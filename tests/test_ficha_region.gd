extends SceneTree
## Issue #18: tocar el detalle de una región que no es la Metropolitana abre su ficha propia (no Nación), con aprobación, piso y
## obras; cabe en el teléfono bajo con letra ×1,5, sus botones miden ≥ 44 px, «Ver todo el país» abre Nación y Cerrar la quita.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _cuadros(n: int) -> void:
	for i in range(n):
		await process_frame


func _correr() -> void:
	Movimiento.forzado = 0
	Tutorial.ruta = "user://preferencias_ficha_region.json"
	Tutorial.marcar_visto()
	var datos := Datos.cargar_todo()
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var motor := Partida.crear(datos, 61, GeneradorPartido.construir_partido("Ficha", "FIC", "metropolitana", resp, datos["ideologia"]))
	var reg := ""
	for r in datos["regiones"]:
		if String(r["id"]) != "metropolitana":
			reg = String(r["id"])
			break
	var d := FichaRegion.datos_region(motor, reg)
	_check(String(d["nombre"]) != reg and float(d["poblacion_miles"]) > 0.0, "la ficha lee nombre y población de la región")
	motor.estado.lineas_jugador.append({"id": "P1", "nombre": "Los Aromos", "nombre_propio": true})
	for lista in [motor.estado.obras_en_curso, motor.estado.obras_terminadas]:
		lista.append({"nombre": "Los Aromos · Variante A", "linea": "P1", "region": reg, "dias_totales": 700, "dias_avanzados": 350.0})
	var con := FichaRegion.datos_region(motor, reg)
	_check(str(con).count("Los Aromos") == 2, "nombra la obra en curso y la terminada con el nombre que les pusiste (%s)" % con)
	for lista in [motor.estado.obras_en_curso, motor.estado.obras_terminadas, motor.estado.lineas_jugador]:
		lista.clear()
	for caso in [[693, 1.5], [844, 0.0]]:
		Ajustes.escala_prueba = caso[1]
		root.content_scale_size = Vector2i(390, int(caso[0]))
		var main: Node = load("res://game/main.tscn").instantiate()
		root.add_child(main)
		await process_frame
		main.motor = motor
		main.mostrar_dia()
		await _cuadros(3)
		var dia: PantallaDia = main._pantalla
		var h0 := motor.estado.calcular_huella()
		dia._riel.detalle.emit(reg)
		await _cuadros(3)
		var f := dia.find_child("FichaRegion", true, false) as Control
		_check(f != null, "el detalle de %s abre la ficha de la región" % reg)
		_check(dia._panel_actual != "nacion", "no abre Nación directamente")
		_check(motor.estado.calcular_huella() == h0, "abrir la ficha no cambia el estado")
		if f != null:
			for n in f.find_children("*", "Control", true, false):
				var c := n as Control
				if not c.is_visible_in_tree():
					continue
				var r := c.get_global_rect()
				if c is BaseButton:
					_check(r.size.y >= Tema.TACTIL - 0.5, "botón «%s» mide %s" % [String(c.get("text")), r.size])
					_check(r.end.y <= float(caso[0]) + 0.5 and r.end.x <= Tema.ANCHO + 0.5, "botón «%s» se sale de la pantalla" % String(c.get("text")))
			var cerrar := f.find_child("Cerrar", true, false) as Button
			_check(cerrar != null, "la ficha tiene Cerrar")
			if cerrar != null:
				cerrar.pressed.emit()
				await _cuadros(2)
				_check(not is_instance_valid(f) or f.is_queued_for_deletion(), "Cerrar quita la ficha")
		main.queue_free()
		await _cuadros(2)
	Ajustes.escala_prueba = 0.0
	root.content_scale_size = Vector2i(390, 844)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.ruta))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://guardado.json"))
	if _fallos == 0:
		print("FICHA DE REGIÓN OK")
	quit(1 if _fallos > 0 else 0)
