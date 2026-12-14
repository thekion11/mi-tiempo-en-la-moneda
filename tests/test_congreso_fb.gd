extends SceneTree
## §FB (prueba del 3-dic, ítems #65, #96, #100, #109 a #113): presidencias ficticias de las cámaras, interpelación y acusación
## constitucional como eventos, iniciativa exclusiva del Presidente (Art. 65), espera del Art. 68 tras un rechazo en la cámara de
## origen, «Mis leyes» con número ficticio, proyectos que cayeron con su razón y asientos del oficialismo en el hemiciclo.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO CONGRESO FB: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _ley(datos: Dictionary, m: MotorTurno, con_costo: bool) -> String:
	## Primera ley votada (no decreto) del catálogo de la partida, con o sin costo fiscal.
	for c in datos["cartas"]:
		var ley: Variant = c["requisitos"]["ley"]
		if ley == null or String(ley) == "decreto_supremo" or not m._cartas_por_id.has(String(c["id"])):
			continue
		if (MotorLegal.costo_fiscal(c["efectos"]) > 0.0) == con_costo:
			return String(c["id"])
	return ""


func _textos(n: Node, acc: Array) -> Array:
	if n is Label:
		acc.append((n as Label).text)
	if n is Button:
		acc.append((n as Button).text)
	for h in n.get_children():
		_textos(h, acc)
	return acc


func _correr() -> void:
	var datos := Datos.cargar_todo()
	var leyes: Dictionary = datos["leyes"]
	_datos(datos)
	_presidencias(datos)
	_art68_y_caidas(datos)
	_mis_leyes(datos)
	_acusacion(datos)
	_interpelacion(datos)
	_iniciativa_exclusiva(datos, leyes)
	await _interfaz(datos)
	print("CONGRESO FB: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)


func _datos(datos: Dictionary) -> void:
	var c: Dictionary = datos["leyes"]["congreso"]
	_check((c["presidentes_ficticios"]["camara"] as Array).size() >= 3 and (c["presidentes_ficticios"]["senado"] as Array).size() >= 3, "hay varios nombres ficticios por cámara")
	_check(String(c["presidentes_ficticios"]["nota"]).contains("FICTICIOS"), "los nombres están rotulados como ficticios en los datos")
	_check(int(c["numeracion_leyes"]["ultimo_numero_real"]) >= 21857, "la numeración ficticia sigue al último número real de los datos")
	var ag: Dictionary = datos["leyes"]["agenda"]
	_check(int(ag["semanas_art68_origen"]) == 52 and int(ag["semanas_art68_origen"]) > int(ag["cooldown_rechazo_semanas"]), "Art. 68: un año (52 semanas) de espera, más que la espera corta")


func _presidencias(datos: Dictionary) -> void:
	var vistos := {}
	for semilla in range(10, 22):
		var m := AyudaV2.gobierno(datos, semilla, [])
		var p := RegistroLeyes.presidentes(m)
		var otra := RegistroLeyes.presidentes(m)
		_check(p == otra, "misma partida, mismas presidencias")
		_check((datos["leyes"]["congreso"]["presidentes_ficticios"]["camara"] as Array).has(p["camara"]) and (datos["leyes"]["congreso"]["presidentes_ficticios"]["senado"] as Array).has(p["senado"]), "los nombres salen de los datos")
		vistos[p["camara"]] = true
		m.estado.ciclo += 1
		_check(RegistroLeyes.presidentes(m)["camara"] != p["camara"], "otro gobierno de la carrera, otra presidencia de la Cámara")
		m.cerrar()
	_check(vistos.size() >= 3, "las partidas reparten distintas presidencias (%d)" % vistos.size())


func _art68_y_caidas(datos: Dictionary) -> void:
	var ag: Dictionary = datos["leyes"]["agenda"]
	var m := AyudaV2.gobierno(datos, 41, [])
	var e := m.estado
	var id := _ley(datos, m, false)
	_check(id != "", "hay una ley sin costo fiscal para probar")
	m.agenda.liberar_rechazada(id, true)
	_check(RegistroLeyes.semanas_espera(m, id) == int(ag["semanas_art68_origen"]), "desechada en la cámara de origen: espera un año (Art. 68)")
	_check(RegistroLeyes.aviso_espera(m, id) == "Puedes volver a presentarla en 52 semanas", "la carta lo dice: «%s»" % RegistroLeyes.aviso_espera(m, id))
	var r := m.agenda.presentar(id)
	_check(not bool(r["ok"]) and String(r["razon"]) == "en_espera_tras_rechazo" and int(r["semanas"]) == 52, "no se puede volver a presentar antes y la respuesta trae las semanas (%s)" % str(r))
	_check(Razones.texto(r).contains("Puedes volver a presentarla en 52 semanas"), "el texto de la razón dice cuánto falta: %s" % Razones.texto(r))
	m.agenda.liberar_rechazada(id)
	_check(RegistroLeyes.semanas_espera(m, id) == int(ag["cooldown_rechazo_semanas"]), "si cae después (revisora, mixta o TC) rige la espera corta")
	e.agenda_rechazos.erase(id)
	_check(RegistroLeyes.aviso_espera(m, id) == "", "sin rechazo no hay aviso")
	# la agenda: cae en el primer trámite (origen) o en el segundo (revisora)
	var c2 := _ley(datos, m, true)
	for par in [["primer_tramite", "origen", 52], ["segundo_tramite", "revisora", 8], ["tc", "tc", 8]]:
		var p := {"carta_id": c2, "etapa": par[0], "origen": "camara", "urgencia": "simple"}
		m.agenda._rechazar(p, {}, {"recurso": par[0] == "tc", "cae": par[0] == "tc"}, false)
		_check(RegistroLeyes.semanas_espera(m, c2) == int(par[2]), "agenda, cae en %s: espera %d semanas" % [par[0], par[2]])
		var ult: Dictionary = RegistroLeyes.caidas(m).back()
		_check(String(ult["carta_id"]) == c2 and String(ult["razon"]) == par[1] and String(ult["texto"]) == String(RegistroLeyes.RAZONES[par[1]]), "la lista de caídos guarda la razón «%s» (%s)" % [par[1], str(ult)])
		e.agenda_rechazos.erase(c2)
	m.cerrar()
	# proyectos de la mano: la votación única anota por qué cayó y aplica el Art. 68 solo si la desechó la cámara de origen
	var vistas := {"origen": 0, "revisora": 0, "aprobada": 0}
	for semilla in range(60, 108):
		var mm := AyudaV2.gobierno(datos, semilla, [])
		var est := mm.estado
		var carta := {}
		for c in datos["cartas"]:
			if c["requisitos"]["ley"] == "reforma_constitucional" and mm._cartas_por_id.has(String(c["id"])):
				carta = c
				break
		var cid := String(carta["id"])
		if semilla % 2 == 0:  # gobierno sin apoyo: la reforma suele caer en la cámara de origen
			est.indicadores["capital"] = 0.0
			est.indicadores["cohesion"] = 0.0
			est.extra["congreso"] = {"senadores": 0, "diputados": 0}
			est.apoyo_coalicion = {"camara": 0, "senado": 0}
		est.cartas_ejecutadas[cid] = true
		est.proyectos_ley.append({"carta_id": cid, "tipo_ley": "reforma_constitucional", "dia_votacion": est.dia_actual, "escala": 1.0, "region": "", "origen": "camara"})
		var vistos := mm.cartas.resolver_proyectos()
		var voto: Dictionary = vistos[0]["voto"]
		if bool(vistos[0]["aprobada"]):
			vistas["aprobada"] += 1
			_check(RegistroLeyes.aprobadas(mm).size() == 1 and RegistroLeyes.caidas(mm).is_empty(), "aprobada: entra a «Mis leyes» y no a los caídos")
		else:
			var caida: Dictionary = RegistroLeyes.caidas(mm).back()
			var en_origen := int(voto["camara"]) < int(voto["min_camara"])
			_check(String(caida["razon"]) == ("origen" if en_origen else ("tc" if bool(voto["aprobada"]) else "revisora")), "la razón coincide con la votación (semilla %d: %s)" % [semilla, str(caida)])
			_check(RegistroLeyes.semanas_espera(mm, cid) == (int(ag["semanas_art68_origen"]) if en_origen else int(ag["cooldown_rechazo_semanas"])), "la espera depende de dónde cayó (semilla %d)" % semilla)
			if String(caida["razon"]) in vistas:
				vistas[String(caida["razon"])] += 1
		mm.cerrar()
	_check(int(vistas["origen"]) > 0, "en 48 semillas alguna reforma cae en la cámara de origen (%s)" % str(vistas))


func _mis_leyes(datos: Dictionary) -> void:
	var dec := AyudaV2.carta_sintetica("zz_decreto_prueba", "politica", {})  # los datos no traen decretos: uno sintético
	dec["requisitos"]["ley"] = "decreto_supremo"
	var m := AyudaV2.gobierno(datos, 43, [dec])
	var e := m.estado
	var base := int(datos["leyes"]["congreso"]["numeracion_leyes"]["ultimo_numero_real"])
	var a := _ley(datos, m, false)
	var b := _ley(datos, m, true)
	var decreto := "zz_decreto_prueba"
	e.registrar_accion("votacion", {"carta": a, "aprobada": true, "agenda": true, "tc": false})
	e.registrar_accion("votacion", {"carta": decreto, "aprobada": true, "senado": 0, "camara": 0, "tc": false})
	e.registrar_accion("votacion", {"carta": b, "aprobada": false, "agenda": true, "etapa": "comision_mixta", "tc": false})
	e.registrar_accion("votacion", {"carta": b, "aprobada": true, "agenda": true, "tc": false})
	var lista := RegistroLeyes.aprobadas(m)
	_check(lista.size() == 2, "el decreto supremo no es ley y la caída no cuenta (%d)" % lista.size())
	if lista.size() == 2:
		_check(int(lista[0]["numero"]) == base + 1 and int(lista[1]["numero"]) == base + 2, "números correlativos en orden de aprobación")
		_check(String(lista[0]["rotulo"]) == "Ley N° %s (ficticio)" % RegistroLeyes.numero_texto(base + 1) and String(lista[0]["rotulo"]).begins_with("Ley N° 21."), "rotulado como ficticio: %s" % lista[0]["rotulo"])
		_check(String(lista[1]["carta_id"]) == b, "la segunda es la que se aprobó después")
	_check(RegistroLeyes.numero_texto(21858) == "21.858", "punto de miles como en el Diario Oficial")
	var caidas := RegistroLeyes.caidas(m)
	_check(caidas.size() == 1 and String(caidas[0]["razon"]) == "comision_mixta", "la caída en la comisión mixta se lista con su razón")
	m.cerrar()


func _acusacion(datos: Dictionary) -> void:
	var evt: Dictionary = {}
	for e in datos["eventos"]:
		if e.get("votacion", null) is Dictionary and String(e["votacion"].get("modo", "")) == "acusacion":
			evt = e
	_check(not evt.is_empty(), "hay un evento de acusación constitucional")
	if evt.is_empty():
		return
	_check(float(evt["peso_sorteo"]) <= 0.02 and String(evt["tipo"]) == "aleatorio_semilla", "es raro (peso %s)" % str(evt["peso_sorteo"]))
	_check(String(evt["descripcion"]).contains("Art. 52") and String(evt["descripcion"]).contains("Art. 53") and String(evt["descripcion"]).contains("ficticio"), "cita los artículos y se rotula ficticio")
	var slot := String(evt["votacion"]["ministerio"])
	_check((datos["ministros"] as Array).any(func(mi: Dictionary) -> bool: return String(mi["ministerio"]) == slot), "el ministerio acusado existe (%s)" % slot)
	var vio := {"no_ha_lugar": 0, "absuelto": 0, "culpable": 0}
	for semilla in range(200, 230):
		var m := AyudaV2.gobierno(datos, semilla, [])
		var e := m.estado
		var debil := semilla % 2 == 0
		if debil:  # gobierno sin apoyo: la Cámara declara que ha lugar
			e.indicadores["capital"] = 10.0
			e.indicadores["cohesion"] = 0.0
			e.extra["congreso"] = {"senadores": 0, "diputados": 0}
			e.apoyo_coalicion = {"camara": 0, "senado": 0}
		var ev := evt.duplicate(true)
		if semilla % 4 == 0:  # quórum del Senado bajo (solo en la prueba) para recorrer la destitución
			ev["votacion"]["quorum_senado"] = {"regla": "fraccion", "fraccion": {"num": 1, "den": 5}, "base_quorum": "en_ejercicio"}
		var antes := m.gabinete.de_ministerio(slot)
		var cap := e.ind("capital")
		var res := m.eventos.aplicar_evento(ev)
		var v: Dictionary = res["votacion"]
		var voto: Dictionary = v["voto"]
		_check(String(v["modo"]) == "acusacion" and not bool(v["tc"]["recurso"]), "sin Tribunal Constitucional en una acusación")
		_check(int(voto["min_camara"]) == m.legal.umbral({"regla": "mayoria", "base_quorum": "presentes"}, 155) and int(voto["min_senado"]) == (26 if semilla % 4 != 0 else 10), "quórums: mayoría de presentes y de senadores en ejercicio (%d, %d)" % [int(voto["min_camara"]), int(voto["min_senado"])])
		_check(int(voto["camara"]) + int(voto["abst_camara"]) + int(voto["contra_camara"]) == int(voto["total_camara"]), "los votos de la Cámara suman sus miembros")
		_check(bool(voto["ha_lugar"]) == (int(voto["camara"]) >= int(voto["min_camara"])) and bool(voto["culpable"]) == (bool(voto["ha_lugar"]) and int(voto["senado"]) >= int(voto["min_senado"])), "ha lugar y culpable siguen sus quórums")
		_check(bool(v["aprobada"]) != bool(voto["culpable"]), "el gobierno resiste si no hay culpabilidad")
		_check((v["oficialismo"] as Dictionary).has("camara"), "trae los asientos del oficialismo para el hemiciclo")
		if bool(voto["culpable"]):
			vio["culpable"] += 1
			var d: Dictionary = voto["destituido"]
			_check(antes == "" or (m.gabinete.de_ministerio(slot) != antes and not d.is_empty()), "culpable: hay destitución y asume otra persona (%s)" % str(d))
			_check(e.ind("capital") < cap, "y cuesta capital")
			_check(VotacionAcusacion.texto_consecuencia(v).contains("destitución"), "la pantalla lo dice")
		elif bool(voto["ha_lugar"]):
			vio["absuelto"] += 1
			_check(m.gabinete.de_ministerio(slot) == antes, "absuelto en el Senado: sigue en el cargo")
		else:
			vio["no_ha_lugar"] += 1
			_check(m.gabinete.de_ministerio(slot) == antes and not VotacionAcusacion.sigue(v), "no ha lugar: no pasa al Senado")
		m.cerrar()
	_check(int(vio["no_ha_lugar"]) > 0 and int(vio["culpable"]) > 0, "se ven los desenlaces (%s)" % str(vio))
	# determinismo: misma semilla y misma acción, mismo resultado
	var r1 := AyudaV2.gobierno(datos, 77, [])
	var r2 := AyudaV2.gobierno(datos, 77, [])
	_check(r1.eventos.aplicar_evento(evt)["votacion"]["voto"] == r2.eventos.aplicar_evento(evt)["votacion"]["voto"], "la acusación es determinista con la semilla")
	r1.cerrar()
	r2.cerrar()


func _interpelacion(datos: Dictionary) -> void:
	var genero := RegEx.create_from_string("(?i)\\b(el ministro|la ministra)\\b")
	var n := 0
	var m := AyudaV2.gobierno(datos, 41, [])
	var paso := float(datos["leyes"]["actores"]["paso"])
	for e in datos["eventos"]:
		if not String(e["id"]).begins_with("evt_interpelacion_"):
			continue
		n += 1
		_check(String(e["descripcion"]).contains("Art. 52 n.º 1 letra b") and String(e["descripcion"]).contains("ficticio"), "%s cita el Art. 52 n.º 1 letra b y se rotula ficticio" % e["id"])
		_check(genero.search(String(e["titulo"]) + " " + String(e["descripcion"])) == null, "%s no fija el género" % e["id"])
		_check(e.has("actor") and String(e["actor"]["id"]).begins_with("min_") and (e["opciones"] as Array).map(func(o: Dictionary) -> int: return int(o["relacion"])) == [1, 0, -1], "%s: el ministerio interpelado y apoyar, negociar o ignorar" % e["id"])
		var id := String(e["id"])
		m.estado.eventos_ocurridos[id] = m.eventos.semana_abs()
		var antes := m.eventos.relacion_actor(String(e["actor"]["id"]))
		_check(bool(m.eventos.decidir(id, 2)["ok"]), "%s: se decide con el sistema de eventos" % id)
		_check(is_equal_approx(m.eventos.relacion_actor(String(e["actor"]["id"])), antes - paso), "%s: dejarle sin respaldo baja la relación (renuncia si cae bajo el umbral)" % id)
	m.cerrar()
	_check(n >= 2, "hay interpelaciones (%d)" % n)


func _iniciativa_exclusiva(datos: Dictionary, leyes: Dictionary) -> void:
	var con := {}
	var sin := {}
	var decreto := {}
	var no_ley := {}
	for c in datos["cartas"]:
		var ley: Variant = c["requisitos"]["ley"]
		var costo := MotorLegal.costo_fiscal(c["efectos"])
		if ley != null and String(ley) != "decreto_supremo" and costo > 0.0 and con.is_empty():
			con = c
		elif ley != null and String(ley) != "decreto_supremo" and costo <= 0.0 and sin.is_empty():
			sin = c
		elif ley != null and String(ley) == "decreto_supremo" and costo > 0.0 and decreto.is_empty():
			decreto = c
		elif ley == null and costo > 0.0 and no_ley.is_empty():
			no_ley = c
	_check(FichaCarta.iniciativa_exclusiva(con, leyes), "una ley con gasto es de iniciativa exclusiva (%s)" % con.get("id", ""))
	_check(not FichaCarta.iniciativa_exclusiva(sin, leyes), "una ley sin gasto no lo es")
	_check(decreto.is_empty() or not FichaCarta.iniciativa_exclusiva(decreto, leyes), "un decreto supremo no es ley")
	_check(no_ley.is_empty() or not FichaCarta.iniciativa_exclusiva(no_ley, leyes), "una carta que no es ley tampoco")


func _interfaz(datos: Dictionary) -> void:
	var leyes: Dictionary = datos["leyes"]
	var con := {}
	for c in datos["cartas"]:
		if FichaCarta.iniciativa_exclusiva(c, leyes):
			con = c
			break
	var f := FichaAmpliada.crear(con, 2, leyes, "Puedes volver a presentarla en 52 semanas")
	root.add_child(f)
	await process_frame
	var t := _textos(f, [])
	_check(t.any(func(x: String) -> bool: return x.contains("Iniciativa exclusiva del Presidente (Art. 65)")), "la ficha muestra la iniciativa exclusiva")
	_check(t.has("Puedes volver a presentarla en 52 semanas"), "y el aviso del Art. 68")
	f.queue_free()
	# hemiciclo: el anillo del oficialismo y la cifra en rojo de la acusación no rompen el dibujo
	var h := Hemiciclo.new()
	h.size = Vector2(358, 205)
	h.configurar_votos(155, 80, 20, 55)
	h.oficialismo = 70
	root.add_child(h)
	h.animar_votacion(78, 80)
	await process_frame
	_check(h.oficialismo == 70, "el hemiciclo recibe los asientos del oficialismo")
	h.queue_free()
	# Congreso: presidencias, «Mis leyes» y caídos, y la acusación en la pantalla de evento
	var m := AyudaV2.gobierno(datos, 43, [])
	var a := _ley(datos, m, false)
	m.estado.registrar_accion("votacion", {"carta": a, "aprobada": true, "agenda": true, "tc": false})
	m.estado.registrar_accion("votacion", {"carta": a, "aprobada": false, "agenda": true, "etapa": "primer_tramite", "tc": false})
	var panel := PanelesDia.congreso(m)
	root.add_child(panel)
	await process_frame
	await process_frame
	var tx := "\n".join(PackedStringArray(_textos(panel, [])))
	_check(tx.contains("Presidencia de la Cámara de Diputadas y Diputados: ") and tx.contains("(nombres ficticios)"), "el Congreso muestra las presidencias ficticias")
	_check(tx.contains("Mis leyes (1)") and tx.contains("Proyectos que cayeron (1)"), "y las dos listas")
	var boton: Button = panel.find_child("BotonMisLeyes", true, false)
	_check(boton != null, "«Mis leyes» se abre con un botón")
	if boton != null:
		_check(boton.size.y >= Tema.TACTIL - 0.5, "zona táctil de al menos 44 px")
		boton.pressed.emit()
		await process_frame
		_check("\n".join(PackedStringArray(_textos(panel, []))).contains("Ley N° %s (ficticio)" % RegistroLeyes.numero_texto(int(leyes["congreso"]["numeracion_leyes"]["ultimo_numero_real"]) + 1)), "al abrirla se ve la ley con su número ficticio")
	panel.queue_free()
	var evt: Dictionary = {}
	for e in datos["eventos"]:
		if String(e["id"]) == "evt_acusacion_interior":
			evt = e
	var res := m.eventos.aplicar_evento(evt)
	var capa := OverlaysDia.evento(res, func() -> void: pass, leyes["congreso"]["nombres"], 10)
	root.add_child(capa)
	await process_frame
	var tc := "\n".join(PackedStringArray(_textos(capa, [])))
	_check(tc.contains("declarar que ha lugar") and tc.contains("Art. 52"), "la acusación se muestra con sus reglas: %s" % tc.left(200))
	_check(tc.contains("Pasa al Senado") == VotacionAcusacion.sigue(res["votacion"]), "pasa al Senado solo si ha lugar")
	capa.queue_free()
	var vt := OverlaysDia.eventos_de_votaciones(m)
	_check(vt.is_empty(), "sin leyes votadas esta semana")
	m.cerrar()
	await process_frame
