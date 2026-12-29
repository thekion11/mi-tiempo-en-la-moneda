extends SceneTree
## Captura de la hoja de las facciones de tu partido en un gobierno de época (1938, Aguirre Cerda; revisión del 29-dic-2026): las tres alas
## genéricas, sin líder con nombre ni cara (FaccionesPartido.lider). No es una prueba: genera PNG.
## Uso: xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-method gl_compatibility --resolution 390x844 -s tests/captura_corrientes_epoca.gd -- /tmp/capturas [1280x720]

const GOBIERNO := "gob_aguirre_cerda_1938"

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


func _correr() -> void:
	Tutorial.ruta = "user://preferencias_captura_corrientes.json"
	Tutorial.marcar_visto()
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	Idioma.aplicar("es")
	var d: Dictionary = main.datos
	var resp: Array[Dictionary] = []
	for p in d["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", resp, d["ideologia"])
	partido["escenario"] = Epoca.a_escenario(d, Epoca.epoca_de(GOBIERNO), GOBIERNO)
	var m := Partida.crear(d, 13, partido)
	m.elegir_gabinete(m.estado.gabinete.duplicate())
	for _i in range(3):
		m.terminar_turno()
	var panel := PanelFacciones.crear(m, Callable())
	root.add_child(panel)
	for _i in range(4):
		await process_frame
	await create_timer(1.0).timeout
	root.get_texture().get_image().save_png("%s/facciones_1938_%dx%d.png" % [_dir, root.size.x, root.size.y])
	quit()
