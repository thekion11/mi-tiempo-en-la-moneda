extends SceneTree
## Captura de las candidaturas parlamentarias de la ronda 12 (R12-candidatos): plan recomendado, delegación, estimación por región y
## cabeza de lista en la fila, en vertical (390×844) y horizontal (1280×720). No es una prueba: genera PNG.
## Uso: xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-method gl_compatibility --resolution 390x844 -s tests/captura_candidatos.gd -- /tmp/capturas [1280x720]

var _dir: String = "/tmp"


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_dir = a[0]
	if a.size() > 1:
		var wh := a[1].split("x")
		DisplayServer.window_set_size(Vector2i(int(wh[0]), int(wh[1])))
		Disposicion.escritorio = int(wh[0]) > int(wh[1])  # formato horizontal de escritorio (§CF)
	DirAccess.make_dir_recursive_absolute(_dir)
	_correr.call_deferred()


func _guardar(nombre: String) -> void:
	for i in range(4):
		await process_frame
	await create_timer(2.5).timeout
	for t in root.find_children("*", "Toast", true, false):
		(t as Control).visible = false
	await process_frame
	root.get_texture().get_image().save_png("%s/%s_%dx%d.png" % [_dir, nombre, root.size.x, root.size.y])


func _ver(nombre_nodo: String) -> void:
	for i in range(3):
		await process_frame
	var n := root.find_child(nombre_nodo, true, false) as Control
	if n == null:
		return
	for sc in root.find_children("*", "ScrollContainer", true, false):
		var s := sc as ScrollContainer
		if s.is_ancestor_of(n) and s.is_visible_in_tree():
			s.scroll_vertical = int(n.global_position.y - s.global_position.y) + s.scroll_vertical - 8


func _correr() -> void:
	Tutorial.ruta = "user://preferencias_captura_cand.json"
	Tutorial.marcar_visto()
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	Idioma.aplicar("es")  # el dueño juega en castellano
	var d: Dictionary = main.datos
	var resp: Array[Dictionary] = []
	for p in d["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Movimiento Cívico Austral", "MCA", "metropolitana", resp, d["ideologia"])
	partido["previa"] = true
	var m := Partida.crear(d, 20260415, partido)
	m.mod.previa.inscribir("metropolitana", 27, 27)
	m.mod.previa.inscribir("valparaiso", 9, 9)
	m.mod.previa.inscribir("maule", 6, 7)
	m.mod.partido.actuar("figura", "metropolitana", "nacional")
	m.ultimos_eventos = []
	main.motor = m
	main.mostrar_dia()
	await process_frame
	var dia: PantallaDia = main._pantalla
	for h in dia._capa.get_children():
		if h is Control and h != dia._toast:
			h.queue_free()
	dia._refrescar()
	dia._abrir_panel("congreso")
	await _ver("PanelInscripcion")
	await _guardar("candidatos_1_cabecera")
	await _ver("Region_maule")
	await _guardar("candidatos_2_filas")
	m.mod.previa.listas("plan")
	dia._abrir_panel("congreso")
	await _ver("Regiones")
	await _guardar("candidatos_3_tras_plan")
	m.mod.previa.listas("delegar")
	dia._abrir_panel("congreso")
	await _ver("PanelInscripcion")
	await _guardar("candidatos_4_delegadas")
	print("captura_candidatos: listo en ", _dir)
	quit()
