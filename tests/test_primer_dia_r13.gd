extends SceneTree
## §R13: el resumen de la asistente del primer día no tapa la mano. Con la meta «arriba» (la que pone AsistenteSemana) la burbuja y la
## asistente quedan sobre el mapa (arriba de la mitad de la pantalla, donde empieza la mano), «Saltar» va dentro de la burbuja y el
## resumen se cierra al cambiar de panel (AsistenteSemana.cerrar_en). Sin la meta, el diálogo de siempre (abajo).

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO PRIMER DÍA: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _lineas() -> Array:
	return [{"quien": "Catalina Fuenzalida", "rol": "asistente", "cargo": "Asistente de agenda presidencial", "texto": "Semana 1: tienes 5 movimientos y 5 cartas en la mano."}]


func _correr() -> void:
	for tam in [Vector2(390, 844), Vector2(390, 693)]:
		var capa := Control.new()
		capa.size = tam
		root.add_child(capa)
		var d := DialogoPersonaje.abrir(capa, _lineas(), [{"texto": "A trabajar", "accion": func() -> void: pass}])
		d.set_meta("arriba", AsistenteSemana.ARRIBA)
		d.set_meta("cerrar_al_cambiar_panel", true)
		d.size = tam
		d._colocar()
		for _i in range(3):
			await process_frame
		var burbuja := (d.get_node("Burbuja") as Control).get_global_rect()
		var pers := (d.get_node("Personaje0") as Control).get_global_rect()
		var mitad: float = tam.y * AsistenteSemana.ARRIBA
		_check(burbuja.end.y <= mitad + 1.0 and pers.end.y <= mitad + 1.0, "la burbuja y la asistente quedan sobre la mano en %s (%s, %s)" % [tam, burbuja, pers])
		_check(burbuja.position.y >= 0.0, "la burbuja cabe arriba en %s (%s)" % [tam, burbuja])
		var sb := (d.find_child("Saltar", true, false) as Control).get_global_rect()
		_check(burbuja.encloses(sb), "«Saltar» va dentro de la burbuja en %s" % tam)
		AsistenteSemana.cerrar_en(capa)
		_check(d.is_queued_for_deletion(), "el resumen se cierra al cambiar de panel")
		var d2 := DialogoPersonaje.abrir(capa, _lineas())
		d2.size = tam
		d2._colocar()
		await process_frame
		_check((d2.get_node("Burbuja") as Control).get_global_rect().end.y > tam.y * 0.5, "sin la meta, el diálogo sigue abajo")
		AsistenteSemana.cerrar_en(capa)
		_check(not d2.is_queued_for_deletion(), "cerrar_en no cierra otros diálogos")
		capa.queue_free()
		await process_frame
	print("PRIMER DÍA R13: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)
