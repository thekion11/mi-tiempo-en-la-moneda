extends SceneTree
## Capturas del apartado «Indicadores» (docs/INDICES_SOCIALES.md): fila de Gestión, balance del gobierno, secciones y ficha de un índice,
## tras 60 semanas de un bot experto. Herramienta de revisión visual, no una prueba. Uso:
##   xvfb-run -a godot --path . --rendering-method gl_compatibility --resolution 390x844 -s tests/captura_indicadores.gd -- /tmp/capturas v
##   (quinto argumento opcional: idioma, «es» o «en»)
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-method gl_compatibility --resolution 1280x720 -s tests/captura_indicadores.gd -- /tmp/capturas h 1280 720

var _dir := "/tmp"
var _pre := "v"


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_dir = a[0]
	if a.size() > 1:
		_pre = a[1]
	if a.size() > 3:
		root.size = Vector2i(int(a[2]), int(a[3]))
	if a.size() > 4:
		Idioma.aplicar(a[4])
	_correr.call_deferred()


func _guardar(nombre: String) -> void:
	for i in range(4):
		await process_frame
	await create_timer(Movimiento.ENFASIS + 0.8).timeout
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [_dir, _pre, nombre])
	print("captura ", nombre, " ", root.get_texture().get_image().get_size())


func _correr() -> void:
	Disposicion.escritorio = _pre == "h"
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var d: Dictionary = main.datos
	var resp: Array[Dictionary] = []
	for p in d["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var m := Partida.crear(d, 31, GeneradorPartido.construir_partido("Movimiento Cívico Austral", "MCA", "metropolitana", resp, d["ideologia"]))
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	Bots.jugar_previa(m)
	for _s in range(int(d["leyes"]["hemiciclo"]["semanas_campana"])):
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	if not Bots.elegir(m, d, "codicioso", rng):
		print("el bot perdió la elección")
		quit(1)
		return
	for _s in range(60):
		Bots.jugar_turno(m, "experto", rng)
		m.terminar_turno()
	m.ultimos_eventos = []
	main.motor = m
	main.mostrar_dia()
	await process_frame
	var dia: Node = main._pantalla
	dia._abrir_panel("gabinete")
	await _guardar("1_gestion")
	(dia.find_child("Hoja_indicadores", true, false) as Button).pressed.emit()
	await _guardar("2_indicadores")
	var sc := dia.find_child("ListaIndicadores", true, false) as ScrollContainer
	for sec in ["sociales", "seguridad"]:
		var t := dia.find_child("Seccion_" + sec, true, false) as Control
		if sc != null and t != null:
			sc.scroll_vertical = int(t.get_global_rect().position.y - sc.get_global_rect().position.y) + sc.scroll_vertical
		await _guardar("3_" + sec)
	var f := dia.find_child("Fila_pobreza_multi", true, false)
	(f.get_node("Ver") as Button).pressed.emit()
	await _guardar("4_ficha")
	quit(0)
