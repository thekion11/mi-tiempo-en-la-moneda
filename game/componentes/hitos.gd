class_name Hitos
extends RefCounted
## Próximo hito fijo del calendario y semanas que faltan (§FB, docs/MEJORAS_PRUEBA_03DIC.md #37): «Faltan 3 semanas para la Cuenta Pública».
## Hitos: Cuenta Pública (1 de junio, art. 24 CPR; en una época, el día de sus eventos: 21 de mayo de 1925 a 2016), plazo de la Ley de Presupuestos (MotorLeyPresupuestos.ventana(); ingreso el 30 de
## septiembre, art. 67 CPR), elecciones (presidencial en la campaña; regionales y municipales con MotorIntermedias.proxima()), fin del mandato,
## cierre de la inscripción y comienzo de la campaña en la etapa previa, y Fiestas Patrias (18 de septiembre; Feriados). Solo lee el motor:
## las fechas salen del mismo reloj que la cabecera (Barras.fecha_iso) y las cifras del juego, de data/leyes.json.

const CUENTA_PUBLICA := "06-01"  # art. 24 inciso final de la Constitución (fuentes.json#cpr_texto_bcn_2025_10_07)
const FIESTAS_PATRIAS := "09-18"  # feriado legal (Feriados.FIESTAS)
const EVENTO_CP := "evt_cuenta_publica_"  # eventos de la Cuenta Pública del catálogo: en una época pueden ir el 21 de mayo (mover_eventos)
const DIA := 86400


static func _unix(iso: String) -> int:
	return int(Time.get_unix_time_from_datetime_string(iso.substr(0, 10) + "T00:00:00"))


static func _iso(u: int) -> String:
	return Time.get_date_string_from_unix_time(u)


static func inicio_semana(motor: MotorTurno) -> String:
	## Primer día de la semana en juego (el de la cabecera).
	var e := motor.estado
	return Barras.fecha_iso(motor.catalogo_leyes, e.etapa, e.turno_actual, e.dia_actual, e.ciclo, e.dias_carrera, bool(e.partido.get("semana_partido", false)))


static func _anual(desde: int, mmdd: String) -> int:
	## Próxima fecha MM-DD a partir del día `desde` (incluido), en segundos.
	var anio := int(_iso(desde).left(4))
	for k in range(3):
		var u := _unix("%04d-%s" % [anio + k, mmdd])
		if u >= desde:
			return u
	return -1


static func _hito(id: String, nombre: String, semanas: int, fecha: String) -> Dictionary:
	return {"id": id, "nombre": nombre, "semanas": semanas, "fecha_iso": fecha}


static func lista(motor: MotorTurno) -> Array[Dictionary]:
	## Todos los hitos por venir de la etapa en curso, del más cercano al más lejano: {id, nombre, semanas (0 = esta semana), fecha_iso}.
	var e := motor.estado
	var leyes := motor.catalogo_leyes
	var out: Array[Dictionary] = []
	if not MotorTurno.ETAPAS_JUEGO.has(e.etapa):
		return out
	var dpt := maxi(1, e.dias_por_turno)
	var ini := _unix(inicio_semana(motor))
	var sem := func(u: int) -> int: return floori(float(u - ini) / float(DIA * dpt))
	var fp := _anual(ini, FIESTAS_PATRIAS)
	out.append(_hito("fiestas_patrias", Idioma.t("Fiestas Patrias"), sem.call(fp), _iso(fp)))
	match e.etapa:
		"previa":
			var pv := motor.mod.previa
			if pv.inscripcion_abierta():
				var cierre := String(pv.cfg()["fecha_limite_inscripcion"])
				if pv.corta():  # 27-dic: la etapa previa corta cierra al terminar su semana de cierre, no el 18 de agosto de 2025
					cierre = _iso(ini + (pv.ultima_semana_inscripcion() - e.turno_actual + 1) * dpt * DIA - DIA)
				out.append(_hito("inscripcion", Idioma.t("el cierre de la inscripción de candidaturas"), pv.ultima_semana_inscripcion() - e.turno_actual, cierre))
			var falta := pv.semanas() + 1 - e.turno_actual
			out.append(_hito("campana", Idioma.t("el comienzo de la campaña"), falta, _iso(ini + falta * dpt * DIA)))
		"campana":
			var ronda2 := e.ronda_electoral == 2
			var total := int(leyes["hemiciclo"]["semanas_campana"]) + (e.semanas_balotaje if ronda2 else 0)
			var f := Barras.fecha_iso(leyes, "campana", total + 1, e.dia_actual, e.ciclo, e.dias_carrera)
			out.append(_hito("eleccion", Idioma.t("la segunda vuelta presidencial") if ronda2 else Idioma.t("la elección presidencial"), total - e.turno_actual, f))
		"gobierno":
			var cp := _cuenta_publica(motor, ini)
			out.append(_hito("cuenta_publica", Idioma.t("la Cuenta Pública"), sem.call(cp), _iso(cp)))
			var v := motor.mod.ley_presupuestos.ventana()
			var lp: Dictionary = leyes["ley_presupuestos"]
			if bool(v["abierta"]) and not bool(v["presentada"]):
				var fin := _unix("%04d-%s" % [int(v["anio"]), String(lp["fecha_ingreso"])]) + int(lp["plazo_dias"]) * DIA
				out.append(_hito("presupuestos_plazo", Idioma.t("el fin del plazo de la Ley de Presupuestos"), int(v["semanas_restantes"]), _iso(fin)))
			else:
				var desde := ini + (int(lp["plazo_dias"]) * DIA if bool(v["abierta"]) else 0)  # con la ley del año ya presentada, la del próximo
				var ing := _anual(desde, String(lp["fecha_ingreso"]))
				out.append(_hito("presupuestos", Idioma.t("el ingreso de la Ley de Presupuestos"), sem.call(ing), _iso(ing)))
			var im := motor.intermedias.proxima()
			if not im.is_empty():
				var segunda := String(im["fecha_iso"]) == String(im["segunda_iso"])
				out.append(_hito("intermedias", Idioma.t("la segunda vuelta de gobernadores") if segunda else Idioma.t("las elecciones regionales y municipales"), int(im["semanas_restantes"]), String(im["fecha_iso"])))
			var fm := motor.turnos_mandato() - e.turno_actual
			out.append(_hito("fin_mandato", Idioma.t("el fin del mandato"), fm, _iso(ini + (fm + 1) * dpt * DIA)))
		"oposicion":
			var cp2 := _anual(ini, CUENTA_PUBLICA)
			out.append(_hito("cuenta_publica", Idioma.t("la Cuenta Pública del gobierno"), sem.call(cp2), _iso(cp2)))
	out = out.filter(func(h: Dictionary) -> bool: return int(h["semanas"]) >= 0)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["semanas"]) < int(b["semanas"]))
	return out


static func _cuenta_publica(motor: MotorTurno, ini: int) -> int:
	## Próxima Cuenta Pública en el gobierno, en segundos: la de los eventos «evt_cuenta_publica_…» del catálogo del motor que aún no pasan
	## (en una época de 1925 a 2016 van el 21 de mayo: EpocaEventos.fechas_fijas); si no queda ninguno, la próxima vez que llega el día de
	## esos eventos (o el 1 de junio si no hay). En una partida normal da lo mismo que antes: sus eventos caen el 1 de junio.
	var e := motor.estado
	var proxima := -1
	var mmdd := CUENTA_PUBLICA
	for ev in motor.catalogo_eventos:
		if not String(ev["id"]).begins_with(EVENTO_CP) or String(ev.get("tipo", "")) != "programado" or String(ev.get("etapa", "gobierno")) != "gobierno":
			continue
		var f := Barras.fecha_iso(motor.catalogo_leyes, "gobierno", e.turno_actual, int(ev["dia_objetivo"]), e.ciclo, e.dias_carrera)
		var u := _unix(f)
		if u >= ini and (proxima < 0 or u < proxima):
			proxima = u
		mmdd = f.substr(5, 5)
	return proxima if proxima >= 0 else _anual(ini, mmdd)


static func proximo(motor: MotorTurno) -> Dictionary:
	## El hito más cercano, o {} si no hay ninguno (fines de periodo).
	var l := lista(motor)
	return l[0] if not l.is_empty() else {}


static func fecha_corta(iso: String) -> String:
	## «1 jun 2027».
	var d := Time.get_datetime_dict_from_unix_time(_unix(iso))
	return "%d %s %d" % [int(d["day"]), Idioma.t(Barras.MESES[int(d["month"]) - 1]), int(d["year"])]


static func texto(motor: MotorTurno) -> String:
	## «Faltan 3 semanas para la Cuenta Pública (1 jun 2027)», «Esta semana: …» o "" si no hay hito.
	var h := proximo(motor)
	if h.is_empty():
		return ""
	var n := int(h["semanas"])
	var nombre := Idioma.t(String(h["nombre"]))
	if n == 0:
		return Idioma.t("Esta semana: %s (%s)") % [nombre, fecha_corta(String(h["fecha_iso"]))]
	return (Idioma.t("Falta %s para %s (%s)") if n == 1 else Idioma.t("Faltan %s para %s (%s)")) % [Tema.cuantos(n, "semana", "semanas"), nombre, fecha_corta(String(h["fecha_iso"]))]  # revisión 22-dic (F44): sin «Faltan» suelto en inglés


static func linea_asistente(motor: MotorTurno) -> Array:
	## Para el asistente de la semana: [] o una frase con el próximo hito.
	var t := texto(motor)
	return [] if t == "" else [Elenco.linea("asistente", Idioma.t("Próximo hito: %s.") % (t.left(1).to_lower() + t.substr(1)))]
