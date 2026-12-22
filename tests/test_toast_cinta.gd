extends SceneTree
## R1-pantallas (22-dic-2026): con ancla, el aviso del día es una cinta de una línea apoyada sobre la mano (no tapa el mapa);
## si el texto no cabe se corta y un toque lo despliega; el texto completo queda en el registro de la semana.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO CINTA: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	var capa := Control.new()
	capa.size = Vector2(390, 844)
	root.add_child(capa)
	var mano := Control.new()
	mano.position = Vector2(0, 440)
	mano.size = Vector2(390, 214)
	capa.add_child(mano)
	var t := Toast.new()
	t.ancla = mano
	capa.add_child(t)
	await process_frame
	HistorialAvisos.limpiar()
	t.mostrar("Corto")
	_check(t.es_cinta() and not t.cortado, "un aviso corto cabe en la cinta")
	_check(is_equal_approx(t.position.y + t.size.y, 440.0 + Toast.SOLAPE), "la base de la cinta queda sobre la mano")
	_check(t.size.y < 40.0, "la cinta corta mide una línea (%.0f px)" % t.size.y)
	_check(t.mouse_filter == Control.MOUSE_FILTER_IGNORE, "una cinta que cabe y sin destino no captura toques")
	_check(t.position.y > 380.0, "la cinta no sube sobre el mapa (y = %.0f)" % t.position.y)
	var largo := "Llegaste al tope de 10: se guardan 0 y se pierden 3. Pulsa de nuevo para terminar la semana."
	t.mostrar(largo)
	_check(t.cortado and t.text_overrun_behavior == TextServer.OVERRUN_TRIM_ELLIPSIS and t.autowrap_mode == TextServer.AUTOWRAP_OFF, "el aviso largo se corta en una línea")
	_check(t.mouse_filter == Control.MOUSE_FILTER_STOP and t.size.y >= 44.0, "la cinta cortada se toca (44 px)")
	_check(HistorialAvisos.lista()[0] == largo, "el texto entero queda en el registro de la semana")
	var base := t.position.y + t.size.y
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = false
	t._gui_input(ev)
	_check(t.desplegado and t.autowrap_mode != TextServer.AUTOWRAP_OFF and t.size.y > 44.0, "un toque despliega el texto entero")
	_check(is_equal_approx(t.position.y + t.size.y, base), "al desplegarse crece hacia arriba y no tapa la mano")
	var abierto := [0]
	t.mostrar("Toca para ver", func() -> void: abierto[0] += 1)
	_check(not t.desplegado and t.mouse_filter == Control.MOUSE_FILTER_STOP, "un aviso nuevo con destino vuelve a una línea y es tocable")
	t._gui_input(ev)
	_check(abierto[0] == 1 and not t.visible, "con destino el toque abre el panel")
	var mano2 := Control.new()  # la pantalla aún no se arma: la mano no tiene tamaño cuando llega el aviso
	capa.add_child(mano2)
	var t2 := Toast.new()
	t2.ancla = mano2
	capa.add_child(t2)
	t2.mostrar("Aviso al abrir")
	_check(not t2.visible, "sin tamaño de la mano, la cinta espera (no aparece fuera de pantalla)")
	mano2.position = Vector2(0, 440)
	mano2.size = Vector2(390, 214)
	_check(t2.visible and t2.position.x >= 0.0 and t2.position.y > 380.0, "cuando la mano tiene lugar, la cinta aparece sobre ella (%s)" % t2.position)
	var suelto := Toast.new()  # sin ancla: el aviso de siempre (otras pantallas)
	capa.add_child(suelto)
	suelto.mostrar(largo)
	_check(not suelto.es_cinta() and suelto.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART, "sin ancla el aviso sigue con ajuste de línea")
	if _fallos == 0:
		print("TOAST CINTA OK")
	quit(0 if _fallos == 0 else 1)
