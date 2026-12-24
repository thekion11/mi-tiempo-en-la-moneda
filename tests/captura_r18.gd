extends SceneTree
## Captura de la ronda 18 (La Moneda de noche): pantalla del día con la pastilla «Noche», una escena con un ministro que duda, la respuesta
## con lo que cambió, una escena con la familia, otra con el jefe de gabinete y su información, la hoja «Tu gente» con el diario de las
## noches y el Despacho con su área, en vertical (390×844) y horizontal (1280×720). No es una prueba: genera PNG.
## Uso: xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-method gl_compatibility --resolution 390x844 -s tests/captura_r18.gd -- /tmp/capturas [1280x720] [en]

var _dir: String = "/tmp"
var _idioma := "es"


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_dir = a[0]
	if a.size() > 1:
		var wh := a[1].split("x")
		DisplayServer.window_set_size(Vector2i(int(wh[0]), int(wh[1])))
		Disposicion.escritorio = int(wh[0]) > int(wh[1])
	if a.size() > 2:
		_idioma = a[2]
	DirAccess.make_dir_recursive_absolute(_dir)
	_correr.call_deferred()


func _guardar(nombre: String) -> void:
	for i in range(4):
		await process_frame
	await create_timer(1.0).timeout
	for t in root.find_children("*", "Toast", true, false):
		(t as Control).visible = false
	await process_frame
	root.get_texture().get_image().save_png("%s/%s_%s_%dx%d.png" % [_dir, nombre, _idioma, root.size.x, root.size.y])


func _limpiar(dia: PantallaDia) -> void:
	for h in dia._capa.get_children():
		if h is Control and h != dia._toast:
			h.queue_free()
	await process_frame


func _poner(m: MotorTurno, esc: String, pj: String) -> void:
	var n := m.mod.noche
	var st := n._st()
	var sem := m.eventos.semana_abs()
	st["ult"] = sem
	st["resp"] = -1
	n._cache = {"k": "%d:%d" % [int(st["ciclo"]), sem], "of": {"sem": sem, "esc": esc, "pj": pj}}


func _hoja(dia: PantallaDia, m: MotorTurno) -> PanelNoche:
	var p := PanelNoche.crear(m, func(t: String) -> void: PanelGira.tras_gira(dia, t))
	dia._capa.add_child(p)
	return p


func _correr() -> void:
	Tutorial.ruta = "user://preferencias_captura_r18.json"
	Tutorial.marcar_visto()
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	Idioma.aplicar(_idioma)
	var d: Dictionary = main.datos
	var resp: Array[Dictionary] = []
	for p in d["ideologia"]["preguntas"]:
		resp.append(p["opciones"][0])
	var rng := RandomNumberGenerator.new()
	var m: MotorTurno = null
	for s in range(8800, 8820):
		rng.seed = s
		var x := Partida.crear(d, s, GeneradorPartido.construir_partido("Movimiento Cívico Austral", "MCA", "metropolitana", resp, d["ideologia"]))
		Bots.jugar_previa(x)
		for _s in range(int(d["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(x, "humano", rng)
			x.terminar_turno()
		if Bots.elegir(x, d, "humano", rng) and x.estado.etapa == "gobierno":
			m = x
			break
	var n := m.mod.noche
	var hechas := 0
	while m.estado.turno_actual < 30:  # unas noches respondidas para que el diario tenga historia
		var of := n.oferta()
		if not of.is_empty():
			n.elegir(hechas % (n.escena(String(of["esc"]))["op"] as Array).size())
			hechas += 1
		Bots.jugar_turno(m, "humano", rng)
		m.terminar_turno()
	main.motor = m
	main.mostrar_dia()
	await process_frame
	var dia: PantallaDia = main._pantalla
	await _limpiar(dia)
	var dudoso := ""
	var lmin := 101.0
	for id in m.estado.gabinete:
		var l := float(m.mod.profundidad.estado_de(id)["lealtad"])
		if l < lmin:
			lmin = l
			dudoso = id
	_poner(m, "m_renuncia", dudoso)
	dia._refrescar()
	dia.accion_hecha.emit()
	print("captura: dia con pastilla")
	await _guardar("01_dia_pastilla_noche")
	print("captura: escena ministro")
	var p := _hoja(dia, m)
	await _guardar("02_escena_ministro")
	(p.find_child("Opcion_0", true, false) as Button).pressed.emit()
	await process_frame
	print("captura: respuesta")
	await _guardar("03_respuesta_ministro")
	await _limpiar(dia)
	_poner(m, "f_cena_fria", "pareja")
	_hoja(dia, m)
	print("captura: familia")
	await _guardar("04_escena_familia")
	await _limpiar(dia)
	_poner(m, "a_lista", "asesor")
	p = _hoja(dia, m)
	await process_frame
	(p.find_child("Opcion_0", true, false) as Button).pressed.emit()
	await process_frame
	print("captura: jefe de gabinete con información")
	await _guardar("05_asesor_informacion")
	var sc := p.find_child("Scroll", true, false) as ScrollContainer
	sc.scroll_vertical = 100000
	print("captura: tu gente")
	await _guardar("06_tu_gente")
	await _limpiar(dia)
	_poner(m, "f_hijo_acto", "hijo")
	_hoja(dia, m)
	await _guardar("07_escena_hijo")
	await _limpiar(dia)
	print("captura: despacho")
	Despacho.abrir(dia)
	await _guardar("08_despacho")
	quit(0)
