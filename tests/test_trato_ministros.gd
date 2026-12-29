extends SceneTree
## Los movimientos internos los hace un ministro (n.º 39): cambia su lealtad y la satisfacción de su partido, lo mismo que se anuncia; lo
## rechazado no cambia nada; hay tope; pesa en el presupuesto y en los encargos; la repetición es idéntica y se ve en el panel.

var _fallos := 0


func _init() -> void:
	_c.call_deferred()


func _check(ok: bool, que: String) -> void:
	if not ok:
		_fallos += 1
		print("FALLO TRATO: ", que)


func _c() -> void:
	var datos := Datos.cargar_todo()
	_acciones(datos)
	_topes(datos)
	_relevo(datos)
	_replay(datos)
	for caso: Array in [[390, "es", 1.0], [360, "en", 1.5]]:
		await _panel(datos, caso)
	Idioma.aplicar("es")
	Ajustes.escala_prueba = 0.0
	print("TRATO %s" % ("OK" if _fallos == 0 else ": %d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)


func _gob(datos: Dictionary) -> MotorTurno:
	var m := AyudaV2.gobierno(datos, 31)
	m.estado.internos_actual = 9
	m.estado.indicadores["capital"] = 60.0
	m.estado.indicadores["riesgo_ejecucion"] = 40.0
	return m


func _aliado(m: MotorTurno, slot: String) -> String:
	## Un aliado con esa cartera como cuota.
	var pid := String(m.coalicion.partidos.keys()[0])
	m.estado.coalicion[pid] = {"satisfaccion": 50.0, "ministros": [slot], "asesores": []}
	return pid


func _acciones(datos: Dictionary) -> void:
	var c: Dictionary = datos["leyes"]["movimientos_internos"]["personas"]
	for caso: Array in [["meta", "meta_salud_1", 1.0], ["subir", "salud", 1.0], ["bajar", "salud", -1.0], ["errores", null, -1.0], ["acelerar", 0, -1.0]]:
		var a := String(caso[0])
		var m := _gob(datos)
		m.obras.iniciar(m.estado, "Obra", 365, "", "", [])
		var p := TratoMinistros.prever(m, a, caso[1])
		var pid := _aliado(m, String(p["cartera"]))
		p = TratoMinistros.prever(m, a, caso[1])
		_check(m.estado.gabinete.has(p["ministro"]) and String(p["aliado"]) == pid, "%s: lo hace alguien del gabinete y se sabe de quién es la cartera" % a)
		_check(signf(float(p["lealtad"])) == float(caso[2]) and is_equal_approx(float(p["lealtad"]), float(c[a]["lealtad"])), "%s: %s la lealtad" % [a, "sube" if float(caso[2]) > 0.0 else "baja"])
		var h := m.estado.calcular_huella()
		TratoMinistros.prever(m, a, caso[1])
		_check(m.estado.calcular_huella() == h, "%s: prever no cambia nada" % a)
		var r: Dictionary
		match a:
			"meta": r = m.buscar_meta(String(caso[1]))
			"errores": r = m.reducir_errores()
			"acelerar": r = m.acelerar_proyecto(0)
			_: r = m.ajustar_sector("salud", 1 if a == "subir" else -1)
		_check(bool(r["ok"]) and is_equal_approx(m.mod.consultas.lealtad(String(p["cartera"])), float(p["lealtad"])), "%s: la lealtad cambia lo anunciado" % a)
		_check(is_equal_approx(float(m.estado.coalicion[pid]["satisfaccion"]) - 50.0, float(c[a]["partido"])), "%s: y su partido también" % a)
		var solo := (m.estado.extra["consultas"]["leal"] as Dictionary).keys()
		_check(solo == [p["cartera"]], "%s: solo cambia quien lo hizo (%s)" % [a, solo])
	var x := _gob(datos)
	_check(TratoMinistros.quien(x, "subir", "salud") == x.gabinete.titular("salud") and TratoMinistros.quien(x, "meta", "meta_vivienda_1") == x.gabinete.titular("vivienda"), "cada sector, su titular")
	var hospital := String(datos["cartas"].filter(func(c: Dictionary) -> bool: return String(c["categoria"]) == "salud")[0]["id"])
	x.obras.iniciar(x.estado, "Hospital", 365, "", hospital, [])
	x.obras.iniciar(x.estado, "Sin carta", 365, "", "", [])
	_check(TratoMinistros.quien(x, "acelerar", 0) == x.gabinete.titular("salud") and TratoMinistros.quien(x, "acelerar", 1) == x.gabinete.titular("obras"), "la obra la apura el ministro de su carta")
	x.estado.obras_en_curso.clear()
	var peor := TratoMinistros.quien(x, "errores")
	_check(x.estado.gabinete.all(func(id: String) -> bool: return float(x.catalogo_ministros[id]["bono_ejecucion"]) >= float(x.catalogo_ministros[peor]["bono_ejecucion"])), "se revisa a quien peor ejecuta")
	x.estado.indices_sector["salud"] = float(datos["leyes"]["movimientos_internos"]["ajustar_sector"]["max"])
	_check(not bool(x.ajustar_sector("salud", 1)["ok"]) and x.mod.consultas.lealtad(x.gabinete.slot_de(x.gabinete.titular("salud"))) == 0.0, "con el índice al máximo no pasa nada")
	x.estado.internos_actual = 0
	var h0 := x.estado.calcular_huella()
	for r: Dictionary in [x.ajustar_sector("salud", 1), x.buscar_meta("meta_salud_1"), x.reducir_errores(), x.acelerar_proyecto(0)]:
		_check(not bool(r["ok"]), "sin movimientos no se puede")
	_check(x.estado.calcular_huella() == h0 and x.mod.consultas.lealtad(x.gabinete.slot_de(x.gabinete.titular("salud"))) == 0.0, "lo rechazado no cambia el trato")


func _topes(datos: Dictionary) -> void:
	var m := _gob(datos)
	var tit := m.gabinete.titular("salud")
	var slot := m.gabinete.slot_de(tit)
	var pid := _aliado(m, slot)
	var f0 := m.presupuesto.fraccion_alineada(slot)
	for i in 30:
		TratoMinistros.aplicar(m, "subir", "salud")
	_check(is_equal_approx(m.mod.consultas.lealtad(slot), m.mod.consultas.tope()) and float(m.estado.coalicion[pid]["satisfaccion"]) <= 100.0, "la lealtad y el partido tienen tope")
	_check(is_zero_approx(float(TratoMinistros.prever(m, "subir", "salud")["lealtad"])), "en el tope no promete más")
	_check(m.presupuesto.fraccion_alineada(slot) > f0, "un ministro leal sigue más tus prioridades")
	for i in 60:
		TratoMinistros.aplicar(m, "bajar", "salud")
	_check(is_equal_approx(m.mod.consultas.lealtad(slot), -m.mod.consultas.tope()) and m.mod.consultas.recargo_delegacion(tit) > 0.0, "uno resentido falla más en los encargos")
	_check(float(m.estado.coalicion[pid]["satisfaccion"]) == 0.0, "el partido no baja de cero")


func _relevo(datos: Dictionary) -> void:
	## Quien asume empieza en cero, el dolido se recuerda, los votos del aliado cambian al tiro y no se insiste siempre con la misma cartera.
	var m := _gob(datos)
	var slot := m.gabinete.slot_de(m.gabinete.titular("salud"))
	m.mod.consultas.sumar_lealtad(slot, -25.0)
	_check(m.mod.consultas.dolidos() == 1, "un ministro muy resentido cuenta como dolido")
	_check(not m.gabinete.revisar_renuncia(slot, true).is_empty() and m.mod.consultas.lealtad(slot) == 0.0 and m.mod.consultas.dolidos() == 1, "quien asume empieza en cero y el que se fue sigue dolido")
	m.mod.consultas.sumar_lealtad(slot, -2.0)
	_check(m.mod.consultas.dolidos() == 1, "un roce chico no deja dolido a nadie")
	var g1: Array = m.estado.gabinete.duplicate()  # cambiar a alguien y volver a nombrarlo no le borra el enojo ni lo cuenta como si se hubiera ido
	var uno := m.gabinete.de_ministerio(slot)
	var otro := String((m.catalogo_ministros.keys() as Array).filter(func(x: String) -> bool: return m.gabinete.slot_de(x) == slot and x != uno and not (m.estado.extra["consultas"].get("fueron", {}) as Dictionary).has(x))[0])
	var g2: Array = g1.map(func(x: String) -> String: return otro if x == uno else x)
	m.mod.consultas.sumar_lealtad(slot, -20.0)
	var enojo := m.mod.consultas.lealtad(slot)
	m.mod.consultas.relevo(g1, g2)
	_check(m.mod.consultas.lealtad(slot) == 0.0 and m.mod.consultas.dolidos() == 2, "el reemplazo parte de cero y el anterior queda dolido")
	m.mod.consultas.relevo(g2, g1)
	_check(is_equal_approx(m.mod.consultas.lealtad(slot), enojo) and m.mod.consultas.dolidos() == 2, "si vuelve, vuelve con su enojo (%.1f)" % m.mod.consultas.lealtad(slot))
	m.mod.consultas.sumar_lealtad(slot, -enojo)
	var pid := _aliado(m, slot)
	m.coalicion._recalcular_apoyo()
	for i in 10:
		TratoMinistros.aplicar(m, "bajar", "salud")
	var antes: Dictionary = m.estado.apoyo_coalicion.duplicate()
	m.coalicion._recalcular_apoyo()
	_check(m.estado.apoyo_coalicion == antes and float(m.estado.coalicion[pid]["satisfaccion"]) < 50.0, "el apoyo en el Congreso queda al día")
	var primero := TratoMinistros.quien(m, "errores")
	for i in 9:
		TratoMinistros.aplicar(m, "errores")
	_check(TratoMinistros.quien(m, "errores") != primero, "tras muchas revisiones le toca a otra cartera")
	_check(m.mod.consultas.lealtad(m.gabinete.slot_de(primero)) > float(datos["leyes"]["consultas_ministros"]["dolido_bajo"]), "y no queda dolido solo por eso")
	var viejo := _gob(datos)
	viejo.estado.partido[ReglasGuardado.MARCA] = ReglasGuardado.GABINETE - 1
	_check(TratoMinistros.prever(viejo, "bajar", "salud").is_empty(), "una partida empezada antes de esta regla sigue sin ella")
	m.mod.consultas.sumar_lealtad(slot, -60.0)
	var txt := LineaTrato.aviso(m, "Hecho.", {"trato": TratoMinistros.prever(m, "bajar", "salud")})
	_check(txt.length() > 10, "con la lealtad al tope, el aviso cuenta lo del partido (%s)" % txt)


func _replay(datos: Dictionary) -> void:
	var resp: Array[Dictionary] = []
	for q in datos["ideologia"]["preguntas"]:
		resp.append(q["opciones"][1])
	var m: MotorTurno = null
	var rng := RandomNumberGenerator.new()
	for sd in range(6150, 6170):
		rng.seed = sd
		m = Partida.crear(datos, sd, GeneradorPartido.construir_partido("Tra", "TRA", "metropolitana", resp, datos["ideologia"]))
		for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(m, "codicioso", rng)
			m.terminar_turno()
		if Bots.elegir(m, datos, "codicioso", rng) and m.estado.etapa == "gobierno":
			break
	var cat := ""
	for c in m.gabinete.categorias_activas():
		if m.gabinete.titular(String(c)) != "" and cat == "":
			cat = String(c)
	m.mod.trucos.aplicar("capital", 10.0)
	_check(bool(m.ajustar_sector(cat, 1)["ok"]), "en una partida real se ajusta %s" % cat)
	m.terminar_turno()
	var rep := Partida.reproducir(datos, JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(datos)))))
	_check(rep != null and rep.estado.calcular_huella() == m.estado.calcular_huella(), "al rehacer la partida queda idéntica")


func _panel(datos: Dictionary, caso: Array) -> void:
	Idioma.aplicar(caso[1])
	Ajustes.escala_prueba = caso[2]
	root.size = Vector2i(caso[0], 844)
	root.content_scale_size = root.size
	var m := _gob(datos)
	m.obras.iniciar(m.estado, "Obra", 365, "", "", [])
	var avisos: Array[String] = []
	var c := PanelInternos.crear(m, func(t: String) -> void: avisos.append(t), func() -> void: pass)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(c)
	for i in 4:
		await process_frame
	var tit := m.gabinete.titular("salud")
	var de_obra := (c.find_children("Trato_" + TratoMinistros.quien(m, "acelerar", 0) + "*", "HBoxContainer", true, false) as Array)
	_check(de_obra.any(func(h: Node) -> bool: return h.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text.contains("−1"))), "también al acelerar")
	var filas := c.find_children("Trato_*", "HBoxContainer", true, false)
	_check(filas.size() > 10 and filas.any(func(h: Node) -> bool: return String(h.name).begins_with("Trato_" + tit)), "%s: cada movimiento muestra a quien lo hace (%d)" % [caso, filas.size()])
	for h: Control in filas:
		_check(h.get_global_rect().end.x <= float(caso[0]) + 0.5, "%s: la fila cabe" % str(caso))
		if caso[1] == "en":
			for l: Label in h.find_children("*", "Label", true, false):
				_check(not l.text.to_lower().contains("lealtad") and not l.text.contains("Si "), "en inglés: %s" % l.text)
	var sube := LineaTrato.crear(m, ["subir", "bajar"], "salud").find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	_check(String(sube[1]).contains("+2") and String(sube[2]).contains("−3"), "subir y bajar dicen cada uno lo suyo (%s)" % str(sube))
	var txt := LineaTrato.aviso(m, "Hecho.", m.ajustar_sector("salud", -1))
	_check(txt.contains(LineaTrato.nombre(m, {"ministro": tit})) and txt.length() > 20, "el aviso dice cómo lo tomó (%s)" % txt)
	c.queue_free()
	await process_frame
