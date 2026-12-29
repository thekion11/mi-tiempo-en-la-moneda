extends SceneTree
## La inauguración dibujada desde la ficha de una línea (RecorridoFicha, formato 1 acordado con Líneas libres): niveles por
## tramo (en alto solo el viaducto), combinaciones según la ficha y no según la distancia, número de coches y tipo de vehículo.

var _fallos := 0


func _init() -> void:
	_correr.call_deferred()


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_fallos += 1
		print("FALLO FICHA: ", msg)


func _ficha(base: Dictionary, vehiculo: String, coches: int) -> Dictionary:
	var traz: Array = base["trazado"]
	var n := traz.size()
	var ests: Array = []
	for i in range(base["estaciones"].size()):
		var c: Array = []
		if i == 1:  # la ficha dice que esta combina con la L5 (abierta) y con una línea del jugador aún sin abrir
			c = [{"id": "L5", "nombre": "Línea 5", "m": 120, "abierta": true}, {"id": "libre_2", "nombre": "Línea Norte", "m": 80, "abierta": false}]
		ests.append({"pos": base["estaciones"][i], "punto": 0, "nombre": String(base["nombres_estaciones"][i]), "nivel": "subterraneo",
				"terminal": i == 0, "nueva": true, "combina": c})
	return {"version": 1, "nombre": "Línea de prueba", "color": Tema.ORO.to_html(false), "modo": "metro", "vehiculo": vehiculo,
			"niveles": [{"desde": 0, "nivel": "subterraneo"}, {"desde": n / 3, "nivel": "viaducto"}, {"desde": 2 * n / 3, "nivel": "superficie"}],
			"trazado": traz, "estaciones": ests, "material": {"modelo": "prueba", "inventado": true, "coches": coches}}


func _correr() -> void:
	var e := EscenasRecorrido.armar("piloto")
	UrbanoBase.fecha_iso = String(e["fecha"])
	var f := _ficha(e["linea"], "metro", 5)
	var l := RecorridoFicha.linea(f)
	_check(bool(l["elevada"]), "una ficha con un tramo en viaducto es elevada")
	_check(int(l["coches"]) == 5, "toma los coches de la ficha")
	_check(String(l["tipo"]) == "metro", "vehículo metro")
	_check(RecorridoFicha.linea(_ficha(e["linea"], "tranvia", 3))["tipo"] == "tranvia", "vehículo tranvía")
	_check(RecorridoFicha.linea(_ficha(e["linea"], "bus", 3))["tipo"] == "bus", "vehículo bus")
	_check(RecorridoFicha.nivel_en(f["niveles"], 0) == "subterraneo", "nivel del primer punto")
	root.size = Vector2i(390, 844)
	var lienzo := Control.new()
	lienzo.size = Vector2(390, 844)
	root.add_child(lienzo)
	var mapa := RecorridoObra3D.new()
	mapa.size = Vector2(390, 844)
	lienzo.add_child(mapa)
	await process_frame
	mapa.poner_linea(l, l["color"], l["elevada"], e["previas"], {"subtitulo": "", "ficha": [], "banos": -1, "tipo": l["tipo"]})
	await process_frame
	_check((mapa.get("_tren") as Array).size() == 5, "el tren tiene los 5 coches de la ficha, no los 6 de siempre")
	var camino: Array = mapa.get("_camino")
	var largos: Array = mapa.get("_largos")
	var centro: Vector2 = mapa.get("_centro")
	var alto_en := func(s: float) -> float:  # altura sobre el suelo del punto en la fracción s del recorrido
		var p: Vector3 = mapa.call("_en", s)
		return p.y - float(mapa.call("_alto", centro.x + p.x * mapa.M_POR_U / mapa.REAL_W_M, centro.y + p.z * mapa.M_POR_U / mapa.REAL_H_M))
	_check(camino.size() > 10 and float(largos[-1]) > 0.0, "hay recorrido")
	_check(alto_en.call(0.1) < 1.0, "el primer tramo, subterráneo, va bajo (%.2f)" % alto_en.call(0.1))
	_check(alto_en.call(0.5) > 2.0, "el tramo del medio, en viaducto, va en alto (%.2f)" % alto_en.call(0.5))
	_check(alto_en.call(0.92) < 1.0, "el último tramo, en superficie, va bajo (%.2f)" % alto_en.call(0.92))
	var por_nombre := {}
	for r in mapa.rotulos:
		if r["tipo"] == "estacion":
			por_nombre[r["texto"]] = r
	var nombres: Array = l["nombres_estaciones"]
	var c1: Array = por_nombre[nombres[1]].get("combina", [])
	_check(c1.size() == 1 and String(c1[0]["texto"]) == "5", "la estación 2 combina solo con la L5 abierta, como dice la ficha: %s" % [c1])
	for i in [0, 2, 3, 4]:
		if i < nombres.size():
			_check((por_nombre[nombres[i]].get("combina", []) as Array).is_empty(), "%s no combina: la ficha no lo dice, aunque quede cerca de otra estación" % nombres[i])
	print("FICHA OK" if _fallos == 0 else "FICHA: %d fallos" % _fallos)
	quit(0 if _fallos == 0 else 1)
