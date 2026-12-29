class_name TraduccionPlantillas
extends Translation
## Traducción de los textos de data/ que sim/ arma llenando marcas ({lugar}, {nombre}, {obra}, {region}…): «Paro regional en el
## Maule» no está tal cual en ninguna capa, pero sí su plantilla «Paro regional en {lugar}». Cada plantilla traducida de las capas
## data/i18n/<idioma>/ se guarda aquí como expresión regular; cuando Godot no encuentra un texto exacto, prueba las plantillas que
## empiezan igual, saca los valores de las marcas, los traduce (sin el artículo en minúscula de las frases hechas: «el Maule» ->
## «Maule») y llena la plantilla traducida. Solo presentación: los datos y la simulación siguen en español.

const PREFIJO := 3  # letras del comienzo fijo de la plantilla que la indexan
const ARTICULOS: Array[String] = ["el ", "la ", "los ", "las "]
const CIFRA := "(-?[0-9][0-9.,]*)"  # lo que llena una marca «%d»

var _por_prefijo: Dictionary = {}  # comienzo fijo (PREFIJO letras) -> [plantilla]
var _abiertas: Array = []  # plantillas que empiezan con una marca: se prueban por su final fijo
var _vistas: Dictionary = {}  # texto en español de la plantilla -> true (no repetir)
var _marca := RegEx.create_from_string("\\{([a-z_0-9]+)\\}")
var _dolar := RegEx.create_from_string("\\$([a-z]+)")


func agregar(es: String, en: String) -> void:
	## Registra una plantilla con marcas y su traducción (ignora textos sin marcas o ya registrados). Un «%s» de los datos que sim/
	## llena con formato cuenta como marca («Balance de las primeras horas de %s»); un «%d» (frases de sim/, TextosSim) es una marca
	## que solo calza con una cifra: «%d retrasos» no se traga «La Comisión de Obras Públicas fiscaliza los retrasos».
	for t in ["s", "n"]:
		var n := 0
		var m := "%s" if t == "s" else "%d"
		while es.contains(m) and en.contains(m):
			var i := es.find(m)
			var j := en.find(m)
			es = es.left(i) + "{%s%d}" % [t, n] + es.substr(i + 2)
			en = en.left(j) + "{%s%d}" % [t, n] + en.substr(j + 2)
			n += 1
	var medidor := es.contains("$")  # avisos del medidor de época: «$valor», «$rotulo»… (sim/escenario_medidor.gd) cuentan como marcas
	if medidor:
		es = _dolar.sub(es, "{$1}", true)
		en = _dolar.sub(en, "{$1}", true)
	var sin_marca: bool = _marca.search(es) == null
	if en == "" or es in _vistas or sin_marca or _marca.sub(es, "", true).strip_edges().length() < 5:
		return  # sin marcas, o casi solo marcas («{nombre}: {texto}» calzaría con cualquier cosa)
	var fijo := es.get_slice("{", 0)
	for prep in [" de ", " a "]:  # «… regional de {region}» también calza con «… regional del Biobío»
		if fijo.ends_with(prep):
			fijo = fijo.left(fijo.length() - prep.length() + 1)
	var p := {"en": en, "es": es, "re": null, "grupos": [], "pre": fijo}
	if fijo.length() >= PREFIJO:
		(_por_prefijo.get_or_add(fijo.left(PREFIJO), []) as Array).append(p)
	else:
		p["fin"] = es.substr(es.rfind("}") + 1)
		if String(p["fin"]).length() < 4 and not medidor:
			return
		if String(p["fin"]).length() < 4:
			p["fin"] = ""  # «$rotulo: $valor de 100. $estado»: empieza y termina con marca; se prueba entera (son pocas)
		_abiertas.append(p)
	_vistas[es] = true


func cantidad() -> int:
	return _vistas.size()


func _get_message(src_message: StringName, _context: StringName) -> StringName:
	var s := String(src_message)
	if s.length() < 6:
		return &""
	for p in _por_prefijo.get(s.left(PREFIJO), []):
		if s.begins_with(String(p["pre"])):
			var r := _llenar(p, s)
			if r != "":
				return StringName(r)
	for p in _abiertas:
		if s.ends_with(String(p["fin"])):
			var r := _llenar(p, s)
			if r != "":
				return StringName(r)
	return &""


func _llenar(p: Dictionary, s: String) -> String:
	if p["re"] == null:
		_compilar(p)
	var m: RegExMatch = (p["re"] as RegEx).search(s)
	if m == null:
		return ""
	var out := String(p["en"])
	var contraido := false
	var g := 1
	for spec in p["grupos"]:  # en el orden del patrón: [«c», _] contracción o [«v», nombre] valor
		var txt := m.get_string(g)
		g += 1
		if spec[0] == "c":
			contraido = txt.ends_with("l ")  # «del Maule», «al Biobío»: la contracción se comió el artículo
			continue
		out = out.replace("{%s}" % String(spec[1]), valor(("el " if contraido else "") + txt))
		contraido = false
	return out


static func valor(v: String) -> String:
	## El valor de una marca en el idioma actual: sin el artículo en minúscula de las frases hechas («el Maule» -> «Maule») y
	## traducido si es un texto de datos (una obra, una ley, la Región Metropolitana).
	var t := v
	for a in ARTICULOS:
		if t.begins_with(a):
			t = t.substr(a.length())
			break
	var tr := String(TranslationServer.translate(t))
	if tr != t:
		return tr
	tr = String(TranslationServer.translate(v))
	if tr != v:
		return tr
	if t.length() > 1 and t[0] != t[0].to_upper():  # «salud» (sim/ lo puso en minúscula): se busca «Salud» y vuelve en minúscula
		var may := t[0].to_upper() + t.substr(1)
		tr = String(TranslationServer.translate(may))
		if tr != may:
			return tr[0].to_lower() + tr.substr(1)
	return t


func _compilar(p: Dictionary) -> void:
	## Patrón anclado: el texto fijo escapado y «(.+?)» por marca. Un « de » o « a » justo antes de una marca también acepta « del » o
	## « al » (sim/ contrae «de el» y «a el»), con su propio grupo.
	var grupos: Array = []
	var patron := "^"
	var resto := String(p["es"])
	while true:
		var m := _marca.search(resto)
		if m == null:
			patron += _escapar(resto)
			break
		var fijo := resto.substr(0, m.get_start())
		var con := ""
		for prep in ["de ", "a "]:
			if fijo == prep or fijo.ends_with(" " + prep) or fijo.ends_with("«" + prep):
				fijo = fijo.left(fijo.length() - prep.length())
				con = "(%s|%sl )" % [prep, prep.strip_edges()]
				break
		patron += _escapar(fijo)
		if con != "":
			patron += con
			grupos.append(["c", ""])
		patron += CIFRA if _es_cifra(m.get_string(1)) else "(.+?)"
		grupos.append(["v", m.get_string(1)])
		resto = resto.substr(m.get_end())
	p["re"] = RegEx.create_from_string(patron + "$")
	p["grupos"] = grupos


static func _es_cifra(marca: String) -> bool:
	## Marca de un «%d» (agregar): n0, n1…
	return marca.length() > 1 and marca[0] == "n" and marca.substr(1).is_valid_int()


static func _escapar(t: String) -> String:
	var r := ""
	for ch in t:
		r += ("\\" + ch) if "\\.^$|?*+()[]{}/".contains(ch) else ch
	return r
