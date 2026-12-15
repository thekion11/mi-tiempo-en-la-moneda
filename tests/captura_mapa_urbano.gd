extends SceneTree
## Capturas del mapa urbano (Metro) al abrirlo, con zoom ×1,5 y ×3 y con la nota de obras desplegada, y tiempo de apertura.
## Uso: xvfb-run -a godot --path . --rendering-method gl_compatibility --resolution 390x844 -s tests/captura_mapa_urbano.gd -- <carpeta> 390x844 <prefijo>
var _dir := "/tmp"
var _tam := Vector2i(390, 844)
var _pref := "x"

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: _dir = a[0]
	if a.size() > 1:
		var p := a[1].split("x")
		_tam = Vector2i(int(p[0]), int(p[1]))
	if a.size() > 2: _pref = a[2]
	_correr.call_deferred()

func _guardar(n: String) -> void:
	for i in range(4): await process_frame
	await create_timer(0.4).timeout
	await process_frame
	if DisplayServer.get_name() != "headless":
		root.get_texture().get_image().save_png("%s/%s_%s.png" % [_dir, _pref, n])
	print("captura ", n)

func _correr() -> void:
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
	var m := Partida.crear(d, 20260415, partido)
	m.estado.etapa = "gobierno"
	m.estado.turno_actual = 6
	m.estado.dia_actual = 36
	main.motor = m
	var horizontal := _tam.x > _tam.y
	Disposicion.escritorio = horizontal
	root.size = _tam
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND if horizontal else Window.CONTENT_SCALE_ASPECT_KEEP_WIDTH
	root.content_scale_size = Disposicion.base(Vector2i(1280, 720)) if horizontal else Vector2i(_tam.x, _tam.y)
	main.mostrar_dia()
	for i in range(6): await process_frame
	var dia: PantallaDia = main._pantalla
	for h in dia._capa.get_children():
		if h != dia._toast:
			h.queue_free()
	await process_frame
	for vez in range(2):
		var t0 := Time.get_ticks_usec()
		dia._abrir_urbano()
		var t1 := Time.get_ticks_usec()
		var mapas: Array = dia._capa.find_children("*", "UrbanoMapa", true, false)
		var mapa: UrbanoMapa = mapas[0]
		var dibujado := [false]
		mapa.draw.connect(func() -> void: dibujado[0] = true)
		var cuadros := 0
		while not dibujado[0] and cuadros < 30:
			await RenderingServer.frame_post_draw
			cuadros += 1
		var t2 := Time.get_ticks_usec()
		var c2 := 0
		while ("_asentado" in mapa) and not mapa.get("_asentado") and c2 < 30:
			await RenderingServer.frame_post_draw
			c2 += 1
		await RenderingServer.frame_post_draw
		var t3 := Time.get_ticks_usec()
		print("APERTURA %d: crear=%.1f ms  primer_cuadro=%.1f ms (cuadros %d)  completo=%.1f ms" % [vez, (t1 - t0) / 1000.0, (t2 - t0) / 1000.0, cuadros, (t3 - t0) / 1000.0])
		if vez == 0:
			await _guardar("abrir")
			mapa._zoom_en(1.5, mapa.size * 0.5)
			await create_timer(0.3).timeout
			await _guardar("zoom15")
			mapa._zoom_en(2.0, mapa.size * 0.5)
			await create_timer(0.3).timeout
			await _guardar("zoom30")
			var notas: Array = dia._capa.find_children("NotaObrasMetro", "Button", true, false)
			if not notas.is_empty():
				(notas[0] as Button).pressed.emit()
				await _guardar("nota_abierta")
				(notas[0] as Button).pressed.emit()
		for h in dia._capa.get_children():
			if h != dia._toast:
				h.queue_free()
		await process_frame
		await process_frame
	Disposicion.escritorio = false
	quit(0)
