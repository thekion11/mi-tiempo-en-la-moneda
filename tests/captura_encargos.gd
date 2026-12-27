extends SceneTree
## Capturas de los encargos propios de los ministros (Gestión › Encargos, 26-dic-2026) y del aviso en la hoja de delegar, en español
## y en inglés. No es una prueba: genera PNG.
## Uso: xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-method gl_compatibility --resolution 390x844 -s tests/captura_encargos.gd -- /tmp/capturas [1280x720]

var _dir: String = "/tmp"
var _lengua: String = "es"


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_dir = a[0]
	if a.size() > 2:
		_lengua = a[2]  # «en»: la partida entera en inglés (los datos se traducen al cargarlos)
	if a.size() > 1 and a[1] != "-":
		var wh := a[1].split("x")
		DisplayServer.window_set_size(Vector2i(int(wh[0]), int(wh[1])))
		Disposicion.escritorio = int(wh[0]) > int(wh[1])
	DirAccess.make_dir_recursive_absolute(_dir)
	_correr.call_deferred()


func _guardar(nombre: String) -> void:
	for i in range(4):
		await process_frame
	await create_timer(1.2).timeout
	for t in root.find_children("*", "Toast", true, false):
		(t as Control).visible = false
	await process_frame
	root.get_texture().get_image().save_png("%s/%s_%dx%d.png" % [_dir, nombre, root.size.x, root.size.y])


func _ver(nodo: Control) -> void:
	var sc: Node = nodo.get_parent()
	while sc != null and not (sc is ScrollContainer):
		sc = sc.get_parent()
	if sc != null:
		await process_frame
		await process_frame
		(sc as ScrollContainer).ensure_control_visible(nodo)


func _limpiar(dia: PantallaDia) -> void:
	for h in dia._capa.get_children():
		if h is Control and h != dia._toast:
			h.queue_free()
	await process_frame


func _correr() -> void:
	Tutorial.ruta = "user://preferencias_captura_encargos.json"
	Tutorial.marcar_visto()
	Idioma.aplicar(_lengua)
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	Idioma.aplicar(_lengua)
	var d: Dictionary = main.datos
	var resp: Array[Dictionary] = []
	for p in d["ideologia"]["preguntas"]:
		resp.append(p["opciones"][0])
	var rng := RandomNumberGenerator.new()
	var m: MotorTurno = null
	for s in range(7700, 7720):
		rng.seed = s
		var x := Partida.crear(d, s, GeneradorPartido.construir_partido("Movimiento Cívico Austral", "MCA", "metropolitana", resp, d["ideologia"]))
		Bots.jugar_previa(x)
		for _s in range(int(d["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(x, "codicioso", rng)
			x.terminar_turno()
		if Bots.elegir(x, d, "codicioso", rng) and x.estado.etapa == "gobierno":
			m = x
			break
	for _i in range(3):
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	var listos := m.mod.encargos.disponibles()
	if listos.size() > 3:  # dos encargos hechos esta semana: la hoja muestra la espera y el cupo usado
		m.mod.encargos.encargar(listos[2])
		m.mod.encargos.encargar(listos[3])
	m.ultimos_eventos = []
	main.motor = m
	main.mostrar_dia()
	await process_frame
	var dia: PantallaDia = main._pantalla
	await _limpiar(dia)
	dia._refrescar()
	PanelGestion.pestana = "encargos"
	dia._abrir_panel("gabinete")
	await _guardar("encargos_01_lista_" + _lengua)
	var lista := dia.find_child("PanelEncargos", true, false) as Control
	var sc := lista.get_parent() as ScrollContainer if lista != null else null
	if sc != null:
		sc.scroll_vertical = 100000  # al final: los que ya hicieron su encargo, con la espera
	await _guardar("encargos_02_abajo_" + _lengua)
	quit()
