extends SceneTree
## Hito de obra en el formato horizontal (E2): la obra isométrica a la izquierda y las fases y la ficha a la derecha; en vertical, una columna.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO HITO HORIZONTAL: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	var datos := Datos.cargar_todo()
	var obra := {"id": "obra_1_0", "nombre": "Hospital regional", "carta_id": "", "region": "metropolitana", "dias_totales": 960, "dias_avanzados": 760, "fase": 4, "retrasos": 0, "efectos_final": []}
	for horizontal in [true, false]:
		Disposicion.escritorio = horizontal
		root.size = Vector2i(1280, 720) if horizontal else Vector2i(390, 844)
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND if horizontal else Window.CONTENT_SCALE_ASPECT_KEEP_WIDTH
		root.content_scale_size = Disposicion.base(Vector2i(1280, 720)) if horizontal else Vector2i(390, 844)
		var hito := PantallaHito.crear(obra, datos["leyes"]["fases_obra"], func() -> void: pass, func() -> void: pass)
		root.add_child(hito)
		for _i in range(4):
			await process_frame
		var lienzo := Rect2(Vector2.ZERO, root.get_visible_rect().size)
		var isos: Array = hito.find_children("*", "Obra3D", true, false) + hito.find_children("*", "MaquetaObra", true, false)  # ítem 51: la de su tipo
		var cuentas: Array = hito.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.text == "Cifras ilustrativas")
		_check(not isos.is_empty() and not cuentas.is_empty(), "el hito tiene la obra y la ficha (horizontal=%s)" % horizontal)
		if not isos.is_empty() and not cuentas.is_empty():
			var ri: Rect2 = (isos[0] as Control).get_global_rect()
			var rf: Rect2 = (cuentas[0] as Label).get_global_rect()
			if horizontal:
				_check(rf.position.x >= ri.end.x - 2.0, "la ficha queda a la derecha de la obra (%s / %s)" % [ri, rf])
				_check(ri.size.x >= 500.0 and ri.size.y >= 300.0, "la obra es grande (%s)" % ri.size)
				_check(lienzo.encloses(ri), "la obra cabe en el lienzo")
			else:
				_check(rf.position.y >= ri.end.y - 2.0, "en vertical la ficha queda bajo la obra")
		hito.queue_free()
		await process_frame
	Disposicion.escritorio = false
	print("HITO HORIZONTAL: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)
