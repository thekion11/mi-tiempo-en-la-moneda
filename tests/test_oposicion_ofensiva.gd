extends SceneTree
## §R11: oposición ofensiva (OposicionOfensiva). Fiscalizar junta antecedentes; la interpelación y la acusación los usan y tienen quórum
## de la Constitución; las leyes alternativas y la alianza dejan votos para la campaña siguiente; azar propio, replay idéntico y panel.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO OFENSIVA: ", msg)


func _en_oposicion(datos: Dictionary, semilla: int) -> MotorTurno:
	var resp: Array[Dictionary] = []
	for pr in datos["ideologia"]["preguntas"]:
		resp.append(pr["opciones"][1])
	var m: MotorTurno = null
	for k in range(20):
		m = Partida.crear(datos, semilla + k * 1000, GeneradorPartido.construir_partido("Opo", "OPO", "metropolitana", resp, datos["ideologia"]))
		for _i in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			m.terminar_turno()
		m.resolver_eleccion_presidencial()
		m.continuar_carrera()
		m.iniciar_turno()
		if m.estado.etapa == "oposicion":
			return m
	return m


func _razon(r: Dictionary) -> String:
	return String(r.get("razon", ""))


func _init() -> void:
	var datos := Datos.cargar_todo()
	var c: Dictionary = datos["leyes"]["oposicion_ofensiva"]
	var m := _en_oposicion(datos, 177)
	var e := m.estado
	_check(e.etapa == "oposicion", "la partida llega a la oposición")
	# 0) Mirar no cambia nada.
	var h0 := e.calcular_huella()
	var v0: Dictionary = m.oposicion.vista()["ofensiva"]
	_check(e.calcular_huella() == h0 and int(v0["evidencia"]) == 0 and float(v0["legado"]) == 0.0 and int(v0["votos"]["dip"]) > 0, "la vista ofensiva es de solo lectura y parte en cero")
	# 1) Fiscalizar: cuesta capital, una vez por semana, suma antecedentes si hay hallazgo y no consume el azar de la partida.
	e.indicadores["capital"] = 60.0
	e.indicadores["cohesion"] = 70.0
	var azar := m.rng.state
	var hallazgos := 0
	for s in range(8):
		var cap := e.ind("capital")
		var ev0 := int(m.oposicion.vista()["ofensiva"]["evidencia"])
		var r := m.oposicion.actuar("fiscalizar", "seguridad")
		_check(bool(r["ok"]) and is_equal_approx(e.ind("capital") - cap + _suma(r["efectos"], "capital"), -float(c["fiscalizar"]["costo"])), "fiscalizar cuesta capital (%s)" % _razon(r))
		if bool(r.get("exito", false)):
			hallazgos += 1
			_check(int(m.oposicion.vista()["ofensiva"]["evidencia"]) == mini(int(c["evidencia_max"]), ev0 + 1), "un hallazgo suma un antecedente")
		if s == 0:
			_check(_razon(m.oposicion.actuar("fiscalizar", "gasto")) == "opo_ya_esta_semana", "una fiscalización por semana")
		_check(m.rng.state == azar, "fiscalizar no consume el azar de la partida")
		m.terminar_turno()
		azar = m.rng.state
	_check(hallazgos >= 2 and hallazgos <= 7, "fiscalizar 8 semanas con 55 %% da entre 2 y 7 hallazgos (%d)" % hallazgos)
	# 2) Acusación: sin antecedentes no se puede; con ellos se vota en las dos cámaras, gasta los antecedentes y es una por periodo.
	var st := m.oposicion.estado_periodo()
	st["evidencia"] = 0
	_check(_razon(m.oposicion.verificar("acusar", "")) == "opo_sin_evidencia", "sin antecedentes no se acusa")
	st["evidencia"] = int(c["acusacion"]["evidencia_min"]) + 1
	e.indicadores["capital"] = 60.0
	var pc: Dictionary = OposicionOfensiva.prob_camaras(m, st)
	_check(float(pc["camara"]) > 0.0 and float(pc["senado"]) > 0.0 and is_equal_approx(OposicionOfensiva.prob(m, st, "acusar", ""), float(pc["camara"]) * float(pc["senado"])), "la acusación tiene probabilidad en cada cámara")
	var ra := m.oposicion.actuar("acusar", "")
	_check(bool(ra["ok"]) and int(m.oposicion.vista()["ofensiva"]["evidencia"]) == 0 and (ra["detalle"] as Dictionary).has("camara"), "acusar gasta los antecedentes y dice qué hizo cada cámara")
	var esperado: Array = c["acusacion"]["aprobada"] if bool(ra["exito"]) else (c["acusacion"]["senado_rechaza"] if bool(ra["detalle"]["camara"]) else c["acusacion"]["camara_rechaza"])
	_check(ra["efectos"] == esperado, "los efectos de la acusación siguen al resultado")
	_check(_razon(m.oposicion.actuar("interpelar", "")) == "opo_ya_esta_semana", "una acción ofensiva por semana")
	m.terminar_turno()
	st = m.oposicion.estado_periodo()
	st["evidencia"] = 4
	e.indicadores["capital"] = 60.0
	_check(_razon(m.oposicion.verificar("acusar", "")) == "opo_tope_periodo", "una acusación por periodo")
	# 3) Interpelación: más probable con antecedentes; espera entre una y otra; necesita un tercio de la Cámara.
	var p_con := OposicionOfensiva.prob(m, st, "interpelar", "")
	st["evidencia"] = 0
	var p_sin := OposicionOfensiva.prob(m, st, "interpelar", "")
	_check(p_con > p_sin, "los antecedentes hacen prosperar la interpelación (%s > %s)" % [p_con, p_sin])
	st["evidencia"] = 2
	if not e.extra.has("congreso"):  # §R13: la bancada que dejó la elección cambia con el ruido; la prueba se asegura el tercio de la Cámara
		e.extra["congreso"] = {}
	e.extra["congreso"]["diputados"] = maxi(int(e.extra["congreso"].get("diputados", 0)), 60)
	_check(bool(m.oposicion.actuar("interpelar", "")["ok"]) and int(m.oposicion.vista()["ofensiva"]["evidencia"]) == 2 - int(c["interpelacion"]["usa_evidencia"]), "interpelar usa un antecedente")
	m.terminar_turno()
	_check(_razon(m.oposicion.verificar("interpelar", "")) == "opo_ya_esta_semana", "entre interpelaciones pasan semanas")
	var cong: Dictionary = e.extra.get("congreso", {}).duplicate()
	var esc := int(e.partido.get("escanos_propios", 0))
	e.extra["congreso"] = {"senadores": 0, "diputados": 0}
	e.partido["escanos_propios"] = 0
	e.indicadores["cohesion"] = 10.0
	e.indicadores["rival"] = 80.0
	_check(_razon(m.oposicion.verificar("investigadora", "")) == "opo_sin_firmas", "sin bancada ni aliados no hay quórum para una investigadora")
	if cong.is_empty():
		e.extra.erase("congreso")
	else:
		e.extra["congreso"] = cong
	e.partido["escanos_propios"] = esc
	e.indicadores["cohesion"] = 70.0
	e.indicadores["rival"] = 50.0
	# 4) Leyes alternativas: dejan programa para la próxima campaña, con espera y sin repetir el tema.
	e.indicadores["capital"] = 60.0
	var rl := m.oposicion.actuar("ley_alt", "seguridad")
	var prog := float(c["ley_alternativa"]["temas"][0]["programa"])
	_check(bool(rl["ok"]) and is_equal_approx(float(m.oposicion.vista()["ofensiva"]["legado"]), prog * (1.0 if bool(rl["exito"]) else 0.5)), "una ley alternativa deja programa para la campaña siguiente")
	_check(_razon(m.oposicion.verificar("ley_alt", "probidad")) == "opo_ya_esta_semana", "entre leyes alternativas pasan semanas")
	for _i in range(int(c["ley_alternativa"]["espera"])):
		m.terminar_turno()
	_check(_razon(m.oposicion.verificar("ley_alt", "seguridad")) == "opo_opcion_invalida", "el mismo tema no se presenta dos veces")
	e.indicadores["capital"] = 60.0
	_check(bool(m.oposicion.actuar("ley_alt", "probidad")["ok"]), "otra ley alternativa después de la espera")
	# 5) Alianza: una por periodo, desde su semana; el pacto programático pide dos leyes; deja huella para la campaña.
	_check(e.turno_actual >= int(c["alianza"]["desde_semana"]), "ya es semana de pactos (%d)" % e.turno_actual)
	var antes := float(m.oposicion.vista()["ofensiva"]["legado"])
	var coh := e.ind("cohesion")
	_check(bool(m.oposicion.actuar("alianza", "pacto_amplio")["ok"]), "se puede sellar el pacto amplio")
	var amplio: Dictionary = c["alianza"]["opciones"][0]
	_check(is_equal_approx(float(m.oposicion.vista()["ofensiva"]["legado"]), minf(antes + float(amplio["huella"]), float(c["legado_tope"]))) and e.ind("cohesion") < coh, "el pacto amplio deja votos y cuesta cohesión")
	_check(float(m.oposicion.vista()["ofensiva"]["disposicion"]) > 0.0, "la disposición se calcula")
	_check(_razon(m.oposicion.verificar("alianza", "solo")) == "opo_tope_periodo", "una alianza por periodo")
	# 6) El legado llega a la campaña siguiente el día 1 y no se vuelve a sumar.
	var legado := float(m.oposicion.vista()["ofensiva"]["legado"])
	var g := 0
	while e.etapa == "oposicion" and g < 80:
		g += 1
		e.indicadores["cohesion"] = 100.0  # §R13: que gane las primarias internas (las prueba tests/test_primarias.gd)
		e.opo["pri"] = 7.0
		e.extra["castigo_derrota"] = 0.0  # integración 12-14: con la oposición de main la derrota anterior dejaba el voto en 49,8 (umbral 50)
		m.terminar_turno()
	Bots.jugar_previa(m)  # 27-dic-2026: etapa previa corta antes de la campaña siguiente
	_check(e.etapa == "campana", "después de la oposición (y la etapa previa corta) viene la campaña")
	m.mod.campana_dec.eventos_semana()
	m.mod.campana_dec.eventos_semana()
	var de_opo := m.mod.campana_dec.historial().filter(func(x: Dictionary) -> bool: return String(x["fuente"]) == "oposicion")
	_check(de_opo.size() == 1 and absf(float(de_opo[0]["nac"]) - legado) < 0.02, "la campaña parte con lo que dejó la oposición (%s de %s)" % [str(de_opo), legado])
	_check(_razon(m.oposicion.verificar("fiscalizar", "gasto")) == "opo_fuera_de_etapa", "en campaña no se fiscaliza")
	m.cerrar()
	# 7) Primarias y pacto programático, y replay idéntico de una oposición con acciones ofensivas.
	var limpio := _en_oposicion(datos, 191)
	limpio.oposicion.actuar("postura", "propositiva")
	limpio.oposicion.actuar("fiscalizar", "gasto")
	limpio.oposicion.actuar("ley_alt", "regiones")
	_check(_razon(limpio.oposicion.verificar("alianza", "pacto_programatico")) in ["opo_alianza_temprano", "opo_faltan_leyes"], "el pacto programático no está disponible al principio")
	for _i in range(int(c["alianza"]["desde_semana"])):
		limpio.terminar_turno()
	limpio.oposicion.actuar("fiscalizar", "licitaciones")
	_check(_razon(limpio.oposicion.verificar("alianza", "pacto_programatico")) == "opo_faltan_leyes", "el pacto programático pide dos leyes alternativas")
	var rp := limpio.oposicion.actuar("alianza", "primarias")
	_check(bool(rp["ok"]), "primarias: se pueden convocar (%s)" % _razon(rp))
	if bool(rp.get("ok", false)):
		var prim: Dictionary = c["alianza"]["opciones"][2]
		var lg := float(limpio.estado.extra["opo_legado"]["alianza"])
		_check(is_equal_approx(lg, float(prim["huella"]) if bool(rp["exito"]) else float(prim["mal_huella"])), "las primarias dejan votos si salen bien y restan si no (%s)" % lg)
	limpio.terminar_turno()
	var gl: Dictionary = JSON.parse_string(JSON.stringify(limpio.estado.exportar_guardado(Datos.huella(datos))))
	var re := Partida.reproducir(datos, gl)
	_check(re != null and re.estado.calcular_huella() == limpio.estado.calcular_huella(), "el replay de una oposición ofensiva da el mismo estado")
	if re != null:
		re.cerrar()
	# 8) Panel: tarjetas nuevas, botones de 44 px o más con nombre, y el aviso al fiscalizar.
	var avisos: Array[String] = []
	var panel := PanelOposicion.crear(limpio, func(t: String) -> void: avisos.append(t))
	root.add_child(panel)
	var botones := panel.find_children("", "Button", true, false)
	var metas := botones.map(func(b: Node) -> String: return String(b.get_meta("accion", "")).get_slice(":", 0))
	for a in ["fiscalizar", "investigadora", "interpelar", "acusar", "ley_alt", "alianza"]:
		_check(metas.has(a), "el panel ofrece «%s»" % a)
	for b in botones:
		_check((b as Button).custom_minimum_size.y >= 44.0, "cada botón mide al menos 44 px")
	for b in botones:
		if String(b.get_meta("accion", "")) == "fiscalizar:seguridad" and not (b as Button).disabled:
			(b as Button).pressed.emit()
			break
	_check(avisos.size() == 1 and (avisos[0].begins_with("Hallazgo") or avisos[0].begins_with("La respuesta")), "al fiscalizar llega el aviso: %s" % str(avisos))
	panel.queue_free()
	limpio.cerrar()
	print("OPOSICION OFENSIVA: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)


func _suma(efectos: Array, ind: String) -> float:
	var t := 0.0
	for ef in efectos:
		if String(ef["ind"]) == ind:
			t += float(ef["delta"])
	return t
