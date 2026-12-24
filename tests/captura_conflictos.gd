extends SceneTree
## Captura de los conflictos (ronda 14): la movilización de un gremio por una ley (escalera de fases, dirigente, costo semanal y las cinco
## cartas, con la mesa de negociación), el aviso de una mesa que fracasa y un caso de corrupción (portada del medio y las dos caras), en
## vertical (390×844) y horizontal (1280×720). No es una prueba: genera PNG.
## Uso: xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-method gl_compatibility --resolution 390x844 -s tests/captura_conflictos.gd -- /tmp/capturas [1280x720]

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


func _abajo(hoja: Control) -> void:
	for sc in hoja.find_children("*", "ScrollContainer", true, false):
		var s := sc as ScrollContainer
		s.scroll_vertical = int(s.get_v_scroll_bar().max_value)


func _sec(m: MotorTurno, sec: String, cambios: Dictionary) -> void:
	m.catalogo_leyes = m.catalogo_leyes.duplicate()
	var c: Dictionary = (m.catalogo_leyes[sec] as Dictionary).duplicate(true)
	for ruta in cambios:
		var partes := String(ruta).split("/")
		var d: Dictionary = c
		for i in range(partes.size() - 1):
			d = d[partes[i]]
		d[partes[partes.size() - 1]] = cambios[ruta]
	m.catalogo_leyes[sec] = c


func _evento(m: MotorTurno, prefijo: String) -> Dictionary:
	for e in m.ultimos_eventos:
		if String(e.get("id", "")).begins_with(prefijo):
			return e
	return {}


func _mostrar(main: Node, m: MotorTurno, ev: Dictionary, nombre: String) -> void:
	var guardados := m.ultimos_eventos
	m.ultimos_eventos = []
	main.motor = m
	main.mostrar_dia()
	await process_frame
	var dia: PantallaDia = main._pantalla
	for h in dia._capa.get_children():
		if h is Control and h != dia._toast:
			h.queue_free()
	var hoja := OverlaysDia.evento(ev, func() -> void: pass, m.catalogo_leyes["congreso"]["nombres"], 40, func(_i: int) -> void: pass)
	dia._capa.add_child(hoja)
	await _guardar(nombre + "_1")
	if ev.has("opciones"):
		_abajo(hoja)
		await _guardar(nombre + "_2_cartas")
	hoja.queue_free()
	m.ultimos_eventos = guardados


func _correr() -> void:
	Tutorial.ruta = "user://preferencias_captura_conf.json"
	Tutorial.marcar_visto()
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	Idioma.aplicar("es")
	var d: Dictionary = main.datos
	# movilización de los portuarios por la ley de cabotaje (paro, tras un bono pagado antes)
	var m := AyudaV2.gobierno(d, 20261222)
	_sec(m, "casos_corrupcion", {"prob_semanal/tope": 0.0})
	while m.estado.turno_actual < 6:
		m.terminar_turno()
	_sec(m, "movilizaciones", {"prob/aprobada": 1.0, "prob/tope": 1.0, "opciones/negociar/acuerdo/min": 0.0, "opciones/negociar/acuerdo/max": 0.0})
	m.estado.registrar_accion("votacion", {"carta": "cur_economia_cabotaje", "aprobada": true})
	m.terminar_turno()
	await _mostrar(main, m, _evento(m, "mov_"), "conflictos_movilizacion")
	m.mod.movil._st()["bonos"] = 1
	m.eventos.decidir(String(m.mod.movil.activa()["id"]), Movilizaciones.OPCIONES.find("negociar"))
	for i in range(int(m.catalogo_leyes["movilizaciones"]["opciones"]["negociar"]["semanas"])):
		m.terminar_turno()
	await _mostrar(main, m, _evento(m, "mov_fin_mesa_fracasa"), "conflictos_mesa_fracasa")
	await _mostrar(main, m, _evento(m, "mov_%d_1" % m.eventos.semana_abs()), "conflictos_paro")
	# caso de corrupción tras un escándalo
	var c := AyudaV2.gobierno(d, 20261223)
	_sec(c, "casos_corrupcion", {"prob_desde_escandalo": 1.0, "prob_semanal/tope": 0.0})
	while c.estado.turno_actual < 8:
		c.terminar_turno()
	for id in c.estado.gabinete:
		if c.mod.casos.puede_caer(id):
			c.estado.registrar_accion("escandalo_ministro", {"ministro": id})
			break
	c.terminar_turno()
	await _mostrar(main, c, _evento(c, "caso_"), "conflictos_caso")
	quit()
