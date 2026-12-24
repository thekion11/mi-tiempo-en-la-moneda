extends SceneTree
## Captura de la ronda 13 (discursos): Cuenta Pública con anuncios y punto de prensa con preguntas, en vertical (390×844) y horizontal
## (1280×720). No es una prueba: genera PNG.
## Uso: xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-method gl_compatibility --resolution 390x844 -s tests/captura_discursos.gd -- /tmp/capturas [1280x720]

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


func _dlg(dia: PantallaDia) -> DialogoPersonaje:
	var res: DialogoPersonaje = null
	for h in dia._capa.get_children():
		if h is DialogoPersonaje and not h.is_queued_for_deletion():
			res = h
	return res


func _opciones(dia: PantallaDia) -> void:
	var d := _dlg(dia)
	if d != null and not d.con_opciones():
		d.saltar()
	await process_frame


func _elegir(dia: PantallaDia, k: int) -> void:
	await _opciones(dia)
	var d := _dlg(dia)
	if d != null and d.opciones.size() > k:
		d.elegir(k)
	for i in range(3):
		await process_frame


func _linea(dia: PantallaDia, n: int) -> void:
	## Avanza hasta la línea n de la charla abierta, entera.
	var d := _dlg(dia)
	if d == null:
		return
	var vueltas := 0
	while d.linea_actual() < mini(n, d._lineas.size() - 1) and vueltas < 50:
		vueltas += 1
		d.tocar()
		if d.escribiendo():
			d.tocar()
	if d.escribiendo():
		d.tocar()


func _a_la_cuenta(d: Dictionary, partido: Dictionary, semilla: int) -> MotorTurno:
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	var m := Partida.crear(d, semilla, partido)
	Bots.jugar_previa(m)
	for _s in range(int(d["leyes"]["hemiciclo"]["semanas_campana"])):
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	if not Bots.elegir(m, d, "codicioso", rng):
		m.cerrar()
		return null
	var presento := false
	for _s in range(30):
		if m.mod.cuenta.disponible():
			return m
		if not presento and m.estado.turno_actual >= 4:
			for pr in m.estado.promesas_pendientes():
				m.estado.pa_actual = maxi(m.estado.pa_actual, 10)
				if bool(m.agenda.presentar(String(pr["carta_id"]), "simple")["ok"]):
					presento = true
					break
		Bots.jugar_turno(m, "humano", rng)
		m.terminar_turno()
	m.cerrar()
	return null


func _correr() -> void:
	Tutorial.ruta = "user://preferencias_captura_disc.json"
	Tutorial.marcar_visto()
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	Idioma.aplicar("es")
	var d: Dictionary = main.datos
	var resp: Array[Dictionary] = []
	for p in d["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Movimiento Cívico Austral", "MCA", "metropolitana", resp, d["ideologia"])
	var m: MotorTurno = null
	for semilla in [41, 42, 43, 44, 45]:  # la primera partida que gana la elección y llega a la Cuenta Pública
		m = _a_la_cuenta(d, partido, semilla)
		if m != null:
			break
		print("captura_discursos: la semilla %d no llega a la Cuenta Pública" % semilla)
	if m == null:
		quit(1)
		return
	var aviso := {}
	for ev in m.ultimos_eventos:
		if ev.has("cadena"):
			aviso = ev
	m.ultimos_eventos = []
	main.motor = m
	main.mostrar_dia()
	await process_frame
	var dia: PantallaDia = main._pantalla
	for h in dia._capa.get_children():
		if h is Control and h != dia._toast:
			h.queue_free()
	dia._refrescar()
	await process_frame
	# Cuenta Pública: aviso, anuncios, tono, discurso y resumen.
	if aviso.is_empty():
		aviso = {"id": "x", "titulo": "La Cuenta Pública va en cadena nacional", "descripcion": "Tu discurso del 1 de junio se transmite completo.", "cadena": {}}
	CadenaDebateUI.aviso(dia, aviso, func() -> void: pass)
	await _opciones(dia)
	await _guardar("discursos_1_aviso_cuenta")
	await _elegir(dia, 0)
	await _opciones(dia)
	await _guardar("discursos_2_anuncios")
	var ops := m.mod.cuenta.opciones()
	var k := 0
	for i in range(ops.size()):
		if String(ops[i]["tipo"]) == "ley":
			k = i
	await _elegir(dia, k)
	await _opciones(dia)
	await _guardar("discursos_3_segundo_anuncio")
	var medida := 1
	var ops2: Array = _dlg(dia).opciones
	for i in range(ops2.size()):
		if String(ops2[i]["texto"]).begins_with("Medida: Bono"):
			medida = i
	await _elegir(dia, medida)
	await _elegir(dia, 0)  # terminar los anuncios
	await _opciones(dia)
	await _guardar("discursos_4_tono")
	await _elegir(dia, 2)  # técnico
	await _opciones(dia)
	await _guardar("discursos_5_cierre")
	await _elegir(dia, 1)  # acuerdo nacional
	await _linea(dia, 1)
	await _guardar("discursos_6_discurso")
	var dl := _dlg(dia)
	if dl != null:
		await _linea(dia, dl._lineas.size() - 1)
	await _guardar("discursos_7_resumen")
	if _dlg(dia) != null:
		_dlg(dia).cerrar()
	await process_frame
	# Punto de prensa: Despacho, intro, pregunta, reacción y cierre.
	m.estado.pa_actual = maxi(m.estado.pa_actual, 4)
	m.terminar_turno()
	m.ultimos_eventos = []
	main.mostrar_dia()
	await process_frame
	dia = main._pantalla
	for h in dia._capa.get_children():
		if h is Control and h != dia._toast:
			h.queue_free()
	m.estado.pa_actual = maxi(m.estado.pa_actual, 4)
	dia._refrescar()
	Despacho.hablar(dia, Despacho.areas(m).filter(func(a: Dictionary) -> bool: return String(a["id"]) == "cadena")[0])
	await _opciones(dia)
	await _guardar("discursos_8_despacho")
	var kp := 0
	var ops_d: Array = _dlg(dia).opciones
	for i in range(ops_d.size()):
		if String(ops_d[i]["texto"]) == "Punto de prensa":
			kp = i
	await _elegir(dia, kp)
	await _opciones(dia)
	await _guardar("discursos_9_punto_intro")
	await _elegir(dia, 0)
	await _opciones(dia)
	await _guardar("discursos_10_pregunta")
	await _elegir(dia, 2)  # una frase para el titular
	await _linea(dia, 1)
	await _guardar("discursos_11_reaccion")
	while m.mod.punto.pendiente() >= 0:
		await _elegir(dia, 0)
		await _elegir(dia, 0)
	await _elegir(dia, 0)
	await _linea(dia, 0)
	await _guardar("discursos_12_cierre_punto")
	if _dlg(dia) != null:
		_dlg(dia).cerrar()
	await process_frame
	# Ronda 14: lo anunciado se cobra. Un anuncio vence incumplido, el asistente lo cuenta, la vocera avisa en la sala de prensa y la Cuenta
	# siguiente lo recuerda (aquí se abre directo, sin esperar al año siguiente).
	var abiertos := m.mod.cuenta.compromisos(true)
	if not abiertos.is_empty():
		abiertos[0]["vence"] = m.eventos.semana_abs() - 1
		m.mod.cuenta.amanecer()
	if abiertos.size() > 1:
		abiertos[1]["vence"] = m.eventos.semana_abs() + 4
	AsistenteSemana.abrir(dia)
	await _linea(dia, 1)
	await _guardar("discursos_13_asistente_incumplido")
	if _dlg(dia) != null:
		_dlg(dia).cerrar()
	await process_frame
	m.estado.extra["punto"]["ult"] = -1000
	m.estado.extra["punto"]["cur"] = {}
	m.estado.pa_actual = maxi(m.estado.pa_actual, 4)
	DiscursosUI.punto(dia, func() -> void: pass)
	await _linea(dia, 1)
	await _opciones(dia)
	await _guardar("discursos_14_punto_riesgo")
	await _elegir(dia, 0)
	await _opciones(dia)
	await _guardar("discursos_15_pregunta_pendiente")
	if _dlg(dia) != null:
		_dlg(dia).cerrar()
	await process_frame
	DiscursosUI.cuenta(dia, func() -> void: pass)
	await _linea(dia, 1)
	await _guardar("discursos_16_rendicion")
	quit()
