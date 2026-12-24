class_name TablaDesafio
extends RefCounted
## Desafío de la semana v2 (24-dic-2026, docs/DECISIONES.md › «Desafío de la semana v2»): tabla local de la semana. El jugador pega los
## códigos de sus amigos (de Reddit, de un chat); cada uno se comprueba en este equipo reproduciendo la partida (CodigoDesafio) y, si
## vale, entra con el apodo que escribe quien lo pega. Se guarda solo aquí (user://desafio_tabla.json): sin servidor, sin cuentas y sin
## enviar nada. Las filas guardan el resumen, no el código.

const ALIAS_MAX := 24
static var ruta := "user://desafio_tabla.json"  # las pruebas la cambian a un archivo temporal


static func leer() -> Array:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(ruta)) if FileAccess.file_exists(ruta) else null
	return (v as Array).filter(func(x: Variant) -> bool: return x is Dictionary and x.get("semana") is String and x.get("huella") is String) if v is Array else []


static func _escribir(lista: Array) -> void:
	var tmp := ruta + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(lista))
	f.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(ruta))


static func limpiar_alias(a: String) -> String:
	## Apodo de una fila: una línea, sin espacios de sobra, de largo acotado; «Amigo» si viene vacío.
	var t := " ".join(a.replace("\n", " ").replace("\t", " ").split(" ", false)).left(ALIAS_MAX)
	return t if t != "" else Idioma.t("Amigo")


static func agregar(texto: String, alias: String, datos: Dictionary, semana: String) -> Dictionary:
	## Comprueba el código pegado y, si vale para `semana`, lo agrega (o actualiza el apodo si ya estaba).
	## {ok, motivo, texto, fila, repetido}.
	var v := CodigoDesafio.validar_texto(texto, datos, semana)
	if not bool(v["ok"]):
		v["fila"] = {}
		v["repetido"] = false
		return v
	var r: Dictionary = v["resumen"]
	var fila := {"semana": String(r["semana"]), "alias": limpiar_alias(alias), "puntaje": int(r["puntaje"]), "final": String(r["final"]),
		"aprobacion": float(r["aprobacion"]), "crisis": String((r.get("crisis", {}) as Dictionary).get("calidad", "")), "huella": String(r["huella"]),
		"fecha": Time.get_date_string_from_system(true)}
	var lista := leer()
	var repetido := false
	for x in lista:
		if String(x["semana"]) == fila["semana"] and String(x["huella"]) == fila["huella"]:
			x["alias"] = fila["alias"]
			repetido = true
	if not repetido:
		lista.append(fila)
	var cfg_max := int(datos["leyes"]["desafio_semanal"].get("tabla_max", 40))
	var de_la := lista.filter(func(x: Dictionary) -> bool: return String(x["semana"]) == fila["semana"])
	de_la.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["puntaje"]) > int(b["puntaje"]))
	var otras := lista.filter(func(x: Dictionary) -> bool: return String(x["semana"]) != fila["semana"])
	_escribir(otras + de_la.slice(0, maxi(1, cfg_max)))
	return {"ok": true, "motivo": "", "texto": "", "fila": fila, "repetido": repetido}


static func quitar(semana: String, huella: String) -> void:
	_escribir(leer().filter(func(x: Dictionary) -> bool: return not (String(x["semana"]) == semana and String(x["huella"]) == huella)))


static func filas(semana: String) -> Array:
	## La tabla de la semana: tu mejor intento («Tú») y los resultados pegados, del mayor al menor puntaje. Un resultado tuyo que también
	## pegaste aparece una vez.
	var res: Array = []
	var vistas := {}
	var mios := RankingDesafio.de_semana(semana)
	if not mios.is_empty():
		var m: Dictionary = mios[0]
		res.append({"alias": Idioma.t("Tú"), "puntaje": int(m["puntaje"]), "final": String(m.get("resultado", "")), "aprobacion": float(m.get("aprobacion", 0.0)),
			"crisis": String((m.get("crisis", {}) as Dictionary).get("calidad", "")) if m.get("crisis") is Dictionary else "", "huella": String(m.get("huella", "")), "propia": true})
		for x in mios:
			vistas[String(x.get("huella", ""))] = true
	for x in leer():
		if String(x["semana"]) == semana and not vistas.has(String(x["huella"])):
			var f: Dictionary = (x as Dictionary).duplicate()
			f["propia"] = false
			res.append(f)
	res.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["puntaje"]) > int(b["puntaje"]))
	return res
