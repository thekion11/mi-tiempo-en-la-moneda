extends SceneTree
## Captura de la ronda 16 (facciones de tu partido y Banco Central): hoja de las facciones con una en rojo y su demanda, hoja del Banco
## Central con un cupo del Consejo por llenar, la hoja más abajo (decisiones), el Despacho con las dos áreas y el Congreso con el acceso a
## las facciones, en vertical (390×844) y horizontal (1280×720). No es una prueba: genera PNG.
## Uso: xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-method gl_compatibility --resolution 390x844 -s tests/captura_facciones_banco.gd -- /tmp/capturas [1280x720]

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
	await create_timer(1.5).timeout
	for t in root.find_children("*", "Toast", true, false):
		(t as Control).visible = false
	await process_frame
	root.get_texture().get_image().save_png("%s/%s_%dx%d.png" % [_dir, nombre, root.size.x, root.size.y])


func _limpiar(dia: PantallaDia) -> void:
	for h in dia._capa.get_children():
		if h is Control and h != dia._toast:
			h.queue_free()
	await process_frame


func _bajar(panel: Node, frac: float) -> void:
	var sc := panel.find_child("Scroll", true, false) as ScrollContainer
	if sc != null:
		await process_frame
		sc.scroll_vertical = int(sc.get_v_scroll_bar().max_value * frac)


func _correr() -> void:
	Tutorial.ruta = "user://preferencias_captura_r16.json"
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
	for s in range(6600, 6620):
		rng.seed = s
		var x := Partida.crear(d, s, GeneradorPartido.construir_partido("Movimiento Cívico Austral", "MCA", "metropolitana", resp, d["ideologia"]))
		Bots.jugar_previa(x)
		for _s in range(int(d["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(x, "codicioso", rng)
			x.terminar_turno()
		if Bots.elegir(x, d, "codicioso", rng) and x.estado.etapa == "gobierno":
			m = x
			break
	for _i in range(30):
		Bots.jugar_turno(m, "humano", rng)
		m.terminar_turno()
	var st := m.mod.facc.estado()
	st["f"][0]["l"] = 31.0  # la doctrinaria, molesta: deja díscolos
	if (st["f"][2]["dem"] as Dictionary).is_empty():
		st["f"][2]["dem"] = {"t": "region", "desde": m.eventos.semana_abs(), "hasta": m.eventos.semana_abs() + 4}
	m.mod.facc._recalcular(st)
	m.mod.bc.estado()["cons"][0]["fin"] = m.eventos.semana_abs()
	m.mod.bc.estado()["exp"] = 1.2
	m.terminar_turno()
	m.ultimos_eventos = []
	main.motor = m
	main.mostrar_dia()
	await process_frame
	var dia: PantallaDia = main._pantalla
	await _limpiar(dia)
	dia._refrescar()
	var pf := PanelFacciones.crear(m, func(t: String) -> void: PanelGira.tras_gira(dia, t))
	dia._capa.add_child(pf)
	await _guardar("01_facciones")
	await _bajar(pf, 0.6)
	await _guardar("02_facciones_abajo")
	pf.queue_free()
	var pb := PanelBancoCentral.crear(m, func(t: String) -> void: PanelGira.tras_gira(dia, t))
	dia._capa.add_child(pb)
	await _guardar("03_banco_central")
	await _bajar(pb, 1.0)
	await _guardar("04_banco_central_decisiones")
	pb.queue_free()
	await process_frame
	print("captura: despacho")
	var dl := Despacho.abrir(dia)
	await process_frame
	dl.saltar()
	await _guardar("05_despacho")
	dl.cerrar()
	await _limpiar(dia)
	for a in Despacho.areas(m):
		if String(a["id"]) == "facciones":
			print("captura: hablar")
			var dh := Despacho.hablar(dia, a)
			await process_frame
			await _guardar("06_despacho_facciones")
			dh.saltar()
			await _guardar("07_despacho_facciones_opciones")
			dh.cerrar()
	await _limpiar(dia)
	print("captura: congreso")
	dia._abrir_panel("congreso")
	await process_frame
	while ArmadoPorPartes.ocupado():  # Congreso arma lo de abajo en los cuadros siguientes (FPS 29-dic-2026)
		await process_frame
	var bf := CachePanel.vigente(dia).find_child("BotonFacciones", true, false) as Control
	if bf != null:
		var sc: Node = bf.get_parent()
		while sc != null and not (sc is ScrollContainer):
			sc = sc.get_parent()
		if sc != null:
			await process_frame
			(sc as ScrollContainer).ensure_control_visible(bf)
	await _guardar("08_congreso_boton")
	quit(0)
