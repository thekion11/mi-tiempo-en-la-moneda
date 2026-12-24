extends SceneTree
## Enciclopedia con teclado y lector de pantalla (foco en cada nivel, orden de las filas, página que se desplaza con las flechas) y con la
## ventana de escritorio que cambia de formato mientras está abierta. El resto se prueba en tests/test_enciclopedia.gd.

var _fallos := 0
var _datos: Dictionary


func _check(ok: bool, msg: String) -> void:
	if not ok:
		_fallos += 1
		print("FALLO: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _cuadros(n: int) -> void:
	for _i in range(n):
		await process_frame


func _borrar() -> void:
	if FileAccess.file_exists(EnciclopediaColeccion.ruta()):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(EnciclopediaColeccion.ruta()))
	EnciclopediaColeccion.olvidar()


func _correr() -> void:
	EnciclopediaColeccion.prefijo = "user://prueba_enct_"
	Coleccion.prefijo = "user://prueba_enct_"
	_borrar()
	_datos = Datos.cargar_todo()
	await _teclado()
	await _formato()
	_borrar()
	print("test_enciclopedia_teclado: ", "OK" if _fallos == 0 else "FALLOS %d" % _fallos)
	quit(1 if _fallos > 0 else 0)


func _tecla(k: Key) -> void:
	for abajo in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = k
		ev.pressed = abajo
		root.push_input(ev)
	await _cuadros(2)


func _indice_foco() -> int:
	var c := root.gui_get_focus_owner()
	return int(c.get_meta("indice")) if c != null and c.has_meta("indice") else -1


func _teclado() -> void:
	## Con el teclado se recorre todo sin perder el foco, y el árbol (lector de pantalla) lleva las filas en el orden de la lista.
	EnciclopediaColeccion.descubrir([String(_datos["cartas"][0]["id"]), String(_datos["cartas"][1]["id"])])
	var base := Control.new()
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(base)
	var boton := Button.new()
	base.add_child(boton)
	boton.grab_focus()
	var e := PantallaEnciclopedia.abrir(base, _datos)
	await _cuadros(2)
	_check(root.gui_get_focus_owner() != null and root.gui_get_focus_owner().name == "Cat_cartas", "al abrir, el foco va al primer mosaico")
	await _tecla(KEY_ENTER)
	_check(e.categoria == "cartas" and _indice_foco() == 0, "Enter abre las cartas con el foco en la primera")
	for _i in range(30):
		await _tecla(KEY_DOWN)
	_check(_indice_foco() == 30, "la flecha recorre la lista más allá de las filas armadas (%d)" % _indice_foco())
	var orden: Array = e._lista._lienzo.get_children().filter(func(f: Control) -> bool: return f.visible).map(func(f: Control) -> int: return f.get_meta("indice"))
	var bien := orden.duplicate()
	bien.sort()
	_check(orden == bien, "las filas van en orden en el árbol (%s)" % str(orden))
	await _tecla(KEY_ENTER)
	_check(e._historia.size() == 1 and root.gui_get_focus_owner() == e._ficha, "al abrir una página, el foco pasa a ella")
	_check(e._ficha.accessibility_name == "Carta por descubrir", "el lector no anuncia el título de una carta sin descubrir")
	e.atras()
	await _cuadros(2)
	_check(_indice_foco() == 30, "atrás devuelve el foco a la fila (%d)" % _indice_foco())
	await _tecla(KEY_TAB)
	_check(root.gui_get_focus_owner() == e._volver, "Tab sale de la lista")
	# Leer una página larga con las flechas
	e.ir_a("epocas")
	e.abrir_pagina(e.cat.pagina("epoca:colonia"))
	await _cuadros(2)
	e._ficha.grab_focus()
	await _tecla(KEY_DOWN)
	_check(e._ficha.scroll_vertical > 0, "la flecha desplaza la página")
	# «Nuevas» baja al leer una
	e.ir_a("cartas")
	var chip := e._chips.find_child("Chip_nuevas", true, false) as Button
	_check(chip.text == "Nuevas (2)", "dos nuevas")
	e.abrir_pagina(e._lista.datos()[0])
	_check(chip.text == "Nuevas (1)", "al leer una carta queda una nueva (%s)" % chip.text)
	e.queue_free()
	await _cuadros(2)
	_check(root.gui_get_focus_owner() == boton, "al cerrar, el foco vuelve al botón que la abrió")
	base.free()
	_borrar()


func _formato() -> void:
	## La ventana de escritorio cambia de ancha a angosta con la enciclopedia abierta: sigue en la misma página y cabe.
	var tam0 := root.size
	var lienzo0 := root.content_scale_size
	Disposicion.escritorio = true
	root.size = Vector2i(1280, 720)
	root.content_scale_size = Vector2i(1280, 720)
	var base := Control.new()
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(base)
	var e := PantallaEnciclopedia.abrir(base, _datos)
	e.ir_a("epocas", {"grupo": "epoca"})
	e.abrir_pagina(e.cat.pagina("epoca:colonia"))
	for caso in [[Vector2i(390, 844), false], [Vector2i(1280, 720), true]]:
		root.size = caso[0]
		root.content_scale_size = caso[0]
		await _cuadros(4)
		_check(e._dos == caso[1] and e._historia.size() == 1 and e.categoria == "epocas" and String(e.filtro["grupo"]) == "epoca", "%s: sigue en su página" % caso[0])
		_check(e._ficha.is_visible_in_tree() and e._izq.get_global_rect().end.x <= float(caso[0].x), "%s: cabe a lo ancho" % caso[0])
	base.free()
	Disposicion.escritorio = false
	root.size = tam0
	root.content_scale_size = lienzo0
	await _cuadros(2)
