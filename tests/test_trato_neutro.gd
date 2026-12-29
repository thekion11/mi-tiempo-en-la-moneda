extends SceneTree
## Trato neutro (decisión del dueño, «texto neutro»): el juego no pregunta el género de quien juega, así que ningún texto que
## le habla o habla de esa persona puede tratarla de hombre ni de mujer, ni en español ni en inglés. Los personajes (ministros,
## rivales, la alcaldesa…) conservan el suyo. Recorre los textos visibles de data/ (sin épocas históricas, fichas de la BCN ni
## fuentes) y los literales de game/, y busca las formas que tenía el juego y otras de la misma familia. La lista PERMITIDOS
## guarda las pocas líneas que coinciden con un patrón pero hablan de otra persona (un personaje, un hecho real).

## Patrones en español (sin distinguir mayúsculas). Cada uno es una forma de tratar de hombre o de mujer a quien juega.
const PATRONES_ES: Array[String] = [
	"\\bbienvenid(o|os|as)\\b", "\\bpresident[ea], bienvenida\\b",
	"\\bse[ñn]or presidente\\b", "\\bsr\\. presidente\\b", "\\bpresidente\\(a\\)",
	"\\bpresidente electo\\b", "\\b(fuiste|eres|quedaste|quedas|saliste|sales) (re)?(elegid|elect)[oa]\\b",
	"\\b(estás|eres) (list|segur|sol|tranquil|preparad|obligad|dispuest|constructiv|estancad)[oa]\\b",
	"\\b(ti|tú|usted) mism[oa]\\b",
	"\\bfuiste (elegid[oa]|alcalde|senador|diputad[oa]|gobernador|ministr[oa]|subsecretari[oa]|concejal|candidat[oa]|president[ea])\\b",
	"\\bte (pone|ponen|deja|dejan|muestra|muestran) (primer|segund|tercer|últim|estancad)[oa]\\b",
	"\\b(un|el) president[ea] (intrascendente|querid[oa]|constructor[a]?|auster[oa])\\b",
	"\\b(el|la) ex ?president[ea] que\\b", "\\b(el|la) gobernante de la época\\b", "\\bcomo (un|una) president[ea] que\\b",
	"\\bllegas legitimad[oa]\\b", "\\bproponerte como candidat[oa]\\b", "\\bir sol[oa] y\\b", "\\bsuperad[oa] por las emergencias\\b",
	"\\bcapitán de tormentas\\b", "\\bnombre del candidat[oa]\\b", "\\bdieta de ex ?president[ea]\\b", "\\bpaso como ex ?president[ea]\\b",
	"\\bcuando estés list[oa]\\b", "\\bvas cómod[oa]\\b", "\\bvas pelead[oa]\\b", "\\bestás más baj[oa]\\b", "\\bme quedé dormid[oa]\\b",
	"\\b(video|foto) juntas\\b", "\\brecorrer juntas\\b", "\\bser (nominad[oa]|mucho más querid[oa])\\b",
	"\\bescucharlo, así que lo escucho\\b", "\\bmirándolo\\b", "\\ba usted no lo vieron\\b", "\\bqué lo convenció\\b",
	"\\blo saludo de parte\\b", "\\blo esperan con\\b", "\\bvamos a verlo\\b", "\\bcompañero (presidente|de tantas)\\b",
	"\\bpresidente querid[oa]\\b", "\\bun aplauso para el presidente\\b", "\\bla gente quiere verlo\\b", "\\ba usted también lo\\b",
	"\\blas encuestas lo tienen\\b", "\\bno se me haga el difícil\\b",
	"\\bel presidente (veta|habla|habló|se dirige|concluye|sigue firme|anda de gira|le declaró)\\b", "\\bllegó el nuevo presidente\\b",
	"\\btono duro del presidente\\b", "\\bdiscursos del presidente\\b", "\\ble cree al presidente\\b",
	"\\bni héroe ni villano\\b", "\\bel mandato del estadista\\b", "^ex president[ea]$",
	"\\b(eres|ganaste: eres) %s\\b", "\\bterminaste tu periodo como %s\\b", "\\bte ofrece ser %s\\b", "\\bte nombró %s\\b",
	"\\brechazaste ser %s\\b", "\\bun escaño de %s\\b", "\\bcampaña a %s\\b", "\\ben la elección a %s\\b",
	"\\b(ganaste|perdiste) la elección a %s( con|$)",  # la de las épocas, «Le ganaste la elección a %s.», nombra al rival
	"\\breírte de ti mism[oa]\\b", "\\bel de las memorias\\b", "\\bel que (colaboró|se defendió)\\b",
	"\\belect[oa]\\b",  # el sello al ganar era «ELECTO»: ahora «TRIUNFO» (como «DERROTA»)
	"\\blo (esperamos|saludan|acompaño|felicito|apoyé|apoyo|respeto|aplaudieron|bendiga|interrumpa)", "\\blo veo cansad[oa]\\b",
	"\\bquienes lo apoyamos\\b", "\\bla gente lo escuchó", "\\bcon la figura de la época\\b",
]
## Inglés: formas que tratan de hombre a quien juega (la capa de datos y en.po).
const PATRONES_EN: Array[String] = ["\\bmr\\.? president\\b", "\\bmadam president\\b", "\\bsubmit his resignation\\b", "\\binto his council\\b",
	"\\bdeclared war on his own\\b", "\\bwhile he tours\\b", "\\beven his own party\\b", "\\bhis own party turns\\b",
	"\\bsummon him\\b", "\\bimpeach him\\b", "\\bthe statesman's term\\b", "\\bcareer statesman\\b"]
## Nombres de cargo de la Carrera: se leen en «Ejerces la %s», «Campaña por la %s»… y no pueden ser sustantivos de persona.
const CARGOS_PERSONA: Array[String] = ["Concejal", "Alcalde", "Consejero regional", "Gobernador regional", "Diputado", "Senador",
	"Ministro de Estado", "Presidente de la República", "Subsecretario", "Jefe de servicio (Alta Dirección Pública)"]
## Coinciden con un patrón, pero hablan de otra persona o de otra cosa: «archivo|texto que contiene».
const PERMITIDOS: Array[String] = [
	"eventos_reales.json|presidente electo José Antonio Kast",  # hecho real: habla de Kast, no de quien juega
	"eventos_reales.json|como presidente electo",
	"lineas_personajes.json|Bienvenido el gobierno al debate",  # «el gobierno» es el sujeto
	"leyes.json|Santiago descubrió que existe {region}. Bienvenidos.",  # a la región
	"debate_memoria.json|Bienvenidas las ideas",  # a las ideas
	"carrera_vida.json|ejerces un cargo electo",  # «electo» concuerda con «cargo»
	"|=electo",  # «=»: el literal entero. La clave «electo» del resultado de la elección y el conteo «~1 electo» de una lista
]
## Carpetas y archivos de data/ que no son textos de pantalla para quien juega (o son épocas con figuras históricas fijas).
const FUERA: Array[String] = ["bcn/", "fuentes.json", "verificacion/", "proyectos/", "geo/", "schemas/", "i18n/", "epocas/", "cartas_reales.json",
	"metro_", "trenes_efe.json", "sectra_planes.json", "indicadores_reales.json", "partidos/"]
## Tablas de palabras clave que se buscan en biografías de personajes (las mismas que salta tools/i18n_cobertura.py).
const IGNORAR_GD: Array[String] = ["game/componentes/rostro_rasgos.gd", "game/traduccion_plantillas.gd"]
const CLAVES_NO_TEXTO: Array[String] = ["id", "fuente", "fuentes", "url", "tipo", "grupo", "citar"]

var _fallos := 0
var _revisados := 0
var _es: Array[RegEx] = []
var _en: Array[RegEx] = []


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO TRATO NEUTRO: ", msg)
		_fallos += 1


func _init() -> void:
	for p in PATRONES_ES:
		_es.append(RegEx.create_from_string("(?i)" + p))
	for p in PATRONES_EN:
		_en.append(RegEx.create_from_string("(?i)" + p))
	_correr.call_deferred()


func _correr() -> void:
	_check(_es.all(func(r: RegEx) -> bool: return r.is_valid()) and _en.all(func(r: RegEx) -> bool: return r.is_valid()), "todos los patrones compilan")
	_check(_patrones_detectan(), "los patrones reconocen las formas viejas (prueba de la propia prueba)")
	for ruta in _archivos("res://data/", ".json"):
		var rel := ruta.trim_prefix("res://data/")
		if FUERA.any(func(f: String) -> bool: return rel.begins_with(f) or rel.contains("/" + f) or rel == f):
			continue
		_recorrer(JSON.parse_string(FileAccess.get_file_as_string(ruta)), rel, "", _es)
	for ruta in _archivos("res://data/i18n/en/", ".json"):
		_recorrer(JSON.parse_string(FileAccess.get_file_as_string(ruta)), "i18n/en/" + ruta.get_file(), "", _en)
	_po()
	_gd()
	_cargos()
	print("trato neutro: %d textos revisados" % _revisados)
	print("RESULTADO: %s (%d fallos)" % ["OK" if _fallos == 0 else "FALLA", _fallos])
	quit(1 if _fallos > 0 else 0)


func _patrones_detectan() -> bool:
	## Cada forma vieja que se corrigió tiene que seguir siendo atrapada: si alguien relaja un patrón, esto falla.
	var viejos := ["Presidente, bienvenido. La señora", "Eres Presidente electo", "Reírte de ti mismo en público", "Una encuesta te pone tercero",
		"Un presidente querido", "El expresidente que eligió sucesor", "Jugar como el gobernante de la época", "Juégala tú mismo o espera.",
		"Nombre del candidato", "Señor Presidente, la Corte", "Fuiste elegido concejal.", "Te preguntan si eres constructivo", "ELECTO",
		"Lo esperamos el jueves.", "En Coquimbo lo aplaudieron.", "Que Dios lo bendiga.", "Lo veo cansado. Cuídese.", "La gente lo escuchó.",
		"Con «{ref}» se olvidó de quienes lo apoyamos.", "Jugar con la figura de la época", "Lo felicito. Es lo correcto"]
	for t in viejos:
		if not _es.any(func(r: RegEx) -> bool: return r.search(t) != null):
			print("  patrón ausente para: ", t)
			return false
	return _en.any(func(r: RegEx) -> bool: return r.search("Count on us in every vote, Mr. President.") != null)


func _archivos(raiz: String, ext: String) -> Array[String]:
	var out: Array[String] = []
	var d := DirAccess.open(raiz)
	if d == null:
		return out
	for f in d.get_files():
		if f.ends_with(ext) and not f.begins_with("_"):
			out.append(raiz + f)
	if raiz.ends_with("i18n/en/"):
		return out
	for sub in d.get_directories():
		out.append_array(_archivos(raiz + sub + "/", ext))
	return out


func _recorrer(v: Variant, archivo: String, ruta: String, patrones: Array[RegEx]) -> void:
	if v is Dictionary:
		for k: Variant in v:
			var ks := str(k)
			if ks in CLAVES_NO_TEXTO or ks.begins_with("nota"):
				continue
			_recorrer(v[k], archivo, ruta + "." + ks, patrones)
	elif v is Array:
		for i in (v as Array).size():
			_recorrer(v[i], archivo, ruta + "." + str(i), patrones)
	elif v is String:
		_revisar(String(v), archivo, ruta, patrones)


func _revisar(t: String, archivo: String, ruta: String, patrones: Array[RegEx]) -> void:
	_revisados += 1
	for r in patrones:
		var m := r.search(t)
		if m == null:
			continue
		if PERMITIDOS.any(func(p: String) -> bool: return archivo.ends_with(p.get_slice("|", 0)) and _permite(t, p.get_slice("|", 1))):
			return
		_check(false, "%s%s: «%s» trata con género a quien juega (%s)" % [archivo, ruta, m.get_string(), t.left(90)])
		return


func _permite(t: String, p: String) -> bool:
	## «=texto»: solo el literal entero (una clave de diccionario); si no, basta con que lo contenga.
	return t == p.substr(1) if p.begins_with("=") else t.contains(p)


func _po() -> void:
	## Catálogo de la interfaz: el msgid (español) con los patrones en español; el msgstr con los del inglés.
	var lineas := FileAccess.get_file_as_string("res://game/i18n/en.po").split("\n")
	for i in lineas.size():
		var l := lineas[i]
		if l.begins_with("msgid \""):
			_revisar(l.substr(7, l.length() - 8), "game/i18n/en.po", ":%d" % (i + 1), _es)
		elif l.begins_with("msgstr \""):
			_revisar(l.substr(8, l.length() - 9), "game/i18n/en.po", ":%d" % (i + 1), _en)


func _gd() -> void:
	## Literales de la interfaz en game/ (el código: los comentarios no cuentan).
	var lit := RegEx.create_from_string("\"((?:[^\"\\\\]|\\\\.)*)\"")
	for ruta in _archivos("res://game/", ".gd"):
		if ruta.trim_prefix("res://") in IGNORAR_GD:
			continue
		var lineas := FileAccess.get_file_as_string(ruta).split("\n")
		for i in lineas.size():
			var codigo := lineas[i].get_slice("#", 0) if not lineas[i].contains("\"#") else lineas[i]
			for m in lit.search_all(codigo):
				_revisar(m.get_string(1), ruta.trim_prefix("res://"), ":%d" % (i + 1), _es)


func _cargos() -> void:
	var cv: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/carrera_vida.json"))
	for id: String in cv["cargos"]:
		var n := String(cv["cargos"][id]["nombre"])
		_check(not n in CARGOS_PERSONA, "carrera_vida.json › cargos.%s.nombre: «%s» es un sustantivo de persona (usa el nombre del cargo)" % [id, n])
		_check(n.begins_with(n.left(1).to_upper()) and not n.is_empty(), "cargos.%s.nombre no está vacío" % id)
	for l in (cv["logros"] as Array):
		_revisar(String(l["nombre"]), "carrera_vida.json", ".logros." + String(l["id"]), _es)
	_cargos_ingles(cv)


func _cargos_ingles(cv: Dictionary) -> void:
	## En inglés cada cargo se lee de su ruta en la capa (no por el texto en español: «Gobernación regional» y «Presidencia de la
	## República» también están en en.po como la oficina y la institución), y las frases con el cargo quedan gramaticales.
	var capa: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/i18n/en/carrera_vida.json"))["textos"]
	var v := CarreraVida.new()
	v.cat = cv
	Idioma.aplicar("en")
	for id: String in cv["cargos"]:
		var en := CarreraTextos.nombre_cargo(v, id)
		_check(en == String(capa.get("cargos.%s.nombre" % id, "")), "en: cargos.%s se traduce «%s», no lo de la capa" % [id, en])
	var frases := {
		CarreraTextos.tr_f("Ejerces la %s.", [CarreraTextos.cargo_frase(v, "gobernador")]): "You serve as regional governor.",
		CarreraTextos.tr_f("En campaña por la %s", [CarreraTextos.cargo_frase(v, "presidente")]): "Running for president of the Republic",
		CarreraTextos.tr_f("Ganaste una %s", [CarreraTextos.cargo_frase(v, "concejal")]): "You won a seat as councillor",
		CarreraTextos.tr_f("Hoy ejerce la %s.", [CarreraTextos.cargo_frase(v, "alcalde")]): "Now serves as mayor.",
		TranslationServer.translate("Presidencia de la República", "firma"): "President of the Republic",
		Idioma.t("TRIUNFO"): "VICTORY"}
	for f: String in frases:
		_check(f == String(frases[f]), "en: «%s» debería leerse «%s»" % [f, frases[f]])
	Idioma.aplicar("es")
	_check(CarreraTextos.tr_f("Ejerces la %s.", [CarreraTextos.cargo_frase(v, "gobernador")]) == "Ejerces la gobernación regional.", "es: «Ejerces la gobernación regional.»")
	_check(TranslationServer.translate("Presidencia de la República", "firma") == "Presidencia de la República", "es: la firma sigue en español")
