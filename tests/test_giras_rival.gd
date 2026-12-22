extends SceneTree
## Ronda 13 (dueño, 16-dic-2026, «Súmalas todas»): (a) giras regionales: apoyo local y mejor relación con gobernador y alcaldes a cambio
## de semanas fuera de Santiago (un movimiento interno menos, leyes más caras y pendientes que se pagan al volver); validaciones, volver
## antes, enfriamiento y replay. (b) rival de oposición con nombre: crece con tus errores y baja con tus aciertos, reacciona en la prensa y
## el muro, te enfrenta en la campaña siguiente (debate y voto), replay idéntico y bots sin romperse. Interfaz a 390 y 1280 px.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO GIRAS_RIVAL: ", msg)
		_fallos += 1


func _init() -> void:
	var datos := Datos.cargar_todo()
	_gira_basica(datos)
	_gira_validaciones(datos)
	_gira_volver_antes(datos)
	_rival_errores_aciertos(datos)
	_rival_eleccion(datos)
	_replay(datos)
	_bots(datos)
	await _interfaz(datos)
	print("test_giras_rival: ", "OK" if _fallos == 0 else "%d fallos" % _fallos)
	quit(1 if _fallos > 0 else 0)


func _gob(datos: Dictionary, semilla: int, hasta_turno: int) -> MotorTurno:
	var m := AyudaV2.gobierno(datos, semilla)
	m.mod.agendas.cargar(datos["elenco_ampliado"])  # el rival con nombre sale del elenco ampliado (Partida lo carga siempre)
	while m.estado.turno_actual < hasta_turno and m.estado.etapa == "gobierno":
		m.terminar_turno()
	return m


func _carta_ley(m: MotorTurno) -> Dictionary:
	for c in m.catalogo_cartas:
		var req: Variant = c.get("requisitos")
		if req is Dictionary and (req as Dictionary).get("ley") != null and int(c["costo_pa"]) <= 2:
			return c
	return {}


func _gira_basica(datos: Dictionary) -> void:
	var cfg: Dictionary = datos["leyes"]["giras"]
	var m := _gob(datos, 71, 6)
	var g := m.mod.giras
	var ley := _carta_ley(m)
	_check(not ley.is_empty(), "hay una carta que va al Congreso")
	var costo_antes := m.costo_carta(ley)
	var maule0 := m.regiones.aprobacion_de(m.estado, "maule")
	var bio0 := m.regiones.aprobacion_de(m.estado, "biobio")
	var voz := m.mod.voz
	var gi := int(voz.idx.get("maule", -1))
	var rel0 := float(voz.st()["g"][gi]) if not voz.st().is_empty() else -1.0
	var cap0 := m.estado.ind("capital")
	var int0 := m.estado.internos_actual
	var pv := g.vista_previa(["maule", "biobio"], 2)
	_check(float(pv["aprob_region"]) > 0.0 and float(pv["capital"]) < 0.0 and float(pv["cohesion"]) < 0.0, "la vista previa muestra beneficio y costo: %s" % str(pv))
	var r := g.iniciar(["maule", "biobio"], 2)
	_check(bool(r["ok"]), "parte de gira: %s" % str(r))
	_check(not g.activa().is_empty(), "la gira queda en curso")
	_check(m.regiones.aprobacion_de(m.estado, "maule") > maule0 and m.regiones.aprobacion_de(m.estado, "biobio") > bio0, "sube la aprobación en las regiones visitadas")
	_check(m.estado.internos_actual == maxi(0, int0 - int(cfg["ausencia"]["internos_menos"])), "un movimiento interno menos esta semana (%d → %d)" % [int0, m.estado.internos_actual])
	_check(m.costo_carta(ley) == costo_antes + int(cfg["ausencia"]["recargo_leyes"]), "las cartas que van al Congreso cuestan más de gira (%d → %d)" % [costo_antes, m.costo_carta(ley)])
	if rel0 >= 0.0:
		_check(float(voz.st()["g"][gi]) > rel0, "mejora la relación con el gobernador del Maule")
	_check(not bool(g.iniciar(["aysen"], 1)["ok"]), "no se puede partir de nuevo mientras estás de gira")
	m.terminar_turno()  # segunda semana fuera
	_check(int(g.activa().get("hechas", 0)) == 2, "segunda semana de gira")
	_check(m.estado.internos_actual < int(datos["leyes"]["movimientos_internos"]["por_turno"]), "la segunda semana también resta un movimiento interno")
	var cap1 := m.estado.ind("capital")
	m.terminar_turno()  # vuelve
	_check(g.activa().is_empty(), "al cumplirse las semanas vuelve a Santiago")
	_check(m.costo_carta(ley) == costo_antes, "de vuelta, las leyes cuestan lo de siempre")
	var vuelta: Array = m.estado.registro_acciones.filter(func(a: Dictionary) -> bool: return String(a["tipo"]) == "gira" and String(a["detalle"]["fase"]) == "vuelta")
	_check(vuelta.size() == 1 and absf(float(vuelta[0]["detalle"]["pend"]) - float(pv["pendientes"])) < 1e-6, "se pagan los pendientes acumulados (%s)" % str(vuelta))
	_check(cap1 > -INF and cap0 > -INF, "capital leído")
	_check(not bool(g.iniciar(["aysen"], 1)["ok"]) and g.semanas_para_poder() > 0, "tras volver hay enfriamiento antes de otra gira")


func _gira_validaciones(datos: Dictionary) -> void:
	var m := _gob(datos, 72, 6)
	var g := m.mod.giras
	_check(String(g.verificar(["metropolitana"], 1)["razon"]) == "gira_invalida", "la Metropolitana no es una gira (es Santiago)")
	_check(String(g.verificar(["maule", "maule"], 1)["razon"]) == "gira_invalida", "sin regiones repetidas")
	_check(String(g.verificar(["maule", "biobio", "aysen", "arica"], 1)["razon"]) == "gira_invalida", "a lo más 3 regiones")
	_check(String(g.verificar(["maule"], 4)["razon"]) == "gira_invalida", "a lo más 3 semanas")
	_check(String(g.verificar([], 1)["razon"]) == "gira_invalida", "al menos una región")
	_check(not bool(g.volver()["ok"]), "no se puede volver sin estar de gira")
	var m2 := AyudaV2.gobierno(datos, 73)
	m2.mod.agendas.cargar(datos["elenco_ampliado"])
	_check(String(m2.mod.giras.verificar(["maule"], 1)["razon"]) == "gira_no_disponible", "no en la primera semana")
	for k in ["gira_no_disponible", "gira_en_curso", "gira_reciente", "gira_invalida", "sin_gira"]:
		_check(Razones.TEXTOS.has(k), "la razón %s tiene texto" % k)
	var f1: float = g.vista_previa(["maule"], 1)["aprob_region"]
	var f3: float = g.vista_previa(["maule", "biobio", "aysen"], 1)["aprob_region"]
	_check(f3 < f1, "recorrer varias regiones rinde menos en cada una")
	_check(float(g.vista_previa(["maule", "biobio", "aysen"], 1)["pendientes"]) > float(g.vista_previa(["maule"], 1)["pendientes"]), "y acumula más pendientes")


func _gira_volver_antes(datos: Dictionary) -> void:
	var m := _gob(datos, 74, 6)
	var g := m.mod.giras
	g.iniciar(["aysen"], 3)
	m.terminar_turno()
	var pend := float(g.activa()["pend"])
	var r := g.volver()
	_check(bool(r["ok"]) and g.activa().is_empty(), "vuelve antes a Santiago")
	_check(absf(float(r["pendientes"]) - pend) < 1e-6, "paga solo los pendientes acumulados hasta hoy")


func _rival_errores_aciertos(datos: Dictionary) -> void:
	var c: Dictionary = datos["leyes"]["rival_nemesis"]
	var m := _gob(datos, 75, 4)
	var nm := m.mod.nemesis
	_check(nm.activo() and nm.visible(), "el rival existe y se ve en el gobierno")
	_check(String(nm.ficha()["nombre"]).contains("Echeverría"), "el rival es un personaje ficticio del elenco con nombre: %s" % str(nm.ficha()))
	var f0 := nm.fuerza()
	m.estado.registrar_accion("escandalo_ministro", {"ministro": String(m.estado.gabinete[0])})
	m.estado.registrar_accion("votacion", {"carta": "x", "aprobada": false})
	m.terminar_turno()
	_check(nm.fuerza() > f0 + 3.0, "tus errores lo hacen crecer (%.1f → %.1f)" % [f0, nm.fuerza()])
	var re := nm.reaccion()
	_check(not re.is_empty() and String(re["clave"]) == "ley_rechazada", "reacciona al hecho más pesado de la semana: %s" % str(re))
	_check(nm.causas().size() >= 2, "anota sus causas")
	var lin: Dictionary = FichasPersonajes.lineas().get("nemesis", {})
	_check(lin.has("prensa") and lin.has("muro") and (lin["prensa"] as Dictionary).has("escandalo") and (lin["muro"] as Dictionary).has("escandalo"), "hay declaración y publicación para su reacción")
	for k in c["pesos"]:
		if k != "promesa_atrasada":
			_check((lin["prensa"] as Dictionary).has(String(k)) and (lin["muro"] as Dictionary).has(String(k)), "textos de reacción para «%s»" % k)
	var f1 := nm.fuerza()
	for _i in range(3):
		m.estado.registrar_accion("obra_terminada", {"obra": "o", "nombre": "Puente de prueba", "retrasos": 0})
		m.estado.registrar_accion("sala_crisis", {"tipo": "x", "fase": "cierre", "pts": 5.0, "auto": false})
		m.terminar_turno()
	_check(nm.fuerza() < f1, "tus aciertos lo achican (%.1f → %.1f)" % [f1, nm.fuerza()])
	m.fx.sumar_ind("aprobacion", 20.0 - m.estado.ind("aprobacion"))
	var f2 := nm.fuerza()
	m.terminar_turno()
	_check(nm.fuerza() > f2, "la aprobación baja lo alimenta")
	_check(nm.fuerza() >= float(c["min"]) and nm.fuerza() <= float(c["max"]), "fuerza dentro de sus límites")
	_check(NIVEL_OK.has(nm.nivel()), "nivel conocido: %s" % nm.nivel())
	# la gira también le da aire
	var m2 := _gob(datos, 76, 6)
	var base := _gob(datos, 76, 6)
	m2.mod.giras.iniciar(["maule"], 2)
	for _i in range(2):
		m2.terminar_turno()
		base.terminar_turno()
	_check(m2.mod.nemesis.fuerza() > base.mod.nemesis.fuerza(), "mientras estás de gira el rival gana terreno (%.1f vs %.1f)" % [m2.mod.nemesis.fuerza(), base.mod.nemesis.fuerza()])


const NIVEL_OK := ["debil", "en_pie", "fuerte", "amenaza"]


func _rival_eleccion(datos: Dictionary) -> void:
	var c: Dictionary = datos["leyes"]["rival_nemesis"]
	var m := _gob(datos, 77, 4)
	var nm := m.mod.nemesis
	_check(nm.rival_eleccion() == "" and nm.efecto_eleccion() == 0.0, "en el gobierno aún no hay elección contra él")
	m.estado.extra[RivalNemesis.CLAVE]["f"] = 90.0
	var ciclo := m.estado.ciclo
	m.estado.etapa = "campana"
	m.estado.ciclo = ciclo + 1
	_check(nm.rival_eleccion() == nm.id(), "en la campaña que sigue a tu gobierno es tu rival")
	_check(nm.visible(), "y se sigue viendo en la campaña")
	var ef := nm.efecto_eleccion()
	_check(ef < 0.0 and ef >= -float(c["eleccion"]["tope"]), "fuerte, te resta votos (%.2f)" % ef)
	m.estado.extra[RivalNemesis.CLAVE]["f"] = 10.0
	_check(nm.efecto_eleccion() > 0.0, "débil, te suma votos")
	m.estado.ciclo = ciclo + 2
	_check(nm.rival_eleccion() == "", "no es tu rival en elecciones que no siguen a su gobierno")
	m.estado.ciclo = ciclo + 1
	m.mod.debate._st()["pend"] = {}
	var evs := m.mod.debate.eventos_semana([{"id": "evt_debate"}])
	_check(not evs.is_empty() and String(m.mod.debate.pendiente().get("rival", "")) == nm.id(), "el debate presidencial de esa campaña es contra él")
	m.estado.extra[RivalNemesis.CLAVE]["f"] = 90.0
	m.estado.turno_actual = int(datos["leyes"]["hemiciclo"]["semanas_campana"]) + 1
	var r1 := m.mandato.resolver_eleccion()
	var ue := m.estado.ultima_eleccion
	_check(bool(r1["ok"]) and ue.has("rival_nemesis") and float(ue["rival_nemesis"]) < 0.0, "el voto lleva el peso del rival y la pantalla lo puede mostrar: %s" % str(ue.get("rival_nemesis")))


func _partida(datos: Dictionary) -> MotorTurno:
	var resp: Array[Dictionary] = []
	for pr in datos["ideologia"]["preguntas"]:
		resp.append(pr["opciones"][0])
	var rng := RandomNumberGenerator.new()
	for s in range(6400, 6420):
		rng.seed = s
		var x := Partida.crear(datos, s, GeneradorPartido.construir_partido("Gir", "GIR", "metropolitana", resp, datos["ideologia"]))
		Bots.jugar_previa(x)
		for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(x, "codicioso", rng)
			x.terminar_turno()
		if Bots.elegir(x, datos, "codicioso", rng) and x.estado.etapa == "gobierno":
			return x
	return null


func _replay(datos: Dictionary) -> void:
	var m := _partida(datos)
	_check(m != null, "llega al gobierno para el replay")
	if m == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var giras := 0
	for i in range(40):
		if m.estado.etapa != "gobierno":
			break
		if i == 4 or i == 16:
			giras += 1 if bool(m.mod.giras.iniciar(["biobio", "nuble"] if i == 4 else ["aysen"], 3 if i == 4 else 2)["ok"]) else 0
		if i == 6:
			m.mod.giras.volver()
		Bots.jugar_turno(m, "humano", rng)
		m.terminar_turno()
	_check(giras == 2, "la partida hizo dos giras (%d)" % giras)
	var huella := Datos.huella(datos)
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(huella)))
	_check(ValidarGuardado.guardado_valido(g), "el guardado con giras es válido")
	var re := Partida.reproducir(datos, g)
	_check(re != null and re.estado.calcular_huella() == m.estado.calcular_huella(), "el replay con giras y rival es idéntico")
	if re != null:
		_check(str(re.estado.extra.get("giras", {})) == str(m.estado.extra.get("giras", {})), "mismo estado de giras tras el replay")
		_check(str(re.estado.extra.get(RivalNemesis.CLAVE, {})) == str(m.estado.extra.get(RivalNemesis.CLAVE, {})), "mismo rival tras el replay")


func _bots(datos: Dictionary) -> void:
	var fs: Array[float] = []
	for s in [81, 82, 83]:
		var m := AyudaV2.gobierno(datos, s)
		m.mod.agendas.cargar(datos["elenco_ampliado"])
		var rng := RandomNumberGenerator.new()
		rng.seed = s
		for _i in range(100):
			if m.estado.etapa != "gobierno":
				break
			Bots.jugar_turno(m, "humano", rng)
			m.terminar_turno()
		fs.append(m.mod.nemesis.fuerza())
		_check(m.mod.nemesis.serie().size() > 0, "el rival tiene su serie semanal")
	print("  fuerza del rival tras 100 semanas (bot humano): ", fs)
	_check(fs.any(func(f: float) -> bool: return f > 0.0 and f < 100.0), "el rival no queda clavado en un extremo en todas las partidas")


func _interfaz(datos: Dictionary) -> void:
	var m := _gob(datos, 78, 6)
	m.estado.registrar_accion("escandalo_ministro", {"ministro": String(m.estado.gabinete[0])})
	m.terminar_turno()
	for tam in [Vector2(390, 844), Vector2(1280, 720)]:
		root.size = Vector2i(tam)
		var tarjeta := TarjetaRival.crear(m)
		root.add_child(tarjeta)
		tarjeta.size = Vector2(tam.x - 32.0, 0)
		await process_frame
		await process_frame
		_check(tarjeta.get_child_count() > 0, "la tarjeta del rival se arma (%s)" % str(tam))
		_check(_tiene(tarjeta, "BarraFuerza"), "la tarjeta trae la barra de fuerza")
		_check(tarjeta.get_combined_minimum_size().x <= tam.x - 32.0, "la tarjeta cabe en %d px" % int(tam.x))
		tarjeta.queue_free()
		var panel := PanelGira.crear(m, "maule", Callable())
		root.add_child(panel)
		await process_frame
		await process_frame
		var cards := panel.find_child("Tarjeta", true, false) as Control
		_check(cards != null and cards.get_combined_minimum_size().x <= tam.x, "el panel de gira cabe en %d px" % int(tam.x))
		var partir := panel.find_child("Partir", true, false) as Button
		_check(partir != null and partir.custom_minimum_size.y >= 44.0, "botón «Partir de gira» táctil")
		panel.queue_free()
		await process_frame
	var pg := PanelGira.crear(m, "maule", Callable())
	root.add_child(pg)
	await process_frame
	(pg.find_child("Partir", true, false) as Button).pressed.emit()
	await process_frame
	_check(not m.mod.giras.activa().is_empty(), "el botón «Partir de gira» inicia la gira")
	var res := {"electo": false, "balotaje": true, "ronda": 1, "voto_final": 47.0, "umbral": 50.0, "rival_nemesis": -1.5}
	var el: Control = PantallaEleccion.crear(m, datos["regiones"], m.estado.aprobacion_regional.duplicate(), res, func() -> void: pass)
	root.add_child(el)
	await process_frame
	var lr := el.find_child("LineaRival", true, false) as Label
	_check(lr != null and lr.text.contains("Echeverría"), "la pantalla de la elección dice cuánto pesó tu rival con nombre")
	el.queue_free()
	_check(not is_instance_valid(pg) or pg.is_queued_for_deletion(), "la hoja se cierra al partir")


func _tiene(n: Node, nombre: String) -> bool:
	return n.find_child(nombre, true, false) != null
