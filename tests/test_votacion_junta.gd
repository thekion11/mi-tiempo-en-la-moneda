extends SceneTree
## Una ley en una sola página (item 70 del plan del 29-dic): las dos cámaras a la vez, la segunda cuenta después de la primera,
## lo que pasó aparece al final, un toque menos por ley, y se puede volver a verlas de a una.

const VOTO := {"camara": 88, "senado": 27, "abst_camara": 12, "abst_senado": 0, "contra_camara": 55, "contra_senado": 23, "total_camara": 155, "total_senado": 50, "min_camara": 78, "min_senado": 26}

var _fallos := 0
var _nombres: Dictionary
var _seguidas := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _cuadros(n: int) -> void:
	for i in n:
		await process_frame


func _abrir(cambios: Dictionary, origen: String = "camara", tipo: String = "") -> Control:
	var voto := VOTO.duplicate()
	voto.merge(cambios, true)
	var v := {"voto": voto, "tc": {"recurso": false, "cae": false}, "aprobada": true, "origen": origen, "oficialismo": {"camara": 70, "senado": 24}}
	var c := OverlaysDia.evento({"id": "x", "tipo_ley": tipo, "titulo": "Ley de prueba", "hora": "VOTACIÓN", "descripcion": "", "efectos": [], "votacion": v}, func() -> void: _seguidas += 1, _nombres)
	root.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c


func _textos(n: Node) -> String:
	var t := ""
	for x in n.find_children("*", "", true, false):
		if (x is Label or x is Button) and not x.is_queued_for_deletion() and (x as Control).is_visible_in_tree():
			t += String(x.text) + "\n"
	return t


func _boton(n: Node, texto: String) -> Button:
	for b: Button in n.find_children("*", "Button", true, false):
		if not b.is_queued_for_deletion() and b.text.contains(texto):
			return b
	return null


func _hemis(n: Node) -> Array:
	return n.find_children("*", "", true, false).filter(func(x: Node) -> bool: return x is Hemiciclo and not x.is_queued_for_deletion())


func _hay_diario() -> bool:
	return root.find_children("*", "", true, false).any(func(x: Node) -> bool: return x is TitularDiario)


func _correr() -> void:
	var antes := Ajustes.votos_juntos
	Movimiento.forzado = 0
	root.size = Vector2i(390, 844)
	root.content_scale_size = root.size
	_nombres = Datos.cargar_todo()["leyes"]["congreso"]["nombres"]
	# de a una: como siempre, con el botón para juntarlas
	Ajustes.votos_juntos = false
	var c := _abrir({})
	await _cuadros(3)
	_check(_hemis(c).size() == 1 and _boton(c, "Pasa al Senado") != null, "de a una, la primera página pasa al Senado")
	_boton(c, "Ver las dos cámaras juntas").pressed.emit()
	await _cuadros(3)
	_check(Ajustes.votos_juntos, "la elección se guarda para las próximas leyes")
	var h := _hemis(c)
	_check(h.size() == 2 and _boton(c, "Pasa al Senado") == null, "juntas: dos hemiciclos y ningún paso intermedio (%d)" % h.size())
	if h.size() == 2:
		_check(int(h[0].total) == 155 and int(h[1].total) == 50, "la cámara de origen va primero")
		_check(absf(h[0].global_position.y - h[1].global_position.y) < 1.0 and h[1].global_position.x > h[0].global_position.x, "van lado a lado, a la misma altura")
	var t := _textos(c)
	_check(t.contains("88 a favor, 55 en contra, 12 abstenciones") and t.contains("sobran 1") and t.contains("27 a favor, 23 en contra\n"), "cada cámara dice sus votos y su margen")
	_check(t.contains("Se promulga sin reparos"), "debajo dice qué pasó con la ley")
	_boton(c, "Continuar").pressed.emit()
	_check(_seguidas == 1, "un solo toque basta para seguir (%d)" % _seguidas)
	await _cuadros(2)
	# la de origen la rechaza: la otra no vota
	c = _abrir({"senado": 20, "contra_senado": 30}, "senado")
	await _cuadros(3)
	t = _textos(c)
	_check(_hemis(c).size() == 1 and t.contains("El proyecto no llegó a la Cámara"), "si cae en la de origen, la otra no vota y se dice")
	_check(t.contains("faltaron 6"), "dice cuántos votos faltaron")
	_boton(c, "Ver las cámaras de a una").pressed.emit()
	await _cuadros(3)
	_check(not Ajustes.votos_juntos and _boton(c, "Ver las dos cámaras juntas") != null, "se puede volver a verlas de a una")
	c.queue_free()
	# la segunda espera a la primera, y lo que pasó espera a la segunda
	Movimiento.forzado = 1
	Ajustes.votos_juntos = true
	c = _abrir({})
	await create_timer(0.7).timeout
	h = _hemis(c)
	_check(h.size() == 2 and h[0].progreso > 0.0 and is_zero_approx(h[1].progreso), "el Senado no empieza hasta que termina la Cámara")
	var pie := c.find_child("Consecuencias", true, false) as Control
	_check(pie != null and pie.modulate.a < 0.05, "el resultado no se adelanta a los votos")
	for x: Control in h:
		_check(not x.accessibility_name.contains("88") and not x.accessibility_name.contains("27"), "el lector de pantalla tampoco lo adelanta (%s)" % x.accessibility_name)
	var callados := ""
	for l: Label in c.find_children("*", "Label", true, false):
		if l.text == "APROBADA" or l.text.contains("88 a favor") or l.text.contains("Se promulga"):
			callados += l.text + "|"
			_check(l is EtiquetaCallada and (l as EtiquetaCallada).callada, "el lector de pantalla todavía no recibe «%s»" % l.text)
	_check(callados.count("|") >= 4, "se miraron la cuenta, los sellos y las consecuencias (%s)" % callados)
	c.queue_free()
	c = _abrir({"camara": 60, "contra_camara": 83})
	await _cuadros(4)
	for l: Label in c.find_children("*", "Label", true, false):
		if l.text.contains("no llegó"):
			_check(l.modulate.a < 0.05, "que no llegó al Senado se dice después de contar")
	c.queue_free()
	c = _abrir({"abst_camara": 1, "contra_camara": 66})
	await create_timer(6.5).timeout  # el Senado va ajustado (27 de 26): su cuenta es la lenta
	_check(_textos(c).contains("una abstención") and (c.find_child("Consecuencias", true, false) as Control).modulate.a > 0.5, "al final se ve todo, y una abstención va en singular")
	_check((_hemis(c)[0] as Control).accessibility_name.contains("88 a favor, 1 abstención"), "y el lector de pantalla ya lo dice")
	for l: Label in c.find_children("*", "Label", true, false):
		_check(not (l is EtiquetaCallada and (l as EtiquetaCallada).callada), "al terminar, el lector recibe todo (%s)" % l.text)
	c.queue_free()
	await _cuadros(2)
	# con cualquier letra, la hoja no salta al aparecer el margen
	Ajustes.votos_juntos = false
	for letra: float in [1.0, 1.5]:
		Ajustes.escala_prueba = letra
		c = _abrir({})
		await create_timer(0.4).timeout
		var antes_y: float = (_hemis(c)[0] as Control).global_position.y
		await create_timer(1.6).timeout
		_check(_textos(c).contains("de margen") and absf((_hemis(c)[0] as Control).global_position.y - antes_y) < 0.6, "letra x%.1f: el margen no mueve la hoja (%.1f)" % [letra, (_hemis(c)[0] as Control).global_position.y - antes_y])
		c.queue_free()
		await _cuadros(2)
	Ajustes.escala_prueba = 0.0
	# de a una página tampoco se adelanta nada
	Ajustes.votos_juntos = false
	c = _abrir({"camara": 60, "contra_camara": 83})
	await create_timer(0.4).timeout
	t = _textos(c)
	_check(not t.contains("faltaron"), "de a una, el margen espera a la cuenta")
	var y0: float = (_hemis(c)[0] as Control).global_position.y
	for l: Label in c.find_children("*", "Label", true, false):
		if l.text.contains("El proyecto cae") or l.text == "RECHAZADA" or l.text.contains("En contra 83"):
			_check(l is EtiquetaCallada and (l as EtiquetaCallada).callada, "ni «%s» llega al lector" % l.text)
	await create_timer(3.0).timeout
	_check(_textos(c).contains("faltaron 18"), "y al terminar lo dice")
	_check(absf((_hemis(c)[0] as Control).global_position.y - y0) < 0.6, "sin que la hoja salte (%.1f)" % ((_hemis(c)[0] as Control).global_position.y - y0))
	c.queue_free()
	await _cuadros(2)
	Ajustes.votos_juntos = true
	# la portada del diario de una ley grande espera a los dos sellos
	c = _abrir({"senado": 40, "contra_senado": 10}, "camara", TitularDiario.TIPOS_GRANDES[0])
	await create_timer(2.6).timeout
	_check(not _hay_diario(), "la portada no tapa la cuenta del Senado")
	await create_timer(2.4).timeout
	_check(_hay_diario(), "y sale después del segundo sello")
	c.queue_free()
	await _cuadros(2)
	# una acusación constitucional sigue en dos páginas
	_check(not VotacionJunta.toca({"modo": "acusacion"}) and VotacionJunta.toca({}), "la acusación constitucional no se junta")
	Ajustes.votos_juntos = antes
	Ajustes.guardar()
	Movimiento.forzado = -1
	print("VOTACION JUNTA OK" if _fallos == 0 else "VOTACION JUNTA %d fallos" % _fallos)
	quit(0 if _fallos == 0 else 1)
