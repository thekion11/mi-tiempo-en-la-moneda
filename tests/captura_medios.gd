extends SceneTree
## Capturas de los medios interactivos (pestaña Prensa: filtración, portadas por medio, nota abierta con réplica y avisaje, resultado,
## relación con los medios e historial). No es una prueba: genera PNG para revisarlos. Uso:
##   xvfb-run -a -s "-screen 0 1400x1000x24" godot --path . --rendering-method gl_compatibility --resolution 390x844 -s tests/captura_medios.gd -- /tmp/capturas [horizontal]

var _dir := "/tmp"
var _horizontal := false


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_dir = a[0]
	_horizontal = a.size() > 1 and a[1] == "horizontal"
	DirAccess.make_dir_recursive_absolute(_dir)
	_correr.call_deferred()


func _guardar(nombre: String, espera := 0.3) -> void:
	for i in range(4):
		await process_frame
	await create_timer(espera + Movimiento.ENFASIS + 0.5).timeout
	var n := ("h_" if _horizontal else "v_") + nombre
	root.get_texture().get_image().save_png("%s/%s.png" % [_dir, n])
	print("captura ", n, " ", root.get_texture().get_image().get_size())


func _gobierno(d: Dictionary) -> MotorTurno:
	## Juega con el bot hasta una semana de gobierno con una filtración abierta y un titular hostil.
	var resp: Array[Dictionary] = []
	for p in d["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Movimiento Cívico Austral", "MCA", "metropolitana", resp, d["ideologia"])
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	var m := Partida.crear(d, 33, partido)
	Bots.jugar_previa(m)
	for _s in range(int(d["leyes"]["hemiciclo"]["semanas_campana"])):
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	Bots.elegir(m, d, "codicioso", rng)
	var avisos := 0
	while m.estado.etapa == "gobierno" and m.estado.turno_actual < 120:
		Bots.jugar_turno(m, "codicioso", rng)
		if m.estado.turno_actual % 9 == 0 and avisos < 2 and bool(m.mod.medios.avisar("canal")["ok"]):
			avisos += 1
		m.terminar_turno()
		var f := m.mod.medios.filtracion()
		var hostil := m.mod.prensa.titulares(m.mod.prensa.ultima()).any(func(t: Dictionary) -> bool: return String(t["tono"]) == "hostil")
		if not f.is_empty() and String(f["r"]) == "" and hostil and m.estado.turno_actual > 20:
			break
	m.estado.pa_actual = maxi(m.estado.pa_actual, 4)
	m.ultimos_eventos = []
	return m


func _scroll(nodo: Node, y: int) -> void:
	for sc in nodo.find_children("*", "ScrollContainer", true, false):
		if (sc as ScrollContainer).find_child("PanelPrensa", true, false) != null:
			(sc as ScrollContainer).scroll_vertical = y


func _correr() -> void:
	Tutorial.ruta = "user://preferencias_captura_medios.json"
	Tutorial.marcar_visto()
	Tutorial.marcar_visto("ayuda_gobierno")
	if _horizontal:
		Disposicion.escritorio = true
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var m := _gobierno(main.datos)
	print("semana ", m.estado.turno_actual, " filtracion ", m.mod.medios.filtracion())
	main.motor = m
	main.mostrar_dia()
	await process_frame
	var dia: PantallaDia = main._pantalla
	PanelPrensa.pestana_inicial = 1
	Despacho.ir_nacion(dia, 2)
	await _guardar("01_prensa_filtracion", 0.6)
	_scroll(dia, 700)
	await _guardar("02_portadas", 0.4)
	var hostil := ""
	for t in m.mod.prensa.titulares(m.mod.prensa.ultima()):
		if String(t["tono"]) == "hostil" and hostil == "":
			hostil = String(t["medio"])
	var ab := dia.find_child("AbrirNota_" + hostil, true, false) as Button
	if ab != null:
		ab.pressed.emit()
		await process_frame
		var nota := dia.find_child("Nota_" + hostil, true, false) as Control
		for sc in dia.find_children("*", "ScrollContainer", true, false):
			if nota != null and (sc as ScrollContainer).is_ancestor_of(nota):
				(sc as ScrollContainer).ensure_control_visible(nota)
		await _guardar("03_nota_abierta", 0.4)
		var br := dia.find_child("Replica_" + hostil, true, false) as Button
		if br != null and not br.disabled:
			br.pressed.emit()
			await process_frame
			_scroll(dia, 0)
			await _guardar("04_resultado_replica", 0.2)
	var bf := dia.find_child("Filtracion_explicar", true, false) as Button
	if bf != null and not bf.disabled:
		bf.pressed.emit()
		await process_frame
		_scroll(dia, 0)
		await _guardar("05_filtracion_explicada", 0.2)
	_scroll(dia, 100000)
	await _guardar("06_relaciones_historial", 0.4)
	quit()
