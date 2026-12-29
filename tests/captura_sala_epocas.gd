extends SceneTree
## Captura de la sala de crisis por época: el terremoto de 1647 en el gobierno de Valdivia (personas del Cabildo) y el terremoto en 1990
## con la directora de la ONEMI. No es una prueba: genera PNG.
## Uso: xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-method gl_compatibility --resolution 390x844 -s tests/captura_sala_epocas.gd -- /tmp/capturas [1280x720]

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
	print("captura ", nombre)


func _dlg(dia: PantallaDia) -> DialogoPersonaje:
	var res: DialogoPersonaje = null
	for h in dia._capa.get_children():
		if h is DialogoPersonaje and not h.is_queued_for_deletion():
			res = h
	return res


func _sala(main: Node, gob: String, tipo: String, nombre: String) -> void:
	var d: Dictionary = main.datos
	var resp: Array[Dictionary] = []
	for p in d["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Movimiento Cívico Austral", "MCA", "metropolitana", resp, d["ideologia"])
	partido["previa"] = true
	partido["semana_partido"] = true
	partido["escenario"] = Epoca.a_escenario(d, Epoca.epoca_de(gob), gob)
	var m := Partida.crear(d, 7, partido)
	m.elegir_gabinete(m.estado.gabinete.duplicate())
	for _i in range(3):
		m.terminar_turno()
	m.ultimos_eventos = []
	main.motor = m
	main.mostrar_dia()
	await process_frame
	var dia: PantallaDia = main._pantalla
	m.mod.sala.forzar(tipo)
	SalaCrisisUI.abrir(dia, func() -> void: pass)
	await _guardar(nombre + "_h1")
	var dl := _dlg(dia)
	if dl != null and not dl.con_opciones():
		dl.saltar()
	await _guardar(nombre + "_h1_opciones")
	dl = _dlg(dia)
	if dl != null and dl.con_opciones():
		dl.elegir(0)
	for _i in range(3):
		await process_frame
	await _guardar(nombre + "_h6")


func _correr() -> void:
	Tutorial.ruta = "user://preferencias_captura_sala.json"
	Tutorial.marcar_visto()
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	Idioma.aplicar("es")
	await _sala(main, "gob_valdivia_1541", "terremoto_colonial", "sala_1647")
	await _sala(main, "gob_aylwin_1990", "terremoto", "sala_1990_onemi")
	Idioma.aplicar("en")
	await _sala(main, "gob_prieto_1831", "terremoto_siglo_xix", "sala_1835_en")
	main.queue_free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.ruta))
	quit(0)
