extends SceneTree
## Mini-mapa de Chile (item 70 del plan del 29-dic): aparece solo al acercar, su marco dice qué se ve, tocar o arrastrar
## lleva la vista ahí, y ni él ni «Ver todo» tapan los botones redondos del mapa.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _cuadros(n: int) -> void:
	for i in n:
		await process_frame


func _clic(m: MiniMapa, pos: Vector2, p: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = p
	e.position = pos
	m._gui_input(e)


func _correr() -> void:
	Movimiento.forzado = 0
	var d := Datos.cargar_todo()
	for tam: Vector2i in [Vector2i(390, 844), Vector2i(390, 693), Vector2i(1280, 720)]:
		Disposicion.escritorio = tam.x > 700
		root.size = tam
		root.content_scale_size = tam
		var s := PantallaDia.new()
		s.reabrir = true
		s.motor = AyudaV2.gobierno(d, 7)
		s.datos = d
		s.geo = JSON.parse_string(FileAccess.get_file_as_string("res://data/geo/regiones_mapa.json"))
		root.add_child(s)
		s.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		await _cuadros(6)
		await _probar(s._mapa, "%dx%d" % [tam.x, tam.y])
		s.queue_free()
		await _cuadros(2)
	print("MINI MAPA OK" if _fallos == 0 else "MINI MAPA %d fallos" % _fallos)
	quit(0 if _fallos == 0 else 1)


func _probar(m: MapaChile, donde: String) -> void:
	_check(m._mini == null, "%s: con la vista completa no hay mini-mapa" % donde)
	m._zoom.acercar_en(3.0, m.centro("biobio"), m.size)
	m._al_cambiar_vista()
	var mini := m._mini
	_check(m._ver_todo.visible, "%s: «Ver todo» aparece" % donde)
	if not mini.visible:
		_check(m.size.y < MiniMapa.ALTO_MIN + MiniMapa.BOTON.y + 40.0, "%s: solo falta si el mapa es muy bajo (%.0f)" % [donde, m.size.y])
		return
	var dentro := Rect2(Vector2.ZERO, m.size)
	for c: Control in [mini, m._ver_todo]:
		var r := Rect2(c.position, c.size)
		_check(dentro.encloses(r) and r.size.x >= Tema.TACTIL and r.size.y >= Tema.TACTIL, "%s: %s cabe en el mapa y se puede tocar (%s)" % [donde, c.name, r])
		for z in m.zonas_rotulos:
			_check(not z.intersects(r), "%s: %s no tapa los botones del mapa (%s y %s)" % [donde, c.name, r, z])
	m.queue_redraw()
	await _cuadros(3)
	for rt: Array in m._rotulos:
		_check(not Rect2(mini.position, mini.size).intersects(Rect2((rt[1] as Rect2).position + Vector2(0.0, 12.0), Vector2((rt[1] as Rect2).size.x, 20.0))), "%s: el nombre de %s no queda bajo el mini-mapa" % [donde, rt[0]])
	var f := mini.marco()
	_check(f.size.y > 0.0 and f.size.y < mini.size.y * 0.6, "%s: el marco es una parte del país (%s)" % [donde, f])
	# tocar el norte y el sur mueve la vista sin cambiar el acercamiento
	var z0 := m._zoom.zoom
	_clic(mini, Vector2(mini.size.x * 0.5, 8.0), true)
	_check(m._zoom.moviendo, "%s: mientras se arrastra el mapa mueve su caché" % donde)
	_check(is_equal_approx(m._zoom.pan.y, 0.0), "%s: tocar arriba va al norte (%s)" % [donde, m._zoom.pan])
	var norte := mini.marco()
	var mv := InputEventMouseMotion.new()
	mv.position = Vector2(mini.size.x * 0.5, mini.size.y - 8.0)
	mv.button_mask = MOUSE_BUTTON_MASK_LEFT
	mini._gui_input(mv)
	_clic(mini, mv.position, false)
	_check(not m._zoom.moviendo and is_equal_approx(m._zoom.zoom, z0), "%s: al soltar se repinta, con el mismo acercamiento" % donde)
	_check(is_equal_approx(m._zoom.pan.y, m.size.y * (1.0 - z0)) and mini.marco().position.y > norte.position.y, "%s: arrastrar abajo va al sur" % donde)
	# mirando el océano, el marco sigue a la vista
	for lado: float in [0.0, 1.0]:
		m._zoom.pan = m.size * (1.0 - z0) * lado
		var b := mini.marco()
		_check(Rect2(Vector2.ZERO, mini.size).encloses(b) and b.size.x >= MiniMapa.MARCO_MIN - 0.01 and b.size.y >= MiniMapa.MARCO_MIN - 0.01, "%s: el marco no desaparece en el borde (%s)" % [donde, b])
	# se repinta al elegir una región o al cambiar la aprobación, y una región fuera de juego va apagada
	await _cuadros(3)
	var dibujos := [0]
	mini.draw.connect(func() -> void: dibujos[0] += 1)
	m.seleccion = "maule" if m.seleccion != "maule" else "nuble"
	await _cuadros(2)
	_check(dibujos[0] == 1, "%s: al elegir una región el mini-mapa se repinta (%d)" % [donde, dibujos[0]])
	m.actualizar(m.valores, m.obras, m.propuestas)
	await _cuadros(2)
	_check(dibujos[0] == 2, "%s: y al cambiar la aprobación (%d)" % [donde, dibujos[0]])
	await _cuadros(5)
	_check(dibujos[0] == 2, "%s: quieto no se redibuja" % donde)
	m.atenuadas["atacama"] = true
	_check(MapaDecor.color_en_juego(m, "atacama") != MapaDecor.color_region(m, "atacama"), "%s: una región fuera de juego va apagada" % donde)
	m.atenuadas.erase("atacama")
	# el punto tocado queda al centro
	var c := mini._origen() + mini._normal(m.centro("maule")) * mini._escala()
	mini.ir(c)
	_check(absf(m.a_pantalla(m.centro("maule")).y - m.size.y * 0.5) < 2.0, "%s: el lugar tocado queda al centro" % donde)
	m._zoom.ir_a(1.0, m.size * 0.5, m.size, m, m._al_cambiar_vista)
	_check(not mini.visible and not m._ver_todo.visible, "%s: con la vista completa se van los dos" % donde)
