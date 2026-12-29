class_name ObrasVista
extends RefCounted
## Avance visible de las obras (ronda 12, dueño 16-dic-2026: «generalmente se ve poco los avances de la infrscatutura»). Solo
## presentación: lee el motor y nunca lo cambia. Arma lo que muestran el mapa (anillo de avance sobre el marcador de la región), el
## telón y la asistente de la semana (qué avanzó, qué cambió de etapa, qué se retrasó y qué se inauguró), la ficha de la obra (etapas
## con fecha estimada) y la ceremonia de inauguración (Inauguracion). La semana se compara con una foto que PantallaDia toma justo
## antes de cerrarla (`foto_previa`); sin foto (partida recién cargada) solo se cuentan las inauguraciones, que salen del registro.

const CORTAS: Array[String] = ["Licitación", "Faena", "Estructura", "Terminación", "Inauguración"]

static var _previa: Dictionary = {}  # id de obra -> {dias, fase, retrasos}: la foto de la semana que se cerró
static var _clave_previa: String = ""  # «ciclo:turno» de esa semana


static func clave(motor: MotorTurno) -> String:
	return "%d:%d" % [motor.estado.ciclo, motor.estado.turno_actual]


static func avance(obra: Dictionary) -> float:
	## Fracción construida (0 a 1).
	return clampf(float(obra.get("dias_avanzados", 0)) / maxf(1.0, float(obra.get("dias_totales", 1))), 0.0, 1.0)


static func fase_continua(obra: Dictionary) -> float:
	## Fase de la maqueta 3D (1,0 a 5,0) que avanza un poco cada semana: la etapa entera más lo hecho dentro de ella.
	return clampf(1.0 + 5.0 * avance(obra), 1.0, 5.0)


static func foto_previa(motor: MotorTurno) -> void:
	## La llama PantallaDia antes de cerrar la semana: guarda cuánto llevaba cada obra en curso.
	_previa = {}
	for o in motor.estado.obras_en_curso:
		_previa[String(o["id"])] = {"dias": int(o["dias_avanzados"]), "fase": MotorObras.fase_de(o), "retrasos": int(o["retrasos"])}
	_clave_previa = clave(motor)


static func previa(obra: Dictionary, motor: MotorTurno) -> Dictionary:
	## La foto de esta obra al empezar la semana recién cerrada ({} si no la hay o es de otra semana).
	if _clave_previa == "" or _clave_previa != "%d:%d" % [motor.estado.ciclo, motor.estado.turno_actual - 1]:
		return {}
	return _previa.get(String(obra.get("id", "")), {})


static func inauguradas(motor: MotorTurno) -> Array[Dictionary]:
	## Obras terminadas al cerrar la semana anterior (del registro de acciones), en el orden en que se terminaron.
	var e := motor.estado
	var desde := int(e.periodos_registro[-1][0]) if not e.periodos_registro.is_empty() else 0  # cada gobierno cuenta sus semanas desde 1
	var ids: Array[String] = []
	var tramos: Array[String] = []  # primer tramo abierto (leyes.json › obras › tramos): la obra sigue en curso
	for i in range(e.registro_acciones.size() - 1, desde - 1, -1):
		var a: Dictionary = e.registro_acciones[i]
		if int(a["turno"]) < e.turno_actual - 1:
			break
		if int(a["turno"]) == e.turno_actual - 1 and String(a["tipo"]) in ["obra_terminada", "obra_tramo"]:
			(ids if String(a["tipo"]) == "obra_terminada" else tramos).push_front(String(a["detalle"].get("obra", "")))
	var res: Array[Dictionary] = []
	for o in e.obras_terminadas:
		if ids.has(String(o["id"])):
			res.append(o)
	for i in range(e.registro_acciones.size() - 1, desde - 1, -1):  # líneas reales de Metro que abren sin tu carta (LineasReales): ceremonia igual
		var a: Dictionary = e.registro_acciones[i]
		if int(a["turno"]) < e.turno_actual - 1:
			break
		if int(a["turno"]) == e.turno_actual - 1 and String(a["tipo"]) == "linea_real_abierta" and e.etapa == "gobierno":
			var d: Dictionary = a["detalle"]
			res.append({"id": "linea_real_%s" % d["linea"], "nombre": d["nombre"], "region": d.get("region", "metropolitana"), "carta_id": "",
					"efectos_final": [], "linea_real": d["linea"], "retrasos": 0, "dias_totales": e.dias_por_turno, "dias_avanzados": e.dias_por_turno, "fase": 5,
					"sin_duracion": true})  # abrió en su fecha sin tu carta: su obra no fue tuya, la ceremonia no dice cuánto duró
	for o in e.obras_en_curso:
		if tramos.has(String(o["id"])):
			var t := (o as Dictionary).duplicate()
			t["primer_tramo"] = true
			res.append(t)
	return res


static func semana(motor: MotorTurno) -> Dictionary:
	## {avanzaron: [{obra, dias}], etapas: [{obra, fase}], retrasadas: [obra], inauguradas: [obra]} de la semana recién cerrada.
	var r := {"avanzaron": [], "etapas": [], "retrasadas": [], "inauguradas": inauguradas(motor)}
	for o in motor.estado.obras_en_curso:
		var p := previa(o, motor)
		if p.is_empty():
			continue
		var d := int(o["dias_avanzados"]) - int(p["dias"])
		if d > 0:
			(r["avanzaron"] as Array).append({"obra": o, "dias": d})
		if MotorObras.fase_de(o) > int(p["fase"]):
			(r["etapas"] as Array).append({"obra": o, "fase": MotorObras.fase_de(o)})
		if int(o["retrasos"]) > int(p["retrasos"]):
			(r["retrasadas"] as Array).append(o)
	return r


static func linea(motor: MotorTurno) -> String:
	## Una frase con lo que pasó en las obras esta semana ("" si nada): la ve el telón y la dice la asistente.
	var s := semana(motor)
	var partes: Array[String] = []
	for o in s["inauguradas"]:
		partes.append(Idioma.t("inauguraste %s") % NombreCompuesto.de_obra(o, motor.estado.lineas_jugador))
	for f in (s["etapas"] as Array).slice(0, 2):
		partes.append(Idioma.t("%s pasó a %s") % [NombreCompuesto.de_obra(f["obra"], motor.estado.lineas_jugador), Idioma.t(CORTAS[int(f["fase"]) - 1]).to_lower()])
	var n := (s["avanzaron"] as Array).size()
	if n > 0:
		partes.append(Idioma.t("%s avanzaron") % Tema.cuantos(n, "obra", "obras") if n > 1 else Idioma.t("1 obra avanzó"))
	var rr := (s["retrasadas"] as Array).size()
	if rr > 0:
		partes.append(Tema.cuantos(rr, "se retrasó", "se retrasaron"))
	if partes.is_empty():
		return ""
	var t := "; ".join(partes.slice(0, 4))
	return Idioma.t("Obras: %s.") % t


static func ritmo(motor: MotorTurno, obra: Dictionary) -> float:
	## Días que avanza en una semana promedio: lo de cada semana sin retraso (con constructoras del Estado y gobernador) por la
	## probabilidad de que no se retrase. Misma cuenta que MotorObras.avanzar, de solo lectura.
	var dias := float(motor.estado.dias_por_turno)
	var b: Dictionary = motor.obras.bono.call() if motor.obras.bono.is_valid() else {}
	var cp: Dictionary = motor.obras.coop.call() if motor.obras.coop.is_valid() else {}
	var rit := float((motor.obras.leyes["obras"] as Dictionary).get("ritmo", 1.0))  # §R7 de main: ritmo < 1 = obras más largas
	var por_semana := roundf(dias * (rit + float(b.get("velocidad", 0.0)) + float(cp.get(String(obra.get("region", "")), 0.0))))
	var p := motor.obras.prob_retraso(motor.estado, String(obra.get("region", ""))) * (1.0 - float(b.get("calidad", 0.0)))
	return maxf(1.0, por_semana * (1.0 - clampf(p, 0.0, 0.95)))


static func proxima_apertura(motor: MotorTurno, obra: Dictionary) -> Dictionary:
	## Lo próximo que se inaugura de esa obra, sin contar lo que esté detenida: {semanas, tramo: true si es solo su primer tramo}.
	var tr: Dictionary = (motor.obras.leyes["obras"] as Dictionary).get("tramos", {})
	var por_tramo: bool = not obra.has("tramo") and not obra.has("ampliacion") and motor.obras.por_tramos(motor.estado).has(String(obra.get("propuesta", "")))
	var meta := float(obra["dias_totales"]) * (float(tr["umbral"]) if por_tramo else 1.0)
	return {"semanas": maxi(1, semanas_hasta(motor, obra.merged({"pausa": 0}, true), [meta])[0]), "tramo": por_tramo}


static func prob_semana(motor: MotorTurno, obra: Dictionary) -> float:
	## Probabilidad de que se retrase esta semana (0 a 1), con la calidad de las constructoras del Estado.
	var b: Dictionary = motor.obras.bono.call() if motor.obras.bono.is_valid() else {}
	return clampf(motor.obras.prob_retraso(motor.estado, String(obra.get("region", ""))) * (1.0 - float(b.get("calidad", 0.0))), 0.0, 1.0)


static func semanas_hasta(motor: MotorTurno, obra: Dictionary, umbrales: Array, sube_riesgo := 0.0) -> Array[int]:
	## Semanas que faltan para pasar cada uno de esos días de obra (de menor a mayor). Sigue el riesgo semana a semana, como
	## MotorTurno: baja solo con el tiempo, y sube mientras haya más obras a la vez que equipos. `obra` puede no haber partido todavía.
	var d: Dictionary = motor.catalogo_leyes["dinamica"]
	var ob: Dictionary = motor.obras.leyes["obras"]
	var reg := String(obra.get("region", ""))
	var b: Dictionary = motor.obras.bono.call() if motor.obras.bono.is_valid() else {}
	var cp: Dictionary = motor.obras.coop.call() if motor.obras.coop.is_valid() else {}
	var por_semana := maxf(1.0, roundf(float(motor.estado.dias_por_turno) * (float(ob.get("ritmo", 1.0)) + float(b.get("velocidad", 0.0)) + float(cp.get(reg, 0.0)))))
	var calidad := 1.0 - float(b.get("calidad", 0.0))
	var ajuste := motor.obras.ajuste_gobernador(motor.estado, reg)
	var libres := int(d["max_obras_concurrentes"]) + motor.mod.construccion.obras_extra()
	if not aparte(obra):
		libres -= 1
	var otras: Array[float] = []  # semanas que le quedan a cada una de las demás
	for o in motor.estado.obras_en_curso:
		if String(o.get("id", "")) != String(obra.get("id", "-")) and not aparte(o):
			otras.append((float(o["dias_totales"]) - float(o["dias_avanzados"])) / ritmo(motor, o) + float(o.get("pausa", 0)))
	otras.sort()
	var riesgo := float(motor.estado.indicadores.get("riesgo_ejecucion", 0.0)) + sube_riesgo
	var hecho := float(obra["dias_avanzados"])
	var res: Array[int] = []
	var sem := 0
	var detenida := int(obra.get("pausa", 0))  # por un imprevisto (ImprevistosObra): esas semanas no avanza
	var primera := 0  # la primera de las demás que sigue en obras
	while res.size() < umbrales.size():
		if hecho >= float(umbrales[res.size()]):
			res.append(sem)
			continue
		while primera < otras.size() and otras[primera] <= float(sem):
			primera += 1
		var p := clampf((riesgo + ajuste) * float(ob["prob_retraso_por_riesgo"]), 0.0, float(ob["tope_prob_retraso"])) * calidad
		if detenida > 0:
			detenida -= 1
		else:
			hecho += por_semana * (1.0 - clampf(p, 0.0, 0.95))
		riesgo = clampf(riesgo + float(maxi(0, otras.size() - primera - libres)) * float(d["riesgo_por_obra_extra"]) - float(d["riesgo_regen_semanal"]), 0.0, 100.0)
		sem += 1
	return res


static func aparte(o: Dictionary) -> bool:
	## ¿La llevan las empresas de transporte, sin ocupar los equipos del Estado? (líneas trazadas a mano; LineasLibres.obras_aparte)
	return String(o.get("propuesta", "")).begins_with("libre_")


static func semanas_de_obra(motor: MotorTurno, o: Dictionary) -> int:
	## Cuántas semanas tomó de verdad: las que pasaron en el registro desde que partió hasta que abrió (o hasta su primer tramo, si se
	## celebra ese). Cuentan los retrasos, los imprevistos y lo que se ganó acelerando. Una obra sin registro (muestras) se estima por lo avanzado.
	var e := motor.estado
	var dia := func(tipo: String) -> int:  # día de la carrera de su última entrada de ese tipo; -1 si no hay
		var pos: Array = motor.mod.reg_idx.posiciones(e.registro_acciones, tipo)
		for k in range(pos.size() - 1, -1, -1):
			var a: Dictionary = e.registro_acciones[pos[k]]
			if String(a["detalle"].get("obra", "")) == String(o.get("id", "-")):
				return RelojPeriodos.base(e, int(pos[k])) + int(a["dia"])
		return -1
	var parte: int = dia.call("obra_iniciada")
	var abre: int = dia.call("obra_tramo" if bool(o.get("primer_tramo", false)) else "obra_terminada")
	if parte >= 0 and abre >= parte:
		return (abre - parte) / maxi(1, e.dias_por_turno) + 1
	var rit := float((motor.obras.leyes["obras"] as Dictionary).get("ritmo", 1.0))
	return maxi(1, ceili(float(o.get("dias_avanzados", 0)) / maxf(1.0, roundf(float(motor.estado.dias_por_turno) * rit)))) + int(o.get("retrasos", 0)) \
			+ (int(motor.mod.imprevistos.de_linea(String(o["linea"]))["semanas"]) if o.has("linea") and not o.has("ampliacion") else 0)


static func estimacion(motor: MotorTurno, obra: Dictionary) -> Dictionary:
	## {semanas, fecha_iso, ritmo, etapas: [{nombre, estado («hecha», «actual», «futura»), semanas, fecha_iso}]}: cuándo empieza cada
	## etapa que falta y cuándo se inaugura, con las obras y el riesgo de hoy. Fecha desde el primer día de la semana en juego (como la cabecera).
	var total := maxf(1.0, float(obra["dias_totales"]))
	var hoy := Hitos.inicio_semana(motor)
	var u0 := int(Time.get_unix_time_from_datetime_string(hoy.substr(0, 10) + "T00:00:00")) if hoy != "" else 0
	var actual := MotorObras.fase_de(obra)
	var faltan := semanas_hasta(motor, obra, range(6).map(func(i: int) -> float: return total * float(i) / 5.0))  # la etapa i+1 empieza al pasar ese día de obra
	var etapas: Array = []
	for i in range(5):
		var est := "hecha" if i + 1 < actual else ("actual" if i + 1 == actual else "futura")
		etapas.append({"nombre": CORTAS[i], "estado": est, "semanas": faltan[i], "fecha_iso": Time.get_date_string_from_unix_time(u0 + faltan[i] * 7 * Hitos.DIA) if u0 > 0 else ""})
	var sem := maxi(1, faltan[5])
	return {"semanas": sem, "ritmo": ritmo(motor, obra), "etapas": etapas, "fecha_iso": Time.get_date_string_from_unix_time(u0 + sem * 7 * Hitos.DIA) if u0 > 0 else ""}


static func texto_estimado(est: Dictionary) -> String:
	## «Inauguración estimada: en 12 semanas (3 mar 2027)».
	var f := String(est.get("fecha_iso", ""))
	return Idioma.t("Inauguración estimada: en %s%s") % [Tema.cuantos(int(est["semanas"]), "semana", "semanas"), (" (%s)" % Hitos.fecha_corta(f)) if f != "" else ""]


static func avance_por_region(est: EstadoSimulacion) -> Dictionary:
	## {región: fracción de su obra más avanzada}: el anillo del marcador en el mapa.
	var r := {}
	for o in est.obras_en_curso:
		var id := String(o["region"])
		r[id] = maxf(float(r.get(id, 0.0)), avance(o))
	return r


static func hitos_por_region(motor: MotorTurno) -> Dictionary:
	## {región: true} donde una obra cambió de etapa en la semana recién cerrada.
	var r := {}
	for f in semana(motor)["etapas"]:
		r[String(f["obra"]["region"])] = true
	return r


static func texto_region(est: EstadoSimulacion, region: String) -> String:
	## « · va en 63 %» (o « · la más avanzada va en 63 %») para la tarjeta de la región ("" sin obras).
	var mejor := -1.0
	var n := 0
	for o in est.obras_en_curso:
		if String(o["region"]) == region:
			mejor = maxf(mejor, avance(o))
			n += 1
	if n == 0:
		return ""
	return (Idioma.t(" · va en %s") if n == 1 else Idioma.t(" · la más avanzada va en %s")) % Tema.pct_frac(mejor)


static func aviso_linea_real(motor: MotorTurno, desde: int) -> String:
	## Tras jugar la carta de una línea real de Metro: cuándo abrirá (la carta ya no abre una obra con barra). "" si no fue esa carta.
	var reg := motor.estado.registro_acciones
	for i in range(maxi(0, desde), reg.size()):
		if String(reg[i]["tipo"]) == "linea_real_impulsada":
			var d: Dictionary = reg[i]["detalle"]
			return Idioma.t("%s abrirá el %s.") % [Idioma.t(String(d.get("nombre", d["linea"]))), Hitos.fecha_corta(String(d["apertura"]))]
	return ""
