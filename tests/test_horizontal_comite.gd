extends SceneTree
## Comité de Planificación en el formato horizontal de escritorio (E2): el mapa del trazado va a la izquierda y las variantes, las cifras y «Aprobar» a la derecha,
## todo dentro del lienzo. En vertical (teléfono) sigue siendo una sola columna.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _cuadros(n: int) -> void:
	for i in range(n):
		await process_frame


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	Tutorial.ruta = "user://preferencias_comite_h.json"
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await _cuadros(2)
	var d: Dictionary = main.datos
	var resp: Array[Dictionary] = []
	for p in d["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Movimiento Cívico Austral", "MCA", "metropolitana", resp, d["ideologia"])
	var m := Partida.crear(d, 20260415, partido)
	m.estado.etapa = "gobierno"
	m.estado.turno_actual = 6
	m.estado.dia_actual = 36
	m.estado.propuestas_abiertas.append("prop_metro_suroriente")
	main.motor = m
	for horizontal in [true, false]:
		Disposicion.escritorio = horizontal
		root.size = Vector2i(1280, 720) if horizontal else Vector2i(390, 844)
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND if horizontal else Window.CONTENT_SCALE_ASPECT_KEEP_WIDTH
		root.content_scale_size = Disposicion.base(Vector2i(1280, 720)) if horizontal else Vector2i(390, 844)
		main.mostrar_dia()
		await _cuadros(4)
		var dia: PantallaDia = main._pantalla
		for h in dia._capa.get_children():
			if h != dia._toast:
				h.queue_free()
		dia._abrir_panel("comite")
		await _cuadros(6)
		var lienzo := Rect2(Vector2.ZERO, root.get_visible_rect().size)
		var mapas: Array = dia._zona_panel.find_children("*", "ComiteMapa", true, false)
		var var_a: Array = dia._zona_panel.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Variante A")
		var aprobar: Array = dia._zona_panel.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text.begins_with("Aprobar"))
		_check(not mapas.is_empty() and not var_a.is_empty(), "el Comité muestra el mapa y las variantes (horizontal=%s)" % horizontal)
		if mapas.is_empty() or var_a.is_empty():
			continue
		var rm: Rect2 = (mapas[0] as Control).get_global_rect()
		var rv: Rect2 = (var_a[0] as Button).get_global_rect()
		if horizontal:
			_check(rv.position.x >= rm.end.x - 2.0, "las variantes quedan a la derecha del mapa (mapa termina en %s, variantes empiezan en %s)" % [rm.end.x, rv.position.x])
			_check(rm.size.y >= 400.0 and rm.size.x >= 350.0, "el mapa del Comité es grande (%s)" % rm.size)
			_check(rm.position.x >= lienzo.position.x and rm.end.x <= lienzo.end.x and rv.end.x <= lienzo.end.x, "mapa y variantes caben a lo ancho del lienzo (%s, %s)" % [rm, rv])
		else:
			_check(rv.position.y >= rm.end.y - 2.0, "en vertical las variantes quedan bajo el mapa (una columna)")
			_check(rm.size.y < 300.0, "en vertical el mapa conserva su alto de teléfono (%s)" % rm.size.y)
		_check(aprobar.is_empty() or (aprobar[0] as Button).get_global_rect().size.y >= 44.0, "el botón de aprobar mantiene la zona táctil de 44 px")
	await _nombres_escritos(m)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.ruta))
	Disposicion.escritorio = false
	if _fallos == 0:
		print("COMITE HORIZONTAL OK")
	quit(1 if _fallos > 0 else 0)


func _nombres_escritos(m: MotorTurno) -> void:
	## Lo que se escribe después de abrir la ficha llega a la obra al aprobar (se perdía: los nombres se juntaban al dibujarla).
	var llega := {}
	var panel := PanelComite.crear(m, func(_p: String, _v: String, _c: Dictionary, nombres: Dictionary) -> void: llega.merge(nombres, true))
	root.add_child(panel)
	await _cuadros(3)
	m.estado.pa_actual = 99
	var campos := panel.find_children("*", "LineEdit", true, false)
	_check(campos.size() > 2, "la ficha trae los campos de nombre")
	campos[0].text = "Línea del Sur"
	campos[0].text_changed.emit("Línea del Sur")
	campos[2].text = "Plaza Uno"
	campos[2].text_changed.emit("Plaza Uno")
	for b in panel.find_children("*", "Button", true, false):
		if (b as Button).text.begins_with("Aprobar"):
			(b as Button).pressed.emit()
	var est: Array = llega.get("estaciones", [])
	_check(String(llega.get("linea", "")) == "Línea del Sur" and est.size() == campos.size() - 1, "al aprobar llega el nombre de la línea (%s)" % llega)
	_check(est.size() > 1 and est[1] == "Plaza Uno" and est[0] == (campos[1] as LineEdit).placeholder_text, "y los de las estaciones; la vacía toma la sugerida (%s)" % str(est))
	_mover_estaciones(panel, llega)
	panel.queue_free()
	await _cuadros(2)


func _pulsar(panel: Control, texto: String) -> void:
	for b in panel.find_children("*", "Button", true, false):
		if not (b as Button).is_queued_for_deletion() and _vivo(b) and (b as Button).text.begins_with(texto):
			(b as Button).pressed.emit()
			return


func _vivo(n: Node) -> bool:
	return n == null or (not n.is_queued_for_deletion() and _vivo(n.get_parent()))


func _campos(panel: Control) -> Array:
	return panel.find_children("*", "LineEdit", true, false).filter(func(c: Node) -> bool: return _vivo(c))


func _mover_estaciones(panel: Control, llega: Dictionary) -> void:
	## Cada nombre escrito sigue en su estación al quitar una, agregar otra o arrastrarla; con otra variante, parten vacíos.
	var mapa: ComiteMapa = panel.find_children("*", "ComiteMapa", true, false)[0]
	_pulsar(panel, "Variante A")
	var campos := _campos(panel)
	for i in range(1, campos.size()):
		campos[i].text_changed.emit("N%d" % i)
	var n := campos.size() - 1
	_pulsar(panel, "Modificar trazado")
	mapa.seleccion = 1
	mapa.quitar_estacion()
	_pulsar(panel, "Aprobar")
	var espera: Array = range(1, n + 1).filter(func(i: int) -> bool: return i != 2).map(func(i: int) -> String: return "N%d" % i)
	_check(llega["estaciones"] == espera, "al quitar la segunda, las demás conservan su nombre (%s)" % str(llega["estaciones"]))
	mapa.seleccion = 0
	mapa.agregar_estacion()
	_pulsar(panel, "Aprobar")
	var est: Array = llega["estaciones"]
	_check(est.size() == n and est[0] == "N1" and not espera.has(est[1]) and est.slice(2) == espera.slice(1), "la agregada parte con su sugerencia y no corre a las otras (%s)" % str(est))
	var ids: Array = mapa.estaciones.duplicate()
	for id in mapa.grafo.pos:
		ids[2] = id
		if not mapa.estaciones.has(id) and mapa.grafo.estaciones_validas(ids):
			break
	mapa.estaciones = ids
	mapa.estaciones_cambiadas.emit(ids)
	_pulsar(panel, "Aprobar")
	_check(llega["estaciones"][2] == "N3" and llega["estaciones"][3] == "N4", "la arrastrada lleva su nombre (%s)" % str(llega["estaciones"]))
	_pulsar(panel, "Variante B")
	_pulsar(panel, "Aprobar")
	_check(llega["estaciones"].all(func(t: String) -> bool: return not espera.has(t)) and llega["linea"] == "Línea del Sur", "otra variante parte sin esos nombres y conserva el de la línea (%s)" % llega)
