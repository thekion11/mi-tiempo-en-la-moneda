extends SceneTree
## §R23: capturas de «Buscar otro cargo público» (hoja «¿Qué quieres ser ahora?» y la Carrera al volver de La Moneda).
## Uso: xvfb-run -a godot --path . --rendering-method gl_compatibility --resolution 390x844 -s tests/captura_otro_cargo.gd -- /tmp/capturas [en]
## (con --resolution 1280x720 usa el formato horizontal). Herramienta de revisión visual, no una prueba.
var _dir := "/tmp/r23/cap"


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_dir = args[0]
	DirAccess.make_dir_recursive_absolute(_dir)
	_correr.call_deferred()


func _g(n: String) -> void:
	for _i in range(4):
		await process_frame
	await create_timer(1.2).timeout
	root.get_texture().get_image().save_png("%s/%s.png" % [_dir, n])
	print("captura ", n)


func _correr() -> void:
	Tutorial.marcar_visto()
	if DisplayServer.window_get_size().x > DisplayServer.window_get_size().y:
		Disposicion.escritorio = true
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	Idioma.aplicar("en" if OS.get_cmdline_user_args().size() > 1 else "es")
	var datos: Dictionary = main.datos
	var p := GeneradorPartido.construir_partido_afiliado("existente", datos["coalicion"][0], "Partido Uno", "PU", "maule", [], datos["ideologia"], datos["leyes"]["afiliacion"])
	p["personaje"] = {"nombre": "Tomás Fuenzalida"}
	var m := AyudaV2.gobierno(datos, 7102)
	m.estado.partido = EstadoSimulacion.normalizar(p)
	m.mandato.finalizar("fin_mandato")
	main.motor = m
	main.mostrar_fin()
	await process_frame
	(main._pantalla.find_child("SeguirCarrera", true, false) as Button).pressed.emit()
	await _g("01_que_ser")
	(main._pantalla.find_child("Camino_cargo", true, false) as Button).pressed.emit()
	await _g("02_carrera")
	var pc: PantallaCarrera = main._pantalla
	pc._pestana = "historia"
	pc.redibujar()
	await _g("03_historia")
	FlujoCarrera.borrar(Ajustes.ranura)
	quit(0)
