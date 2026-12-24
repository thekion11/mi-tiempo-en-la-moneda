class_name RegistroHistoria
extends RefCounted
## Mejor resultado de cada escenario del modo historia (ronda 13), guardado solo en este dispositivo (user://historia_mejores.json):
## estrellas, objetivos cumplidos y fecha UTC. No se envía a ninguna parte. Las partidas con trucos no cuentan.

static var ruta := "user://historia_mejores.json"  # las pruebas la cambian a un archivo temporal


static func leer() -> Dictionary:
	## {id de escenario: {estrellas, cumplidos, total, fecha, huellas}} ({} si no hay archivo o está dañado).
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(ruta)) if FileAccess.file_exists(ruta) else null
	if not (v is Dictionary):
		return {}
	var res := {}
	for k in v:
		if v[k] is Dictionary and (v[k] as Dictionary).has("estrellas"):
			res[String(k)] = v[k]
	return res


static func mejor(id: String) -> Dictionary:
	## Mejor resultado guardado del escenario `id` ({} si nunca lo terminaste).
	return leer().get(id, {})


static func registrar(motor: MotorTurno, leyes: Dictionary) -> Dictionary:
	## Anota el resultado de un escenario terminado (una vez por partida: volver a ver el final no lo repite). Devuelve {record, mejor}
	## (record: esta partida es el mejor resultado) o {} si no corresponde (no es del modo historia, no terminó o tiene trucos).
	var id := ModoHistoria.id_de(motor.estado)
	if id == "" or MotorTurno.ETAPAS_JUEGO.has(motor.estado.etapa) or motor.estado.ciclo != 1 or motor.mod.trucos.con_trucos():
		return {}
	var r := ModoHistoria.resultado(motor, leyes)
	var huella := motor.estado.calcular_huella().substr(0, 16)
	var todo := leer()
	var previo: Dictionary = todo.get(id, {})
	var huellas: Array = previo.get("huellas", [])
	if huellas.has(huella):  # final ya anotado (se vuelve a mostrar): es el mejor si iguala lo guardado
		return {"record": int(previo["estrellas"]) == int(r["estrellas"]) and int(previo.get("cumplidos", 0)) == int(r["cumplidos"]), "mejor": previo}
	var nuevo := previo.is_empty() or int(r["estrellas"]) > int(previo["estrellas"]) or (int(r["estrellas"]) == int(previo["estrellas"]) and int(r["cumplidos"]) > int(previo.get("cumplidos", 0)))
	var fila := {"estrellas": int(r["estrellas"]), "cumplidos": int(r["cumplidos"]), "total": int(r["total"]), "fecha": Time.get_date_string_from_system(true)} if nuevo else previo.duplicate()
	huellas.append(huella)
	fila["huellas"] = huellas.slice(maxi(0, huellas.size() - 20))
	todo[id] = fila
	var tmp := ruta + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(todo))
		f.close()
		DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(ruta))
	return {"record": nuevo, "mejor": fila}
