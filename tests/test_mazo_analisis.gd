extends SceneTree
## El análisis completo de una línea es un mazo de cartas (Mario, 29-dic-2026: «que sea estilo cartas y que no se vea como un formulario»):
## todas caben en cada tamaño e idioma, se pasan deslizando, tocando el abanico o con flechas, y dicen las cifras del estudio.

const Cap := preload("res://tests/captura_lineas_libres.gd")
var _fallos := 0
var _donde := ""


func _check(c: bool, m: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO MAZO ANALISIS (%s): %s" % [_donde, m])


func _init() -> void:
	Movimiento.forzado = 0
	_correr.call_deferred()


func _correr() -> void:
	var datos := Datos.cargar_todo()
	IdiomaDatos.al_cargar_datos(datos)
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("P", "P", "metropolitana", resp, datos["ideologia"])
	for caso in [[Vector2i(390, 844), "es"], [Vector2i(360, 640), "en"], [Vector2i(1280, 720), "en"], [Vector2i(1280, 720), "es"]]:
		_donde = "%s %s" % [caso[0], caso[1]]
		Idioma.aplicar(caso[1])
		Disposicion.escritorio = caso[0].x > caso[0].y
		root.size = caso[0]
		root.content_scale_size = caso[0]
		var m := Partida.crear(datos, 11, partido)
		m.estado.etapa = "gobierno"
		Cap.con_cinco(m)
		for modo in ["metro", "viaducto", "tranvia", "buses"]:
			await _hojear(m, modo, Cap.puntos(Cap.SEXTA))
		await _hojear(m, "metro", _por_estaciones())
	Idioma.aplicar("es")
	Disposicion.escritorio = false
	if _fallos == 0:
		print("MAZO ANALISIS OK")
	quit(0 if _fallos == 0 else 1)


func _por_estaciones() -> PackedVector2Array:
	## Una línea que combina en estaciones con varias líneas y nombre largo.
	var r := PackedVector2Array()
	for n in ["Puente Cal y Canto", "Baquedano", "Pedro de Valdivia", "Los Leones"]:
		for e in UrbanoBase.datos()["estaciones"]:
			if String(e["n"]) == n:
				r.append(Vector2(float(e["p"][0]), float(e["p"][1])))
				break
	return r


func _hojear(m: MotorTurno, modo: String, est: PackedVector2Array) -> void:
	var a := m.mod.lineas.estudiar({"modo": modo, "est": est})
	var mazo := MazoAnalisis.crear(AnalisisLineaUI.cartas(m, a, Color("#103A2A")))
	mazo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mazo.offset_left = 16.0
	mazo.offset_right = -16.0
	root.add_child(mazo)
	var n := mazo._cartas.size()
	_check(n == 8 and mazo.cual == 0, "son ocho cartas y parte por la del equipo")
	for i in range(n):
		mazo.ir(i)
		for _k in range(3):
			await process_frame
		var hoja: Control = mazo._rollo.get_child(0)
		_check(mazo._rollo.get_child_count() == 1 and mazo.cual == i, "una carta a la vez")
		_check(hoja.get_combined_minimum_size().x <= mazo._rollo.size.x + 1.0, "%s: «%s» cabe a lo ancho" % [modo, mazo._cartas[i]["largo"]])
		for x in hoja.find_children("*", "Label", true, false):
			_check(_cabe_palabra(x as Label), "%s: «%s» no se parte dentro de una palabra (%.0f px)" % [modo, (x as Label).text, (x as Label).size.x])
		_check(hoja.find_children("*", "Label", true, false).size() >= 2, "«%s» dice algo" % mazo._cartas[i]["largo"])
	var gente := mazo._cartas.filter(func(x: Dictionary) -> bool: return x["id"] == "gente")
	_check(String(gente[0]["fichas"][0][0]) == TextosLinea.miles_de(float(a["hab"])), "la carta de la gente lleva su cifra")
	mazo.ir(n)
	_check(mazo.cual == 0, "después de la última viene la primera")
	await process_frame
	var desde := mazo._rollo.get_global_rect().get_center()
	_deslizar(mazo, desde, Vector2(-90, 6))
	_check(mazo.cual == 1, "deslizar hacia la izquierda pasa a la que sigue")
	_deslizar(mazo, desde, Vector2(20, -120))
	_check(mazo.cual == 1, "deslizar hacia arriba solo la recorre")
	var tecla := InputEventKey.new()
	tecla.keycode = KEY_RIGHT
	tecla.pressed = true
	mazo._unhandled_key_input(tecla)
	_check(mazo.cual == 2, "la flecha derecha del teclado pasa a la que sigue")
	mazo.ir(1)
	_check((mazo._mano == null) == (Tema.pantalla_baja() or Disposicion.activa()), "en pantallas bajas hay flechas en vez de abanico")
	if mazo._mano != null:
		mazo._mano._tocar("cifras")
		_check(mazo.cual == 1, "tocar la que está al frente no la cambia")
		mazo._mano._tocar("gente")
		_check(String(mazo._cartas[mazo.cual]["id"]) == "gente", "tocar una carta del abanico la pone al frente")
	root.remove_child(mazo)
	mazo.queue_free()


func _cabe_palabra(l: Label) -> bool:
	for w in l.text.split(" "):
		if l.get_theme_font("font").get_string_size(w, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x > l.size.x + 1.0:
			return false
	return true


func _deslizar(mazo: MazoAnalisis, desde: Vector2, cuanto: Vector2) -> void:
	for x in [[desde, true], [desde + cuanto, false]]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.position = x[0]
		ev.pressed = x[1]
		mazo._input(ev)
