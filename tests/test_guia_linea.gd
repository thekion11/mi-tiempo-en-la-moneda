extends SceneTree
## Tutorial de las líneas propias: sale solo la primera vez, avanza cuando el jugador hace lo que dice (con toques de verdad), deja una línea que
## se puede aprobar, se salta, se repite con «?» y con Ajustes › «Repetir tutorial», y nunca tapa «Salir».

const Cap := preload("res://tests/captura_lineas_libres.gd")
var _fallos := 0
var _donde := ""


func _check(c: bool, m: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO GUÍA (%s): %s" % [_donde, m])


func _init() -> void:
	Movimiento.forzado = 0
	_correr.call_deferred()


func _correr() -> void:
	Tutorial.ruta = "user://prueba_guia_linea.json"
	var datos := Datos.cargar_todo()
	IdiomaDatos.al_cargar_datos(datos)
	var partido := GeneradorPartido.construir_partido("P", "P", "metropolitana", [], datos["ideologia"])
	for caso in [[Vector2i(390, 844), "es", 0, "metro"], [Vector2i(360, 640), "es", 2, "buses"], [Vector2i(390, 844), "en", 0, "tranvia"], [Vector2i(1280, 720), "es", 0, "viaducto"]]:
		_donde = "%s %s letra %d" % [caso[0], caso[1], caso[2]]
		Idioma.aplicar(caso[1])
		Ajustes.tamano_letra = caso[2]
		Disposicion.escritorio = caso[0].x > caso[0].y
		root.size = caso[0]
		root.content_scale_size = caso[0]
		Tutorial.reiniciar()
		var m := Partida.crear(datos, 11, partido)
		m.estado.etapa = "gobierno"
		await _entera(m, String(caso[3]))
		await _saltada(m)
	Ajustes.tamano_letra = 0
	Idioma.aplicar("es")
	Disposicion.escritorio = false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.ruta))
	if _fallos == 0:
		print("GUIA LINEA OK")
	quit(0 if _fallos == 0 else 1)


func _cuadros(n: int = 4) -> void:
	for _i in range(n):
		await process_frame


func _abrir(m: MotorTurno) -> PantallaLinea:
	var p := PantallaLinea.crear(m)
	root.add_child(p)
	await _cuadros()
	return p


func _paso(p: PantallaLinea, cual: String) -> void:
	await _cuadros()
	_check(p.guia != null and p.guia.paso == cual, "toca el paso «%s» y va en «%s»" % [cual, p.guia.paso if p.guia != null else "cerrada"])
	if p.guia == null:
		return
	var texto := p.guia._texto.text
	_check(texto != "" and texto.split(" ").size() <= 24, "%s dice algo corto: %s" % [cual, texto])
	var burbuja := (p.guia._fila.get_child(1) as Control).get_global_rect()
	_check(Rect2(Vector2.ZERO, Vector2(root.content_scale_size)).encloses(burbuja), "%s: la burbuja cabe (%s)" % [cual, burbuja])
	for b in p.find_children("*", "Button", true, false):
		if (b as Button).is_visible_in_tree() and not p.guia.is_ancestor_of(b):
			_check(not burbuja.grow(-2.0).intersects((b as Button).get_global_rect()), "%s: la burbuja no tapa el botón %s" % [cual, b.name])
	if p.guia.destino() != Vector2.INF:
		_check(not burbuja.has_point(p.mapa.get_global_transform() * p.mapa._px(p.guia.destino())), "%s: el lugar que late queda a la vista" % cual)


func _raton(mapa: EditorLinea, desde: Vector2, hasta: Vector2) -> void:
	for x in [[true, desde], [false, hasta]]:
		if not bool(x[0]) and desde != hasta:
			var mv := InputEventMouseMotion.new()
			mv.position = hasta
			mv.relative = hasta - desde
			mapa._gui_input(mv)
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = x[0]
		e.position = x[1]
		mapa._gui_input(e)


func _entera(m: MotorTurno, modo: String) -> void:
	var p := await _abrir(m)
	await _paso(p, "tipo")
	p.mesa.mano.elegir(modo)
	p._seguir()
	for k in range(3):
		await _paso(p, "punto_%d" % k)
		var aqui := p.mapa._px(p.guia.destino())
		_raton(p.mapa, aqui, aqui)
		if k == 1:  # deshacer también retrocede la guía
			p.mapa.deshacer()
			await _paso(p, "punto_1")
			p.mapa.rehacer()
	_check(p.mapa.combina.size() == 1, "la tercera combina con una línea")
	await _paso(p, "corrige")
	_raton(p.mapa, p.mapa._px(p.mapa.est[1]), p.mapa._px(p.mapa.est[1]) + Vector2(22, 4))
	for _i in range(400):
		if not p.is_processing():
			break
		await process_frame
	_check(not p.consejos.is_empty(), "queda algo que mejorar")
	await _paso(p, "mejora")
	p.mesa.mano.elegir("c0")
	p._seguir()
	await _paso(p, "presenta")
	_check(float(p.estudio["nota"]) >= 4.0, "la línea del tutorial es buena (%.1f)" % float(p.estudio["nota"]))
	p.mesa.mano.elegir("proyecto")
	p._seguir()
	await _paso(p, "decide")
	while p.fase == "decide":
		p.mesa.mano.elegir(p.presenta.pasos[p.presenta.paso]["opciones"][0]["id"])
		p._seguir()
	await _cuadros()
	_check(p.fase == "carta" and p.guia == null, "con la carta final el tutorial termina")
	_check(not GuiaLinea.toca(), "y no vuelve a salir")
	_check(por_que(p) == "", "la línea se puede aprobar (%s)" % por_que(p))
	Movimiento.forzado = 1  # con el timbre cayendo, «Atrás» no deja la aprobación a medias
	var avisos := [0]
	p.aprobada.connect(func(_r: Dictionary) -> void: avisos[0] += 1)
	p._aprobar()
	await _cuadros(3)
	p._atras()
	_check(p._hoja != null, "«Atrás» espera al timbre")
	await create_timer(2.2).timeout
	_check(avisos[0] == 1 and not is_instance_valid(p), "aprobada una vez y de vuelta al juego")
	Movimiento.forzado = 0
	await _cuadros()


func por_que(p: PantallaLinea) -> String:
	return p.por_que_no()


func _saltada(m: MotorTurno) -> void:
	BorradorLinea.olvidar("")
	var p := await _abrir(m)
	_check(p.guia == null, "vista una vez, no sale sola")
	(p.find_child("Mapa_ayuda", true, false) as Button).pressed.emit()
	await _paso(p, "tipo")
	var suya := AnalisisLinea.puntos_de(m.mod.lineas.linea("P1")["estaciones"])[0]
	_check(p.l.mapa().metros(p.guia._puntos[0], suya) > 1000.0, "con la primera línea hecha, propone otro lugar")
	(p.find_child("SaltarGuia", true, false) as Button).pressed.emit()
	await _cuadros()
	_check(p.guia == null, "«Saltar» la cierra")
	p.queue_free()
	await _cuadros()
	Tutorial.reiniciar()
	_check(GuiaLinea.toca(), "«Repetir tutorial» la trae de vuelta")
	m.estado.lineas_jugador[0]["estado"] = "operativa"
	p = await _abrir(m)
	p.mesa.mano.elegir("ampliar")
	p._seguir()
	await _cuadros()
	_check(p.guia == null and GuiaLinea.toca(), "si parte ampliando, la guía queda para otra vez")
	p.queue_free()
	await _cuadros()
	Tutorial.marcar_visto()
	_check(not GuiaLinea.toca(), "saltar todas las ayudas también la salta")
