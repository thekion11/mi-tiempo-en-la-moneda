extends "res://tests/captura_lineas_libres.gd"
## Capturas del tutorial de líneas, paso a paso, con los toques que pide. Mismos argumentos que captura_lineas_libres.gd.


func _correr() -> void:
	Tutorial.marcar_visto()
	var prefs := Tutorial.prefs()
	prefs.erase(GuiaLinea.CLAVE)
	Tutorial.escribir(prefs)
	Idioma.aplicar(_idioma.left(2))
	if _idioma.ends_with("+"):
		Ajustes.tamano_letra = 2
	var d := Datos.cargar_todo()
	IdiomaDatos.al_cargar_datos(d)
	var m := Partida.crear(d, 20260415, GeneradorPartido.construir_partido("P", "P", "metropolitana", [], d["ideologia"]))
	m.estado.etapa = "gobierno"
	m.estado.indicadores["fiscal"] = 70.0
	m.estado.indicadores["capital"] = 60.0
	var horizontal := _tam.x > _tam.y
	Disposicion.escritorio = horizontal
	root.size = _tam
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND if horizontal else Window.CONTENT_SCALE_ASPECT_KEEP_WIDTH
	root.content_scale_size = Disposicion.base(Vector2i(1280, 720)) if horizontal else _tam
	var p := PantallaLinea.crear(m)
	root.add_child(p)
	await _guardar("g1_tipo")
	p.mesa.mano.elegir("metro")
	p._seguir()
	await create_timer(0.6).timeout
	for k in range(3):
		await _guardar("g2_punto_%d" % k)
		_tocar(p.mapa, p.guia.destino())
	await _guardar("g3_corrige")
	var antes := p.mapa._px(p.mapa.est[1])
	for x in [[true, antes], [false, antes + Vector2(20, 6)]]:
		if not bool(x[0]):
			var mv := InputEventMouseMotion.new()
			mv.position = x[1]
			mv.relative = Vector2(20, 6)
			p.mapa._gui_input(mv)
			await _guardar("g3_moviendo")
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = x[0]
		e.position = x[1]
		p.mapa._gui_input(e)
	await create_timer(1.6).timeout
	await _guardar("g4_mejora")
	p.mesa.mano.elegir("c0")
	p._seguir()
	await create_timer(1.6).timeout
	await _guardar("g5_presenta")
	p._seguir()
	await create_timer(0.5).timeout
	await _guardar("g6_decide")
	quit()
