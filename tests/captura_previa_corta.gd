extends SceneTree
## Captura de la etapa previa corta antes de una campaña que no es la primera (PreviaCiclos, 27-dic-2026): día y panel de candidaturas.
## No es una prueba: genera PNG a partir de un guardado hecho en la etapa previa corta.
## Uso: xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-method gl_compatibility --resolution 390x844 -s tests/captura_previa_corta.gd -- <guardado.json> /tmp/capturas [1280x720] [en]

var _dir: String = "/tmp"
var _guardado: String = ""
var _idioma := "es"


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	_guardado = a[0]
	if a.size() > 1:
		_dir = a[1]
	if a.size() > 2:
		var wh := a[2].split("x")
		DisplayServer.window_set_size(Vector2i(int(wh[0]), int(wh[1])))
		Disposicion.escritorio = int(wh[0]) > int(wh[1])
	if a.size() > 3:
		_idioma = a[3]
	DirAccess.make_dir_recursive_absolute(_dir)
	_correr.call_deferred()


func _guardar(nombre: String) -> void:
	for i in range(4):
		await process_frame
	await create_timer(3.0).timeout
	for t in root.find_children("*", "Toast", true, false):
		(t as Control).visible = false
	await process_frame
	root.get_texture().get_image().save_png("%s/%s_%s_%dx%d.png" % [_dir, nombre, _idioma, root.size.x, root.size.y])


func _correr() -> void:
	Tutorial.ruta = "user://preferencias_captura_previa_corta.json"
	Tutorial.marcar_visto()
	Idioma.aplicar(_idioma)
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	Idioma.aplicar(_idioma)
	var d: Dictionary = main.datos
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_guardado))
	var m := Partida.cargar(d, g)
	m.ultimos_eventos = []
	main.motor = m
	main.mostrar_dia()
	await process_frame
	var dia: PantallaDia = main._pantalla
	for h in dia._capa.get_children():
		if h is Control and h != dia._toast:
			h.queue_free()
	dia._refrescar()
	await _guardar("previa_corta_dia")
	dia._abrir_panel("congreso")
	await _guardar("previa_corta_panel")
	print("captura_previa_corta: listo en ", _dir)
	quit()
