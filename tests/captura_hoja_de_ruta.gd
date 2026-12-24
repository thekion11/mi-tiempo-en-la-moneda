extends SceneTree
## Capturas de la hoja de ruta (§HR): la pastilla del día, la primera vez con las cuatro tarjetas, la ficha de un paso, el camino elegido
## con pasos hechos y uno en curso, las ramas, el cambio de camino y la pestaña en inglés. No es una prueba: genera PNG.
## Uso: xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-method gl_compatibility --resolution 390x844 -s tests/captura_hoja_de_ruta.gd -- /tmp/capturas [1280x720]

var _dir: String = "/tmp"


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_dir = a[0]
	if a.size() > 1:
		var wh := a[1].split("x")
		DisplayServer.window_set_size(Vector2i(int(wh[0]), int(wh[1])))
		Disposicion.escritorio = int(wh[0]) > int(wh[1])
	DirAccess.make_dir_recursive_absolute(_dir)
	_correr.call_deferred()


func _guardar(nombre: String) -> void:
	for i in range(4):
		await process_frame
	await create_timer(1.2).timeout
	for t in root.find_children("*", "Toast", true, false):
		(t as Control).visible = false
	await process_frame
	root.get_texture().get_image().save_png("%s/%s_%dx%d.png" % [_dir, nombre, root.size.x, root.size.y])


func _ver(nodo: Control) -> void:
	var sc: Node = nodo.get_parent()
	while sc != null and not (sc is ScrollContainer):
		sc = sc.get_parent()
	if sc != null:
		await process_frame
		await process_frame
		(sc as ScrollContainer).ensure_control_visible(nodo)


func _limpiar(dia: PantallaDia) -> void:
	for h in dia._capa.get_children():
		if h is Control and h != dia._toast:
			h.queue_free()
	await process_frame


func _correr() -> void:
	Tutorial.ruta = "user://preferencias_captura_ruta.json"
	Tutorial.marcar_visto()
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	Idioma.aplicar("es")
	var d: Dictionary = main.datos
	var resp: Array[Dictionary] = []
	for p in d["ideologia"]["preguntas"]:
		resp.append(p["opciones"][0])
	var rng := RandomNumberGenerator.new()
	var m: MotorTurno = null
	for s in range(7700, 7720):
		rng.seed = s
		var x := Partida.crear(d, s, GeneradorPartido.construir_partido("Movimiento Cívico Austral", "MCA", "metropolitana", resp, d["ideologia"]))
		Bots.jugar_previa(x)
		for _s in range(int(d["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(x, "codicioso", rng)
			x.terminar_turno()
		if Bots.elegir(x, d, "codicioso", rng) and x.estado.etapa == "gobierno":
			m = x
			break
	while m.estado.etapa == "gobierno" and not m.mod.ruta.abierta():
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	m.ultimos_eventos = []
	main.motor = m
	main.mostrar_dia()
	await process_frame
	var dia: PantallaDia = main._pantalla
	await _limpiar(dia)
	dia._refrescar()
	dia.accion_hecha.emit()
	await _guardar("ruta_01_dia_pastilla")
	PanelGestion.pestana = "ruta"
	dia._abrir_panel("gabinete")
	await _guardar("ruta_02_elige_camino")
	var t2 := dia.find_child("Tarjeta_regiones", true, false) as Control
	if t2 != null:
		var des := t2.find_child("Desplegar", true, false) as Button
		if des != null:
			des.button_pressed = true
		var ar := t2.find_child("Arbol_regiones", true, false) as Control
		if ar != null:
			await _ver(ar)
	await _guardar("ruta_03_tarjeta_desplegada")
	DetalleRuta.abrir(dia, m, "est_1", func(_t: String) -> void: pass, func() -> void: pass)
	await _guardar("ruta_04_ficha_primer_paso")
	await _limpiar(dia)
	# Camino con avance: tres pasos hechos, el nivel 4 en curso y una rama empezada.
	var hr := m.mod.ruta
	hr.iniciar("seg_1")
	for _i in range(12):
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	for id in ["est_1", "est_2", "est_3b"]:
		hr.iniciar(id)
		var e: Dictionary = m.estado.extra["ruta"]
		e["prog"][id] = int(e["dur"][id]) - 1
		m.terminar_turno()
	hr.iniciar("est_4")
	for _i in range(5):
		m.terminar_turno()
	dia._abrir_panel("mapa")
	await process_frame
	dia._refrescar()
	dia.accion_hecha.emit()
	await _guardar("ruta_05_dia_en_curso")
	dia._abrir_panel("gabinete")
	await _guardar("ruta_06_camino_elegido")
	var arbol := dia.find_child("Paso_est_5", true, false) as Control
	if arbol != null:
		await _ver(arbol)
	await _guardar("ruta_07_arbol_abajo")
	var rama := dia.find_child("Rama_mundo", true, false) as Control
	if rama != null:
		await _ver(rama)
	await _guardar("ruta_08_ramas")
	DetalleRuta.abrir(dia, m, "est_5", func(_t: String) -> void: pass, func() -> void: pass)
	await _guardar("ruta_09_ficha_ultimo_paso")
	await _limpiar(dia)
	var cam := dia.find_child("CambiarCamino", true, false) as Button
	if cam != null:
		cam.pressed.emit()
	await _guardar("ruta_10_cambio_camino")
	await _limpiar(dia)
	Idioma.aplicar("en")
	m.ultimos_eventos = []  # sin la pantalla de eventos de la semana: directo al día
	main.mostrar_dia()
	await process_frame
	dia = main._pantalla
	dia._abrir_panel("gabinete")
	await _guardar("ruta_11_ingles")
	DetalleRuta.abrir(dia, m, "est_4", func(_t: String) -> void: pass, func() -> void: pass)
	await _guardar("ruta_12_ficha_ingles")
	await _limpiar(dia)
	# Pantalla final: el acta del legado dice qué camino elegiste y si lo completaste (en español y en inglés).
	var e3: Dictionary = m.estado.extra["ruta"]
	for id in ["est_4", "est_5"]:
		if not (e3["hechos"] as Array).has(id):
			e3["hechos"].append(id)
	e3["act"] = ""
	m.estado.etapa = "fin_mandato"
	for idioma in ["es", "en"]:
		Idioma.aplicar(idioma)
		var fondo := PanelContainer.new()
		fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var sc := ScrollContainer.new()
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		var tarjeta := TarjetaLegado.fin(m)
		tarjeta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_child(tarjeta)
		fondo.add_child(sc)
		dia._capa.add_child(fondo)
		await process_frame
		await process_frame
		var lineas := tarjeta.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.text.begins_with("Hoja de ruta:") or l.text.begins_with("Roadmap:"))
		if not lineas.is_empty():  # la línea de la hoja de ruta con el mapa y el resto del acta encima
			sc.scroll_vertical = maxi(0, int((lineas[0] as Label).get_global_rect().position.y - sc.get_global_rect().position.y) - 260)
		await _guardar("ruta_13_legado_" + idioma)
		fondo.queue_free()
		await process_frame
	quit(0)
