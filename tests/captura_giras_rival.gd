extends SceneTree
## Captura de la ronda 13 (giras regionales y rival con nombre): ficha de región con «Planear una gira», hoja de la gira con lo que se
## gana y lo que cuesta, pantalla del día de gira (píldora y cartas más caras), tarjeta del rival en la Prensa y su publicación fijada en
## el muro, en vertical (390×844) y horizontal (1280×720). No es una prueba: genera PNG.
## Uso: xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-method gl_compatibility --resolution 390x844 -s tests/captura_giras_rival.gd -- /tmp/capturas [1280x720]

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
	await create_timer(2.0).timeout
	for t in root.find_children("*", "Toast", true, false):
		(t as Control).visible = false
	await process_frame
	root.get_texture().get_image().save_png("%s/%s_%dx%d.png" % [_dir, nombre, root.size.x, root.size.y])


func _limpiar(dia: PantallaDia) -> void:
	for h in dia._capa.get_children():
		if h is Control and h != dia._toast:
			h.queue_free()
	for h in dia.get_children():
		if h is FichaRegion or h is PanelGira:
			h.queue_free()
	await process_frame


func _correr() -> void:
	Tutorial.ruta = "user://preferencias_captura_giras.json"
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
	for s in range(6400, 6420):
		rng.seed = s
		var x := Partida.crear(d, s, GeneradorPartido.construir_partido("Movimiento Cívico Austral", "MCA", "metropolitana", resp, d["ideologia"]))
		Bots.jugar_previa(x)
		for _s in range(int(d["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(x, "codicioso", rng)
			x.terminar_turno()
		if Bots.elegir(x, d, "codicioso", rng) and x.estado.etapa == "gobierno":
			m = x
			break
	for _i in range(14):
		Bots.jugar_turno(m, "humano", rng)
		m.terminar_turno()
	m.ultimos_eventos = []
	main.motor = m
	main.mostrar_dia()
	await process_frame
	var dia: PantallaDia = main._pantalla
	await _limpiar(dia)
	dia._refrescar()
	dia.add_child(FichaRegion.crear(m, "maule", Callable(), func(t: String) -> void: PanelGira.tras_gira(dia, t)))
	await process_frame
	var fr := root.find_child("FichaRegion", true, false)
	if fr != null:
		var sc := fr.find_child("Desplazable", true, false) as ScrollContainer
		if sc != null:
			sc.scroll_vertical = 100000
	await _guardar("giras_1_ficha_region")
	await _limpiar(dia)
	var pg := PanelGira.crear(m, "maule", func(t: String) -> void: PanelGira.tras_gira(dia, t))
	pg.elegidas.append("biobio")
	pg.semanas = 2
	dia.add_child(pg)
	await _guardar("giras_2_planear")
	var sc2 := pg.find_child("ScrollContainer", true, false) as ScrollContainer
	if sc2 == null:
		for c in pg.find_children("*", "ScrollContainer", true, false):
			sc2 = c
	if sc2 != null:
		sc2.scroll_vertical = 100000
	await _guardar("giras_3_balance")
	(pg.find_child("Partir", true, false) as Button).pressed.emit()
	await _limpiar(dia)
	dia._refrescar()
	await _guardar("giras_4_dia_de_gira")
	dia.add_child(PanelGira.crear(m, "", Callable()))
	await _guardar("giras_5_en_gira")
	await _limpiar(dia)
	m.estado.registrar_accion("escandalo_ministro", {"ministro": String(m.estado.gabinete[0])})
	m.terminar_turno()
	m.ultimos_eventos = []
	dia._refrescar()
	PanelPrensa.pestana_inicial = 1
	Despacho.ir_nacion(dia, 2)
	await _guardar("rival_1_prensa")
	for h in dia._zona_panel.get_children():
		h.free()  # sin la caché de paneles: que se arme de nuevo en el muro
	PanelPrensa.pestana_inicial = 0
	Despacho.ir_nacion(dia, 2)
	await _guardar("rival_2_muro")
	var pub := dia.find_child("PublicacionRival", true, false) as Control
	if pub != null:
		var sc3: Node = pub.get_parent()
		while sc3 != null and not sc3 is ScrollContainer:
			sc3 = sc3.get_parent()
		if sc3 != null:
			(sc3 as ScrollContainer).scroll_vertical = maxi(0, int(pub.global_position.y - (sc3 as ScrollContainer).global_position.y) - 20)
	await _guardar("rival_2b_muro_fijada")
	await _limpiar(dia)
	Despacho.hablar(dia, {"id": "rival", "rol": "vocera", "categoria": "", "titulo": "Tu rival"})
	await _guardar("rival_3_despacho")
	await _limpiar(dia)
	var res := PantallaEleccion.con_poblacion(m, {"electo": false, "balotaje": true, "ronda": 1, "voto_final": 47.2, "umbral": 50.0, "rival_nemesis": -1.6})
	var el: Control = PantallaEleccion.crear(m, d["regiones"], m.estado.aprobacion_regional.duplicate(), res, func() -> void: pass)
	dia._capa.add_child(el)
	await _guardar("rival_4_eleccion")
	quit()
