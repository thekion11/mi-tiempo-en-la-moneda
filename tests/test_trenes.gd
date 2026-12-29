extends SceneTree
## Issue #113: la vista de transporte abre «Trenes y ascensores» con una pestaña por ciudad, cada línea con sus estaciones,
## combinaciones marcadas, y se cierra con Volver o con Atrás.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO TRENES: ", msg)


func _cuadros(n: int) -> void:
	for i in range(n):
		await process_frame


func _init() -> void:
	_correr.call_deferred()


func _esquemas(n: Node) -> Array:
	return n.find_children("*", "Control", true, false).filter(func(c: Node) -> bool: return c is PantallaTrenes.EsquemaTren and not c.is_queued_for_deletion())


func _correr() -> void:
	var d := PantallaTrenes.datos()
	_check((d.get("ciudades", []) as Array).size() == 3, "tres ciudades")
	var c := PantallaTrenes._compartidas(d["ciudades"][2]["lineas"])
	_check(c.has("Concepción") and c.has("Hualqui") and not c.has("Coronel"), "Concepción combina; Coronel no")
	Tutorial.ruta = "user://preferencias_trenes.json"
	Tutorial.marcar_visto()
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await _cuadros(2)
	var resp: Array[Dictionary] = []
	for p in main.datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	main.motor = Partida.crear(main.datos, 9, GeneradorPartido.construir_partido("T", "T", "metropolitana", resp, main.datos["ideologia"]))
	main.mostrar_dia()
	await _cuadros(3)
	var dia: PantallaDia = main._pantalla
	for h in dia._capa.get_children():
		if h != dia._toast:
			h.queue_free()
	await _cuadros(1)
	dia._abrir_urbano()
	await _cuadros(3)
	var bt := dia.find_child("BotonTrenesEFE", true, false) as Button
	_check(bt != null and bt.is_visible_in_tree(), "la vista de transporte ofrece «Trenes y ascensores»")
	if bt != null:
		bt.pressed.emit()
		await _cuadros(3)
		_check(_esquemas(dia).size() == 4, "Santiago muestra 4 líneas (%d)" % _esquemas(dia).size())
		for ciudad in [["valparaiso", 1, 20], ["concepcion", 3, 12]]:
			var b := dia.find_child("Ciudad_" + String(ciudad[0]), true, false) as Button
			b.pressed.emit()
			await _cuadros(2)
			var es := _esquemas(dia)
			_check(es.size() == ciudad[1], "%s muestra %d líneas (%d)" % [ciudad[0], ciudad[1], es.size()])
			if not es.is_empty():
				_check((es[0] as Control).size.y >= 22.0 * float(ciudad[2]), "%s: el esquema tiene alto para sus estaciones" % ciudad[0])
			var asc := dia.find_children("*", "Control", true, false).filter(func(n: Node) -> bool: return n is PantallaTrenes.FilaAscensor and not n.is_queued_for_deletion()).size()
			_check(asc == (7 if ciudad[0] == "valparaiso" else 0), "%s: ascensores (%d)" % [ciudad[0], asc])
		main.atras()
		await _cuadros(2)
		_check(dia.find_child("BotonVolverTrenes", true, false) == null or (dia.find_child("BotonVolverTrenes", true, false) as Node).is_queued_for_deletion(), "Atrás cierra los trenes")
		_check(bt.is_visible_in_tree(), "y vuelve a la vista de transporte")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.ruta))
	if _fallos == 0:
		print("TRENES OK")
	quit(1 if _fallos > 0 else 0)
