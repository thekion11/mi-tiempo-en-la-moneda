extends SceneTree
## Ronda 9 (Fondo Audiovisual, punto 7): el recorrido de la primera semana se entiende en menos de 2 minutos.
## Comprueba: 5 a 7 pasos; cada frase corta (≤ 25 palabras) que empieza diciendo qué tocar o mirar; tiempo de lectura a
## ≈200 palabras por minuto más una acción por paso dentro de 120 s, en español y en inglés; cada paso tiene su elemento
## resaltado en la pantalla del día; se puede saltar y repetir (Ajustes › «Repetir tutorial»). Imprime la tabla de palabras.

const PALABRAS_POR_MINUTO := 200.0
const SEGUNDOS_ACCION := 10.0  # tiempo estimado para hacer lo que pide cada paso (tocar, mirar, cerrar)
const LIMITE_S := 120.0
const MAX_PALABRAS_PASO := 25
const VERBOS_ES := ["Toca", "Mira"]
const VERBOS_EN := ["Tap", "Look", "Watch"]

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO: ", msg)


func _init() -> void:
	Movimiento.forzado = 0
	_correr.call_deferred()


static func palabras(t: String) -> int:
	var n := 0
	for w in t.replace("›", " ").replace("«", " ").replace("»", " ").split(" ", false):
		if w.strip_edges() != "":
			n += 1
	return n


func _medir(idioma: String, verbos: Array) -> float:
	TranslationServer.set_locale(idioma)
	var total := 0
	print("Tutorial de la primera semana (%s):" % idioma)
	for p in Tutorial.PASOS:
		var titulo := TranslationServer.translate(String(p[0]))
		var texto := TranslationServer.translate(String(p[1]))
		var n := palabras(texto)
		total += palabras(titulo) + n
		print("  %-20s %2d palabras | %s" % [titulo, n, texto])
		_check(n <= MAX_PALABRAS_PASO, "%s: «%s» tiene %d palabras (máx. %d)" % [idioma, titulo, n, MAX_PALABRAS_PASO])
		_check(verbos.any(func(v: String) -> bool: return texto.begins_with(v)), "%s: «%s» debe empezar diciendo qué tocar o mirar" % [idioma, titulo])
		if idioma == "en":
			_check(texto != String(p[1]), "en: el paso «%s» debe tener traducción en game/i18n/en.po" % String(p[0]))
	var lectura := float(total) / PALABRAS_POR_MINUTO * 60.0
	var con_accion := lectura + SEGUNDOS_ACCION * Tutorial.PASOS.size()
	print("  total: %d palabras, lectura %.0f s, con acción %.0f s (límite %.0f s)" % [total, lectura, con_accion, LIMITE_S])
	_check(con_accion <= LIMITE_S, "%s: la primera semana debe caber en %.0f s (da %.0f s)" % [idioma, LIMITE_S, con_accion])
	TranslationServer.set_locale("es")
	return con_accion


func _correr() -> void:
	_check(Tutorial.PASOS.size() >= 5 and Tutorial.PASOS.size() <= 7, "el tutorial debe tener de 5 a 7 pasos (tiene %d)" % Tutorial.PASOS.size())
	for i in range(Tutorial.PASOS.size()):
		_check(String(Tutorial.PASOS[i][0]).begins_with("%d." % (i + 1)), "el paso %d está numerado" % (i + 1))
	_medir("es", VERBOS_ES)
	_medir("en", VERBOS_EN)
	# en la pantalla del día: un elemento resaltado por paso, saltable y repetible
	Tutorial.ruta = "user://preferencias_primera_semana.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.ruta))
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var resp: Array[Dictionary] = []
	for p in main.datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	main.motor = Partida.crear(main.datos, 17, GeneradorPartido.construir_partido("U", "UUU", "metropolitana", resp, main.datos["ideologia"]))
	main.mostrar_dia()
	for _k in range(4):
		await process_frame
	var tuts: Array = main._pantalla._capa.find_children("*", "Tutorial", true, false)
	_check(tuts.size() == 1, "la primera semana abre el tutorial")
	if tuts.size() == 1:
		var t: Tutorial = tuts[0]
		_check(t.objetivos.size() == Tutorial.PASOS.size(), "un elemento resaltado por paso (%d para %d pasos)" % [t.objetivos.size(), Tutorial.PASOS.size()])
		for o in t.objetivos:
			_check(o is Control and is_instance_valid(o), "cada paso apunta a un elemento de la pantalla")
		var saltar := t.find_children("*", "Button", true, false).filter(func(b: Node) -> bool: return (b as Button).text == "Saltar tutorial")
		_check(saltar.size() == 1, "se puede saltar desde el primer paso")
		t._cerrar()
	_check(not Tutorial.debe_mostrar(), "cerrado, no se repite solo")
	Tutorial.reiniciar()
	_check(Tutorial.debe_mostrar(), "Ajustes › «%s» lo vuelve a mostrar" % PantallaAjustes.TXT_REPETIR)
	main.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.ruta))
	print("test_tutorial_primera_semana: ", "OK" if _fallos == 0 else "%d fallos" % _fallos)
	quit(1 if _fallos > 0 else 0)
