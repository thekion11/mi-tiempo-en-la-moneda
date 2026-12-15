extends SceneTree
## Voces cortas de los personajes (Voces, 14-dic-2026): guion completo para los 9 roles del Elenco y las 10 figuras del elenco
## ampliado con voz propia (15-dic-2026: una voz distinta cada uno), clave de voz de cada línea, clips importados válidos
## (OGG Vorbis mono, 0,3 a 3,5 s, menos de 3 MB en total), ánimo → categoría, elección determinista por línea, pausa global y por
## rol, Ajustes › Voces y Sonido apagados = silencio, volumen 0 = silencio, la música baja mientras habla, los diálogos y avisos
## piden su voz, y todo corre en headless sin reproductor. Usa un catálogo a mano: no depende de que haya clips en el repositorio.

const GUION := "res://tools/audio/voces_guion.json"
const DIR := "res://game/audio/voces"

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _cuadros(n: int) -> void:
	for i in range(n):
		await process_frame


func _init() -> void:
	_correr.call_deferred()


func _catalogo() -> Dictionary:
	var cat := {}
	for rol in Voces.ROLES + Voces.PERSONAJES:
		var por := {}
		for c in Voces.CATEGORIAS:
			por[c] = ["%s/%s/%s_1.ogg" % [DIR, rol, c], "%s/%s/%s_2.ogg" % [DIR, rol, c]]
		cat[rol] = por
	return cat


func _guion() -> void:
	var j := JSON.new()
	_check(j.parse(FileAccess.get_file_as_string(GUION)) == OK and j.data is Dictionary, "el guion de las voces es un JSON válido")
	var g: Dictionary = j.data if j.data is Dictionary else {}
	var roles: Dictionary = g.get("roles", {})
	_check(roles.size() == Voces.ROLES.size(), "el guion tiene los 9 roles")
	for rol in Voces.ROLES:
		_check(Elenco.FICHAS.has(rol), "%s es un rol del Elenco (personaje ficticio)" % rol)
		var r: Dictionary = roles.get(rol, {})
		_check(String(r.get("voice_id", "")) != "" and String(r.get("voz", "")) != "", "%s tiene voz elegida de la lista de ElevenLabs" % rol)
		var frases: Dictionary = r.get("frases", {})
		for c in Voces.CATEGORIAS:
			var t := String(frases.get(c, ""))
			_check(t != "" and t.split(" ").size() <= 7 and t.length() <= 40, "%s/%s es una frase corta (1 a 3 s): «%s»" % [rol, c, t])
	_check(Array(g.get("orden", [])) == Voces.CATEGORIAS, "el orden del guion es el de Voces.CATEGORIAS (el importador corta en ese orden)")
	var pjs: Dictionary = g.get("personajes", {})
	_check(pjs.keys() == Voces.PERSONAJES, "el guion tiene los personajes con voz propia de Voces.PERSONAJES, en el mismo orden")
	var j2 := JSON.new()
	j2.parse(FileAccess.get_file_as_string("res://data/elenco_ampliado.json"))
	var nombres := {}
	for pj in (j2.data as Dictionary).get("personajes", []):
		nombres[String(pj["id"])] = String(pj["nombre"])
	var ids := {}
	for rol in roles:
		ids[String(roles[rol].get("voice_id", ""))] = rol
	for id in Voces.PERSONAJES:
		var r: Dictionary = pjs.get(id, {})
		_check(nombres.has(id) and String(r.get("nombre", "")) == String(nombres.get(id, "")), "%s es una figura ficticia del elenco ampliado" % id)
		_check(not Voces.ROLES.has(id), "%s no choca con un rol del Elenco" % id)
		_check(String(r.get("voice_id", "")) != "" and String(r.get("voz", "")) != "", "%s tiene voz elegida de la lista de ElevenLabs" % id)
		ids[String(r.get("voice_id", ""))] = id
		var frases: Dictionary = r.get("frases", {})
		for c in Voces.CATEGORIAS:
			var t := String(frases.get(c, ""))
			_check(t != "" and t.split(" ").size() <= 7 and t.length() <= 40, "%s/%s es una frase corta (1 a 3 s): «%s»" % [id, c, t])
	_check(ids.size() == Voces.ROLES.size() + Voces.PERSONAJES.size(), "cada personaje tiene una voz distinta (%d voces)" % ids.size())


func _archivos() -> void:
	## Los clips que haya: nombre válido, carga como OGG Vorbis, mono, 0,3 a 3,5 s, y el total bajo 3 MB.
	var total := 0
	var n := 0
	var d := DirAccess.open(DIR)
	if d == null:
		print("  (sin clips de voz en el repositorio: el juego calla hasta que se importen)")
		return
	for rol in d.get_directories():
		_check(Voces.tiene(rol), "carpeta de voces de un rol o personaje conocido: %s" % rol)
		var dr := DirAccess.open(DIR + "/" + rol)
		for f in dr.get_files():
			if not f.ends_with(".ogg"):
				continue
			n += 1
			var base := f.get_basename()
			var cat := base.substr(0, base.rfind("_"))
			var num := int(base.substr(base.rfind("_") + 1))
			_check(Voces.CATEGORIAS.has(cat) and num >= 1 and num <= Voces.MAX_TOMAS, "nombre válido: %s/%s" % [rol, f])
			var ruta := "%s/%s/%s" % [DIR, rol, f]
			total += FileAccess.get_file_as_bytes(ruta).size()
			var s: Variant = load(ruta)
			_check(s is AudioStreamOggVorbis, "%s se importa como OGG Vorbis" % ruta)
			var crudo := AudioStreamOggVorbis.load_from_file(ProjectSettings.globalize_path(ruta))
			_check(crudo != null and crudo.get_length() > 0.0, "%s es un OGG Vorbis legible tal cual" % ruta)
			if s is AudioStreamOggVorbis:
				var largo := (s as AudioStreamOggVorbis).get_length()
				_check(largo >= 0.3 and largo <= 3.5, "%s dura entre 0,3 y 3,5 s (%.2f)" % [ruta, largo])
				_check(not (s as AudioStreamOggVorbis).loop, "%s no se repite en bucle" % ruta)
			_check(Voces.clips(rol, cat).has(ruta), "Voces encuentra %s" % ruta)
	print("  clips de voz: %d, %d KB" % [n, total / 1024])
	_check(total < 3 * 1024 * 1024, "las voces pesan menos de 3 MB")


func _logica() -> void:
	Voces.reiniciar(_catalogo())
	_check(Voces.categorias("neutral") == ["saludo", "acuerdo"] and Voces.categorias("contento") == ["contento"], "neutral → saludo o acuerdo; contento → contento")
	_check(Voces.categorias("molesto") == ["molesto"] and Voces.categorias("preocupado") == ["preocupado"], "molesto y preocupado tienen su frase")
	_check(Voces.categorias("otra cosa") == ["saludo", "acuerdo"], "un ánimo desconocido cuenta como neutral")
	var a := Voces.elegir("hacienda", "preocupado", "La caja está en rojo.")
	_check(a.contains("/hacienda/preocupado_"), "Hacienda preocupada dice su frase de preocupación: %s" % a)
	_check(a == Voces.elegir("hacienda", "preocupado", "La caja está en rojo."), "la misma línea elige siempre el mismo clip (determinista)")
	var vistos := {}
	for i in range(40):
		vistos[Voces.elegir("vocera", "contento", "Línea %d" % i)] = true
	_check(vistos.size() == 2, "líneas distintas reparten entre las tomas (aleatorio pero determinista)")
	var neutras := {}
	for i in range(40):
		neutras[Voces.elegir("congreso", "neutral", "L%d" % i).get_file().get_slice("_", 0)] = true
	_check(neutras.has("saludo") and neutras.has("acuerdo") and neutras.size() == 2, "el ánimo neutral usa saludo y acuerdo, nada más")
	_check(Voces.elegir("ministro", "neutral", "x") == "", "un rol sin voz (ministro genérico) calla")
	# Clave de voz: «voz» manda, luego el id de una figura con voz propia, luego el rol
	_check(Voces.clave(Elenco.linea("vocera", "x")) == "vocera", "una línea del Elenco suena con la voz de su rol")
	_check(Voces.clave({"id": "baeza", "texto": "x"}) == "baeza", "una línea del elenco ampliado con voz propia usa la suya")
	_check(Voces.clave({"id": "kreuz", "rol": "mundo"}) == "mundo", "un id sin voz propia cae en el rol de la línea")
	_check(Voces.clave({"voz": "", "rol": "vocera"}) == "", "«voz» vacía: calla aunque el rol tenga voz")
	_check(Voces.clave({"id": "min_hacienda", "rol": "ministro"}) == "ministro", "un ministro delegado no tiene voz propia")
	var ira := Voces.elegir("irarrazabal", "molesto", "No me obligue.")
	_check(ira.contains("/irarrazabal/molesto_"), "la senadora molesta dice su frase molesta: %s" % ira)
	_check(Voces.tiene("toledo") and not Voces.tiene("kreuz") and not Voces.tiene(""), "Voces.tiene: rol o personaje con voz")
	var linea := CabeceraPersonaje.linea_aviso({"quien": "Álvaro Benavente Costa", "texto": "Lo escribo el domingo.", "grupo": "prensa",
		"personaje": "benavente", "emocion": "molesto"})
	_check(String(linea["rol"]) == "vocera" and Voces.clave(linea) == "benavente", "la reacción de un columnista suena con su voz, no la de la vocera")
	var sin_voz := CabeceraPersonaje.linea_aviso({"quien": "Don Pancho", "texto": "Hola.", "grupo": "iglesia_sociedad_civil", "personaje": "kreuz"})
	_check(Voces.elegir(Voces.clave(sin_voz), "neutral", "Hola.") == "", "una figura sin voz propia calla (no presta la del rol de su grupo)")
	# Pausas
	Ajustes.sonido = true
	Ajustes.voces = true
	AjustesEscritorio.voces = 1.0
	var t := 100000
	_check(Voces.hablar("jefe_gabinete", "neutral", "Hola", t) != "", "la primera línea suena")
	_check(Voces.hablar("hacienda", "contento", "Hola", t + 2000) == "", "otra voz antes de la pausa global calla")
	_check(Voces.hablar("hacienda", "contento", "Hola", t + Voces.PAUSA_MS) != "", "pasada la pausa global otro personaje habla")
	_check(Voces.hablar("jefe_gabinete", "molesto", "Otra", t + 2 * Voces.PAUSA_MS) == "", "el mismo personaje no repite antes de su pausa propia")
	_check(Voces.hablar("jefe_gabinete", "molesto", "Otra", t + Voces.PAUSA_ROL_MS + 1) != "", "pasada su pausa propia vuelve a hablar")
	_check(Voces.hablar("ministro", "neutral", "x", t + 10 * Voces.PAUSA_ROL_MS) == "", "rol sin voz calla aunque haya pasado la pausa")
	# Ajustes
	Voces.reiniciar(_catalogo())
	Ajustes.voces = false
	_check(Voces.hablar("redes", "contento", "x", t) == "" and not Voces.activas(), "Ajustes › Voces apagado: silencio")
	Ajustes.voces = true
	Ajustes.sonido = false
	_check(Voces.hablar("redes", "contento", "x", t) == "", "Sonido apagado: las voces también callan")
	Ajustes.sonido = true
	AjustesEscritorio.voces = 0.0
	_check(Voces.hablar("redes", "contento", "x", t) == "", "volumen de voces en 0: silencio")
	AjustesEscritorio.voces = 1.0
	_check(Voces.hablar("redes", "contento", "x", t) != "", "todo encendido: suena")
	# Persistencia
	Ajustes.poner("voces", false)
	_check(not Ajustes.leer("voces"), "Ajustes.poner/leer «voces»")
	Ajustes.poner("voces", true)
	AjustesEscritorio.voces = 0.35
	AjustesEscritorio.guardar()
	AjustesEscritorio.voces = 1.0
	AjustesEscritorio.cargar()
	_check(is_equal_approx(AjustesEscritorio.voces, 0.35), "el volumen de las voces se guarda y se carga")
	AjustesEscritorio.voces = 1.0
	AjustesEscritorio.guardar()


func _buses() -> void:
	## Bus propio con su volumen y la música que baja mientras suena una voz.
	Voces.asegurar_bus()
	if AudioServer.get_bus_index(Musica.BUS) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, Musica.BUS)
	var iv := AudioServer.get_bus_index(Voces.BUS)
	var im := AudioServer.get_bus_index(Musica.BUS)
	_check(iv >= 0, "existe el bus «Voces»")
	AjustesEscritorio.voces = 0.5
	AjustesEscritorio.aplicar_volumenes()
	_check(absf(AudioServer.get_bus_volume_db(iv) - AjustesEscritorio.db(0.5)) < 0.01, "el bus de voces sigue el deslizador")
	var base := AudioServer.get_bus_volume_db(im)
	Voces.agachar(true)
	_check(absf(AudioServer.get_bus_volume_db(im) - (base + Voces.AGACHE_DB)) < 0.01, "la música baja %.0f dB mientras habla una voz" % Voces.AGACHE_DB)
	Voces.agachar(false)
	_check(absf(AudioServer.get_bus_volume_db(im) - base) < 0.01, "y vuelve al terminar")
	AjustesEscritorio.voces = 1.0
	AjustesEscritorio.aplicar_volumenes()


func _pantallas() -> void:
	## Diálogos y avisos piden su voz (headless: sin reproductor, sin error) y Ajustes tiene el interruptor.
	Voces.iniciar(root)
	_check(not Voces.agachada, "en headless no hay reproductor ni música bajada")
	Voces.reiniciar(_catalogo())
	var capa := Control.new()
	capa.size = Vector2(390, 844)
	root.add_child(capa)
	var dl := DialogoPersonaje.abrir(capa, [Elenco.linea("jefe_gabinete", "Buenos días, esta es la semana."), Elenco.linea("jefe_gabinete", "Segunda línea.")])
	await _cuadros(2)
	_check(Voces.ultima.contains("/jefe_gabinete/"), "la primera línea del diálogo del jefe de gabinete pide su voz: %s" % Voces.ultima)
	var primera := Voces.ultima
	dl.tocar()
	_check(dl.linea_actual() == 1, "el diálogo pasó a la segunda línea")
	await _cuadros(2)
	_check(Voces.ultima == primera, "la segunda línea seguida no vuelve a hablar (pausa)")
	dl.cerrar()
	Voces.reiniciar(_catalogo())
	var l := Elenco.linea("hacienda", "La caja no alcanza.")
	l["emocion"] = "preocupado"
	AvisoPersonaje.en_pruebas = true
	AvisoPersonaje.mostrar(capa, l)
	await _cuadros(2)
	_check(Voces.ultima.contains("/hacienda/preocupado_"), "un aviso de Hacienda preocupada suena preocupado: %s" % Voces.ultima)
	Voces.reiniciar(_catalogo())
	var dl2 := DialogoPersonaje.abrir(capa, [{"quien": "Mónica Baeza Urrutia", "id": "baeza", "cargo": "Moderadora", "texto": "Bienvenidos."}])
	await _cuadros(2)
	_check(Voces.ultima.contains("/baeza/"), "la moderadora del debate habla con su propia voz: %s" % Voces.ultima)
	dl2.cerrar()
	Voces.reiniciar(_catalogo())
	var capa2 := Control.new()  # otra capa: en la primera el aviso de Hacienda sigue a la vista y este quedaría en cola
	capa2.size = Vector2(390, 844)
	root.add_child(capa2)
	AvisoPersonaje.mostrar(capa2, CabeceraPersonaje.linea_aviso({"quien": "Rebeca Toledo Navarrete", "texto": "Nos vamos a movilizar.",
		"grupo": "sindicatos", "personaje": "toledo", "emocion": "molesto"}))
	await _cuadros(2)
	_check(Voces.ultima.contains("/toledo/molesto_"), "la reacción de la dirigenta sindical suena con su voz: %s" % Voces.ultima)
	AvisoPersonaje.en_pruebas = false
	capa.queue_free()
	capa2.queue_free()
	Voces.reiniciar()
	var aj := PantallaAjustes.new()
	root.add_child(aj)
	await _cuadros(3)
	var hay: Array = aj.find_children("*", "CheckButton", true, false).filter(func(b: CheckButton) -> bool: return b.text == "Voces de los personajes")
	_check(hay.size() == 1 and (hay[0] as CheckButton).button_pressed, "Ajustes tiene «Voces de los personajes», encendido por omisión")
	var rot: Array = aj.find_children("*", "Label", true, false).filter(func(x: Label) -> bool: return x.text == "Volumen de las voces")
	_check(rot.size() == 1, "Ajustes tiene el deslizador «Volumen de las voces»")
	aj.queue_free()
	await _cuadros(2)


func _correr() -> void:
	Ajustes.animaciones = false  # sin animaciones: las líneas se muestran enteras al tiro
	_guion()
	_archivos()
	_logica()
	_buses()
	await _pantallas()
	Voces.reiniciar()
	if _fallos == 0:
		print("OK test_voces")
	quit(1 if _fallos > 0 else 0)
