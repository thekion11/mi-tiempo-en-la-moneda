extends SceneTree
## Voz propia de cada personaje (registro 29-dic, entrada 5: «la voz propia de 162 personajes está escrita y nadie la usa»): los 100
## ministros, 20 asesores y 42 figuras traen en data su forma de hablar, su humor, su profesión, su origen y dos frases típicas. El
## generador de voz (VozPerfiles) usa esa ficha: el perfil sigue su registro y su humor, y las líneas (VozEscrita) dicen sus frases típicas
## de vez en cuando (nunca dos veces seguidas: a lo más una cada CADA apariciones, alternando las dos). Personajes con
## fichas distintas suenan distinto, y en inglés las frases típicas salen en inglés (data/i18n/en).
## Revisión: «Tranquilo, que esto sale.» trata al jugador en masculino y sale como «Calma, que esto sale.» (generador › muletillas_neutras;
## el vocativo «Presidente» se queda); una frase de usted no va con quien tutea y «Lo resolvió la directiva.» solo con partidos y
## coaliciones; una frase de inicio no termina al final (si el núcleo saluda, esa línea no la lleva) y la cuenta solo avanza si la frase
## quedó en la línea; partida nueva o cargada empieza la cuenta de cero (main.gd llama a VozEscrita.olvidar).
## Repaso 29-dic: quien tutea recibe la forma con tú de la frase que perdería (generador › muletillas_tu): el mentor dice «Escucha a la
## gente, no a la directiva.» y «Te lo digo con cariño.» (en inglés, “Listen to the people, not to the party leadership.” y “I say this with affection.”).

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
	_ajustes_ficha(fichas)
	_inicio_y_cuenta()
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
		_check(p.get("muletillas", []) == VozPerfiles.muletillas_de(String(id), String(p["trato"]), v["muletillas"]), "%s: el perfil trae sus frases típicas (ajustadas)" % id)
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
		var mul: Array = VozPerfiles.perfil(String(id)).get("muletillas", [])
		if mul.is_empty():
			continue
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


func _ajustes_ficha(fichas: Dictionary) -> void:
	## Lo que se ajusta de las frases de la ficha (sin tocar data/ministros.json, que entra en la huella).
	var con_tranquilo := 0
	var neutras := 0
	for id in fichas:
		var mul: Array = VozPerfiles.perfil(String(id)).get("muletillas", [])
		con_tranquilo += 1 if mul.has("Tranquilo, que esto sale.") else 0
		neutras += 1 if mul.has("Calma, que esto sale.") and (fichas[id]["muletillas"] as Array).has("Tranquilo, que esto sale.") else 0
	_check(con_tranquilo == 0 and neutras == 5, "nadie le dice «Tranquilo» al jugador: los 5 dicen «Calma, que esto sale.» (%d con «Tranquilo», %d neutras)" % [con_tranquilo, neutras])
	_check(VozPerfiles.perfil("min_economia")["muletillas"] == ["Calma, que esto sale.", "Hay que sentarse a la mesa."], "la ministra de Economía: %s" % [VozPerfiles.perfil("min_economia")["muletillas"]])
	_check((VozPerfiles.perfil("min_educacion")["muletillas"] as Array).has("Al tiro, Presidente."), "el vocativo «Presidente» se queda")
	var mentor: Array = VozPerfiles.perfil("entorno:mentor")["muletillas"]
	_check(not mentor.has("Con todo respeto.") and not mentor.has("Lo resolvió la directiva."), "el mentor tutea: sin «Con todo respeto.» ni la directiva (%s)" % [mentor])
	_check(mentor == ["Escucha a la gente, no a la directiva.", "Te lo digo con cariño."], "repaso 29-dic: el mentor conserva dos frases, con tú (%s)" % [mentor])
	for id in ["elenco:mundo", "elenco:oposicion"]:
		var l: Array = VozPerfiles.perfil(id)["muletillas"]
		_check(not l.has("Lo resolvió la directiva.") and l.has("Con todo respeto."), "%s: sin la directiva, con su «Con todo respeto.» (%s)" % [id, l])
	for id in ["coalicion:liga_laica", "partido:leiva"]:
		_check((VozPerfiles.perfil(id)["muletillas"] as Array).has("Lo resolvió la directiva."), "%s sí tiene directiva" % id)
	_check((VozPerfiles.perfil("entorno:bancada")["muletillas"] as Array).size() == 2, "el excompañero de bancada tutea y sus dos frases van con eso")
	var g: Dictionary = VozPerfiles.datos()["generador"]
	var con_tu := {}
	for par in g["muletillas_tu"]:
		con_tu[String(par[0])] = String(par[1])
	for f in g["muletillas_trato"]["usted"]:
		var tu := VozPerfiles.muletillas_de("x", "tu", [f])
		_check((tu.is_empty() if not con_tu.has(f) else tu == [con_tu[f]]) and VozPerfiles.muletillas_de("x", "usted", [f]) == [f],
			"«%s» es de usted: a quien tutea no le llega (o le llega su forma con tú)" % f)
	for par in g["muletillas_tu"]:
		_check(not (g["muletillas_trato"]["usted"] as Array).has(String(par[1])) and VozPerfiles.muletillas_de("x", "usted", [String(par[1])]) == [String(par[1])],
			"«%s» es de tú, no de usted" % par[1])
	_check(VozPerfiles.muletillas_de("partido:x", "tu", ["Lo resolvió la directiva."]) == ["Lo resolvió la directiva."], "quien es de un partido y tutea dice la directiva tal cual")


func _inicio_y_cuenta() -> void:
	## Una frase de inicio no se va al final: si el núcleo saluda, esa línea no la lleva. La cuenta solo avanza si la frase quedó.
	var mul := {"texto": "Vamos por partes.", "al_inicio": true}
	var p := VozPerfiles.perfil("min_vivienda_c")
	var con_saludo := VozEscrita._armar(p, "saludo", "neutral", {}, 12345, "Buenos días, Presidente. Traigo el informe.", false, mul)
	_check(not con_saludo.contains("Vamos por partes."), "una frase de inicio no va después de un saludo: «%s»" % con_saludo)
	var sin_saludo := VozEscrita._armar(p, "saludo", "neutral", {}, 12345, "Traigo el informe de la semana.", false, mul)
	_check(sin_saludo.begins_with("Vamos por partes."), "sin saludo va al inicio: «%s»" % sin_saludo)
	var q := VozPerfiles.perfil("cuenta_prueba", {"id": "cuenta_prueba", "voz": {"registro": "formal", "trato": "usted", "muletillas": ["Frase A.", "Frase B."]}})
	VozEscrita.olvidar()
	var primera := {}
	for _i in range(CADA + 2):
		primera = VozPerfiles.muletilla(q, 1)
		if not primera.is_empty():
			break
	_check(String(primera.get("texto", "")) == "Frase A.", "le toca su primera frase (%s)" % [primera])
	var otra := VozPerfiles.muletilla(q, 1)  # la anterior no quedó en la línea: sigue tocando la misma, sin esperar
	_check(String(otra.get("texto", "")) == "Frase A.", "si la frase no quedó, la cuenta no avanza (%s)" % [otra])
	VozPerfiles.muletilla_dicha(q)
	_check(VozPerfiles.muletilla(q, 1).is_empty(), "si quedó, espera %d líneas" % CADA)
	var siguiente := {}
	for _i in range(CADA + 2):
		siguiente = VozPerfiles.muletilla(q, 1)
		if not siguiente.is_empty():
			break
	_check(String(siguiente.get("texto", "")) == "Frase B.", "y después toca la otra (%s)" % [siguiente])
	VozEscrita.olvidar()
	_check(String(VozPerfiles.muletilla(q, 0).get("texto", "")) == "Frase A.", "olvidar() empieza la cuenta de cero")
	for ruta in ["res://game/main.gd", "res://game/componentes/migracion_guardado.gd"]:
		_check(FileAccess.get_file_as_string(ruta).count("VozEscrita.olvidar()") >= (2 if ruta.ends_with("main.gd") else 1), "%s olvida las voces al crear o cargar una partida" % ruta)
	VozEscrita.olvidar()


func _ingles(fichas: Dictionary) -> void:
	Idioma.aplicar("en")
	var sin_traducir: Array[String] = []
	for id in fichas:
		for f in fichas[id]["muletillas"]:
			if Idioma.t(String(f)) == String(f):
				sin_traducir.append(String(f))
	_check(sin_traducir.is_empty(), "las 324 frases típicas tienen inglés (faltan %s)" % [sin_traducir])
	for par in [["Calma, que esto sale.", "Easy now, this will come through."], ["En la sala se nota al tiro.", "In the classroom you notice it right away."],
			["Démosle una vuelta más.", "Let's think it over once more."]]:
		_check(Idioma.t(String(par[0])) == String(par[1]), "«%s» en inglés: «%s»" % [par[0], Idioma.t(String(par[0]))])
	var mentor_en: Array = (VozPerfiles.perfil("entorno:mentor")["muletillas"] as Array).map(func(x: Variant) -> String: return Idioma.t(String(x)))
	_check(mentor_en == ["Listen to the people, not to the party leadership.", "I say this with affection."], "las dos frases del mentor en inglés: %s" % [mentor_en])
	VozEscrita.olvidar()
	var l := _lineas("as_economista", 8, "en")
	var todo := "\n".join(l)
	_check(todo.contains(Idioma.t("Los números no mienten.")) or todo.contains(Idioma.t("La regla fiscal no se negocia.")),
		"en inglés dice su frase típica en inglés: %s" % [l])
	_check(not todo.contains("Los números no mienten.") and not todo.contains("La regla fiscal no se negocia."), "y no en español")
	Idioma.aplicar("es")
