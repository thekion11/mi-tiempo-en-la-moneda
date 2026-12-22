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
	Movimiento.forzado = -1
	for r in [Tutorial.ruta, main.RUTA_GUARDADO]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(r))
	if _fallos == 0:
		print("ANIMAR TRANSICIONES OK")
	quit(1 if _fallos > 0 else 0)
