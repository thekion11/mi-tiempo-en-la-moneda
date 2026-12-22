class_name AlmacenEscenarios
extends RefCounted
## Escenarios del editor guardados en el equipo (§FD, Fase 2): los del juego (res://data/escenarios, solo lectura), los del jugador
## (user://escenarios/mios) y los importados de otros jugadores (user://escenarios/importados). Exportar e importar como texto JSON
## (portapapeles) o como archivo (descarga en la web, carpeta del juego en escritorio y Android).

const DEL_JUEGO := "res://data/escenarios/"
const CARPETAS := {"mios": "user://escenarios/mios/", "importados": "user://escenarios/importados/"}
const RAIZ_USUARIO := "user://escenarios/"

static var ruta_base := ""  # pruebas: otra carpeta en vez de user://escenarios/ (vacío = la normal)


static func carpeta(origen: String) -> String:
	if ruta_base != "":
		return ruta_base.path_join(origen) + "/"
	return String(CARPETAS.get(origen, RAIZ_USUARIO + origen + "/"))


static func del_juego() -> Array[Dictionary]:
	## Escenarios que trae el juego, en el orden del plan (Chile 2025 primero).
	var orden := ["chile_2025", "dos_bloques", "congreso_fragmentado", "sin_el_centro", "presidente_sin_mayoria", "coalicion_siete", "regiones_primero"]
	var out: Array[Dictionary] = []
	var vistos := {}
	for id in orden:
		var e: Variant = Datos.leer_json(DEL_JUEGO + id + ".json") if FileAccess.file_exists(DEL_JUEGO + id + ".json") else null
		if e is Dictionary:
			out.append(e)
			vistos[id] = true
	for f in DirAccess.get_files_at(DEL_JUEGO):
		var id := f.get_basename()
		if f.ends_with(".json") and not (f in Escenario.NO_ESCENARIOS) and not vistos.has(id):
			var e: Variant = Datos.leer_json(DEL_JUEGO + f)
			if e is Dictionary:
				out.append(e)
	return out


static func propios(origen: String) -> Array[Dictionary]:
	## Escenarios guardados por el jugador (origen «mios» o «importados»), por título. Un archivo dañado se salta.
	var out: Array[Dictionary] = []
	var dir := carpeta(origen)
	if not DirAccess.dir_exists_absolute(dir):
		return out
	for f in DirAccess.get_files_at(dir):  # un corte entre borrar y renombrar (Windows) dejó solo el .tmp: se recupera
		if f.ends_with(".json.tmp") and not FileAccess.file_exists(dir + f.trim_suffix(".tmp")):
			DirAccess.rename_absolute(ProjectSettings.globalize_path(dir + f), ProjectSettings.globalize_path(dir + f.trim_suffix(".tmp")))
	for f in DirAccess.get_files_at(dir):
		if not f.ends_with(".json"):
			continue
		var e: Variant = _json(FileAccess.get_file_as_string(dir + f))
		if e is Dictionary and _legible(e, f.get_basename()):
			out.append(e)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a["titulo"]).naturalnocasecmp_to(String(b["titulo"])) < 0)
	return out


static func _legible(e: Dictionary, nombre: String) -> bool:
	## Lo mínimo para listarlo, borrarlo y editarlo sin caerse: forma válida, id igual al nombre del archivo y textos como texto.
	if not Escenario.forma_valida(e) or not (e.get("id") is String) or String(e["id"]) != nombre or not (e.get("titulo") is String):
		return false
	return [e.get("autor", ""), e.get("descripcion", "")].all(func(v: Variant) -> bool: return v is String)


static func guardar(esc: Dictionary, origen: String) -> bool:
	## Guarda el escenario como <id>.json (lo escribe aparte y lo renombra, como el guardado de la partida).
	var dir := carpeta(origen)
	DirAccess.make_dir_recursive_absolute(dir)
	var ruta := dir + String(esc.get("id", "escenario")) + ".json"
	var f := FileAccess.open(ruta + ".tmp", FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(texto(esc))
	f.close()
	if FileAccess.file_exists(ruta):  # Windows no renombra sobre un archivo existente; si se corta aquí, propios() recupera el .tmp
		DirAccess.remove_absolute(ProjectSettings.globalize_path(ruta))
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(ruta + ".tmp"), ProjectSettings.globalize_path(ruta)) == OK


static func borrar(id: String, origen: String) -> void:
	var ruta := carpeta(origen) + id + ".json"
	if FileAccess.file_exists(ruta):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(ruta))


static func existe(id: String) -> bool:
	## true si algún escenario (del juego, propio o importado) ya usa ese id.
	if FileAccess.file_exists(DEL_JUEGO + id + ".json"):
		return true
	for origen in CARPETAS:
		if FileAccess.file_exists(carpeta(origen) + id + ".json"):
			return true
	return false


static func id_libre(base: String) -> String:
	## Id nuevo a partir de `base` que no choque con otro escenario (base_2, base_3…), dentro del largo permitido.
	var raiz := base.left(24)
	var id := raiz
	var n := 2
	while existe(id):
		id = "%s_%d" % [raiz, n]
		n += 1
	return id


static func texto(esc: Dictionary) -> String:
	## JSON legible del escenario (lo que se copia, se descarga o se pega en un comentario).
	return JSON.stringify(esc, "  ", false)


static func desde_texto(txt: String) -> Variant:
	## El escenario que trae un texto pegado (un objeto JSON) o null si no es JSON.
	var limpio := txt.replace("\ufeff", "").strip_edges()  # un texto pegado desde otro programa puede traer la marca BOM
	if limpio == "" or not limpio.begins_with("{"):
		return null
	return _json(limpio)


static func _json(t: String) -> Variant:
	## Lee JSON sin escribir un error en el registro si el texto está roto (un archivo dañado o un pegado incompleto es normal).
	var j := JSON.new()
	return j.data if j.parse(t) == OK else null


static func copia(esc: Dictionary, autor: String = "") -> Dictionary:
	## Copia editable de un escenario con id propio, para guardarla en «mios» sin pisar el original.
	var c := esc.duplicate(true)
	c["id"] = id_libre(String(esc.get("id", "escenario")) + "_copia")
	c["titulo"] = (String(esc.get("titulo", "Escenario")) + " (copia)").left(60)
	c["autor"] = autor  # la copia es del jugador: no conserva la firma del juego ni la de otro jugador
	c.erase("ficcion")
	if autor == "":
		c.erase("autor")
	return c


static func importar(txt: String, datos: Dictionary) -> Dictionary:
	## Revisa un texto pegado y, si sirve, lo guarda en «importados» (con id propio si ese id ya existe).
	## Devuelve {ok, errores, escenario}.
	var e: Variant = desde_texto(txt)
	if not (e is Dictionary):
		return {"ok": false, "errores": [tr_es("El texto no es un escenario: pega el texto completo, desde la primera llave.")], "escenario": {}}
	var errs := Escenario.errores(e, datos)
	if not errs.is_empty():
		return {"ok": false, "errores": errs, "escenario": e}
	var esc: Dictionary = e
	if existe(String(esc["id"])):
		esc = esc.duplicate(true)
		esc["id"] = id_libre(String(esc["id"]))
	return {"ok": guardar(esc, "importados"), "errores": [], "escenario": esc}


static func exportar_archivo(esc: Dictionary) -> String:
	## Descarga el escenario como archivo en la web; en escritorio y Android lo deja en la carpeta del juego y devuelve su ruta.
	var nombre := String(esc.get("id", "escenario")) + ".json"
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(texto(esc).to_utf8_buffer(), nombre, "application/json")
		return nombre
	var dir := carpeta("exportados")
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(dir + nombre, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_string(texto(esc))
	f.close()
	return ProjectSettings.globalize_path(dir + nombre)


static func copiar(esc: Dictionary) -> void:
	## Copia el texto del escenario al portapapeles (también en la web, donde el portapapeles es del navegador).
	DisplayServer.clipboard_set(texto(esc))  # en la web Godot ya lo pasa al portapapeles del navegador

static func tr_es(t: String) -> String:
	return Idioma.t(t)
