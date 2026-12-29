extends SceneTree
## La inauguración nueva dentro del juego (InauguracionRecorrido): la obra del Comité de una línea del jugador arma el recorrido
## con su trazado, sus estaciones y nombres, su vehículo y color, y las líneas del jugador ya inauguradas; una obra que no es
## línea no lo arma; corre hasta el final, sigue sola una vez y un toque la salta. Nada de esto cambia el motor.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	var d := Datos.cargar_todo()
	var m := AyudaV2.gobierno(d, 20261229)
	var e := EscenasRecorrido.armar("tercera")  # una línea del Comité como la guarda el juego, con una ya inaugurada
	var nueva: Dictionary = e["linea"]
	var vieja: Dictionary = e["previas"][0]["linea"]
	m.estado.lineas_jugador.append({"id": "P1", "nombre": vieja["nombre"], "prop": "prop_metro_norte", "variante": "A", "trazado": vieja["trazado"],
			"estaciones": vieja["estaciones"], "nombres_estaciones": vieja["nombres_estaciones"], "estado": "operativa"})
	m.estado.lineas_jugador.append({"id": "P2", "nombre": "Línea Suroriente", "prop": "prop_metro_suroriente", "variante": "A", "trazado": nueva["trazado"],
			"estaciones": nueva["estaciones"], "nombres_estaciones": nueva["nombres_estaciones"], "estado": "operativa"})
	var antes := JSON.stringify([m.estado.lineas_jugador, m.estado.indicadores])
	var obra := {"id": "obra_c", "nombre": "Metro suroriente · A", "propuesta": "prop_metro_suroriente", "variante": "A", "linea": "P2",
			"region": "metropolitana", "dias_totales": 1500, "retrasos": 3}
	var datos := InauguracionRecorrido.linea_de(m, obra)
	_check(not datos.is_empty(), "una obra con línea arma el recorrido")
	_check(datos["linea"]["trazado"] == nueva["trazado"] and datos["linea"]["nombres_estaciones"] == nueva["nombres_estaciones"], "trazado y nombres del jugador")
	_check(String(datos["linea"]["tipo"]) == "metro", "vehículo del Metro")
	_check((datos["previas"] as Array).size() == 1 and String(datos["previas"][0]["linea"]["id"]) == "P1", "la línea ya inaugurada se ve quieta")
	_check(datos["color"] == RecorridoTrazado.color_de(1) and datos["previas"][0]["color"] == RecorridoTrazado.color_de(0), "cada línea con su color, distinto")
	_check(str(datos["info"]["ficha"]).contains("estaciones"), "la ficha final con las estaciones")
	_check(InauguracionRecorrido.linea_de(m, {"id": "obra_k", "nombre": "Hospital", "region": "valparaiso", "dias_totales": 300}).is_empty(), "un hospital no arma recorrido")
	root.size = Vector2i(390, 844)
	var capa := Control.new()
	capa.size = Vector2(390, 844)
	root.add_child(capa)
	var veces := [0]
	Movimiento.forzado = 0
	_check(not InauguracionRecorrido.mostrar(capa, m, obra, func() -> void: veces[0] += 1) and veces[0] == 0, "sin animaciones no se abre ni sigue sola")
	Movimiento.forzado = 1
	var ok := InauguracionRecorrido.mostrar(capa, m, obra, func() -> void: veces[0] += 1)
	_check(ok, "con animaciones se abre")
	if ok:
		var c: InauguracionRecorrido = capa.get_node("InauguracionRecorrido")
		await process_frame
		await process_frame
		_check(c.mapa != null and (c.mapa.get("_camino") as Array).size() > 10, "el mapa dibuja la línea")
		c.mapa.ir_a(1.0)
		for i in range(4):
			await process_frame
		c._process(InauguracionRecorrido.ESPERA_FINAL + 0.1)
		c._process(1.0)
		await process_frame
		_check(veces[0] == 1, "al terminar sigue la semana una vez (%d)" % veces[0])
		var ok2 := InauguracionRecorrido.mostrar(capa, m, obra, func() -> void: veces[0] += 1)
		_check(ok2, "se vuelve a abrir")
		var c2: InauguracionRecorrido = capa.get_node("InauguracionRecorrido")
		var toque := InputEventMouseButton.new()
		toque.pressed = true
		c2._gui_input(toque)
		c2._gui_input(toque)
		_check(veces[0] == 2, "un toque la salta, una sola vez (%d)" % veces[0])
	_check(JSON.stringify([m.estado.lineas_jugador, m.estado.indicadores]) == antes, "no cambia el motor")
	print("INAUGURACION RECORRIDO OK" if _fallos == 0 else "INAUGURACION RECORRIDO: %d fallos" % _fallos)
	quit(0 if _fallos == 0 else 1)
