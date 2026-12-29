extends SceneTree
## Captura del repaso del 28-dic-2026 (cargo regional por época): ficha de la Araucanía en una partida de 1541 (corregidor, sin
## personajes de hoy) y en una de hoy (gobernador, delegado y alcaldes), arriba y desplazada hasta la sección de voces. No es una prueba.
## Uso: xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-method gl_compatibility --resolution 390x844 -s tests/captura_cargo_regional.gd -- /tmp/capturas [1280x720]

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


func _motor(datos: Dictionary, gob: String) -> MotorTurno:
	var respuestas: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		respuestas.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "araucania", respuestas, datos["ideologia"])
	if gob != "":
		partido["previa"] = true
		partido["semana_partido"] = true
		partido["escenario"] = Epoca.a_escenario(datos, Epoca.epoca_de(gob), gob)
	var m := Partida.crear(datos, 3, partido)
	if gob != "":
		m.elegir_gabinete(m.estado.gabinete.duplicate())
	return m


func _correr() -> void:
	Tutorial.ruta = "user://preferencias_captura_cargo.json"
	Tutorial.marcar_visto()
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	Idioma.aplicar("es")
	for caso in [["1541", "gob_valdivia_1541"], ["hoy", ""]]:
		var m := _motor(main.datos, String(caso[1]))
		m.ultimos_eventos = []
		main.motor = m
		main.mostrar_dia()
		await process_frame
		var dia: Control = main._pantalla
		var f := FichaRegion.crear(m, "araucania")
		dia.add_child(f)
		await process_frame
		await _guardar("cargo_regional_%s_arriba" % caso[0])
		var sc := f.find_child("Desplazable", true, false) as ScrollContainer
		var voz := f.find_child("VozRegion", true, false) as Control
		if sc != null and voz != null:
			sc.scroll_vertical = maxi(0, int(voz.global_position.y - sc.global_position.y) + sc.scroll_vertical - 10)
		await _guardar("cargo_regional_%s_voces" % caso[0])
		f.queue_free()
		await process_frame
	quit()
