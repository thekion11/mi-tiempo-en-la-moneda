class_name EconomiaEpocaTexto
extends RefCounted
## La economía de la época (Gestión › «La economía de la época»), en el idioma de la interfaz. sim/epoca_economia.gd › campo() la arma en
## español y la guarda en el escenario, que entra en el guardado y en la huella: no puede cambiar con el idioma. Aquí se vuelve a separar
## en sus piezas (oraciones enteras unidas con un espacio) y cada una se traduce: las plantillas de data/epocas/indice.json ›
## escenario.economia (inflación, colección, moneda, exportaciones, sin informe) se reconocen y se vuelven a llenar con su traducción
## (data/i18n/en/epocas_indice.json), con las cifras en el formato del idioma y cada exportación y fuente traducida; los hechos del gobierno
## se traducen enteros (data/i18n/en/epocas_*.json). Una pieza sin traducción queda en español, con las cifras convertidas. Determinista y
## solo presentación: no lee el gobierno ni su paquete, así una partida importada o reproducida se ve igual.

const CLAVES: Array[String] = ["inflacion_tope", "inflacion_baja", "inflacion", "texto", "moneda", "exportaciones", "sin_informe"]

static var _plantillas: Array = []  # [[RegEx, plantilla en español, [marcas en orden]]]
static var _marca := RegEx.create_from_string("\\{([a-z_]+)\\}")


static func texto(ctx: String) -> String:
	## El texto de la economía de la época para la pantalla (en español, tal cual).
	if not Idioma.ingles() or ctx == "":
		return ctx
	var out: Array[String] = []
	var i := 0
	while i < ctx.length():
		var fines := _fines(ctx, i)
		var hecho := ""
		var fin: int = fines[0]
		for f: int in fines:  # la pieza más corta que tiene traducción (un hecho puede traer «. » adentro)
			hecho = _pieza(ctx.substr(i, f - i))
			if hecho != "":
				fin = f
				break
		if hecho == "":
			hecho = Idioma.cifras_ingles(ctx.substr(i, fin - i))
		out.append(hecho)
		i = fin + 1
	return " ".join(out)


static func _fines(ctx: String, desde: int) -> Array[int]:
	## Dónde puede terminar la pieza que empieza en `desde`: después de cada punto seguido de espacio o del final.
	var res: Array[int] = []
	var k := ctx.find(".", desde)
	while k >= 0:
		if k + 1 == ctx.length() or ctx[k + 1] == " ":
			res.append(k + 1)
		k = ctx.find(".", k + 1)
	if res.is_empty() or res[res.size() - 1] != ctx.length():
		res.append(ctx.length())
	return res


static func _pieza(p: String) -> String:
	## Traducción de una pieza, o "" si no la hay.
	for c in _lista():
		var m: RegExMatch = (c[0] as RegEx).search(p)
		var r := "" if m == null else _llenar(c, m)
		if r != "":
			return r
	return _oracion(p)


static func _llenar(c: Array, m: RegExMatch) -> String:
	## La plantilla traducida con sus marcas llenas; "" si falta la traducción o una marca no es válida.
	var destino := Idioma.t(String(c[1]))
	if destino == String(c[1]):
		return ""
	var vals := {}
	for j in (c[2] as Array).size():
		var v := _valor(String(c[2][j]), m.get_string(j + 1))
		if v == "":
			return ""
		vals[String(c[2][j])] = v
	return destino.format(vals)


static func _valor(marca: String, v: String) -> String:
	## El valor de una marca en el idioma de la interfaz; "" si no es un valor válido (se tragó otra pieza o no tiene traducción).
	if marca == "texto":
		return _oracion(v + ".").trim_suffix(".")
	if v.contains(". "):
		return ""
	match marca:
		"valor", "juego":
			return Idioma.cifras_ingles(v)
		"lista":
			var items: Array[String] = []
			for x in v.split(", "):
				items.append(Idioma.t(x))
			return ", ".join(items)
		"anio":
			return v
	return Idioma.t(v)


static func _oracion(p: String) -> String:
	## Una oración de los datos traducida entera (con o sin el punto final que le agrega sim/); "" sin traducción.
	var t := Idioma.t(p)
	if t != p:
		return t
	var sin := p.trim_suffix(".")
	t = Idioma.t(sin)
	if t == sin:
		return ""
	return t if t.ends_with(".") or t.ends_with("!") or t.ends_with("?") else t + "."


static func _lista() -> Array:
	if not _plantillas.is_empty():
		return _plantillas
	var indice: Variant = Datos.leer_json("res://data/epocas/indice.json")
	var cfg: Dictionary = (indice as Dictionary).get("escenario", {}).get("economia", {}) if indice is Dictionary else {}
	for k in CLAVES:
		var es := String(cfg.get(k, ""))
		if es == "" or _marca.search(es) == null:
			continue  # sin marcas («sin_informe»): se traduce entera
		var patron := "^"
		var marcas: Array[String] = []
		var desde := 0
		for m in _marca.search_all(es):
			patron += _escapar(es.substr(desde, m.get_start() - desde)) + "(.+?)"
			marcas.append(m.get_string(1))
			desde = m.get_end()
		_plantillas.append([RegEx.create_from_string(patron + _escapar(es.substr(desde)) + "$"), es, marcas])
	return _plantillas


static func _escapar(t: String) -> String:
	var out := ""
	for ch in t:
		out += ("\\" + ch) if ch in ".^$*+?()[]{}|\\/" else ch
	return out
