class_name SucesionCarrera
extends RefCounted
## Quién gobierna después de ti y cuándo vuelve a votar el país (docs/DECISIONES.md §R22; diseño «Qué ser al dejar La Moneda», 24-dic-2026).
## Arregla dos incoherencias de la carrera: (1) tu candidato ganaba y tú pasabas igual a la oposición contra un gobierno «rival»; ahora, si tu
## sector sigue en La Moneda, seguir la carrera es romper con él y cuesta cohesión; (2) tras un mandato completo la elección siguiente llegaba
## a los pocos meses (2030); ahora, al cerrar la oposición, el reloj salta hasta la campaña de la primera vuelta que toca (cada 4 años, tercer
## domingo de noviembre: 2033, 2037…). Las dos reglas valen solo para la carrera seguida con este cambio (la entrada «continuar» lleva
## «fecha»): un guardado anterior se reproduce igual que antes. Solo lectura del estado salvo `al_continuar`. Cifras en leyes.json › sucesion.

const CLAVE := "salto_fecha"
const _DIA := 86400


static func sector_propio(m: MotorTurno) -> bool:
	## ¿Gobierna tu sector después de tu mandato completo? Sí sobre el umbral alto, no bajo el reñido; entre ambos decide la semilla, más
	## probable cuanto más cerca del umbral alto. Tras una caída (o sin mandato completo) gobierna el otro sector.
	var e := m.estado
	if e.etapa != "fin_mandato":
		return false
	var c: Dictionary = m.catalogo_leyes["sucesion"]
	var ap := e.ind("aprobacion")
	var alto := float(c["umbral_gana"])
	var bajo := float(c["umbral_renida"])
	if ap >= alto or ap < bajo:
		return ap >= alto
	return float(Huella.fnv32("%d:%d:sucesor" % [e.semilla, e.ciclo]) % 10000) / 10000.0 < (ap - bajo) / (alto - bajo)


static func rompe(m: MotorTurno) -> bool:
	## ¿Seguir la carrera ahora es romper con tu sector? (mandato completo sin reelección y tu sector sigue gobernando). En un gobierno de
	## época anterior a 1990 no hay sucesión presidencial de hoy que romper (repaso 2, G-G3: FinEpoca.antigua), y no cuesta cohesión.
	return sector_propio(m) and not m.estado.cartas_ejecutadas.has("reforma_reeleccion") and not FinEpoca.antigua(m)


static func al_continuar(m: MotorTurno, con_fecha: bool) -> void:
	## Lo llama MotorMandato.continuar_carrera antes de abrir el periodo: con la regla nueva, deja el reloj listo para saltar al cerrar la
	## oposición y cobra la cohesión si rompes con tu sector.
	if not con_fecha:
		return
	var e := m.estado
	e.extra[CLAVE] = true
	if rompe(m):
		e.indicadores["cohesion"] = clampf(e.ind("cohesion") - float(m.catalogo_leyes["sucesion"]["romper_cohesion"]), 0.0, 100.0)


static func activa(m: MotorTurno) -> bool:
	## ¿Esta carrera sigue con las reglas de §R22? (la entrada «continuar» llevó «fecha»; un guardado anterior no).
	return bool(m.estado.extra.get(CLAVE, false))


static func saltar(m: MotorTurno) -> int:
	## Lo llama MotorMandato.cerrar_oposicion: calcula el salto y, si lo hay, deja el aviso de los años que pasan para la primera semana de
	## la campaña ({ciclo, anios, anio} en extra.salto_aviso). Devuelve los días del salto.
	var d := salto(m)
	var real := d - PreviaCiclos.semanas_de_la_oposicion(m) * m.estado.dias_por_turno  # 27-dic: las semanas que la etapa previa tomó de la oposición no son un salto
	if real > 0:
		var e := m.estado
		var cal: Dictionary = m.catalogo_leyes["calendario"]
		var parte := Time.get_unix_time_from_datetime_string(String(cal["fecha_inicio_mandato"]) + "T00:00:00") + float(e.dias_carrera + m.mandato.e_dias_oposicion() + d) * _DIA
		var dias_campana := int(m.catalogo_leyes["hemiciclo"]["semanas_campana"]) * e.dias_por_turno
		var anio := int(Time.get_datetime_dict_from_unix_time(int(parte + float(dias_campana) * _DIA))["year"])
		e.extra["salto_aviso"] = {"ciclo": e.ciclo + 1, "anios": maxi(1, roundi(float(real) / float(m.catalogo_leyes["sucesion"]["dias_por_anio"]))), "anio": anio}
	return d


static func aviso(m: MotorTurno) -> Dictionary:
	## Aviso de la primera semana de la campaña tras un salto (o de su etapa previa corta, si la hay): {texto, n, anio}, con texto la plantilla de leyes.json › sucesion › textos
	## («Pasaron {n} años. El país vuelve a votar en noviembre de {anio}.»); {} si no toca.
	var e := m.estado
	var a: Dictionary = e.extra.get("salto_aviso", {})
	var pv: Dictionary = e.extra.get("previa", {})  # 27-dic: con etapa previa corta antes de la campaña, el aviso sale en su primera semana
	var etapa := "previa" if bool(pv.get("corta", false)) and int(pv.get("ciclo", -1)) == e.ciclo else "campana"
	if a.is_empty() or int(a["ciclo"]) != e.ciclo or e.etapa != etapa or e.turno_actual != 1:
		return {}
	var tx: Dictionary = m.catalogo_leyes["sucesion"]["textos"]
	return {"texto": String(tx["salto_uno"] if int(a["anios"]) == 1 else tx["salto"]), "n": int(a["anios"]), "anio": int(a["anio"])}


static func salto(m: MotorTurno, dias_oposicion: int = -1) -> int:
	## Días que salta el reloj al cerrar la oposición, para que la campaña parta 8 semanas antes de la primera vuelta que toca (en múltiplos de
	## 7, para que la semana absoluta siga entera). 0 con un guardado anterior, en épocas y escenarios, o sin calendario. dias_oposicion:
	## los días de oposición a suponer (por omisión, los jugados hasta hoy).
	var e := m.estado
	if not activa(m) or e.partido.get("escenario") != null or ModoHistoria.id_de(e) != "":
		return 0
	var cal: Dictionary = m.catalogo_leyes.get("calendario", {})
	if not cal.has("fecha_inicio_mandato") or not cal.has("fecha_primera_vuelta"):
		return 0
	var dia0 := Time.get_unix_time_from_datetime_string(String(cal["fecha_inicio_mandato"]) + "T00:00:00")
	var dias_campana := int(m.catalogo_leyes["hemiciclo"]["semanas_campana"]) * e.dias_por_turno
	var parte := dia0 + float(e.dias_carrera + (m.mandato.e_dias_oposicion() if dias_oposicion < 0 else dias_oposicion)) * _DIA  # cuándo partiría la campaña, sin salto
	var anio := int(String(cal["fecha_primera_vuelta"]).substr(0, 4))
	var paso := int(m.catalogo_leyes["sucesion"]["anios_entre_elecciones"])
	while anio < int(Time.get_datetime_dict_from_unix_time(int(parte))["year"]) + paso + 1:
		var inicio := primera_vuelta(anio) - float(dias_campana) * _DIA
		if inicio >= parte:
			return int((inicio - parte) / _DIA) / 7 * 7
		anio += paso
	return 0


static func primera_vuelta(anio: int) -> float:
	## Unix de la primera vuelta presidencial de ese año: el tercer domingo de noviembre (Constitución, art. 26; 16-nov-2025, 20-nov-2033).
	var d1 := Time.get_unix_time_from_datetime_string("%d-11-01T00:00:00" % anio)
	var wd := int(Time.get_datetime_dict_from_unix_time(int(d1))["weekday"])  # 0 = domingo
	return d1 + float(((7 - wd) % 7) + 14) * _DIA
