class_name ConsejosAsesores
extends RefCounted
## §R10 (evaluación del 22-dic-2026, «Asesores: 55/100»): voz de los asesores según la situación del gobierno. Cada asesor de
## data/asesores.json trae su historia, un consejo por situación (aprobación baja, caja baja, Congreso difícil, equipo dividido
## o buen momento) y un roce con otro asesor. Solo presentación: lee los indicadores y no cambia nada.

## Umbrales de presentación (no son balance: solo eligen qué consejo leer). Orden = prioridad si hay empate.
const SITUACIONES: Array[Array] = [["aprobacion", 40.0, "aprobacion_baja"], ["fiscal", 40.0, "caja_baja"], ["capital", 40.0, "congreso_dificil"], ["cohesion", 45.0, "equipo_dividido"]]
const CALMA := "buen_momento"


static func situacion(indicadores: Dictionary) -> String:
	## La situación más apretada (el indicador más por debajo de su umbral) o «buen_momento» si ninguno lo está.
	var peor := CALMA
	var margen := 0.0
	for s in SITUACIONES:
		var falta := float(s[1]) - float(indicadores.get(String(s[0]), 100.0))
		if falta > margen:
			margen = falta
			peor = String(s[2])
	return peor


static func consejo(asesor: Dictionary, sit: String) -> String:
	return Idioma.t(String((asesor.get("consejos", {}) as Dictionary).get(sit, "")))


static func de_la_semana(motor: MotorTurno) -> Dictionary:
	## {asesor, texto} de un asesor contratado (rota cada semana) según la situación; {} sin asesores.
	var ids := motor.estado.asesores
	if ids.is_empty():
		return {}
	var id := ids[posmod(motor.estado.turno_actual, ids.size())]
	var a: Dictionary = motor.equipo.asesores.get(id, {})
	var t := consejo(a, situacion(motor.estado.indicadores))
	return {} if t == "" else {"asesor": Idioma.t(String(a.get("nombre", id))), "texto": t}


static func roce_en_equipo(motor: MotorTurno) -> Dictionary:
	## El primer roce entre dos asesores contratados: {asesor, con, texto}; {} si no hay.
	for id in motor.estado.asesores:
		var a: Dictionary = motor.equipo.asesores.get(id, {})
		var r: Dictionary = a.get("roce", {})
		if motor.estado.asesores.has(String(r.get("con", ""))):
			var otro: Dictionary = motor.equipo.asesores.get(String(r["con"]), {})
			return {"asesor": Idioma.t(String(a["nombre"])), "con": Idioma.t(String(otro.get("nombre", ""))), "texto": Idioma.t(String(r["linea"]))}
	return {}


static func roce(motor: MotorTurno, asesor: Dictionary) -> String:
	## Línea de la ficha: «Choca con X: …» (vacía si no tiene roce).
	var r: Dictionary = asesor.get("roce", {})
	var otro: Dictionary = motor.equipo.asesores.get(String(r.get("con", "")), {})
	if otro.is_empty():
		return ""
	return Idioma.t("Choca con %s: «%s»") % [Idioma.t(String(otro["nombre"])), Idioma.t(String(r["linea"]))]
