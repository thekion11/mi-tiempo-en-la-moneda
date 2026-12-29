class_name RegistroReto
extends RefCounted
## Tus líneas del reto semanal de transporte, solo en este dispositivo (user://retos_linea.json): la mejor de cada semana y el último trazado,
## para seguir donde lo dejaste. Sin servidor ni cuentas.

const SEMANAS := 60  # las más viejas se olvidan
static var ruta := "user://retos_linea.json"  # las pruebas la cambian a un archivo temporal


static func leer() -> Dictionary:
	## {semana: {viajes, costo, modo, estrellas, intentos, plan: {modo, est}}}; vacío si no hay archivo o está dañado.
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(ruta)) if FileAccess.file_exists(ruta) else null
	var res := {}
	if v is Dictionary:
		for k in v:
			if v[k] is Dictionary and DesafioSemanal.numero_semana(String(k)) >= 0:
				res[k] = v[k]
				for c in ["viajes", "estrellas", "costo", "intentos"]:
					if (v[k] as Dictionary).has(c) and not (v[k][c] is float or v[k][c] is int):
						(v[k] as Dictionary).erase(c)
				var viajes := float(v[k].get("viajes", 0.0))
				if not v[k].has("estrellas") or not (viajes > 0.0 and viajes < 1e7):  # ninguna línea mueve diez millones al día
					(v[k] as Dictionary).erase("viajes")
				v[k]["estrellas"] = clampi(int(v[k].get("estrellas", 0)), 0, 3)
	return res


static func de(clave: String) -> Dictionary:
	return leer().get(clave, {})


static func _escribir(todo: Dictionary) -> void:
	var claves: Array = todo.keys()
	claves.sort_custom(func(a: String, b: String) -> bool: return DesafioSemanal.numero_semana(a) > DesafioSemanal.numero_semana(b))
	for k in claves.slice(SEMANAS):
		todo.erase(k)
	var tmp := ruta + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return
	var bien := f.store_string(JSON.stringify(todo))
	f.close()
	if not bien:  # sin espacio: se queda lo anterior
		return
	DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(ruta))


static func guardar_plan(clave: String, modo: String, est: PackedVector2Array) -> void:
	## El trazado como quedó al salir.
	var todo := leer()
	var x: Dictionary = todo.get(clave, {})
	x["plan"] = {"modo": modo, "est": Array(est).map(func(p: Vector2) -> Array: return [p.x, p.y])}
	todo[clave] = x
	_escribir(todo)


static func anotar(clave: String, a: Dictionary, estrellas: int) -> bool:
	## Una línea entregada. Devuelve si es tu mejor marca de la semana.
	var todo := leer()
	var x: Dictionary = todo.get(clave, {})
	x["intentos"] = int(x.get("intentos", 0)) + 1
	var mejor := float(a["viajes"]) > float(x.get("viajes", 0.0))
	if mejor:
		x.merge({"viajes": roundi(float(a["viajes"])), "costo": roundi(float(a["costo"])), "modo": String(a["modo"]), "estrellas": estrellas}, true)
	todo[clave] = x
	_escribir(todo)
	return mejor


static func plan(clave: String) -> Dictionary:
	## El último trazado {modo, est: PackedVector2Array}; {} si no hay o no se entiende.
	var p: Variant = de(clave).get("plan")
	if not (p is Dictionary) or not (p.get("est") is Array) or not (p.get("modo") is String):
		return {}
	var est := PackedVector2Array()
	for q in p["est"]:
		if not (q is Array) or q.size() != 2 or not (q[0] is float) or not (q[1] is float) or not is_finite(q[0]) or not is_finite(q[1]):
			return {}
		est.append(Vector2(q[0], q[1]).clamp(Vector2.ZERO, Vector2.ONE))
	return {"modo": String(p["modo"]), "est": est}
