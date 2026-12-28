extends SceneTree
## Estaciones con identidad (dueño, 26-dic-2026: «Prepara las cinco», idea 2): datos, precios, celebración al abrir, aporte semanal, datos
## para dibujar la inauguración, guardado y pantalla.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO ESTACIONES: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	Idioma.aplicar("es")
	var d := Datos.cargar_todo()
	_poner(d)
	_abrir(d)
	_semana(d)
	_replay(d)
	await _pantalla(d)
	print("PRUEBA DE ESTACIONES CON IDENTIDAD SUPERADA" if _fallos == 0 else "PRUEBA DE ESTACIONES CON IDENTIDAD: %d fallos" % _fallos)
	quit(0 if _fallos == 0 else 1)


func _obra(d: Dictionary) -> MotorTurno:
	var m := AyudaRed.con_lineas(d, 6, 1, 0, 1100)
	m.estado.indicadores["fiscal"] = 50.0
	m.estado.indicadores["aprobacion"] = 50.0
	return m


func _region(m: MotorTurno) -> float:
	return float(m.estado.aprobacion_regional["metropolitana"])


func _poner(d: Dictionary) -> void:
	var m := _obra(d)
	var es := m.mod.estaciones
	es.amanecer()
	_check(not m.estado.extra.has(EstacionesIdentidad.MODULO) and es.aporta("P1").is_empty(), "sin elegir nada no deja rastro")
	for parte in es.cfg()["partes"]:
		for id in es.cfg()["partes"][parte]["opciones"]:
			var o := es.opcion(parte, id)
			_check(float(o["caja"]) < 0.0 and float(o["ap"]) > 0.0 and String(o["detalle"]) != "", "%s %s tiene precio, efecto y texto" % [parte, id])
	var antes := _region(m)
	var p := es.prever("P1:1", "m:mar")
	var r := es.decidir("P1:1", "m:mar")
	_check(bool(r["ok"]) and is_equal_approx(m.estado.ind("fiscal"), 50.0 + float(p["caja"])) and is_equal_approx(_region(m), antes), "se paga al elegir y se celebra después")
	_check(es.de_estacion("P1", 1)["mural"] == "mar" and es.de_estacion("P1", 0)["mural"] == "" and es.de_linea("P1").size() == 5, "queda en esa estación")
	_check(not bool(es.decidir("P1:1", "m:mar")["ok"]), "no se cobra dos veces lo mismo")
	var todas := es.prever("P1", "m:barrio")
	_check((todas["estaciones"] as Array) == [0, 2, 3, 4] and bool(es.decidir("P1", "m:barrio")["ok"]) and es.de_estacion("P1", 1)["mural"] == "mar" and es.faltan("P1", "m").is_empty(), "«en todas» no pisa lo que ya elegiste")
	_check(is_equal_approx(float(es.prever("P1:1", "m:trenes")["ap"]), 0.0) and bool(es.prever("P1:1", "m:trenes")["puede"]), "cambiar un mural por otro se puede, pero no se celebra de nuevo")
	for malo in [["P1:9", "m:mar"], ["P1:-1", "m:mar"], ["P1:x", "m:mar"], ["P9:1", "m:mar"], ["P1:1", "m:nada"], ["P1:1", "z:mar"], ["P1:1", "m"], ["P1", "m:mar"], ["", ""]]:
		_check(not bool(es.decidir(malo[0], malo[1])["ok"]), "%s no existe" % [malo])
	m.estado.indicadores["fiscal"] = 0.0
	_check(String(es.decidir("P1:0", "c:cafe").get("razon", "")) == "fiscal_insuficiente", "sin caja no se puede")


func _abrir(d: Dictionary) -> void:
	var m := _obra(d)
	var es := m.mod.estaciones
	es.decidir("P1", "a:completo")
	es.decidir("P1", "m:oficios")
	m.estado.obras_en_curso[0]["dias_totales"] = 700
	var subidas: Array[float] = []
	for i in range(150):
		AyudaRed.avanzar(m, 1)
		for reg in m.estado.aprobacion_regional:
			m.estado.aprobacion_regional[reg] = 50.0
		m.estado.indicadores["aprobacion"] = 50.0
		es.amanecer()
		if _region(m) > 50.05:
			subidas.append(_region(m) - 50.0)
	_check(subidas.size() == 2 and subidas[0] + subidas[1] > 1.65 and subidas[0] + subidas[1] < 1.9, "se celebra al abrir el tramo y al completar la línea (%s)" % [subidas])
	_check(es.de_linea("P1").all(func(e: Dictionary) -> bool: return bool(e["abierta"])), "todas funcionan")
	m.estado.indicadores["fiscal"] = 50.0
	m.estado.indicadores["aprobacion"] = 50.0
	m.estado.aprobacion_regional["metropolitana"] = 50.0
	var p := es.prever("P1:0", "c:biblioteca")
	es.decidir("P1:0", "c:biblioteca")
	_check(is_equal_approx(m.estado.ind("fiscal"), 50.0 - 0.45) and absf(_region(m) - 50.0 - float(p["ap"])) < 0.02 and float(p["ap"]) > 0.0, "en una estación que ya funciona cuesta más y se nota de inmediato (%.3f y %.3f)" % [_region(m) - 50.0, p["ap"]])
	es.decidir("P1:0", "c:quiosco")
	_check(is_zero_approx(float(es.prever("P1:0", "c:biblioteca")["ap"])), "quitar y volver a poner no se celebra dos veces")


func _semana(d: Dictionary) -> void:
	var m := AyudaRed.con_lineas(d, 6, 1, 90)
	var mt := m.mod.metro
	var antes := mt.ahora("P1")
	for que in ["a:completo", "c:cafe"]:
		m.estado.indicadores["fiscal"] = 50.0
		_check(bool(m.mod.estaciones.decidir("P1", que)["ok"]), "%s en toda la línea" % que)
	var luego := mt.ahora("P1")
	_check(float(luego["viajes"]) / float(antes["viajes"]) > 1.05 and float(luego["viajes"]) / float(antes["viajes"]) < 1.09, "atrae viajes (%d y %d)" % [antes["viajes"], luego["viajes"]])
	_check(float(luego["caja"]) > float(antes["caja"]) + 0.01, "el café deja algo de caja por semana")


func _replay(d: Dictionary) -> void:
	var m := AyudaRed.partida_real(d, 2, 90, func(x: MotorTurno) -> void:
		if x.estado.turno_actual % 5 == 0:
			for ln in x.estado.lineas_jugador:
				x.mod.estaciones.decidir("%s:%d" % [ln["id"], x.estado.turno_actual % 4], ["m:mar", "c:quiosco", "a:completo"][x.estado.turno_actual / 5 % 3]))
	_check(not m.mod.estaciones.estado().is_empty(), "la partida real eligió estaciones")
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(d))))
	_check(Partida.reproducir(d, g).estado.calcular_huella() == m.estado.calcular_huella(), "la partida se reproduce idéntica")
	for ent in g["entradas"]:
		if String(ent.get("modulo", "")) == EstacionesIdentidad.MODULO:
			ent["b"] = "x"
	_check(Partida.reproducir(d, g) != null, "con entradas dañadas la partida carga")


func _pantalla(d: Dictionary) -> void:
	for idioma in ["es", "en"]:
		Idioma.aplicar(idioma)
		var m := _obra(d)
		var dicho := [""]
		var p := PanelEstaciones.crear(m, m.estado.lineas_jugador[0], func(t: String) -> void: dicho[0] = t)
		root.add_child(p)
		await process_frame
		(p.find_child("Estacion2", true, false) as Button).pressed.emit()
		(p.find_child("Op_m_mar", true, false) as Button).pressed.emit()
		await process_frame
		_check(is_equal_approx(m.estado.ind("fiscal"), 50.0) and m.mod.estaciones.elegido("P1", 2).is_empty(), "probar es gratis")
		(p.find_child("Poner_m_aqui", true, false) as Button).pressed.emit()
		await process_frame
		_check(m.mod.estaciones.de_estacion("P1", 2)["mural"] == "mar" and String(dicho[0]) != "", "ponerlo lo deja en la estación que miras")
		(p.find_child("Poner_m_todas", true, false) as Button).pressed.emit()
		await process_frame
		_check(m.mod.estaciones.faltan("P1", "m").is_empty() and p.find_child("Poner_m_todas", true, false) == null, "y en todas las que faltan")
		_check(PanelEstaciones.resumen(m, m.estado.lineas_jugador[0]).contains("5"), "resumen")
		p.queue_free()
		await process_frame
		var red := PantallaRed.crear(m)
		root.add_child(red)
		await process_frame
		(red.find_child("EstacionesP1", true, false) as Button).pressed.emit()
		await process_frame
		_check(red.find_child("PanelEstaciones", true, false) != null, "se llega desde «Tus líneas» con la línea en obras")
		red.queue_free()
		await process_frame
	Idioma.aplicar("es")
	var m2 := AyudaRed.con_lineas(d, 6, 1, 60)
	var ficha := PanelLinea.crear(m2, m2.estado.lineas_jugador[0], func(_t: String) -> void: pass, func() -> void: pass)
	root.add_child(ficha)
	await process_frame
	(ficha.find_child("Identidad", true, false) as Button).pressed.emit()
	await process_frame
	_check(ficha.find_child("PanelEstaciones", true, false) != null, "y desde la ficha de una línea que ya funciona")
	ficha.queue_free()
	await process_frame
