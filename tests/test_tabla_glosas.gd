extends SceneTree
## Ronda 17 (dueño, 22-dic-2026: «profunidzar en mecanicas» y «sube el nivel, busca mas mejoras posibles»): (a) tabla del Congreso:
## presidencias de comisión por D'Hondt, comisiones que congelan o informan en contra según la bancada, cupo semanal de la sala por urgencia
## y antigüedad, indicaciones, urgencias con su costo y abuso, archivo de un congelado; (b) glosas del presupuesto con las bancadas;
## (c) ecos de las cartas que no repiten su texto y recuerdan lo anterior; (d) foco de la semana solo en semanas sin decisiones, con
## prensa, acierto y descuido que lee el rival. Replay idéntico y hojas a 390 y 1280 px.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO TABLA_GLOSAS: ", msg)
		_fallos += 1


func _init() -> void:
	var datos := Datos.cargar_todo()
	_presidencias(datos)
	_comision(datos)
	_cupo(datos)
	_decisiones(datos)
	_archivo(datos)
	_glosas(datos)
	_ecos(datos)
	_foco(datos)
	_replay(datos)
	await _interfaz(datos)
	print("test_tabla_glosas: ", "OK" if _fallos == 0 else "%d fallos" % _fallos)
	quit(1 if _fallos > 0 else 0)


func _gob(datos: Dictionary, semilla: int, hasta_turno: int) -> MotorTurno:
	var m := AyudaV2.gobierno(datos, semilla)
	m.mod.agendas.cargar(datos["elenco_ampliado"])
	while m.estado.turno_actual < hasta_turno and m.estado.etapa == "gobierno":
		_avanzar(m)
	return m


func _avanzar(m: MotorTurno) -> void:
	## Cierra la semana manteniendo vivo el gobierno (sin jugar cartas, la aprobación caería hasta la crisis).
	for k in ["aprobacion", "cohesion", "capital", "fiscal"]:
		m.estado.indicadores[k] = maxf(m.estado.ind(k), 50.0)
	m.terminar_turno()


func _leyes(m: MotorTurno, n: int, cat: String = "") -> Array[Dictionary]:
	## Cartas de ley con votación (tipo ley simple), de la categoría si se pide.
	var res: Array[Dictionary] = []
	for c in m.catalogo_cartas:
		if c["requisitos"]["ley"] != null and String(c["requisitos"]["ley"]) == "ley_simple" and (cat == "" or String(c["categoria"]) == cat):
			res.append(c)
			if res.size() >= n:
				break
	return res


func _proyecto(m: MotorTurno, c: Dictionary, dia: int) -> Dictionary:
	var p := {"carta_id": c["id"], "tipo_ley": "ley_simple", "escala": 1.0, "region": "", "origen": "camara", "dia_ingreso": m.estado.dia_actual, "dia_votacion": dia}
	m.estado.proyectos_ley.append(p)
	return p


func _presidencias(datos: Dictionary) -> void:
	var m := _gob(datos, 171, 2)
	var tb := m.mod.tabla
	var pres := tb.presidencias()
	_check(tb.activo() and pres.size() == (tb.cfg()["comisiones"] as Array).size(), "cada comisión tiene presidencia en gobierno (%d)" % pres.size())
	var gob := pres.filter(func(p: Dictionary) -> bool: return bool(p["gob"])).size()
	var comp := m.legal.composicion(m.estado, true)
	_check(gob >= 1 and gob < pres.size(), "el oficialismo preside algunas y la oposición otras (%d de %d; propios %d)" % [gob, pres.size(), int(comp["propios"])])
	var anio0 := int(tb.estado()["anio"])
	while m.estado.turno_actual < 54 and m.estado.etapa == "gobierno":
		_avanzar(m)
	_check(int(tb.estado()["anio"]) == anio0 + 1, "las presidencias se reparten de nuevo cada año legislativo")


func _comision(datos: Dictionary) -> void:
	var m := _gob(datos, 172, 2)
	var tb := m.mod.tabla
	var st := tb._st()
	var cat := "seguridad"
	var com := String(tb.comision_de(cat)["id"])
	var hostil := ""
	var mejor := 2.0
	for b in m.mod.bancadas.lista():
		if not bool(b["aliado"]) and m.mod.bancadas.inclinacion(String(b["id"]), cat) < mejor:
			mejor = m.mod.bancadas.inclinacion(String(b["id"]), cat)
			hostil = String(b["id"])
	_check(hostil != "" and tb.hostilidad(hostil, cat) > 0.0, "hay una bancada hostil a %s (hostilidad %.2f)" % [cat, tb.hostilidad(hostil, cat)])
	st["pres"][com] = hostil
	var leyes := _leyes(m, 12, cat)
	var cong := 0
	var desf := 0
	for c in leyes:
		_proyecto(m, c, m.estado.dia_actual + 28)
	_avanzar(m)
	for c in leyes:
		var en: Dictionary = tb.estado()["p"].get(String(c["id"]), {})
		cong += 1 if bool(en.get("cong", false)) else 0
		desf += 1 if String(en.get("inf", "")) == "desf" and not bool(en.get("cong", false)) else 0
	_check(cong > 0 and cong + desf == leyes.size(), "la comisión hostil congela algunos y al resto los informa en contra (%d congelados, %d desfavorables de %d)" % [cong, desf, leyes.size()])
	var x := {} as Dictionary
	for p in m.estado.proyectos_ley:
		if String(tb.estado()["p"].get(String(p["carta_id"]), {}).get("inf", "")) == "desf":
			x = p
			break
	_check(not x.is_empty() and float(x.get("rt", 0.0)) > 0.0, "un informe desfavorable resta votos al proyecto (rt %.3f)" % float(x.get("rt", 0.0)))
	st["pres"][com] = TablaCongreso.GOB
	var c2 := _leyes(m, 20, "seguridad").filter(func(c: Dictionary) -> bool: return not tb.estado()["p"].has(String(c["id"])))
	if not c2.is_empty():
		var p2 := _proyecto(m, c2[0], m.estado.dia_actual + 28)
		_avanzar(m)
		_check(String(tb.estado()["p"][String(c2[0]["id"])]["inf"]) == "fav" and float(p2["rt"]) < 0.0, "con presidencia propia el informe es favorable y suma apoyo")


func _cupo(datos: Dictionary) -> void:
	var m := _gob(datos, 173, 2)
	var tb := m.mod.tabla
	tb._st()["pres"] = {}
	for k in tb.cfg()["comisiones"]:
		tb._st()["pres"][String(k["id"])] = TablaCongreso.GOB  # sin congelados: solo el cupo
	var cupo := int(tb.cfg()["cupo_sala"])
	var leyes := _leyes(m, cupo + 2)
	var limite := m.estado.dia_actual + m.estado.dias_por_turno
	for c in leyes:
		_proyecto(m, c, m.estado.dia_actual)
	tb.estado()["p"].clear()
	var sala := tb.sala()
	_check(sala.size() == leyes.size() and sala.filter(func(x: Dictionary) -> bool: return bool(x["entra"])).size() == cupo, "la tabla de la semana muestra %d que entran de %d" % [cupo, sala.size()])
	var v0 := m.estado.registro_acciones.size()
	_avanzar(m)
	var votadas := 0
	var post := 0
	for k in range(v0, m.estado.registro_acciones.size()):
		var a: Dictionary = m.estado.registro_acciones[k]
		votadas += 1 if String(a["tipo"]) == "votacion" else 0
		post += 1 if String(a["tipo"]) == "tabla" and String(a["detalle"]["accion"]) == "postergado" else 0
	_check(votadas == cupo and post == leyes.size() - cupo, "la sala vota %d y posterga %d (votadas %d, postergadas %d)" % [cupo, leyes.size() - cupo, votadas, post])
	_check(m.estado.proyectos_ley.all(func(p: Dictionary) -> bool: return int(p["dia_votacion"]) >= limite), "los que esperan se votan la semana siguiente")


func _decisiones(datos: Dictionary) -> void:
	var m := _gob(datos, 174, 2)
	var tb := m.mod.tabla
	var leyes := _leyes(m, 3, "seguridad")
	var ps: Array[Dictionary] = []
	for c in leyes:
		ps.append(_proyecto(m, c, m.estado.dia_actual + 28))
	_avanzar(m)
	var st := tb.estado()
	var en: Dictionary = st["p"][String(leyes[0]["id"])]
	en["b"] = String(m.mod.bancadas.lista().filter(func(b: Dictionary) -> bool: return not bool(b["aliado"]))[0]["id"])
	en["cong"] = true
	en["h"] = 0.6
	m.estado.pa_actual = 5
	var e0 := float(ps[0]["escala"])
	var r := tb.decidir("indicaciones", String(leyes[0]["id"]))
	_check(bool(r["ok"]) and float(ps[0]["escala"]) < e0 and not bool(en["cong"]) and String(en["inf"]) == "fav", "aceptar indicaciones descongela, informa a favor y el proyecto rinde menos (%.2f → %.2f)" % [e0, float(ps[0]["escala"])])
	_check(m.estado.pa_actual == 5 - int(tb.cfg()["indicaciones"]["movimientos"]), "las indicaciones cuestan sus movimientos")
	_check(not bool(tb.verificar("indicaciones", String(leyes[0]["id"]), "")["ok"]), "no se aceptan indicaciones dos veces")
	m.estado.indicadores["capital"] = 50.0
	var en1: Dictionary = st["p"][String(leyes[1]["id"])]
	en1["b"] = en["b"]
	en1["cong"] = true
	var d0 := int(ps[1]["dia_votacion"])
	var cap0 := m.estado.ind("capital")
	var u0 := tb.urgencias_recientes()
	var r2 := tb.decidir("urgencia", String(leyes[1]["id"]), "suma")
	_check(bool(r2["ok"]) and int(ps[1]["dia_votacion"]) < d0 and m.estado.ind("capital") < cap0, "la urgencia suma adelanta la votación y cuesta capital")
	_check(not bool(en1["cong"]) and String(en1["inf"]) == "desf", "con urgencia la comisión debe despachar, pero lo informa en contra")
	_check(tb.urgencias_recientes() == u0 + 1, "la urgencia cuenta para el abuso")
	_check(not bool(tb.verificar("urgencia", String(leyes[1]["id"]), "suma")["ok"]) and bool(tb.verificar("urgencia", String(leyes[1]["id"]), "inmediata")["ok"]), "solo se puede subir la urgencia")
	for _i in range(int(tb.cfg()["abuso"]["libres"]) + 1):
		tb._st()["urg"].append(m.eventos.semana_abs())
	_check(tb.abuso() > 0.0, "pasado el tope de urgencias el Congreso reclama (recargo %.3f)" % tb.abuso())


func _archivo(datos: Dictionary) -> void:
	var m := _gob(datos, 175, 2)
	var tb := m.mod.tabla
	var c: Dictionary = _leyes(m, 1, "salud")[0]
	_proyecto(m, c, m.estado.dia_actual + 28)
	_avanzar(m)
	var en: Dictionary = tb.estado()["p"][String(c["id"])]
	en["cong"] = true
	en["b"] = String(m.mod.bancadas.lista()[0]["id"])
	en["sc"] = int(tb.cfg()["congelar"]["semanas_max"]) - 1
	var pl := float(tb.cfg()["congelar"]["prob_libera"])
	tb.cfg()["congelar"]["prob_libera"] = 0.0
	_avanzar(m)
	tb.cfg()["congelar"]["prob_libera"] = pl
	_check(not m.estado.proyectos_ley.any(func(p: Dictionary) -> bool: return String(p["carta_id"]) == String(c["id"])), "el congelado se archiva al llegar a su plazo")
	_check(m.agenda.en_espera(String(c["id"])), "el archivado queda en espera como un rechazo")
	_check(m.estado.registro_acciones.any(func(a: Dictionary) -> bool: return String(a["tipo"]) == "tabla" and String(a["detalle"]["accion"]) == "archivo"), "el archivo queda en el registro (lo lee el rival)")


func _glosas(datos: Dictionary) -> void:
	var m := _gob(datos, 176, 2)
	while m.estado.etapa == "gobierno" and not m.mod.ley_presupuestos.pendiente():
		_avanzar(m)
	var r := m.mod.debate_lp.decidir("abrir", "neutro", "manual")  # reparto en la base: todas piden glosas regionales
	_check(bool(r["ok"]), "se abre el debate del presupuesto")
	var gl := m.mod.glosas
	var ofs := gl.ofertas()
	_check(ofs.size() == int(gl.cfg()["max_ofertas"]), "las bancadas piden glosas en el debate (%d)" % ofs.size())
	var reg := ofs.filter(func(o: Dictionary) -> bool: return String(o["tipo"]) == "region")
	_check(not reg.is_empty(), "al menos una glosa regional: %s" % str(ofs.map(func(o: Dictionary) -> String: return "%s %s %s" % [o["sigla"], o["tipo"], o["partida"]])))
	if reg.is_empty():
		return
	var o: Dictionary = reg[0]
	var anio := int(m.mod.ley_presupuestos.ventana()["anio"])
	var d0: Dictionary = m.mod.debate_lp.registro(anio).duplicate(true)
	var a := gl.decidir("aceptar", String(o["bancada"]))
	var d1: Dictionary = m.mod.debate_lp.registro(anio)
	var p := String(o["partida"])
	_check(bool(a["ok"]) and int(d1["reparto"][p]) == int(d0["reparto"][p]) + 2 and int(d1["reparto"]["resto"]) == int(d0["reparto"]["resto"]) - 2, "la glosa sube su partida y baja el resto")
	_check(float(d1["apoyo"]) > float(d0["apoyo"]), "la glosa suma apoyo al despacho")
	_check(not bool(gl.verificar("aceptar", String(o["bancada"]))["ok"]), "no se responde dos veces la misma glosa")
	var otra := ofs.filter(func(x: Dictionary) -> bool: return String(x["bancada"]) != String(o["bancada"]))
	if not otra.is_empty():
		var bid := String(otra[0]["bancada"])
		var c0 := float(m.mod.bancadas.memoria(bid)["conf"])
		gl.decidir("rechazar", bid)
		_check(float(m.mod.bancadas.memoria(bid)["conf"]) < c0, "rechazar una glosa baja la confianza de la bancada")
	var resto := ofs.filter(func(x: Dictionary) -> bool: return String(x["bancada"]) != String(o["bancada"]))
	if not resto.is_empty():  # si subes algo que una bancada de oposición rechaza, pide recortarlo
		var b2 := String(resto[-1]["bancada"])
		var rech: Array = m.coalicion.partidos[b2]["categorias_rechazadas"]
		var mapa: Dictionary = gl.cfg()["categoria_partida"]
		var pr := ""
		for cat in rech:
			if mapa.has(String(cat)) and String(mapa[String(cat)]) != p:
				pr = String(mapa[String(cat)])
		if pr != "" and not bool(resto[-1]["aliado"]):
			m.mod.debate_lp.decidir("ajustar", pr, "+")
			var o2: Array = gl.ofertas().filter(func(x: Dictionary) -> bool: return String(x["bancada"]) == b2)
			_check(not o2.is_empty() and String(o2[0]["tipo"]) == "recorte" and String(o2[0]["partida"]) == pr, "subir %s hace que %s pida recortarla" % [pr, b2])
	var region := String(o["region"])
	var ap0 := float(m.estado.aprobacion_regional.get(region, 0.0))
	var v := m.mod.debate_lp.decidir("votar")
	_check(bool(v["ok"]) and (v.get("glosas", []) as Array).size() == 1, "al votarse se cumple la glosa aceptada")
	if m.regiones.existe(region):
		_check(float(m.estado.aprobacion_regional[region]) > ap0, "la región de la glosa sube su aprobación")


func _ecos(datos: Dictionary) -> void:
	var m := _gob(datos, 177, 3)
	var carta := {} as Dictionary
	for c in m.catalogo_cartas:
		if c.has("diferido") and c["requisitos"]["ley"] == null and String(c["diferido"].get("texto", "")) != "":
			carta = c
			break
	_check(not carta.is_empty(), "hay una carta con eco diferido")
	var textos: Array[String] = []
	for i in range(5):
		m.estado.pendientes.append({"tipo": "efecto", "semana": m.eventos.semana_abs() + 1, "origen": String(carta["id"]), "efectos": [], "texto": String(carta["diferido"]["texto"]), "carta": true})
		_avanzar(m)
		for ev in m.ultimos_eventos:
			if String(ev["id"]) == "dif_" + String(carta["id"]):
				textos.append(String(ev["descripcion"]))
	_check(textos.size() == 5, "el eco vuelve cada vez (%d)" % textos.size())
	_check(textos.size() > 0 and textos[0] == String(carta["diferido"]["texto"]), "la primera vez se lee el texto de la carta")
	var distintos := {}
	for t in textos:
		distintos[t] = true
	_check(distintos.size() == textos.size(), "ningún eco repite el texto de otro (%d distintos de %d)" % [distintos.size(), textos.size()])
	_check(textos.size() > 1 and textos[1].contains(String(carta["diferido"]["texto"])) and textos[1].contains(" · "), "las repeticiones citan el eco y agregan memoria: %s" % (textos[1] if textos.size() > 1 else ""))


func _foco(datos: Dictionary) -> void:
	var m := _gob(datos, 178, 3)
	var fo := m.mod.foco
	var guard := 0
	while not fo.ofrecido() and guard < 30:
		_avanzar(m)
		guard += 1
	_check(fo.ofrecido(), "el foco se ofrece en una semana sin decisiones en pantalla")
	_check(m.ultimos_eventos.all(func(ev: Dictionary) -> bool: return not ev.has("opciones") or (ev["opciones"] as Array).is_empty()), "solo en semanas sin decisiones en pantalla")
	var peor := fo.sugerido()
	var otro := ""
	for t in fo.temas():
		if String(t["id"]) != peor:
			otro = String(t["id"])
			break
	var cats: Array = m.estado.extra["prensa"]["cats"]
	var cat_peor := String(fo.temas().filter(func(t: Dictionary) -> bool: return String(t["id"]) == peor)[0]["categoria"])
	var n0 := int((cats[-1] as Dictionary).get(cat_peor, 0))
	var ap0 := m.estado.ind("aprobacion")
	var r := fo.elegir(peor)
	_check(bool(r["ok"]) and bool(r["acierto"]) and m.estado.ind("aprobacion") > ap0, "elegir lo que más preocupa es un acierto y suma aprobación")
	_check(int((cats[-1] as Dictionary).get(cat_peor, 0)) == n0 + int(fo.cfg()["peso_prensa"]), "el tema cuenta para la prensa y las encuestas")
	_check(not bool(fo.elegir(otro)["ok"]) and not fo.ofrecido(), "una vez por semana")
	var descuidos := 0
	var hechas := 0
	for _i in range(60):
		_avanzar(m)
		if fo.ofrecido():
			var t := ""
			for x in fo.temas():
				if not bool(x["peor"]):
					t = String(x["id"])
					break
			hechas += 1 if bool(fo.elegir(t)["ok"]) else 0
		if hechas >= int(fo.cfg()["semanas_descuido"]) + 1:
			break
	_avanzar(m)
	for a in m.estado.registro_acciones:
		descuidos += 1 if String(a["tipo"]) == "foco" and String(a["detalle"]["accion"]) == "descuido" else 0
	_check(descuidos >= 1, "elegir otro tema %d veces seguidas es un descuido que el rival aprovecha (%d)" % [int(fo.cfg()["semanas_descuido"]), descuidos])


func _replay(datos: Dictionary) -> void:
	var resp: Array[Dictionary] = []
	for pr in datos["ideologia"]["preguntas"]:
		resp.append(pr["opciones"][0])
	var rng := RandomNumberGenerator.new()
	var m: MotorTurno = null
	for s in range(7700, 7720):
		rng.seed = s
		var x := Partida.crear(datos, s, GeneradorPartido.construir_partido("Tab", "TAB", "metropolitana", resp, datos["ideologia"]))
		Bots.jugar_previa(x)
		for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(x, "codicioso", rng)
			x.terminar_turno()
		if Bots.elegir(x, datos, "codicioso", rng) and x.estado.etapa == "gobierno":
			m = x
			break
	_check(m != null, "llega al gobierno para el replay")
	if m == null:
		return
	var hechas := {"tabla": 0, "glosa": 0, "foco": 0}
	for _i in range(70):
		if m.estado.etapa != "gobierno":
			break
		if m.mod.foco.ofrecido():
			hechas["foco"] += 1 if bool(m.mod.foco.elegir(m.mod.foco.sugerido())["ok"]) else 0
		for x in m.mod.tabla.en_comision():
			if bool(x["congelado"]) or String(x["informe"]) == "desf":
				var ok := bool(m.mod.tabla.decidir("indicaciones", String(x["carta_id"]))["ok"]) or bool(m.mod.tabla.decidir("urgencia", String(x["carta_id"]), "suma")["ok"])
				hechas["tabla"] += 1 if ok else 0
		if m.mod.ley_presupuestos.pendiente() and m.mod.debate_lp.actual().is_empty():
			m.mod.debate_lp.decidir("abrir", "neutro", "recomendado")
		for o in m.mod.glosas.ofertas():
			if String(o["estado"]) == "":
				hechas["glosa"] += 1 if bool(m.mod.glosas.decidir("aceptar" if String(o["tipo"]) == "region" else "rechazar", String(o["bancada"]))["ok"]) else 0
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	_check(int(hechas["foco"]) >= 3 and int(hechas["tabla"]) >= 1, "la partida tomó decisiones de la tabla y del foco (%s)" % str(hechas))
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(datos))))
	_check(ValidarGuardado.guardado_valido(g), "el guardado es válido")
	var re := Partida.reproducir(datos, g)
	_check(re != null and re.estado.calcular_huella() == m.estado.calcular_huella(), "el replay con tabla, glosas y foco es idéntico")
	if re != null:
		for k in ["tabla", "glosas", "foco"]:
			_check(str(re.estado.extra.get(k, {})) == str(m.estado.extra.get(k, {})), "mismo estado de «%s» tras el replay" % k)


func _interfaz(datos: Dictionary) -> void:
	var m := _gob(datos, 179, 3)
	var tb := m.mod.tabla
	var leyes := _leyes(m, 5, "seguridad")
	for c in leyes:
		_proyecto(m, c, m.estado.dia_actual + 7)
	_avanzar(m)
	var en: Dictionary = tb.estado()["p"][String(leyes[0]["id"])]
	en["cong"] = true
	en["b"] = String(m.mod.bancadas.lista().filter(func(b: Dictionary) -> bool: return not bool(b["aliado"]))[0]["id"])
	for tam in [Vector2(390, 844), Vector2(1280, 720)]:
		root.size = Vector2i(tam)
		for panel in [PanelTabla.crear(m, Callable()), PanelFoco.crear(m, Callable())]:
			root.add_child(panel)
			await process_frame
			await process_frame
			var t := (panel as Control).find_child("Tarjeta", true, false) as Control
			_check(t != null and t.get_combined_minimum_size().x <= tam.x, "%s cabe en %d px (%.0f)" % [panel.name, int(tam.x), t.get_combined_minimum_size().x if t != null else -1.0])
			for b in (panel as Control).find_children("*", "Button", true, false):
				if (b as Button).visible:
					_check((b as Button).get_combined_minimum_size().y >= 44.0, "botón táctil en %s: %s" % [panel.name, (b as Button).name])
			panel.queue_free()
			await process_frame
	var pt := PanelTabla.crear(m, Callable())
	root.add_child(pt)
	await process_frame
	m.estado.pa_actual = 5
	var b := pt.find_child("Indicaciones__" + String(leyes[0]["id"]), true, false) as Button
	_check(b != null and not b.disabled, "la hoja ofrece aceptar las indicaciones del congelado")
	if b != null:
		b.pressed.emit()
		await process_frame
		_check(not bool(en["cong"]), "el botón acepta las indicaciones")
	_check(pt.find_child("Abuso", true, false) != null, "la hoja muestra las urgencias usadas")
	pt.queue_free()
	var areas := Despacho.areas(m)
	_check(areas.any(func(a: Dictionary) -> bool: return String(a["id"]) == "tabla"), "el Despacho ofrece la tabla")
	_check(not Despacho.frases(m, "tabla").is_empty(), "el Despacho tiene frases para la tabla")
	await process_frame
