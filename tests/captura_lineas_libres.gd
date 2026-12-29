extends SceneTree
## Capturas de la construcción libre de líneas: cinco líneas ya hechas, la sexta trazada con toques en el mapa, su análisis y la aprobación.
## Uso: xvfb-run -a godot --path . --rendering-method gl_compatibility --resolution 390x844 -s tests/captura_lineas_libres.gd -- <carpeta> 390x844 <prefijo> [es|en][+ letra muy grande]
const ANTERIORES := [
	["metro", [[.93, .36], [.915, .41], [.90, .46], [.885, .51], [.875, .56], [.86, .61]]],
	["viaducto", [[.30, .93], [.33, .89], [.35, .85], [.37, .81], [.385, .77], [.395, .73], [.40, .69]]],
	["tranvia", [[.60, .30], [.63, .28], [.66, .265], [.69, .25], [.72, .235], [.75, .225]]],
	["buses", [[.13, .62], [.16, .60], [.19, .585], [.22, .57], [.25, .56], [.28, .55]]],
	["tren", [[.20, .74], [.255, .70], [.31, .655], [.365, .615], [.425, .575]]],
]
const SEXTA := [[.5113, .4255], [.467, .4255], [.436, .464], [.392, .464], [.347, .464], [.306, .485], [.266, .464]]
var _dir := "/tmp"
var _tam := Vector2i(390, 844)
var _pref := "x"
var _idioma := "es"


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: _dir = a[0]
	if a.size() > 1: _tam = Vector2i(int(a[1].split("x")[0]), int(a[1].split("x")[1]))
	if a.size() > 2: _pref = a[2]
	if a.size() > 3: _idioma = a[3]
	_correr.call_deferred()


func _guardar(n: String) -> void:
	for i in range(5): await process_frame
	await create_timer(0.35).timeout
	await process_frame
	if DisplayServer.get_name() != "headless":
		root.get_texture().get_image().save_png("%s/%s_%s.png" % [_dir, _pref, n])
	print("captura ", n)


static func puntos(lista: Array) -> PackedVector2Array:
	return AnalisisLinea.puntos_de(lista)


static func con_cinco(m: MotorTurno) -> void:
	## Cinco líneas propias: tres abiertas y dos en obras. Rellena caja y movimientos: es una muestra visual, no una partida.
	for k in range(ANTERIORES.size()):
		m.estado.pa_actual = 10
		m.estado.indicadores["fiscal"] = 90.0
		m.estado.indicadores["capital"] = 90.0
		var r := m.mod.lineas.aprobar({"modo": ANTERIORES[k][0], "est": puntos(ANTERIORES[k][1])})
		if not bool(r["ok"]):
			print("NO SE APROBÓ ", k, " ", r)
		elif k < 3:
			for ln in m.estado.lineas_jugador:
				ln["estado"] = "operativa"
			m.estado.obras_en_curso.pop_back()
	m.estado.pa_actual = 10
	m.estado.indicadores["fiscal"] = 70.0
	m.estado.indicadores["capital"] = 60.0


func _tocar(mapa: EditorLinea, p: Vector2) -> void:
	var pos := mapa._px(p)
	for abajo in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = abajo
		e.position = pos
		mapa._gui_input(e)


func _correr() -> void:
	Tutorial.marcar_visto()
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	Idioma.aplicar(_idioma.left(2))
	if _idioma.ends_with("+"):  # letra muy grande
		Ajustes.tamano_letra = 2
	var d: Dictionary = main.datos
	var resp: Array[Dictionary] = []
	for p in d["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Movimiento Cívico Austral", "MCA", "metropolitana", resp, d["ideologia"])
	var m := Partida.crear(d, 20260415, partido)
	m.estado.etapa = "gobierno"
	m.estado.turno_actual = 6
	m.estado.dia_actual = 36
	main.motor = m
	var horizontal := _tam.x > _tam.y
	Disposicion.escritorio = horizontal
	root.size = _tam
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND if horizontal else Window.CONTENT_SCALE_ASPECT_KEEP_WIDTH
	root.content_scale_size = Disposicion.base(Vector2i(1280, 720)) if horizontal else (_tam if _tam.x < 600 else _tam / 2)  # más de 600 px de ancho: un teléfono de doble densidad
	con_cinco(m)
	main.mostrar_dia()
	for i in range(6): await process_frame
	var dia: PantallaDia = main._pantalla
	for h in dia._capa.get_children():
		if h != dia._toast:
			h.queue_free()
	await process_frame
	dia._abrir_panel("comite")
	await _guardar("1_comite")
	dia._abrir_linea()
	for i in range(4): await process_frame
	var p: PantallaLinea = dia._capa.find_children("*", "PantallaLinea", true, false)[0]
	await _guardar("2_tipos")
	p.mesa.mano.elegir("metro")
	await _guardar("2_tipos_elegido")
	p._seguir()
	await _guardar("3_vacia")
	for k in range(SEXTA.size()):
		var t := Time.get_ticks_usec()
		_tocar(p.mapa, Vector2(SEXTA[k][0], SEXTA[k][1]))
		print("toque %.1f ms, estaciones %d" % [(Time.get_ticks_usec() - t) / 1000.0, p.mapa.est.size()])
		await process_frame
	print("veredicto ", p.veredicto.get("razon"), " nota ", p.estudio.get("nota"))
	await create_timer(1.6).timeout
	await _guardar("4_traza")
	if p.consejos.size() > 0:
		p.mesa.mano.elegir("c0")
		await _guardar("4_consejo")
		p.mesa.mano.elegir("proyecto")
	p._seguir()
	var k := 0
	while p.fase == "decide":
		k += 1
		await create_timer(0.5).timeout
		await _guardar("5_decision_%d" % k)
		p.mesa.mano.elegir(p.presenta.pasos[p.presenta.paso]["opciones"][1]["id"])
		await _guardar("5_decision_%d_elegida" % k)
		p._seguir()
	await create_timer(0.5).timeout
	await _guardar("6_carta")
	var h := p._hoja as HojaProyecto
	h._girar("reverso")
	await create_timer(0.5).timeout
	await _guardar("7_reverso")
	h._abrir_todo()
	await _guardar("7_todo")
	var sc: ScrollContainer = h.find_children("ScrollAnalisis", "ScrollContainer", true, false)[-1]
	for n in range(1, 3):
		sc.scroll_vertical = int(sc.size.y * 0.92) * n
		await _guardar("7_todo_%d" % n)
	h.cerrar_detalle()
	h._girar("nombres")
	await _guardar("7_nombres")
	(h.find_child("LetreroLinea", true, false) as LetreroLinea)._ir(3)
	await _guardar("7_nombres_estacion")
	h.cerrar_detalle()
	await create_timer(0.8).timeout
	p._aprobar()
	await create_timer(0.6).timeout
	await _guardar("8_timbre")
	await create_timer(1.0).timeout
	await _guardar("8_aprobada")
	dia._abrir_urbano()
	await _guardar("9_mapa_urbano")
	quit()
