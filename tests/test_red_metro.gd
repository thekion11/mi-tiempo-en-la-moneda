extends SceneTree
## Pasajeros en tus líneas (dueño, 26-dic-2026: «Prepara las cinco», idea 1): cuentas, efectos, decisiones, guardado y tablas de cifras.
## Con «-- tabla» imprime la ocupación de cada propuesta con cada frecuencia, para calibrar.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO PASAJEROS: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _tabla(d: Dictionary) -> void:
	var m := AyudaRed.con_lineas(d, 5, 5, int(OS.get_cmdline_user_args()[1]))
	m.mod.metro.amanecer()
	for ln in m.estado.lineas_jugador:
		var id := String(ln["id"])
		var s := m.mod.metro.estado(id)
		print(">> %s %s pob %s km %s flota %s parte %s" % [id, ln["prop"], s["pob"], s["km"], s["f"], s["p"]])
		if not m.mod.metro.funciona(id):
			continue
		var mo := m.mod.metro.de_linea(String(ln["id"]))
		for k in range((mo["minutos"] as Array).size()):
			var f := []
			for sem in [0, 20, 45, 208]:
				var c := m.mod.metro.calcular(id, k, false, sem)
				f.append("s%d v%d oc%.2f %s caja/año %.2f ap %.3f" % [sem, c["viajes"], c["ocupacion"], c["clave"], float(c["caja"]) * 52.0, c["aprobacion"]])
			print(">>    cada %s min, %d trenes: %s" % [mo["minutos"][k], m.mod.metro.trenes_para(id, k), " | ".join(f)])


func _correr() -> void:
	Idioma.aplicar("es")
	var d := Datos.cargar_todo()
	for p in d["propuestas"]:  # la prueba cuenta con las cinco estaciones que tenía cada variante antes de combinar con la red
		for x in p["variantes"]:
			x["estaciones"] = x.get("estaciones_antes", x["estaciones"])
	if "tabla" in OS.get_cmdline_user_args():
		_tabla(d)
		quit()
		return
	_cuentas(d)
	_decisiones(d)
	_variantes(d)
	_guardado(d)
	_replay(d)
	await _pantalla(d)
	await _primer_tramo(d)
	_aprobacion_dicha(d)
	if _fallos == 0:
		print("PRUEBA DE PASAJEROS SUPERADA")
	else:
		print("PRUEBA DE PASAJEROS: %d fallos" % _fallos)
	quit(0 if _fallos == 0 else 1)


func _cuentas(d: Dictionary) -> void:
	var r: Dictionary = d["leyes"]["red_metro"]["reglas"]
	var vacio := AyudaV2.gobierno(d, 3)
	vacio.mod.metro.amanecer()
	_check(not vacio.estado.extra.has(RedMetro.MODULO), "sin líneas propias el módulo no deja rastro")
	for p in d["propuestas"]:
		_check(d["leyes"]["red_metro"]["modos"].has(p["id"]), "%s tiene su modo" % p["id"])
	var m := AyudaRed.con_lineas(d, 5, 2, 10)
	var mt := m.mod.metro
	_check(not mt.funciona("P1") and mt.ahora("P1").is_empty(), "en obras no lleva pasajeros")
	while not mt.funciona("P1"):
		AyudaRed.avanzar(m, 1)
	var s := mt.estado("P1")
	_check(is_equal_approx(float(s["p"]), float(d["leyes"]["obras"]["tramos"]["umbral"])), "parte con su primer tramo (%s)" % s["p"])
	_check(mt.estaciones_abiertas("P1") == 3 and mt.por_estacion("P1", 50000).size() == 3, "con el primer tramo funcionan tres de cinco (%d)" % mt.estaciones_abiertas("P1"))
	var flota := int(s["f"])
	var viajes := int(mt.ahora("P1")["viajes"])
	while float(mt.estado("P1")["p"]) < 1.0:
		AyudaRed.avanzar(m, 1)
	_check(int(mt.estado("P1")["f"]) > flota and int(mt.ahora("P1")["viajes"]) > viajes, "completa trae más trenes y más gente")
	_check(mt.estaciones_abiertas("P1") == 5, "completa funciona entera")
	_check(mt.trenes_para("P1", int(mt.estado("P1")["i"])) <= int(mt.estado("P1")["f"]), "la flota alcanza para la frecuencia de apertura")
	var todas := AyudaRed.con_lineas(d, 5, 5, 120)
	for ln in todas.estado.lineas_jugador:
		var id := String(ln["id"])
		var x := todas.mod.metro.estado(id)
		var madura := todas.mod.metro.calcular(id, int(x["i"]), false, int(r["semanas_madurez"]))
		_check(float(madura["ocupacion"]) <= 0.85 and float(madura["aprobacion"]) > 0.0, "%s: como la deja la obra, la gente viaja cómoda (%s)" % [id, madura["ocupacion"]])
		# un trazado enorme no lleva más gente que la que cabe
		x["pob"] = 9000.0
		var n := (todas.mod.metro.de_linea(String(ln["id"]))["minutos"] as Array).size()
		_check(float(todas.mod.metro.calcular(id, n - 1, false, int(r["semanas_madurez"]))["ocupacion"]) <= float(r["tope_demanda"]) + 0.01, "%s: con la frecuencia más seguida se sale de lo repleto" % id)
	_check(todas.mod.metro.fuera_de_santiago("P4", 10000) == 5500 and todas.mod.metro.fuera_de_santiago("P1", 10000) == 0, "el tren a Valparaíso reparte aparte lo de fuera de Santiago")
	var antes := 0
	for k in range((mt.modo("prop_metro_suroriente")["minutos"] as Array).size()):
		var c := mt.calcular("P1", k, false, 78)
		_check(int(c["viajes"]) >= antes, "pasar más seguido no espanta gente (%d)" % k)
		antes = int(c["viajes"])
		if k > 0:
			_check(float(c["ocupacion"]) < float(mt.calcular("P1", k - 1, false, 78)["ocupacion"]), "pasar más seguido baja la ocupación (%d)" % k)
			_check(mt.trenes_para("P1", k) >= mt.trenes_para("P1", k - 1), "pasar más seguido pide más trenes (%d)" % k)
	_check(int(mt.calcular("P1", 2, false, 78)["viajes"]) > int(mt.calcular("P1", 2, false, 0)["viajes"]), "la gente se acostumbra a la línea con el tiempo")
	_check(is_equal_approx(float(mt.calcular("P1", 2, true, 78)["ocupacion"]), float(mt.calcular("P1", 2, false, 78)["ocupacion"])), "los viajes de noche no llenan la hora punta")
	_check(int(mt.calcular("P1", 2, true, 78)["viajes"]) > int(mt.calcular("P1", 2, false, 78)["viajes"]) and float(mt.calcular("P1", 2, true, 78)["caja"]) < float(mt.calcular("P1", 2, false, 78)["caja"]), "de noche viaja más gente y cuesta más")
	var suma := 0
	for x in mt.por_estacion("P1", 100000):
		suma += x
	_check(absi(suma - 100000) <= 50, "las estaciones suman la línea (%d)" % suma)
	_check(is_equal_approx(RedMetro._segun(r["aprobacion"], 0.0), float(r["aprobacion"][0][1])) and is_equal_approx(RedMetro._segun(r["aprobacion"], 9.0), float(r["aprobacion"][-1][1])), "la curva de aprobación es plana en los extremos")
	var a0 := m.estado.ind("aprobacion")
	var f0 := m.estado.ind("fiscal")
	mt.amanecer()
	_check(absf(m.estado.ind("aprobacion") - a0) < 0.1 and absf(m.estado.ind("fiscal") - f0) < 0.1, "el efecto de una semana es chico")


func _decisiones(d: Dictionary) -> void:
	var m := AyudaRed.con_lineas(d, 6, 1, 60)
	var mt := m.mod.metro
	var i := int(mt.estado("P1")["i"])
	_check(String(mt.decidir("servicio", "P1", str((i + 2) * 2)).get("razon", "")) == "metro_faltan_trenes", "sin trenes no se puede pasar más seguido")
	_check(String(mt.decidir("servicio", "P1", str(i * 2)).get("razon", "")) == "opcion_invalida", "la misma frecuencia no es un cambio")
	for malo in ["-1", "99", "x", ""]:
		_check(not bool(mt.decidir("servicio", "P1", malo)["ok"]), "valor inválido: «%s»" % malo)
	_check(not bool(mt.decidir("servicio", "P9", "0")["ok"]) and not bool(mt.decidir("otra", "P1", "0")["ok"]), "línea o acción inexistente")
	_check(bool(mt.decidir("servicio", "P1", str((i - 1) * 2 + 1))["ok"]) and bool(mt.estado("P1")["n"]) and int(mt.estado("P1")["i"]) == i - 1, "menos frecuencia y de noche")
	_check(String(mt.decidir("servicio", "P1", str(i * 2)).get("razon", "")) == "metro_espera", "hay que esperar para volver a cambiar")
	m.estado.indicadores["fiscal"] = 50.0
	var l := mt.lote("P1")
	_check(bool(mt.decidir("trenes", "P1", "1")["ok"]) and is_equal_approx(m.estado.ind("fiscal"), 50.0 - float(l["fiscal"])), "el pedido se paga al hacerlo")
	_check(String(mt.decidir("trenes", "P1", "1").get("razon", "")) == "metro_pedido_en_camino", "un pedido a la vez")
	var f := int(mt.estado("P1")["f"])
	AyudaRed.avanzar(m, int(l["semanas"]) + 1)
	_check(int(mt.estado("P1")["f"]) == f + int(l["n"]) and (mt.estado("P1")["ped"] as Array).is_empty(), "los trenes llegan")
	(m.estado.extra[RedMetro.MODULO]["P1"] as Dictionary)["f"] = ceili(float(mt.corriendo("P1", (mt.modo("prop_metro_suroriente")["minutos"] as Array).size() - 1, 1.0)) * (1.0 + float(d["leyes"]["red_metro"]["reglas"]["compra"]["reserva_max"]))) - 1
	_check(int(mt.lote("P1")["n"]) == 1, "el pedido se recorta a lo que sirve")
	(m.estado.extra[RedMetro.MODULO]["P1"] as Dictionary)["f"] = 900
	_check(String(mt.decidir("trenes", "P1", "1").get("razon", "")) == "metro_flota_completa", "no se compran trenes que no sirven")
	(m.estado.extra[RedMetro.MODULO]["P1"] as Dictionary)["f"] = 20
	m.estado.indicadores["fiscal"] = 0.0
	_check(String(mt.decidir("trenes", "P1", "1").get("razon", "")) == "fiscal_insuficiente", "sin caja no hay pedido")
	m.estado.etapa = "campana"
	_check(not bool(mt.decidir("servicio", "P1", "0")["ok"]), "fuera del gobierno no decides")


func _variantes(d: Dictionary) -> void:
	## El «Bus rápido en vía exclusiva» a Valparaíso lleva buses, no trenes; también con un trazado propio que parte de esa variante.
	var m := AyudaV2.gobierno(d, 9)
	m.grafo.cargar(d.get("grafo", {}))
	m.estado.indicadores["fiscal"] = 90.0
	m.estado.pa_actual = 9
	m.estado.propuestas_abiertas.append("prop_tren_valparaiso")
	_check(bool(m.aprobar_propuesta("prop_tren_valparaiso", "C")["ok"]), "se aprueba el bus rápido")
	var mo := m.mod.metro.de_linea("P1")
	_check(String(mo["vehiculo"]) == "bus" and int(mo["capacidad"]) < 150 and int(mo["km"]) == 115, "la variante C lleva buses y conserva el recorrido (%s)" % [mo])
	_check(String(m.mod.metro.modo("prop_tren_valparaiso")["vehiculo"]) == "tren", "las demás variantes, trenes")
	_check(PanelLinea.vehiculos(m, m.estado.lineas_jugador[0], 2) == "2 buses", "la pantalla dice buses")
	(m.estado.extra[RedMetro.MODULO]["P1"] as Dictionary)["p"] = 1.0
	var c := m.mod.metro.calcular("P1", m.mod.metro.apertura("P1"), false, 60)
	_check(float(c["ocupacion"]) > 0.4 and float(c["ocupacion"]) <= 0.85, "y su frecuencia alcanza (%s)" % [c])
	LiberarMotor.liberar(m)


func _guardado(d: Dictionary) -> void:
	## El módulo dentro de un gobierno completo: el corredor abre y se toman decisiones semana a semana.
	var m := AyudaV2.gobierno(d, 9)
	m.grafo.cargar(d["grafo"])
	m.estado.indicadores["riesgo_ejecucion"] = 0.0
	var mt := m.mod.metro
	var hechas := 0
	for sem in range(170):
		m.estado.indicadores["aprobacion"] = maxf(50.0, m.estado.ind("aprobacion"))
		if m.estado.etapa != "gobierno":
			break
		if sem == 3:
			m.estado.propuestas_abiertas.append("prop_buses_maipu")
			m.estado.pa_actual = 9
			_check(bool(m.aprobar_propuesta("prop_buses_maipu", "B")["ok"]), "se aprueba el corredor")
		if mt.funciona("P1") and mt.espera("P1") == 0 and hechas < 3:
			hechas += 1 if bool(mt.decidir("servicio", "P1", str(int(mt.estado("P1")["i"]) * 2 + (0 if bool(mt.estado("P1")["n"]) else 1)))["ok"]) else 0
		m.terminar_turno()
	_check(mt.funciona("P1") and hechas == 3, "el corredor abre y se toman decisiones (%d)" % hechas)
	_check(int(mt.estado("P1")["v"]) > 0, "lleva gente")


func _replay(d: Dictionary) -> void:
	## Una partida de verdad, sin tocar el estado a mano, con cambios de servicio y pedidos: se guarda y se reproduce idéntica; con entradas dañadas, carga igual.
	var hechas := {"servicio": 0, "trenes": 0}
	var m := AyudaRed.partida_con_linea(d, func(x: MotorTurno) -> void:
		var mt := x.mod.metro
		for ln in x.estado.lineas_jugador:
			var id := String(ln["id"])
			if mt.funciona(id):
				hechas["trenes"] += 1 if bool(mt.decidir("trenes", id, "1")["ok"]) else 0
				hechas["servicio"] += 1 if bool(mt.decidir("servicio", id, str(int(mt.estado(id)["i"]) * 2 + (0 if bool(mt.estado(id)["n"]) else 1)))["ok"]) else 0)
	_check(int(hechas["servicio"]) > 0 and int(hechas["trenes"]) > 0, "la partida real toma decisiones de las dos clases (%s, semana %d, %d líneas)" % [hechas, m.estado.turno_actual, m.estado.lineas_jugador.size()])
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(d))))
	_check(Partida.reproducir(d, g).estado.calcular_huella() == m.estado.calcular_huella(), "la partida se reproduce idéntica")
	for ent in g["entradas"]:
		if String(ent.get("modulo", "")) == RedMetro.MODULO:
			ent["b"] = "x"
			ent["a"] = "P99"
	_check(Partida.reproducir(d, g) != null, "con entradas dañadas la partida carga")


func _cartas(m: MotorTurno, pl: Control) -> void:
	## La mesa de la línea: probar una carta cambia el dibujo y dice qué movería, pero solo jugarla cambia la partida.
	var mt := m.mod.metro
	var mesa: MesaLinea = pl.find_child("MesaLinea", true, false)
	var escena: EscenaLinea = pl.find_child("EscenaLinea", true, false)
	var ap: Button = pl.find_child("Aplicar", true, false)
	var pista: Label = pl.find_child("Pista", true, false)
	var tocar := func(n: String) -> void: (pl.find_child(n, true, false) as Button).pressed.emit()
	m.estado.indicadores["fiscal"] = 50.0
	(m.estado.extra[RedMetro.MODULO]["P1"] as Dictionary).merge({"i": mt.apertura("P1"), "n": false, "ult": -1000, "ped": [], "f": mt.trenes_para("P1", mt.apertura("P1"))}, true)
	mesa._volver_a_hoy()
	var antes := m.estado.calcular_huella()
	var i := int(mt.estado("P1")["i"])
	_check(ap.disabled and escena.estaciones.size() == (m.estado.lineas_jugador[0]["estaciones"] as Array).size(), "sin cambios no hay nada que jugar y están todas las estaciones")
	var sep := escena.separa
	tocar.call("Mas")
	_check(ap.disabled and escena.separa < sep and pista.text.contains(str(mt.trenes_para("P1", i + 1))), "más seguido se ve, pero faltan trenes: %s" % pista.text)
	tocar.call("Menos")
	tocar.call("Menos")
	_check(not ap.disabled and escena.separa > sep and _suma(pl).contains("−"), "menos seguido se puede jugar y dice lo que quita (%s)" % _suma(pl))
	tocar.call("Noche")
	_check(escena.noche and m.estado.calcular_huella() == antes, "probar cartas no cambia la partida")
	var c := mt.calcular("P1", i - 1, true, m.eventos.semana_abs() - int(mt.estado("P1")["ab"]))
	_check((escena.estaciones.map(func(e: Dictionary) -> int: return int(e["v"]))) == Array(mt.por_estacion("P1", int(c["viajes"]))), "la gente dibujada es la de la prueba")
	(escena.get_node("Estacion1") as Button).pressed.emit()
	_check(escena.elegida == 1 and String((pl.find_child("Voz", true, false).find_children("*", "Label", true, false)[1] as Label).text).contains(String(escena.estaciones[1]["n"])), "la estación que tocas habla")
	ap.pressed.emit()
	_check(int(mt.estado("P1")["i"]) == i - 1 and bool(mt.estado("P1")["n"]) and ap.disabled, "jugar la carta cambia frecuencia y horario de una vez")
	tocar.call("Mas")
	_check(ap.disabled and pista.text != "", "recién cambiada, hay que esperar (%s)" % pista.text)
	tocar.call("Compra")
	var l := mt.lote("P1")
	_check(not ap.disabled and _suma(pl).contains(Tema.dec(float(l["fiscal"]))), "la carta de compra dice cuánto cuesta (%s)" % _suma(pl))
	ap.pressed.emit()
	_check((mt.estado("P1")["ped"] as Array).size() == 1 and is_equal_approx(m.estado.ind("fiscal"), 50.0 - float(l["fiscal"])), "jugarla paga el pedido")
	tocar.call("Compra")
	_check(ap.disabled, "un pedido a la vez")
	var num: Control = pl.find_child("Numeros", true, false)
	_check(not num.visible, "los números quedan detrás de un toque")
	tocar.call("VerNumeros")
	_check(num.visible and num.find_children("*", "ProgressBar", true, false).size() > 3, "y ahí están todos")
	await process_frame


func _promesas(m: MotorTurno, pl: Control) -> void:
	## Lo que dicen las cartas es lo que pasa: signos, cifras de la prueba, qué se podrá con lo comprado y qué falta cuando no se puede.
	var mt := m.mod.metro
	var mesa: MesaLinea = pl.find_child("MesaLinea", true, false)
	var ap: Button = pl.find_child("Aplicar", true, false)
	var pista: Label = pl.find_child("Pista", true, false)
	var st: Dictionary = m.estado.extra[RedMetro.MODULO]["P1"]
	var tocar := func(n: String) -> void: (pl.find_child(n, true, false) as Button).pressed.emit()
	var hoy := func(x: Dictionary) -> void:
		st.merge({"i": 0, "n": false, "ult": -1000, "ped": [], "f": 200, "p": 1.0}, true)
		st.merge(x, true)
		m.estado.indicadores["fiscal"] = 50.0
		mesa._volver_a_hoy()
	var tope := mesa._minutos().size() - 1
	hoy.call({})
	var antes := mt.ahora("P1")
	for k in range(1, tope + 1):  # tocar la carta la prueba: un paso más seguido, y tras el tope vuelve al principio
		tocar.call("Frecuencia")
		_check(mesa._i == k, "tocar la carta de frecuencia la prueba")
	var c := mesa._prueba()
	_check(mesa._cifras[0].text.contains(Tema.miles(int(c["viajes"]))) and mesa._cifras[1].text.contains(Tema.pct_frac(float(c["ocupacion"]))), "arriba se lee la línea que se prueba")
	var dc := (float(c["caja"]) - float(antes["caja"])) * float(mt.cfg()["reglas"]["semanas_anio"])
	_check(_suma(pl).contains(Idioma.t("Caja: %s al año") % Tema.dec_signo(dc, 1)) and absf(dc) > 0.05, "la caja sube o baja como dice (%s)" % _suma(pl))
	tocar.call("Frecuencia")
	_check(mesa._i == 0, "y tras lo más seguido vuelve a lo de menos")
	tocar.call("Noche")
	_check(String((mesa._cartas["n"] as CartaServicio)._nombre.text) == "De noche, abierta" and mesa._escena.noche, "la carta de la noche dice cómo queda")
	hoy.call({"f": mt.trenes_para("P1", 0)})
	tocar.call("Compra")
	var k1 := mesa._alcanza(mt.trenes_para("P1", 0) + int(mt.lote("P1")["n"]))
	_check(_suma(pl).contains(Idioma.t("Podrá pasar %s") % PanelLinea.minutos(float(mesa._minutos()[k1]))) == (k1 > 0) and (k1 == tope or mt.trenes_para("P1", k1 + 1) > int(st["f"]) + int(mt.lote("P1")["n"])), "promete solo lo que alcanza (%s)" % _suma(pl))
	m.estado.indicadores["fiscal"] = 0.0
	tocar.call("Compra")
	_check(ap.disabled and pista.text != "", "sin caja no se puede comprar")
	# primer tramo: ya pasa lo más seguido, y lo que falta es para el resto de la línea
	st["p"] = 0.45
	hoy.call({"p": 0.45, "f": mt.trenes_para("P1", tope), "i": tope})
	_check(int(mt.lote("P1")["n"]) > 0, "en el primer tramo todavía se compran trenes para el resto")
	tocar.call("Compra")
	_check(not _suma(pl).contains((Idioma.t("Podrá pasar %s") % "").strip_edges()) and pista.text.begins_with("Servirán"), "no promete lo que ya se puede (%s)" % pista.text)
	st["p"] = 1.0
	hoy.call({"f": mt.trenes_para("P1", tope), "i": tope})
	tocar.call("Compra")
	_check(int(mt.lote("P1")["n"]) > 0 and pista.text.contains("reserva") and _suma(pl).contains(Idioma.t("Reserva: %d a %d") % [mt.reserva("P1"), mt.reserva("P1") + int(mt.lote("P1")["n"])]), "con la línea completa y a tope, lo comprado queda de reserva (%s)" % pista.text)
	hoy.call({"f": mt.trenes_para("P1", 1), "i": 0})
	tocar.call("Mas")
	tocar.call("Compra")
	_check(pista.text == Idioma.t("Ya puedes pasar %s con los que tienes.") % PanelLinea.minutos(float(mesa._minutos()[1])), "si le sobran trenes, lo dice antes de gastar (%s)" % pista.text)
	_check(mesa._i == 0 and mesa._cifras[0].text.contains(Tema.miles(int(mt.ahora("P1")["viajes"]))), "al mirar la compra, la línea vuelve a verse como va hoy")
	_check(pista.get_parent() == ap.get_parent() and ap.get_parent().get_parent() != mesa._baja and pista.get_index() < ap.get_index(), "el motivo va pegado al botón, sin desplazarse")
	hoy.call({"f": mt.trenes_para("P1", 0), "ped": [[m.eventos.semana_abs() + 5, 3]], "ult": m.eventos.semana_abs()})
	tocar.call("Frecuencia")
	_check(ap.disabled and pista.text.contains(Tema.cuantos(5, "semana", "semanas")) and pista.text.contains(Tema.cuantos(mt.espera("P1"), "semana", "semanas")), "con un pedido en camino dice cuándo llega, y la espera (%s)" % pista.text)
	if Idioma.actual == "en":
		var dice := ((mesa._cartas["n"] as CartaServicio)._boton as Button).accessibility_name
		_check(not dice.contains("noche"), "el lector de pantalla también va en inglés (%s)" % dice)
	var im: Dictionary = m.mod.imprevistos.cfg()["casos"]
	for caso: String in im:
		var op := (im[caso]["opciones"] as Array).find_custom(func(o: Dictionary) -> bool: return String(o.get("marca", "")) != "")
		if op < 0:
			continue
		var guardado := m.mod.imprevistos.estado()
		m.estado.extra[m.mod.imprevistos.MODULO] = {"h": [{"lin": "P1", "id": caso, "s": 2, "v": 2, "est": 1, "op": op}]}
		(mesa._escena.get_node("Estacion1") as Button).pressed.emit()
		_check(mesa._de.text.contains(Idioma.t(String(im[caso]["opciones"][op]["marca"]))), "la estación cuenta lo que quedó de su obra (%s)" % mesa._de.text)
		if guardado.is_empty():
			m.estado.extra.erase(m.mod.imprevistos.MODULO)
		else:
			m.estado.extra[m.mod.imprevistos.MODULO] = guardado
		break
	_check(EscenaLinea.cuanta_gente(0.2) < EscenaLinea.cuanta_gente(0.7) and EscenaLinea.cuanta_gente(0.7) < EscenaLinea.cuanta_gente(1.1), "más llena, más gente")
	for clave: String in VozAnden.FRASES:
		_check(VozAnden.frase(clave, "Ñuble", false) in VozAnden.FRASES[clave], "la frase calza con lo llena que va")
	var f := Tema.fuente_texto(600)
	var nombres := EscenaLinea.partir("Universidad Metropolitana Tecnológica de la Construcción", f, 10, 44.0)
	_check(nombres.size() <= 3 and nombres[-1].ends_with("…") and Array(nombres).all(func(t: String) -> bool: return f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x <= 44.0), "los nombres largos se abrevian sin salirse")


func _aprobacion_dicha(d: Dictionary) -> void:
	## La aprobación que muestra la pantalla es la que la línea suma esa semana en su región.
	var m := AyudaRed.con_lineas(d, 5, 1, 60)
	var mt := m.mod.metro
	var region := String(m.catalogo_propuestas[m.estado.lineas_jugador[0]["prop"]]["region"])
	mt.amanecer()
	var dicha := PanelLinea.aprueba(m, mt.ahora("P1"))
	var r0 := float(m.estado.aprobacion_regional[region])
	mt.amanecer()
	_check(dicha > 0.0 and is_equal_approx(snappedf(float(m.estado.aprobacion_regional[region]) - r0, 0.0001), snappedf(dicha, 0.0001)), "la aprobación dicha es la que se suma (%f y %f)" % [dicha, float(m.estado.aprobacion_regional[region]) - r0])


func _suma(pl: Control) -> String:
	return " | ".join(pl.find_child("Efectos", true, false).find_children("*", "Label", true, false).map(func(x: Label) -> String: return x.text))


func _primer_tramo(d: Dictionary) -> void:
	## Con el primer tramo abierto se ven todas las estaciones, y las que faltan, en obras; fuera del gobierno no hay cartas.
	var m := AyudaRed.con_lineas(d, 11, 1, 60)
	(m.estado.extra[RedMetro.MODULO]["P1"] as Dictionary)["p"] = 0.45
	var n := m.mod.metro.estaciones_abiertas("P1")
	var mesa := MesaLinea.crear(m, m.estado.lineas_jugador[0], func(_t: String) -> void: pass, func() -> void: pass)
	root.add_child(mesa)
	await process_frame
	var e: EscenaLinea = mesa.find_child("EscenaLinea", true, false)
	_check(n < e.estaciones.size() and e.estaciones.filter(func(x: Dictionary) -> bool: return bool(x["abierta"])).size() == n, "las que faltan se ven en obras")
	(e.get_node("Estacion%d" % n) as Button).pressed.emit()
	_check((mesa.find_child("Voz", true, false).find_children("*", "Label", true, false)[1] as Label).text.contains("en obras"), "y lo dicen")
	mesa.queue_free()
	m.estado.etapa = "campana"
	var otra := MesaLinea.crear(m, m.estado.lineas_jugador[0], func(_t: String) -> void: pass, func() -> void: pass)
	root.add_child(otra)
	await process_frame
	_check(otra.find_child("Cartas", true, false) == null and otra.find_child("EscenaLinea", true, false) != null, "sin gobernar se mira, pero no hay cartas")
	otra.queue_free()
	await process_frame


func _pantalla(d: Dictionary) -> void:
	var m := AyudaRed.con_lineas(d, 20261226, 2, 60)
	_check(PanelLinea.estado_corto(m).contains("%"), "el Despacho dice cómo va: %s" % PanelLinea.estado_corto(m))
	for idioma in ["es", "en"]:
		Idioma.aplicar(idioma)
		var red := PantallaRed.crear(m)
		root.add_child(red)
		await process_frame
		(red.find_child("VerP1", true, false) as Button).pressed.emit()
		await process_frame
		var pl: Control = red.find_child("PanelLinea", true, false)
		await _cartas(m, pl)
		_promesas(m, pl)
		red.queue_free()
		await process_frame
	Idioma.aplicar("es")
