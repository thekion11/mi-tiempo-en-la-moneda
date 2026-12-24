extends SceneTree
## Transiciones entre pantallas, pestañas y hojas (TransicionVista): terminan exactas, apagadas son inmediatas, con «Reducir
## movimiento» no desplazan nada, y lo que se va se libera al instante (lo que se funde es una foto).

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _cuadros(n: int) -> void:
	for i in range(n):
		await process_frame


func _exacto(c: Control, donde: String) -> void:
	_check(is_equal_approx(c.modulate.a, 1.0) and not c.offset_transform_enabled and c.offset_transform_position == Vector2.ZERO, "%s: no quedó en su estado final (a=%.2f, d=%s)" % [donde, c.modulate.a, c.offset_transform_position])


func _panel(dia: PantallaDia) -> Control:
	return dia._zona_panel.get_child(-1) as Control


func _foto() -> CanvasLayer:
	return root.get_node_or_null("FotoTransicion") as CanvasLayer


func _correr() -> void:
	Tutorial.ruta = "user://preferencias_transiciones_prueba.json"
	Tutorial.marcar_visto()
	Ajustes.reducir = false
	Ajustes.ahorro = false
	_check(TransicionVista.lado("mapa", "congreso") == 1.0 and TransicionVista.lado("gabinete", "comite") == -1.0 and TransicionVista.lado("comite", "comite") == 0.0, "el lado sale del orden de la barra")
	var tex := ImageTexture.create_from_image(Image.create_empty(39, 84, false, Image.FORMAT_RGBA8))

	# 1) apagado: todo inmediato y sin foto
	Movimiento.forzado = 0
	var c := Control.new()
	root.add_child(c)
	TransicionVista.entrar(c, Vector2(50, 0))
	_exacto(c, "apagado")
	_check(TransicionVista.poner_foto(self, tex) == null, "apagado no hay foto")

	# 2) reducido: solo fundido, también en la foto
	Movimiento.forzado = 1
	Ajustes.reducir = true
	TransicionVista.entrar(c, Vector2(50, 0))
	_check(not c.offset_transform_enabled and c.modulate.a < 0.1, "reducido: se funde sin desplazarse")
	var f := TransicionVista.poner_foto(self, tex, true)
	var y0 := (f.get_child(0) as Control).position.y
	await _cuadros(4)
	_check(is_instance_valid(f) and (f.get_child(0) as Control).position.y == y0, "reducido: la foto no baja")
	Ajustes.reducir = false

	# 3) encendido: se desplaza sin tocar el rectángulo, repetida corta la anterior y termina exacta
	var rect := c.get_global_rect()
	TransicionVista.entrar(c, Vector2(50, 0))
	_check(c.offset_transform_position == Vector2(50, 0) and c.get_global_rect() == rect, "el desplazamiento es solo visual")
	await _cuadros(2)
	TransicionVista.entrar(c, Vector2(-30, 0))
	f = TransicionVista.poner_foto(self, tex, true, Rect2(20, 300, 350, 400), Color(0, 0, 0, 0.6))
	_check(f.get_child_count() == 2 and f.get_children().all(func(n: Node) -> bool: return (n as Control).mouse_filter == Control.MOUSE_FILTER_IGNORE), "la foto de una hoja lleva su velo y no recibe toques")
	await create_timer(0.6).timeout
	await _cuadros(2)
	_exacto(c, "encendido")
	_check(_foto() == null and not is_instance_valid(f), "la foto se libera al terminar")

	# 4) en el juego: pestañas, hojas, pausa y botón Atrás en plena transición
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await _cuadros(2)
	var d: Dictionary = main.datos
	var resp: Array[Dictionary] = []
	for p in d["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	main.motor = Partida.crear(d, 31, GeneradorPartido.construir_partido("A", "A", "metropolitana", resp, d["ideologia"]))
	var menu: Control = main._pantalla
	main.mostrar_dia()
	await _cuadros(2)
	_check(not is_instance_valid(menu), "la pantalla anterior se libera al instante")
	var dia: PantallaDia = main._pantalla
	for h in dia._capa.get_children():
		if h != dia._toast:
			h.queue_free()
	dia._cola_eventos.clear()
	await _cuadros(2)
	await create_timer(0.6).timeout  # que termine la entrada de la pantalla
	var boton := dia._btn_jugar.get_global_rect()
	dia._abrir_panel("congreso")
	_check(_panel(dia).offset_transform_position.x > 0.0, "del Mapa al Congreso entra desde la derecha")
	dia._abrir_panel("comite")
	_check(_panel(dia).offset_transform_position.x < 0.0, "del Congreso al Comité entra desde la izquierda")
	dia._abrir_panel("comite")
	_check(not _panel(dia).offset_transform_enabled and _panel(dia).modulate.a > 0.5, "la misma pestaña rehecha no se desplaza ni se apaga")
	dia._abrir_panel("mapa")
	await create_timer(0.6).timeout
	await _cuadros(2)
	_exacto(dia._mapa, "el mapa al volver")
	_check(dia._btn_jugar.get_global_rect() == boton, "el botón principal no se movió")
	main._abrir_pausa(dia)
	var pausa := dia._capa.get_child(-1) as Control
	_check(TransicionVista.partes(pausa).size() == 2 and TransicionVista.partes(pausa)[1].offset_transform_position.y > 0.0, "la pausa sube")
	_check(TransicionVista.abiertos(dia._capa, dia._toast), "la pausa cuenta como abierta")
	main.atras()  # Atrás a mitad de la entrada
	await _cuadros(2)
	_check(not is_instance_valid(pausa) and not TransicionVista.abiertos(dia._capa, dia._toast), "Atrás cierra la pausa en plena entrada")
	var hoja := HojasGestion.abrir(dia, "partido", main.motor, dia._avisar, func() -> void: pass)
	await create_timer(0.6).timeout
	await _cuadros(2)
	for x in hoja.find_children("*", "VBoxContainer", false, false):
		_exacto(x as Control, "la hoja")
	# lo que se despide (Movimiento.salir) no cuenta como abierto ni atrapa el botón Atrás
	Movimiento.salir(hoja)
	_check(not TransicionVista.vivo(hoja) and not TransicionVista.abiertos(dia._capa, dia._toast), "lo que se despide no cuenta como abierto")
	dia._abrir_panel("congreso")
	main.atras()
	_check(dia._panel_actual == "mapa", "Atrás actúa sobre lo que queda, no sobre la hoja que se va")
	await create_timer(0.6).timeout
	await _repetidas()
	await _ahorro()
	await _gestos(dia)
	await _pausa(main, dia)
	Movimiento.forzado = -1
	for r in [Tutorial.ruta, main.RUTA_GUARDADO]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(r))
	if _fallos == 0:
		print("ANIMAR TRANSICIONES OK")
	quit(1 if _fallos > 0 else 0)


func _repetidas() -> void:
	## Dos animaciones seguidas sobre lo mismo: manda la última y nada queda a medias.
	var c := Control.new()
	root.add_child(c)
	Movimiento.aparecer(c)
	await create_timer(0.08).timeout
	Movimiento.aparecer(c)  # cerrar y volver a abrir la ficha de un puesto antes de que termine de entrar
	await create_timer(0.5).timeout
	_check(is_equal_approx(c.modulate.a, 1.0) and c.scale.is_equal_approx(Vector2.ONE), "aparecer dos veces no deja el bloque translúcido (a=%.2f)" % c.modulate.a)
	Movimiento.aparecer(c)
	await _cuadros(2)
	Movimiento.forzado = 0
	Movimiento.aparecer(c)
	_check(is_equal_approx(c.modulate.a, 1.0) and c.scale.is_equal_approx(Vector2.ONE), "sin animaciones, aparecer deja el estado final al instante")
	Movimiento.forzado = 1
	var l := Label.new()
	root.add_child(l)
	var texto := func(x: float) -> String: return str(roundi(x))
	Movimiento.contar(l, 50.0, texto, 0.0, 0.3, 0.1)
	Movimiento.contar(l, 80.0, texto, 80.0)  # llega otra cifra mientras la anterior cuenta
	var b := ProgressBar.new()
	root.add_child(b)
	Movimiento.barra(b, 90.0, 0.0, 0.3)
	Movimiento.forzado = 0
	Movimiento.barra(b, 20.0)
	Movimiento.forzado = 1
	await create_timer(0.6).timeout
	_check(l.text == "80", "la cuenta anterior no pisa la cifra nueva (%s)" % l.text)
	_check(is_equal_approx(b.value, 20.0), "el llenado anterior no pisa el valor nuevo de la barra (%.0f)" % b.value)
	# la ventana cambia de tamaño (girar, dividir pantalla, plegable): la foto del tamaño viejo no se queda encima
	var f := TransicionVista.poner_foto(self, ImageTexture.create_from_image(Image.create_empty(39, 84, false, Image.FORMAT_RGBA8)))
	TransicionVista.cambio_tamano()
	await _cuadros(1)
	_check(not is_instance_valid(f) and _foto() == null, "al cambiar el tamaño de la ventana la foto vieja se quita")
	for n: Node in [c, l, b]:
		n.queue_free()


func _ahorro() -> void:
	## Encender «Ahorro de batería» con el día abierto detiene los vaivenes sin fin que ya corrían; al apagarlo, el halo vuelve.
	var b := Button.new()
	root.add_child(b)
	Movimiento.halo(b)
	var carta := Control.new()
	root.add_child(carta)
	Movimiento.mecer(carta, 40.0, 3.0, 0.0)
	Movimiento.realzar(b, true)  # el pulso rápido, para no esperar tanto
	await _cuadros(3)
	Ajustes.ahorro = true
	await create_timer(3.2).timeout
	var h := b.get_meta("_halo_panel") as Panel
	var antes := [h.modulate.a, carta.position.y]
	await create_timer(0.3).timeout
	_check(h.modulate.a == antes[0] and h.modulate.a > 0.3, "con ahorro de batería el halo queda quieto y visible")
	_check(carta.position.y == antes[1] and is_equal_approx(carta.position.y, 40.0), "con ahorro de batería la carta elegida queda quieta en su sitio (%.1f)" % carta.position.y)
	Ajustes.ahorro = false
	Movimiento.realzar(b, true)
	await create_timer(0.2).timeout
	_check(h.modulate.a != antes[0], "al apagar el ahorro el halo vuelve a respirar")
	b.queue_free()
	carta.queue_free()


func _toque(d: DeslizarPestanas, dedo: int, pos: Vector2, pulsado: bool, cancelado: bool = false) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = dedo
	ev.position = pos
	ev.pressed = pulsado
	ev.canceled = cancelado
	d._input(ev)


func _gestos(dia: PantallaDia) -> void:
	## Deslizar entre pestañas: solo cuenta un dedo, y un gesto que el sistema cancela no cambia nada.
	var d := dia.find_children("*", "DeslizarPestanas", true, false)[0] as DeslizarPestanas
	dia._abrir_panel("mapa")
	var p := dia._nav.get_global_rect().get_center()
	var izq := p - Vector2(120, 0)
	_toque(d, 0, p, true)
	_toque(d, 0, izq, false, true)
	_check(dia._panel_actual == "mapa", "un gesto cancelado por el sistema no cambia de pestaña")
	_toque(d, 0, p, true)
	_toque(d, 1, p + Vector2(120, 0), true)
	_toque(d, 0, p, false)
	_toque(d, 1, p + Vector2(120, 0), false)
	_check(dia._panel_actual == "mapa", "tocar la barra con dos dedos no cambia de pestaña")
	_toque(d, 0, p, true)
	_toque(d, 0, izq, false)
	_check(dia._panel_actual == "comite", "un dedo sigue cambiando de pestaña")
	dia._abrir_panel("mapa")
	await create_timer(0.5).timeout


func _pausa(main: Node, dia: PantallaDia) -> void:
	## La pausa con la ventana que se angosta y con el teclado: la hoja cabe, y Enter no actúa sobre lo que quedó tapado.
	main._abrir_pausa(dia)
	var pausa := dia._capa.get_child(-1) as Control
	await _cuadros(2)
	pausa.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	pausa.size = Vector2(1280, 720)
	await _cuadros(1)
	var hoja := TransicionVista.partes(pausa)[1]
	_check(hoja.size.x >= 419.0, "con ventana ancha la hoja de la pausa mide 420 (%.0f)" % hoja.size.x)
	pausa.size = Vector2(390, 844)
	await _cuadros(1)
	_check(hoja.position.x >= 0.0 and hoja.position.x + hoja.size.x <= 390.0, "al angostar la ventana la hoja de la pausa sigue cabiendo (x=%.0f, ancho %.0f)" % [hoja.position.x, hoja.size.x])
	var avisos := pausa.find_child("PausaAvisos", true, false) as Button
	avisos.grab_focus()
	avisos.pressed.emit()
	await _cuadros(2)
	var foco := root.gui_get_focus_owner()
	_check(foco == null or not hoja.is_ancestor_of(foco), "con los avisos encima, el teclado no sigue sobre un botón tapado")
	main.atras()  # Atrás en plena entrada de la capa: vuelve a la pausa y al teclado
	await _cuadros(2)
	_check(is_instance_valid(pausa) and pausa.get_child_count() == 2, "Atrás cierra los avisos y deja la pausa")
	avisos.grab_focus()
	_check(avisos.has_focus(), "al volver a la pausa el teclado la recorre otra vez")
	main.atras()
	await _cuadros(2)
	_check(not is_instance_valid(pausa), "otro Atrás cierra la pausa")
