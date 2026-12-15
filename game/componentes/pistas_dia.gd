class_name PistasDia
extends RefCounted
## Pistas contextuales al cerrar la semana (mejoras #85 y #86 de la prueba del 03-dic): solo leen el registro de acciones
## y aparecen una vez por racha (la semana en que la racha llega a su largo), no cada semana.

const SEMANAS_SIN_CARTAS := 2
const SEMANAS_CAYENDO := 3


static func _semanas(est: EstadoSimulacion) -> Array[Dictionary]:
	## Cada semana cerrada de la etapa en curso: {aprobacion, cartas} (cartas jugadas o delegadas esa semana).
	var res: Array[Dictionary] = []
	var cartas := 0
	for a in est.registro_acciones:
		if String(a["tipo"]) == "periodo_nuevo" or String(a["etapa"]) != est.etapa:
			res.clear()
			cartas = 0
			continue
		if String(a["tipo"]) == "carta":
			cartas += 1
		elif String(a["tipo"]) == "cierre_turno":
			res.append({"aprobacion": float(a["detalle"].get("aprobacion", 0.0)), "cartas": cartas})
			cartas = 0
	return res


static func pista(est: EstadoSimulacion) -> String:
	var s := _semanas(est)
	var sin_cartas := 0
	for i in range(s.size() - 1, -1, -1):
		if int(s[i]["cartas"]) > 0:
			break
		sin_cartas += 1
	if sin_cartas == SEMANAS_SIN_CARTAS:
		return Idioma.t("Llevas %d semanas sin jugar cartas: deslízalas hacia arriba para gobernar; lo que no gastes se guarda solo hasta el tope.") % SEMANAS_SIN_CARTAS
	var cayendo := 0
	for i in range(s.size() - 1, 0, -1):
		if float(s[i]["aprobacion"]) >= float(s[i - 1]["aprobacion"]):
			break
		cayendo += 1
	if cayendo == SEMANAS_CAYENDO and est.etapa == "gobierno":
		return Idioma.t("Tu aprobación cae hace %d semanas: prueba con cartas regionales donde estás más bajo.") % SEMANAS_CAYENDO
	return ""
