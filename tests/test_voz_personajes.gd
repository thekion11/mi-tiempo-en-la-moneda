extends SceneTree
## Voz propia de cada personaje (registro 29-dic, entrada 5: «la voz propia de 162 personajes está escrita y nadie la usa»): los 100
## ministros, 20 asesores y 42 figuras traen en data su forma de hablar, su humor, su profesión, su origen y dos frases típicas. El
## generador de voz (VozPerfiles) usa esa ficha: el perfil sigue su registro y su humor, y las líneas (VozEscrita) dicen sus frases típicas
## de vez en cuando (nunca dos veces seguidas: a lo más una cada CADA apariciones, alternando las dos). Personajes con
## fichas distintas suenan distinto, y en inglés las frases típicas salen en inglés (data/i18n/en).

const ARCHIVOS: Array[String] = ["res://data/ministros.json", "res://data/asesores.json", "res://data/figuras_entorno.json"]
const VUELTAS := 14
const CADA := 4  # VozPerfiles.MULETILLA_CADA (aquí fija, para que la prueba corra también en main y falle ahí)

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	Datos.cargar_todo()
	var fichas := _fichas()
	_check(fichas.size() == 162, "162 personajes con ficha de voz en data (hay %d)" % fichas.size())
	_perfil_sigue_ficha(fichas)
	_dice_sus_frases(fichas)
	_suenan_distinto()
	_modulo_nuevo()
	_ingles(fichas)
	print("test_voz_personajes: ", "OK" if _fallos == 0 else "FALLO")
	IdiomaDatos.soltar()  # las traducciones con script registradas al cerrar hacen abortar a Godot
	quit(1 if _fallos > 0 else 0)


func _fichas() -> Dictionary:
	## id -> voz escrita en data (ministros, asesores y figuras del entorno).
	var res := {}
	for ruta in ARCHIVOS:
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(ruta))
		var lista: Array = v if v is Array else (v as Dictionary).get("personajes", [])
		for x in lista:
			if x is Dictionary and x.get("voz") is Dictionary:
				res[String(x["id"])] = x["voz"]
	return res


func _perfil_sigue_ficha(fichas: Dictionary) -> void:
	var regs := {"formal": "formal", "tecnico": "formal", "campechano": "semiformal", "coloquial": "coloquial"}
	var malos := 0
	for id in fichas:
		var v: Dictionary = fichas[id]
		var p := VozPerfiles.perfil(String(id))
		_check(not VozPerfiles.datos_de(String(id)).is_empty(), "%s: el catálogo de voces lo conoce" % id)
		_check(p.get("muletillas", []) == v["muletillas"], "%s: el perfil trae sus dos frases típicas" % id)
		if not bool(p.get("a_mano", false)) and (String(p["registro"]) != String(regs[v["registro"]]) or String(p["trato"]) != String(v["trato"])
				or String(p["origen"]) != String(v["origen"])):
			malos += 1
	_check(malos == 0, "el registro, el trato y el origen del perfil salen de la ficha (%d no)" % malos)
	_check(String(VozPerfiles.perfil("min_interior")["oficio"]) != "", "la profesión da su oficio")


func _lineas(id: String, n: int, tag: String) -> Array[String]:
	var res: Array[String] = []
	var sits := ["saludo", "consulta", "crisis", "ley_aprobada", "resp_escuchar", "delegacion_bien", "sin_caja"]
	for i in range(n):
		res.append(VozEscrita.componer(id, sits[i % sits.size()], ["neutral", "contento", "molesto", "preocupado"][i % 4], {"aprobacion": 45}, "%s:%d" % [tag, i]))
	return res


func _dice_sus_frases(fichas: Dictionary) -> void:
	VozEscrita.olvidar()
	var sin_decir := 0
	var seguidas := 0
	var una_sola := 0
	for id in fichas:
		var mul: Array = fichas[id]["muletillas"]
		var donde: Array[int] = []
		var cuales := {}
		var lineas := _lineas(String(id), VUELTAS, "es")
		for i in range(lineas.size()):
			for f in mul:
				if lineas[i].contains(String(f)):
					donde.append(i)
					cuales[f] = true
					break
		if donde.is_empty():
			sin_decir += 1
		if cuales.size() < mini(2, mul.size()):
			una_sola += 1
		for k in range(1, donde.size()):
			if donde[k] - donde[k - 1] < CADA:
				seguidas += 1
		_check(donde.size() <= ceili(float(VUELTAS) / CADA) + 1, "%s: no repite sus frases típicas a cada rato (%d de %d)" % [id, donde.size(), VUELTAS])
	_check(sin_decir == 0, "todo personaje con frases típicas las dice alguna vez (%d nunca)" % sin_decir)
	_check(seguidas == 0, "ninguna frase típica sale antes de %d apariciones (%d veces)" % [CADA, seguidas])
	_check(una_sola == 0, "las dos frases típicas se alternan (%d dicen solo una)" % una_sola)
	var l := _lineas("min_exteriores", 6, "ex")
	_check(l.any(func(x: String) -> bool: return x.contains("Yo hablo con ellos.") or x.contains("Conversando se entiende la gente.")),
		"la canciller dice «Yo hablo con ellos.» o «Conversando se entiende la gente.»: %s" % [l])


func _suenan_distinto() -> void:
	var a := VozPerfiles.perfil("as_economista")
	var b := VozPerfiles.perfil("as_sindicalista")
	_check(a["registro"] != b["registro"] and a["humor"] != b["humor"] and a["oficio"] != b["oficio"],
		"la economista y el sindicalista hablan distinto (%s/%s, %s/%s, %s/%s)" % [a["registro"], b["registro"], a["humor"], b["humor"], a["oficio"], b["oficio"]])
	VozEscrita.olvidar()
	var la := _lineas("as_economista", 8, "d")
	var lb := _lineas("as_sindicalista", 8, "d")
	var iguales := 0
	for i in range(la.size()):
		iguales += 1 if la[i] == lb[i] else 0
	_check(iguales == 0, "en la misma situación dicen líneas distintas (%d iguales)" % iguales)
	_check("\n".join(la).contains("Los números no mienten.") or "\n".join(la).contains("La regla fiscal no se negocia."), "la economista suena a sí misma")
	_check("\n".join(lb).contains("Mis compañeros me preguntan.") or "\n".join(lb).contains("Con la gente, Presidente."), "el sindicalista suena a sí mismo")


func _modulo_nuevo() -> void:
	## Un personaje que llega con su ficha (p. ej. de otro módulo) también habla con su voz escrita.
	var p := VozPerfiles.perfil("ficha_prueba", {"id": "ficha_prueba", "nombre": "Persona de Prueba", "voz": {"registro": "coloquial", "humor": "picaro",
		"trato": "tu", "origen": "Chillán", "profesion": "Agricultor", "muletillas": ["Frase uno de prueba.", "Frase dos de prueba."]}})
	_check(p["registro"] == "coloquial" and p["trato"] == "tu" and p["origen"] == "Chillán" and p["oficio"] == "campo" and p["humor"] == "campechano",
		"la ficha manda en el perfil generado: %s" % [p])
	_check(p["muletillas"] == ["Frase uno de prueba.", "Frase dos de prueba."], "y trae sus frases típicas")


func _ingles(fichas: Dictionary) -> void:
	Idioma.aplicar("en")
	var sin_traducir: Array[String] = []
	for id in fichas:
		for f in fichas[id]["muletillas"]:
			if Idioma.t(String(f)) == String(f):
				sin_traducir.append(String(f))
	_check(sin_traducir.is_empty(), "las 324 frases típicas tienen inglés (faltan %s)" % [sin_traducir])
	VozEscrita.olvidar()
	var l := _lineas("as_economista", 8, "en")
	var todo := "\n".join(l)
	_check(todo.contains(Idioma.t("Los números no mienten.")) or todo.contains(Idioma.t("La regla fiscal no se negocia.")),
		"en inglés dice su frase típica en inglés: %s" % [l])
	_check(not todo.contains("Los números no mienten.") and not todo.contains("La regla fiscal no se negocia."), "y no en español")
	Idioma.aplicar("es")
