extends SceneTree
## Imprevistos en la obra de tus líneas (dueño, 26-dic-2026: «Prepara las cinco», idea 4): datos, llegada, cada opción, plazos, vitrinas,
## guardado y pantalla.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO IMPREVISTOS: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	Idioma.aplicar("es")
	var d := Datos.cargar_todo()
	_datos(d)
	_llegada(d)
	_opciones(d)
	_promesas(d)
	_marca(d)
	_replay(d)
	await _pantalla(d)
	print("PRUEBA DE IMPREVISTOS EN LA OBRA SUPERADA" if _fallos == 0 else "PRUEBA DE IMPREVISTOS EN LA OBRA: %d fallos" % _fallos)
	quit(0 if _fallos == 0 else 1)


func _obras(d: Dictionary, n: int, semilla: int = 6) -> MotorTurno:
	## Gobierno con `n` líneas recién aprobadas y sus plazos de verdad.
	var m := AyudaRed.con_lineas(d, semilla, n, 0, 1100)
	for ob in m.estado.obras_en_curso:
		ob["dias_avanzados"] = 0
	return m


func _forzar(m: MotorTurno, id: String, k: int = 0) -> void:
	if not m.estado.extra.has(ImprevistosObra.MODULO):
		m.estado.extra[ImprevistosObra.MODULO] = {"o": {}, "act": {}, "h": []}
	var ob: Dictionary = m.estado.obras_en_curso[k]
	m.estado.extra[ImprevistosObra.MODULO]["act"] = {"id": id, "ob": ob["id"], "lin": ob["linea"], "est": 1, "sem": m.eventos.semana_abs(), "c": m.estado.ciclo}
	ob["pausa"] = 3


func _region(m: MotorTurno) -> float:
	return float(m.estado.aprobacion_regional[RedMetro.region(m, "prop_metro_suroriente")])


func _datos(d: Dictionary) -> void:
	var c: Dictionary = d["leyes"]["imprevistos_obra"]
	for id in c["casos"]:
		var x: Dictionary = c["casos"][id]
		var ops: Array = x["opciones"]
		_check(ops.size() == 3 and float(ops[int(x["calma"])].get("caja", 0.0)) == 0.0 and not ops[int(x["calma"])].has("prob_mal"), "%s: tres salidas y la que toma el equipo no cuesta ni arriesga" % id)
		_check(not _domina(ops), "%s: ninguna salida gana en todo" % id)
		_check(ops.any(func(o: Dictionary) -> bool: return float(o.get("caja", 0.0)) < 0.0) and int(ops.map(func(o: Dictionary) -> int: return int(o["semanas"])).max()) >= 7, "%s: se elige entre plazo y costo" % id)
		for o in ops:
			_check(o.has("bien") and o.has("prob_mal") == o.has("mal") and o.has("mal") == o.has("ap_mal") and o.has("mal") == o.has("semanas_mal"), "%s: «%s» dice cómo sale" % [id, o["texto"]])
	_reparto(c["casos"])
	for p in d["propuestas"]:
		for v in p["variantes"]:
			var donde: Array = c["donde"][p["id"]][v["id"]]
			var n: int = (c["casos"] as Dictionary).values().filter(func(x: Dictionary) -> bool: return int(v["expropiaciones"]) >= int(x.get("expropiaciones", 0)) and (x["donde"] as Array).any(func(y: Variant) -> bool: return donde.has(y))).size()
			_check(n >= 5, "%s %s: bastantes imprevistos posibles (%d)" % [p["id"], v["id"], n])
			_check(not bool(v["elevada"]) or donde.has("elevada"), "%s %s va en altura" % [p["id"], v["id"]])


func _domina(ops: Array) -> bool:
	## ¿Hay una salida al menos igual de buena que otra en plazo, caja y aprobación (en promedio)? Entonces no hay decisión.
	var v := ops.map(func(o: Dictionary) -> Array:
		var mal := float(o.get("prob_mal", 0.0))
		return [-lerpf(float(o["semanas"]), float(o.get("semanas_mal", 0)), mal), float(o.get("caja", 0.0)), lerpf(float(o["ap"]), float(o.get("ap_mal", 0.0)), mal) + (1.8 if o.has("marca") else 0.0)])
	for x: Array in v:
		for y: Array in v:
			if x != y and x[0] >= y[0] and x[1] >= y[1] and x[2] >= y[2]:
				return true
	return false


func _reparto(casos: Dictionary) -> void:
	## Esperar, pagar y arriesgarse convienen cada una en varias situaciones, según cuánto valga la caja para quien juega. Una semana de atraso
	## vale entre 0,03 (tranvía) y 0,06 (Metro) puntos de aprobación, medido el 28-dic-2026 con 208 semanas por delante, y una marca, 1.
	var veces := {"espera": {}, "paga": {}, "arriesga": {}}
	for caja: float in [0.0, 0.5, 1.0, 1.5]:
		for id: String in casos:
			var mejor := -INF
			var cual := ""
			var ops: Array = casos[id]["opciones"]
			for k in range(ops.size()):
				var o: Dictionary = ops[k]
				var mal := float(o.get("prob_mal", 0.0))
				var v := lerpf(float(o["ap"]) * 0.6 - 0.05 * float(o["semanas"]), float(o.get("ap_mal", 0.0)) - 0.05 * float(o.get("semanas_mal", 0)), mal) + caja * float(o.get("caja", 0.0)) + (1.0 if o.has("marca") else 0.0)
				if v > mejor:
					mejor = v
					cual = "espera" if k == int(casos[id]["calma"]) else ("paga" if float(o.get("caja", 0.0)) < 0.0 else "arriesga")
			veces[cual][id] = true
	for cual: String in veces:
		_check((veces[cual] as Dictionary).size() >= 4, "%s conviene en varias situaciones (%s)" % [cual, veces[cual].keys()])


func _promesas(d: Dictionary) -> void:
	## Cifras escritas a mano, no las que calcula el mismo código: tamaño de la obra, riesgo, región y lo que dicen la pantalla y la asistente.
	var m := _obras(d, 1)
	var im := m.mod.imprevistos
	var ob: Dictionary = m.estado.obras_en_curso[0]
	m.estado.indicadores["fiscal"] = 50.0
	for x: Array in [[1300, 14, -1.5, 18], [780, 8, -0.9, 11], [100, 8, -0.9, 11], [2600, 17, -1.8, 22]]:
		ob["dias_totales"] = x[0]
		_forzar(m, "vasijas")
		_check(int(im.prever(0)["semanas"]) == int(x[1]) and is_equal_approx(float(im.prever(1)["caja"]), float(x[2])) and int(im.prever(2)["semanas_mal"]) == int(x[3]), "una obra de %d días se detiene %d semanas (%s)" % [x[0], x[1], im.prever(0)["semanas"]])
	ob["dias_totales"] = 1300
	var malas := 0
	for i in range(400):  # vasijas, salida 2: 22 % de que salga mal
		m.estado.turno_actual = i % 200
		m.estado.ciclo = 1 + i / 200
		m.estado.semilla = 100 + i
		_forzar(m, "vasijas")
		malas += 0 if bool(im.decidir(2)["bien"]) else 1
	_check(malas > 60 and malas < 116, "sale mal más o menos lo que anuncia (%d de 400, se anuncian 88)" % malas)
	malas = 0
	m.estado.semilla = 77
	m.estado.ciclo = 1
	for i in range(200):  # en la misma obra, cada imprevisto tiene su propia suerte
		m.estado.turno_actual = i
		_forzar(m, "vasijas")
		malas += 0 if bool(im.decidir(2)["bien"]) else 1
	_check(malas > 22 and malas < 66, "en la misma obra no sale siempre igual (%d de 200, se anuncian 44)" % malas)
	m.estado.turno_actual = 20
	_forzar(m, "vasijas")
	var nota := PanelImprevisto.crear(m, func(_t: String) -> void: pass) as PanelImprevisto
	nota._dia = im.abierto()
	_check(nota._nota(im.prever(1)).contains("Cuesta 1,5 de caja.") and nota._nota(im.prever(2)).contains("22 % de que salga mal"), "la pantalla dice precio y riesgo (%s)" % nota._nota(im.prever(2)))
	_check(not nota._nota(im.prever(0)).contains("Ya no alcanzarías"), "con tiempo no asusta")
	m.estado.turno_actual = m.turnos_mandato() - nota._abre(0) - 2
	_check(nota._nota(im.prever(0)).contains("Ya no alcanzarías a inaugurarla") and nota._nota(im.prever(2)).contains("Si sale mal, ya no alcanzarías"), "avisa cuando no alcanzas a inaugurar")
	nota.free()
	m.estado.turno_actual = 20
	_forzar(m, "vasijas")
	for i in range(3):
		m.estado.turno_actual += 1
		im.amanecer()
	_check(int(ob["pausa"]) == 14 and String(PanelImprevisto.linea(m).get("texto", "")).contains("Nadie respondió") and String(PanelImprevisto.linea(m).get("texto", "")).contains("17 semanas"), "la asistente cuenta que decidió el equipo, con la espera (%s)" % [PanelImprevisto.linea(m)])
	var t := _obras(d, 4)  # la cuarta es el tren a Valparaíso: opina el barrio de Santiago
	for reg in t.estado.aprobacion_regional:
		t.estado.aprobacion_regional[reg] = 50.0
	t.estado.indicadores["fiscal"] = 50.0
	_forzar(t, "viaducto", 3)
	t.mod.imprevistos.decidir(0)
	_check(float(t.estado.aprobacion_regional["metropolitana"]) > float(t.estado.aprobacion_regional["valparaiso"]) + 0.3, "en el tren opina el barrio de Santiago (%s)" % [t.estado.aprobacion_regional])


func _llegada(d: Dictionary) -> void:
	var vacio := AyudaV2.gobierno(d, 3)
	vacio.mod.imprevistos.amanecer()
	_check(not vacio.estado.extra.has(ImprevistosObra.MODULO), "sin líneas propias no deja rastro")
	var vistos := {}
	for semilla in range(1, 7):
		var m := _obras(d, 3, semilla)
		var im := m.mod.imprevistos
		var detenida := {}
		var ultimo := -99
		for i in range(330):
			m.estado.indicadores["aprobacion"] = 50.0
			var antes := {}
			for ob in m.estado.obras_en_curso:
				antes[ob["id"]] = [int(ob["dias_avanzados"]), int(ob.get("pausa", 0))]
			AyudaRed.avanzar(m, 1)
			for ob in m.estado.obras_en_curso:
				if int(antes[ob["id"]][1]) > 0:
					_check(int(ob["dias_avanzados"]) == int(antes[ob["id"]][0]) and int(ob["pausa"]) == int(antes[ob["id"]][1]) - 1, "detenida no avanza")
					detenida[ob["id"]] = true
			im.amanecer()
			var a := im.abierto()
			if not a.is_empty():
				vistos[a["id"]] = true
				if int(a["sem"]) == m.eventos.semana_abs():
					_check(int(a["sem"]) - ultimo >= int(d["leyes"]["imprevistos_obra"]["reglas"]["separacion_semanas"]) and m.mod.dias_red.abierto().is_empty(), "no llegan pegados ni junto a un día difícil")
					_check(float(a["obra"]["dias_avanzados"]) >= 0.21 * float(a["obra"]["dias_totales"]) or bool(a["datos"].get("antes", false)), "en la licitación no hay excavaciones (%s)" % a["id"])
				ultimo = m.eventos.semana_abs()
				_check(int(a["est"]) < (a["linea"]["estaciones"] as Array).size() and int(a["est"]) >= (m.mod.metro.estaciones_abiertas(String(a["lin"])) if m.mod.metro.funciona(String(a["lin"])) else 0), "pasa donde sigue la obra")
		var h: Array = im.estado()["h"]
		_check(h.size() >= 3 and h.size() <= 6 and detenida.size() == 3, "entre uno y dos por obra (%d)" % h.size())
		_check(h.all(func(x: Dictionary) -> bool: return int(x["op"]) == -1 and float(x["ap"]) == 0.0 and int(x["s"]) > 0 and int(x["v"]) == 0), "sin respuesta decide el equipo: demora, sin costo ni aplauso")
		_check(m.estado.obras_en_curso.is_empty(), "todas las obras terminan (%d sin terminar)" % m.estado.obras_en_curso.size())
		for ln in m.estado.lineas_jugador:
			var ids: Array = h.filter(func(x: Dictionary) -> bool: return x["lin"] == ln["id"]).map(func(x: Dictionary) -> String: return x["id"])
			_check(ids.size() < 2 or ids[0] != ids[1], "no se repite en la misma obra")
		var todos := {}
		for x in h:
			todos[x["id"]] = true
		_check(todos.size() == h.size(), "no se repite en el mismo gobierno")
		LiberarMotor.liberar(m)
	_check(vistos.size() >= 6, "salen situaciones variadas (%s)" % [vistos.keys()])
	var viejo := _obras(d, 1)  # una partida guardada antes de esto, con la obra a la mitad: no recibe de golpe los que se saltó
	viejo.estado.obras_en_curso[0]["dias_avanzados"] = 500
	viejo.mod.imprevistos.amanecer()
	_check(viejo.mod.imprevistos.abierto().is_empty(), "una obra avanzada de una partida anterior no se detiene de golpe")


func _opciones(d: Dictionary) -> void:
	var m := _obras(d, 1)
	var im := m.mod.imprevistos
	var ob: Dictionary = m.estado.obras_en_curso[0]
	for id in d["leyes"]["imprevistos_obra"]["casos"]:
		for k in range(3):
			for semana in range(3):  # el azar cambia con la semana: se ven los dos finales
				m.estado.turno_actual += 1
				m.estado.indicadores["fiscal"] = 50.0
				m.estado.indicadores["aprobacion"] = 50.0
				for reg in m.estado.aprobacion_regional:
					m.estado.aprobacion_regional[reg] = 50.0
				_forzar(m, id)
				var p := im.prever(k)
				var antes := _region(m)
				var r := im.decidir(k)
				_check(bool(r["ok"]) and is_equal_approx(m.estado.ind("fiscal"), 50.0 + float(p["caja"])), "%s/%d cobra lo que dijo" % [id, k])
				_check(int(ob["pausa"]) == int(p["semanas"] if bool(r["bien"]) else p["semanas_mal"]) and int(r["semanas"]) == int(ob["pausa"]), "%s/%d detiene lo que dijo" % [id, k])
				_check(absf(_region(m) - antes - float(p["ap"] if bool(r["bien"]) else p["ap_mal"])) < 0.06, "%s/%d mueve la región lo que dijo (%.2f)" % [id, k, _region(m) - antes])
				_check(String(im.decidir(k).get("razon", "")) == "imprevisto_cerrado", "%s/%d se responde una vez" % [id, k])
	_forzar(m, "vasijas")
	m.estado.indicadores["fiscal"] = 0.0
	_check(String(im.decidir(1).get("razon", "")) == "fiscal_insuficiente" and bool(im.prever(0)["puede"]), "sin caja se puede esperar")
	m.estado.internos_actual = 9
	_check(String(m.acelerar_proyecto(0).get("razon", "")) == "obra_detenida" and m.estado.internos_actual == 9, "una obra detenida no se acelera ni se cobra")
	var sem0 := int(ObrasVista.estimacion(m, ob)["semanas"])
	ob["pausa"] = 0
	_check(sem0 == int(ObrasVista.estimacion(m, ob)["semanas"]) + 3, "la fecha estimada cuenta lo detenido")
	_check(bool(ObrasVista.proxima_apertura(m, ob)["tramo"]), "el Metro abre primero un tramo")
	for malo in [-1, 3, 99]:
		_check(not bool(im.decidir(malo)["ok"]), "opción %d no existe" % malo)
	_forzar(m, "ruido")
	m.estado.ciclo += 1
	_check(im.abierto().is_empty(), "uno de otro gobierno no se responde ni se cobra")
	im.amanecer()
	_check(int(ob["pausa"]) == 0, "ni deja la obra detenida")
	m.estado.ciclo -= 1
	m.estado.extra[ImprevistosObra.MODULO] = {"o": {}, "act": {}, "h": []}
	m.estado.turno_actual = m.turnos_mandato() - 1
	for av in range(0, 1000, 50):
		ob["dias_avanzados"] = av
		im.amanecer()
	_check(im.abierto().is_empty(), "en las últimas semanas ya no llega ninguno")


func _marca(d: Dictionary) -> void:
	## Lo rescatado se celebra una sola vez, cuando abre su estación.
	var m := _obras(d, 1)
	var im := m.mod.imprevistos
	_forzar(m, "vasijas")
	_check(String(im.decidir(0)["marca"]) != "" and not bool(im.de_linea("P1")["marcas"][0]["abierta"]), "el rescate deja una vitrina por abrir")
	im.amanecer()
	_check(not bool(im.de_linea("P1")["marcas"][0]["abierta"]), "todavía no abre")
	m.estado.obras_en_curso[0]["dias_totales"] = 210
	AyudaRed.avanzar(m, 70)
	m.estado.indicadores["aprobacion"] = 50.0
	var antes := _region(m)
	im.amanecer()
	_check(bool(im.de_linea("P1")["marcas"][0]["abierta"]) and _region(m) > antes + 0.5, "al abrir la estación, la región lo celebra (%.2f)" % (_region(m) - antes))
	var luego := _region(m)
	im.amanecer()
	_check(is_equal_approx(_region(m), luego), "una sola vez")


func _replay(d: Dictionary) -> void:
	## Una partida de verdad con imprevistos respondidos y sin responder se reproduce idéntica; con entradas dañadas, carga igual.
	var m: MotorTurno = null
	for semilla in range(2, 12):  # la primera que construye una línea antes de la semana 90: cuál es cambia con el balance
		if m != null:
			LiberarMotor.liberar(m)
		m = AyudaRed.partida_real(d, semilla, 90, func(x: MotorTurno) -> void:
			if (x.mod.imprevistos.estado().get("h", []) as Array).size() % 2 == 0:
				BotsSistemas.imprevisto(x))
		if not (m.mod.imprevistos.estado().get("h", []) as Array).is_empty():
			break
	_check((m.mod.imprevistos.estado().get("h", []) as Array).size() > 0, "la partida real tuvo imprevistos (semana %d, %d líneas)" % [m.estado.turno_actual, m.estado.lineas_jugador.size()])
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(d))))
	_check(Partida.reproducir(d, g).estado.calcular_huella() == m.estado.calcular_huella(), "la partida se reproduce idéntica")
	for ent in g["entradas"]:
		if String(ent.get("modulo", "")) == ImprevistosObra.MODULO:
			ent["b"] = "x"
	_check(Partida.reproducir(d, g) != null, "con entradas dañadas la partida carga")


func _pantalla(d: Dictionary) -> void:
	var m := _obras(d, 1)
	for idioma in ["es", "en"]:
		Idioma.aplicar(idioma)
		for id in d["leyes"]["imprevistos_obra"]["casos"]:
			m.estado.indicadores["fiscal"] = 50.0
			_forzar(m, id)
			_check(PanelImprevisto.titulo(m).contains("(P1)") and not PanelImprevisto.linea(m).is_empty() and Pendientes.lista(m).any(func(x: Dictionary) -> bool: return x["pestana"] == "imprevisto"), "%s avisa" % id)
			var dicho := [""]
			var p := PanelImprevisto.crear(m, func(t: String) -> void: dicho[0] = t)
			root.add_child(p)
			await process_frame
			for l in p.find_children("*", "Label", true, false):
				_check(not (l as Label).text.contains("{") and not (l as Label).text.contains("%s") and not (l as Label).text.contains("%d"), "%s/%s deja una marca sin llenar: %s" % [id, idioma, (l as Label).text])
			_mano(m, p, id)
			(p.find_child("Opcion%d" % (Huella.fnv32(id) % 3), true, false) as Button).pressed.emit()
			_check(not m.mod.imprevistos.abierto().is_empty(), "%s: tocar una carta solo la elige" % id)
			(p.find_child("Jugar", true, false) as Button).pressed.emit()
			_check(p._elegida == Huella.fnv32(id) % 3, "%s: se juega la carta elegida" % id)
			for i in range(30):
				await process_frame
			var fin: Button = p.find_child("Cerrar", true, false)
			var paro := int(p._res["semanas"])
			_check(_dice(p, Idioma.t("La obra se detiene %s.") % Tema.cuantos(paro, "semana", "semanas") if paro > 0 else "La obra sigue de inmediato."), "%s: el final dice las semanas que se detuvo" % id)
			_check(fin != null and m.mod.imprevistos.abierto().is_empty(), "%s se responde en la pantalla" % id)
			if fin != null:
				(p.get_meta("atras") as Callable).call()  # el botón Atrás avisa igual que «Seguir»
			await process_frame
			_check(String(dicho[0]) != "", "%s cuenta cómo salió" % id)
	Idioma.aplicar("es")


func _mano(m: MotorTurno, p: PanelImprevisto, id: String) -> void:
	## Cada carta dice lo que el motor haría, con su dibujo; sin elegir una, no se juega.
	var jugar: Button = p.find_child("Jugar", true, false)
	_check(jugar.disabled, "%s: sin elegir no se juega" % id)
	jugar.pressed.emit()
	_check(not m.mod.imprevistos.abierto().is_empty(), "%s: jugar sin elegir no decide" % id)
	var faltan := m.mod.imprevistos.faltan()
	_check(p._detalle.text.contains(Idioma.t("Tienes %d semanas para responder.") % faltan if faltan > 1 else Idioma.t("Es la última semana para responder.")), "%s: dice cuánto espera" % id)
	var fuente := FileAccess.get_file_as_string("res://game/componentes/arte_obra.gd")
	for k in range(3):
		var x := m.mod.imprevistos.prever(k)
		var c: CartaMano = p.find_child("CartaOpcion%d" % k, true, false)
		var motivo := String(c.dibujo.get_bound_arguments()[0])
		_check(motivo == ArteObra.DE_CASO[id][k] and (motivo in ["bombas", "acuerdo", "megafono"] or fuente.count("\"%s\"" % motivo) > ArteObra.DE_CASO.values().reduce(func(n: int, v: Array) -> int: return n + v.count(motivo), 0)), "%s/%d tiene su dibujo" % [id, k])
		var dice := c._boton.accessibility_name
		var f := AyudaRed.fichas(c)
		var ap := float(x["ap"])
		var sem := int(x["semanas"])
		_check(AyudaRed.ficha_caja_mal(c, x, m.estado.ind("fiscal")) == "", "%s/%d dice lo que cuesta (%s, %s)" % [id, k, f, x["caja"]])
		_check((c._arte.modulate == Color.WHITE) == bool(x["puede"]), "%s/%d se ve apagada solo si no se puede" % [id, k])
		_check(dice.contains("+" + Tema.cuantos(int(x["semanas"]), "semana", "semanas") if int(x["semanas"]) > 0 else Idioma.t("Sigue ya")), "%s/%d dice cuánto espera la obra (%s)" % [id, k, dice])
		_check(dice.contains(Idioma.t("Se conserva")) == (float(x["marca"]) > 0.0), "%s/%d dice si queda algo (%s)" % [id, k, dice])
		_check(absf(ap) < 0.05 or f.get(Idioma.t("Aprob. %s") % Tema.dec_signo(ap, 1), 0) == int(signf(ap)), "%s/%d dice su aprobación, verde o roja (%s)" % [id, k, f])
		_check(dice.contains(Idioma.t("Riesgo %s") % Tema.pct_frac(float(x["prob_mal"]))) == (float(x["prob_mal"]) > 0.0), "%s/%d dice su riesgo (%s)" % [id, k, dice])
		_check(dice.contains(Idioma.t("Hoy no se puede")) != bool(x["puede"]), "%s/%d dice si se puede (%s)" % [id, k, dice])
		c._boton.pressed.emit()
		_check(p._detalle.text == p._nota(x) and c.elegida, "%s/%d explica la carta tocada" % [id, k])
		_check(p._detalle.text.contains(Idioma.t("La obra se detiene %s.") % Tema.cuantos(sem, "semana", "semanas") if sem > 0 else Idioma.t("La obra sigue de inmediato.")), "%s/%d: el detalle dice las semanas (%s)" % [id, k, p._detalle.text])
		_check(c.mouse_filter == Control.MOUSE_FILTER_PASS and c._boton.mouse_filter == Control.MOUSE_FILTER_PASS, "deslizar sobre la carta mueve la hoja")
	m.estado.indicadores["fiscal"] = 0.1
	p._elegir(0)
	for k in range(3):
		var x := m.mod.imprevistos.prever(k)
		if String(x["razon"]) == "fiscal_insuficiente":
			p._elegir(k)
			_check(jugar.disabled and AyudaRed.ficha_caja_mal(p.find_child("CartaOpcion%d" % k, true, false), x, m.estado.ind("fiscal")) == "", "%s/%d: sin caja lo dice la carta" % [id, k])
	m.estado.indicadores["fiscal"] = 50.0
	p._elegir(-1)


func _dice(p: Control, texto: String) -> bool:
	return p.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return Idioma.t(l.text).contains(texto) or l.text.contains(texto) or l.text.contains(Idioma.t(texto)))
