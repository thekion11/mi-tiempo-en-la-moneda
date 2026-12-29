extends SceneTree
## Días difíciles en tus líneas (dueño, 26-dic-2026: «Prepara las cinco», idea 5): datos, llegada, cada opción, guardado y pantalla.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO DIAS RED: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	Idioma.aplicar("es")
	var d := Datos.cargar_todo()
	_datos(d)
	_llegada(d)
	_opciones(d)
	_replay(d)
	await _pantalla(d)
	await _resumen(d)
	print("PRUEBA DE DÍAS DIFÍCILES SUPERADA" if _fallos == 0 else "PRUEBA DE DÍAS DIFÍCILES: %d fallos" % _fallos)
	quit(0 if _fallos == 0 else 1)


func _datos(d: Dictionary) -> void:
	var dias: Dictionary = d["leyes"]["dias_red"]["dias"]
	for id in dias:
		var ops: Array = dias[id]["opciones"]
		_check(ops.size() == 3, "%s tiene tres salidas" % id)
		_check(ops.any(func(o: Dictionary) -> bool: return not o.has("reserva") and float(o.get("caja", 0.0)) >= 0.0), "%s tiene una salida sin gasto ni reserva" % id)
		for o in ops:
			var puede_mal: bool = o.has("prob_mal") or o.has("aguanta")
			_check(o.has("bien") and puede_mal == o.has("mal") and puede_mal == o.has("ap_mal"), "%s: «%s» dice cómo sale" % [id, o["texto"]])
	var m := AyudaRed.con_lineas(d, 6, 5, 130)
	for ln in m.estado.lineas_jugador:  # con todo lo que se puede comprar, la salida de reserva alcanza aun en la frecuencia más seguida
		var lin := String(ln["id"])
		var s: Dictionary = m.estado.extra[RedMetro.MODULO][lin]
		s["i"] = (m.mod.metro.de_linea(String(ln["id"]))["minutos"] as Array).size() - 1
		for _k in range(12):
			s["f"] = int(s["f"]) + int(m.mod.metro.lote(lin)["n"])
		_forzar(m, "clasico", lin)
		_check(int(m.mod.dias_red.prever(0)["reserva"]) <= int(m.mod.dias_red.prever(0)["libres"]), "%s: la reserva se puede comprar (%s)" % [lin, m.mod.dias_red.prever(0)])
	for v in ["tren", "tranvia", "bus"]:
		for mes in range(1, 13):
			var n := 0
			for id in dias:
				var x: Dictionary = dias[id]
				if not bool(x.get("urbano", false)) and not x.has("horario") and ((x["vehiculos"] as Array).is_empty() or (x["vehiculos"] as Array).has(v)) and (x["meses"] as Array).is_empty():
					n += 1
			_check(n > 1, "%s en el mes %d: siempre queda un día posible (%d)" % [v, mes, n])


func _forzar(m: MotorTurno, id: String, lin: String = "P1") -> void:
	if not m.estado.extra.has(DiasRed.MODULO):
		m.estado.extra[DiasRed.MODULO] = {"c": m.estado.ciclo, "prox": 9999, "act": {}, "h": []}
	var s := m.mod.metro.estado(lin)
	m.estado.extra[DiasRed.MODULO]["act"] = {"id": id, "lin": lin, "sem": m.eventos.semana_abs(), "c": m.estado.ciclo, "i": s["i"], "n": s["n"]}


func _region(m: MotorTurno) -> float:
	return float(m.estado.aprobacion_regional[RedMetro.region(m, "prop_metro_suroriente")])


func _llegada(d: Dictionary) -> void:
	var vacio := AyudaV2.gobierno(d, 3)
	vacio.mod.dias_red.amanecer()
	_check(not vacio.estado.extra.has(DiasRed.MODULO) and vacio.mod.dias_red.abierto().is_empty(), "sin líneas propias no deja rastro")
	var m := AyudaRed.con_lineas(d, 5, 3, 60)
	var llegan: Array[int] = []
	for i in range(140):
		m.estado.indicadores["aprobacion"] = 50.0
		m.estado.indicadores["fiscal"] = 50.0
		AyudaRed.avanzar(m, 1)
		m.mod.dias_red.amanecer()
		var a := m.mod.dias_red.abierto()
		if not a.is_empty() and int(a["sem"]) == m.eventos.semana_abs():
			llegan.append(int(a["sem"]))
	_check(llegan.size() >= 4, "llegan varios días en tres años (%d)" % llegan.size())
	for k in range(1, llegan.size()):
		_check(llegan[k] - llegan[k - 1] >= int(d["leyes"]["dias_red"]["reglas"]["separacion_semanas"]), "separados (%d)" % (llegan[k] - llegan[k - 1]))
	_check(llegan[0] <= 60 + 10 + int(d["leyes"]["dias_red"]["reglas"]["primera_semana"]) + int(d["leyes"]["dias_red"]["reglas"]["azar_primera"]), "el primero llega poco después de abrir (%d)" % llegan[0])
	var h: Array = m.mod.dias_red.estado()["h"]
	var bien_ubicados := h.all(func(x: Dictionary) -> bool: return String(x["id"]) != "concierto_noche")
	_check(bien_ubicados, "sin horario nocturno no llega el día de la línea que abre de noche")
	_check(h.all(func(x: Dictionary) -> bool: return int(x["op"]) == -1 and not bool(x["bien"])), "sin respuesta, sale mal")
	for k in range(1, h.size()):
		_check(h[k]["id"] != h[k - 1]["id"], "no se repite el mismo día seguido")


func _opciones(d: Dictionary) -> void:
	var m := AyudaRed.con_lineas(d, 6, 5, 130)
	var dr := m.mod.dias_red
	for id in d["leyes"]["dias_red"]["dias"]:
		var x: Dictionary = d["leyes"]["dias_red"]["dias"][id]
		var lin := "P5" if (x["vehiculos"] as Array).has("bus") else "P1"
		for k in range(3):
			for reserva in [0, 40]:
				m.estado.indicadores["fiscal"] = 50.0
				m.estado.indicadores["aprobacion"] = 50.0
				_forzar(m, id, lin)
				var s: Dictionary = m.estado.extra[RedMetro.MODULO][lin]
				s["f"] = m.mod.metro.trenes_para(lin, int(s["i"])) + reserva
				var p := dr.prever(k)
				_check(bool(p["puede"]) or (reserva == 0 and String(p["razon"]) == "dia_red_sin_reserva"), "%s/%d se puede con reserva (%s)" % [id, k, p["razon"]])
				var antes := _region(m)
				var r := dr.decidir(k)
				_check(bool(r["ok"]) == bool(p["puede"]), "%s/%d: lo previsto es lo que pasa" % [id, k])
				if bool(r["ok"]):
					_check(is_equal_approx(float(r["ap"]), float(p["ap"] if bool(r["bien"]) else p["ap_mal"])) and is_equal_approx(m.estado.ind("fiscal"), 50.0 + float(p["caja"])), "%s/%d aplica lo que dijo" % [id, k])
					if lin == "P1":
						_check(absf(_region(m) - antes - float(r["ap"])) < 0.06, "%s/%d: la región cambia lo que dice la pantalla (%.2f y %.2f)" % [id, k, _region(m) - antes, r["ap"]])
					_check(dr.abierto().is_empty() and String(dr.decidir(k).get("razon", "")) == "dia_red_cerrado", "%s/%d se responde una vez" % [id, k])
	# usar la reserva la deja en revisión; una línea llena no aguanta; sin caja no se gasta
	m.estado.indicadores["fiscal"] = 50.0
	_forzar(m, "clasico")
	var sm: Dictionary = m.estado.extra[RedMetro.MODULO]["P1"]
	sm.erase("t")
	sm["f"] = m.mod.metro.corriendo("P1", int(sm["i"]), float(sm["p"])) + int(dr.prever(0)["reserva"])
	_check(bool(dr.decidir(0)["ok"]) and m.mod.metro.reserva("P1") == 0, "los vehículos usados quedan en revisión")
	_forzar(m, "clasico")
	_check(String(dr.prever(0)["razon"]) == "dia_red_sin_reserva", "y no se pueden volver a usar enseguida")
	sm["t"][0] = m.eventos.semana_abs()
	_check(m.mod.metro.reserva("P1") > 0, "vuelven cuando termina la revisión")
	_forzar(m, "clasico")
	var libres := int(dr.prever(0)["libres"])
	(m.estado.extra[RedMetro.MODULO]["P1"] as Dictionary)["i"] = 0
	_check(int(dr.prever(0)["libres"]) == libres, "bajar la frecuencia esa misma semana no regala reserva")
	_forzar(m, "clasico")
	_check(float(dr.prever(2)["ocupacion"]) > float(dr.prever(2)["aguanta"]) and not bool(dr.decidir(2)["bien"]), "una línea llena no aguanta el clásico")
	_forzar(m, "falla_electrica")
	m.estado.indicadores["fiscal"] = 0.0
	_check(String(dr.decidir(0).get("razon", "")) == "fiscal_insuficiente" and bool(dr.prever(2)["puede"]), "sin caja queda la salida gratis")
	_forzar(m, "temporal")
	_check(bool(dr.decidir(0)["bien"]) and not bool(dr.estado()["h"][-1]["bien"]), "cerrar la estación sale como se esperaba, pero no cuenta como un día bueno")
	_forzar(m, "falla_electrica")
	for malo in [-1, 3, 99]:
		_check(not bool(dr.decidir(malo)["ok"]), "opción %d no existe" % malo)
	m.estado.ciclo += 1
	_check(dr.abierto().is_empty(), "un día de otro gobierno no se responde ni se cobra")


func _replay(d: Dictionary) -> void:
	## Una partida de verdad con días respondidos y sin responder se reproduce idéntica; con entradas dañadas, carga igual.
	var m := AyudaRed.partida_con_linea(d, func(x: MotorTurno) -> void:
		if x.estado.turno_actual % 2 == 0:
			BotsSistemas.dia_red(x), 40)
	_check(not (m.mod.dias_red.estado().get("h", []) as Array).is_empty(), "la partida real tuvo días difíciles (semana %d)" % m.estado.turno_actual)
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(d))))
	_check(Partida.reproducir(d, g).estado.calcular_huella() == m.estado.calcular_huella(), "la partida se reproduce idéntica")
	for ent in g["entradas"]:
		if String(ent.get("modulo", "")) == DiasRed.MODULO:
			ent["b"] = "x"
	_check(Partida.reproducir(d, g) != null, "con entradas dañadas la partida carga")


func _pantalla(d: Dictionary) -> void:
	var m := AyudaRed.con_lineas(d, 7, 2, 60)
	for idioma in ["es", "en"]:
		Idioma.aplicar(idioma)
		for id in d["leyes"]["dias_red"]["dias"]:
			m.estado.indicadores["fiscal"] = 50.0
			_forzar(m, id)
			_check(PanelDiaRed.titulo(m).contains("(P1)") and not PanelDiaRed.linea(m).is_empty(), "%s avisa" % id)
			var dicho := [""]
			var p := PanelDiaRed.crear(m, func(t: String) -> void: dicho[0] = t)
			root.add_child(p)
			await process_frame
			for l in p.find_children("*", "Label", true, false):
				_check(not (l as Label).text.contains("{") and not (l as Label).text.contains("%s"), "%s/%s deja una marca sin llenar: %s" % [id, idioma, (l as Label).text])
			_mano(m, p, id)
			var hecho := false
			for k in range(3):
				var b: Button = p.find_child("Opcion%d" % k, true, false)
				if hecho:
					continue
				b.pressed.emit()
				var jugar: Button = p.find_child("Jugar", true, false)
				_check(jugar.disabled != bool(m.mod.dias_red.prever(k)["puede"]) and not m.mod.dias_red.abierto().is_empty(), "%s: tocar una carta solo la elige" % id)
				if not jugar.disabled:
					jugar.pressed.emit()
					hecho = true
			for i in range(30):
				await process_frame
			var fin: Button = p.find_child("Cerrar", true, false)
			_check(fin != null and m.mod.dias_red.abierto().is_empty(), "%s se responde en la pantalla" % id)
			if fin != null:
				(p.get_meta("atras") as Callable).call()  # el botón Atrás avisa igual que «Seguir»
			await process_frame
			_check(String(dicho[0]) != "", "%s cuenta cómo salió" % id)
	Idioma.aplicar("es")


func _mano(m: MotorTurno, p: PanelDiaRed, id: String) -> void:
	## Cada carta dice lo que el motor haría, con su dibujo; sin elegir una, no se juega.
	var jugar: Button = p.find_child("Jugar", true, false)
	_check(jugar.disabled, "%s: sin elegir no se juega" % id)
	jugar.pressed.emit()
	_check(not m.mod.dias_red.abierto().is_empty(), "%s: jugar sin elegir no decide" % id)
	_check(p._detalle.text.contains("(%s)" % Tema.dec_signo(m.mod.dias_red.sin_respuesta(), 1)) and m.mod.dias_red.sin_respuesta() < 0.0, "%s: dice lo que pasa si no respondes" % id)
	var fuente := FileAccess.get_file_as_string("res://game/componentes/arte_salida.gd")
	for k in range(3):
		var x := m.mod.dias_red.prever(k)
		var c: CartaMano = p.find_child("CartaOpcion%d" % k, true, false)
		var motivo := String(c.dibujo.get_bound_arguments()[0])
		_check(motivo == ArteSalida.DE_DIA[id][k] and fuente.count("\"%s\"" % motivo.trim_suffix("_noche")) > ArteSalida.DE_DIA.values().reduce(func(n: int, v: Array) -> int: return n + v.count(motivo.trim_suffix("_noche")), 0), "%s/%d tiene su dibujo" % [id, k])
		var dice := c._boton.accessibility_name
		var aguanta: bool = float(x["aguanta"]) <= 0.0 or float(x["ocupacion"]) <= float(x["aguanta"])
		var ap := float(x["ap"] if aguanta else x["ap_mal"])
		var f := AyudaRed.fichas(c)
		_check(absf(ap) < 0.05 or f.get(Idioma.t("Aprob. %s") % Tema.dec_signo(ap, 1), 0) == int(signf(ap)), "%s/%d dice su aprobación, verde o roja (%s)" % [id, k, f])
		_check(AyudaRed.ficha_caja_mal(c, x, m.estado.ind("fiscal")) == "", "%s/%d dice lo que cuesta (%s, %s)" % [id, k, f, x["caja"]])
		_check(f.has(Idioma.t("Va muy llena")) == not aguanta, "%s/%d dice si la línea no da abasto (%s)" % [id, k, f])
		var usa := int(x["reserva"])
		_check(f.has(Idioma.t("Falta reserva")) == (usa > int(x["libres"])) and f.has(Idioma.t("Usa %d de reserva") % usa) == (usa > 0 and usa <= int(x["libres"])), "%s/%d dice la reserva que pide (%s)" % [id, k, f])
		_check((c._arte.modulate == Color.WHITE) == bool(x["puede"]), "%s/%d se ve apagada solo si no se puede" % [id, k])
		_check((motivo.ends_with("_noche") or motivo.begins_with("noche_")) == (id.begins_with("concierto") and motivo != "boleta"), "%s/%d es de día o de noche" % [id, k])
		_check(dice.contains(Idioma.t("Riesgo %s") % Tema.pct_frac(float(x["prob_mal"]))) == (float(x["prob_mal"]) > 0.0), "%s/%d dice su riesgo (%s)" % [id, k, dice])
		_check(dice.contains(Idioma.t("Hoy no se puede")) != bool(x["puede"]), "%s/%d dice si se puede (%s)" % [id, k, dice])
		c._boton.pressed.emit()
		_check(p._detalle.text == p._nota(x) and c.elegida, "%s/%d explica la carta tocada" % [id, k])
		_check(c.mouse_filter == Control.MOUSE_FILTER_PASS and c._boton.mouse_filter == Control.MOUSE_FILTER_PASS, "deslizar sobre la carta mueve la hoja")
	m.estado.indicadores["fiscal"] = 0.1  # con algo de caja, lo que falta no es todo el costo
	p._elegir(0)
	for k in range(3):
		var x := m.mod.dias_red.prever(k)
		if String(x["razon"]) == "fiscal_insuficiente":
			p._elegir(k)
			_check(jugar.disabled and AyudaRed.ficha_caja_mal(p.find_child("CartaOpcion%d" % k, true, false), x, m.estado.ind("fiscal")) == "", "%s/%d: sin caja lo dice la carta" % [id, k])
	m.estado.indicadores["fiscal"] = 50.0
	p._elegir(-1)


func _resumen(d: Dictionary) -> void:
	## En el resumen de la semana, «Ir: un día difícil…» abre el día (el repaso del 27-dic halló que no abría nada).
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var m := AyudaRed.con_lineas(d, 7, 2, 60)
	_forzar(m, "clasico")
	main.motor = m
	main.mostrar_dia()
	await process_frame
	var dia: PantallaDia = main._pantalla
	for h in dia._capa.get_children():
		if h is DialogoPersonaje:
			h.free()
	var dlg := AsistenteSemana.abrir(dia)
	dlg.saltar()
	await process_frame
	dlg.elegir(0)
	for _i in range(20):
		await process_frame
	_check(dia._capa.find_child("PanelDiaRed", true, false) != null, "el resumen de la semana lleva al día difícil")
	main.queue_free()
	await process_frame
