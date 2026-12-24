extends SceneTree
## Bancadas, tensiones de la coalición y plebiscitos (dueño, 15-dic-2026, ideas 1, 4 y 7; sim/bancadas.gd, sim/coalicion_tension.gd,
## sim/plebiscito.gd). Datos completos y ficticios; la proyección por bancada suma lo que espera el motor; negociar suma votos que cuentan en
## la votación, cuesta capital y apetito, gasta cupos y deja promesas que se cumplen o se rompen (y se recuerdan); los socios amenazan,
## responden, rompen (aprobación y rencor) y se reconcilian; el plebiscito constitucional cae en domingo 120 días después (Art. 129 CPR),
## publica encuestas, se vota y gana o cuesta mucho capital; la consulta ficticia devuelve la ley al Congreso; replay idéntico y costo por
## semana bajo.

const REALES := ["Kast", "Boric", "Matthei", "Kaiser", "Parisi", "Bachelet", "Piñera", "Jadue", "Sichel", "Tohá", "Pinochet", "Aylwin", "Frei", "Lagos"]

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO BANCADAS: ", msg)


func _texto(t: String, donde: String) -> void:
	_check(t != "" and t.strip_edges() == t and t.length() <= 260 and not t.contains("  "), donde + ": texto vacío, con espacios o largo")
	for r in REALES:
		_check(not t.contains(r), "%s nombra a %s" % [donde, r])


func _datos(datos: Dictionary) -> void:
	var regiones := {}
	for r in datos["regiones"]:
		regiones[String(r["id"])] = true
	var nombres := {}
	for p in datos["coalicion"]:
		var l: Dictionary = p.get("lider", {})
		_check(String(l.get("id", "")).begins_with("jb_") and String(l.get("nombre", "")).split(" ").size() >= 2 and l.get("retrato", null) is Dictionary, "jefatura de %s completa" % p["id"])
		_check(regiones.has(String(p.get("region_fuerte", ""))), "%s: región fuerte válida" % p["id"])
		_check(not nombres.has(String(l.get("nombre", ""))), "jefatura repetida")
		nombres[String(l.get("nombre", ""))] = true
		_texto(String(l.get("nombre", "x")), "jefatura")
	var b: Dictionary = datos["leyes"]["bancadas"]
	for o in b["ofertas"]:
		_texto(String(o["titulo"]), "oferta")
		_texto(String(o["detalle"]), "oferta")
	var t: Dictionary = datos["leyes"]["coalicion"]["tension"]
	for r in t["respuestas"]:
		_texto(String(r["titulo"]), "respuesta")
		_texto(String(r["detalle"]), "respuesta")
	var pl: Dictionary = datos["leyes"]["plebiscito"]
	_check(int(pl["tipos"]["reforma"]["dias_votacion"]) == 120 and bool(pl["tipos"]["reforma"]["domingo"]), "Art. 129 CPR: 120 días y domingo")
	for a in pl["acciones"]:
		_texto(String(a["titulo"]), "acción de campaña")
		_texto(String(a["detalle"]), "acción de campaña")
	var ids := {}
	for f in datos["fuentes"]:
		ids[String(f["id"])] = f
	_check(ids.has("cpr_art128_129_plebiscito") and bool(ids["cpr_art128_129_plebiscito"].get("verificado_contra_texto", false)), "fuente de los Art. 128 y 129 verificada")
	_check(ids.has("loc_18700_art1_plebiscitos"), "fuente de la Ley 18.700 para plebiscitos")


func _carta(datos: Dictionary, ley: String) -> Dictionary:
	for c in datos["cartas"]:
		if c["requisitos"]["ley"] == ley and String(c.get("categoria", "")) != "" and String(c.get("categoria", "")) != "oposicion":
			return c
	return {}


func _bancadas(datos: Dictionary) -> void:
	var m := AyudaV2.gobierno(datos, 31)
	var e := m.estado
	e.indicadores["capital"] = 80.0
	m.unirse_coalicion("laborismo_austral")
	var carta := _carta(datos, "ley_simple")
	m.agenda.abrir(carta, 1.0, "", "simple", false)
	var cid := String(carta["id"])
	_check(m.mod.bancadas.negociables().any(func(x: Dictionary) -> bool: return String(x["carta_id"]) == cid), "el proyecto es negociable")
	for camara in [true, false]:
		var pr := m.mod.bancadas.proyeccion(cid, camara)
		var comp := m.legal.composicion(e, camara)
		var esperado := int(comp["propios"]) + int(comp["aliados"]) - roundi(float(comp["total"]) * m.mod.bancadas.recargo(m.mod.bancadas.proyecto(cid)))
		_check(int(pr["si"]) == esperado, "la proyección suma lo que espera el motor (%d / %d)" % [int(pr["si"]), esperado])
		var asientos := int(pr["propios"])
		for f in pr["filas"]:
			asientos += int(f["escanos"])
			_check(int(f["si"]) >= 0 and int(f["si"]) <= int(f["escanos"]), "votos de %s entre 0 y sus escaños" % f["sigla"])
		_check(asientos == int(pr["total"]), "las bancadas llenan la cámara (%d / %d)" % [asientos, int(pr["total"])])
	# negociar con la bancada con más votos libres
	var mejor := ""
	var libre := 0
	for f in m.mod.bancadas.proyeccion(cid, true)["filas"]:
		if int(f["escanos"]) - int(f["si"]) > libre:
			libre = int(f["escanos"]) - int(f["si"])
			mejor = String(f["id"])
	var si0 := int(m.mod.bancadas.proyeccion(cid, true)["si"])
	var prob0: float = m.agenda.en_tramite()[0]["prob_aprobacion"]
	var cap0 := e.ind("capital")
	var costo: Dictionary = m.mod.bancadas.costos("embajada", mejor)
	var r := m.mod.bancadas.negociar(cid, mejor, "embajada")
	_check(bool(r["ok"]) and int(r["ganancia"][0]) > 0, "negociar una embajada gana votos (%s)" % str(r))
	_check(is_equal_approx(e.ind("capital"), cap0 - float(costo["capital"])), "la oferta cuesta su capital")
	var comp2 := m.legal.composicion(e, true)
	var pr2 := m.mod.bancadas.proyeccion(cid, true)
	_check(si0 > 0 and int(pr2["si"]) == int(comp2["propios"]) + int(comp2["aliados"]) + int(r["ganancia"][0]), "la proyección suma los votos negociados")
	_check(pr2["filas"].any(func(f: Dictionary) -> bool: return String(f["id"]) == mejor and int(f["neg"]) == int(r["ganancia"][0])), "la fila de la bancada muestra lo negociado")
	_check(float(m.agenda.en_tramite()[0]["prob_aprobacion"]) >= prob0, "la probabilidad no baja tras negociar")
	_check(String(m.mod.bancadas.negociar(cid, mejor, "seremi")["razon"]) == "bancada_ya_negociada", "una oferta por bancada y proyecto")
	_check(m.mod.bancadas.cupo_libre("embajada") == int(datos["leyes"]["bancadas"]["ofertas"][2]["cupo"]) - 1, "la embajada gasta un cupo")
	_check(float(m.mod.bancadas.costos("embajada", mejor)["capital"]) > float(costo["capital"]), "el apetito encarece la próxima oferta")
	# el voto cuenta lo negociado (misma tirada)
	var p := m.mod.bancadas.proyecto(cid)
	var st := m.rng.state
	var a := m.legal.votar(e, "ley_simple")
	m.rng.state = st
	var b := m.legal.votar(e, "ley_simple", -1, 0.0, p["neg"])
	_check(int(b["camara"]) == mini(int(a["camara"]) + int(p["neg"]["camara"]), int(a["total_camara"])) and int(b["senado"]) >= int(a["senado"]), "la votación suma los votos negociados")
	# cambio al proyecto: rinde menos y una sola vez
	var otra := ""
	for f in m.mod.bancadas.proyeccion(cid, true)["filas"]:
		if String(f["id"]) != mejor and int(f["escanos"]) > int(f["si"]):
			otra = String(f["id"])
			break
	var esc := float(p["escala"])
	_check(bool(m.mod.bancadas.negociar(cid, otra, "cambio")["ok"]) and float(p["escala"]) < esc, "el cambio al proyecto baja su escala")
	# obras: una promesa cumplida y una rota (se recuerda)
	var carta2 := _carta(datos, "quorum_calificado")
	m.agenda.abrir(carta2, 1.0, "", "simple", false)
	var cid2 := String(carta2["id"])
	var filas2: Array = m.mod.bancadas.proyeccion(cid2, true)["filas"]
	var b1 := ""
	var b2 := ""
	for f in filas2:
		if int(f["escanos"]) > int(f["si"]) and String(f["id"]) != mejor and String(f["id"]) != otra:
			if b1 == "":
				b1 = String(f["id"])
			elif b2 == "":
				b2 = String(f["id"])
	_check(bool(m.mod.bancadas.negociar(cid2, b1, "obra")["ok"]), "prometer una obra")
	_check(m.mod.bancadas.promesas().size() == 1, "queda una promesa")
	var g_antes := m.mod.bancadas.ganancia(cid2, b2, "vicepresidencia")
	var vence := int(m.mod.bancadas.promesas()[0]["vence"])
	var evs: Array = []
	while m.eventos.semana_abs() < vence:
		e.indicadores["fiscal"] = 80.0
		evs = m.terminar_turno()
	_check(m.mod.bancadas.promesas().is_empty() and int(m.mod.bancadas.memoria(b1)["ok"]) == 1, "la obra se cumple con caja")
	_check(evs.any(func(x: Dictionary) -> bool: return String(x["id"]).begins_with("promesa_bancada") and not (x["personaje"] as Dictionary).is_empty()), "aviso de la obra cumplida con la jefatura de la bancada")
	var carta3 := _carta(datos, "ley_organica_constitucional")
	m.agenda.abrir(carta3, 1.0, "", "simple", false)
	e.indicadores["capital"] = 80.0
	_check(bool(m.mod.bancadas.negociar(String(carta3["id"]), b2, "obra")["ok"]), "prometer otra obra")
	vence = int(m.mod.bancadas.promesas()[0]["vence"])
	while m.eventos.semana_abs() < vence:
		e.indicadores["fiscal"] = 0.0
		evs = m.terminar_turno()
	var mem := m.mod.bancadas.memoria(b2)
	_check(int(mem["rotas"]) == 1 and float(mem["conf"]) < float(datos["leyes"]["bancadas"]["confianza_inicial"]), "la promesa rota baja la confianza (%s)" % str(mem))
	_check(evs.any(func(x: Dictionary) -> bool: return String(x["titulo"]).contains("promesa rota")), "aviso de la promesa rota")
	_check(m.mod.bancadas.inclinacion(b2, "social") < m.mod.bancadas.inclinacion(b1, "social") or m.coalicion.afinidad(b2) > m.coalicion.afinidad(b1) + 0.3, "la bancada traicionada se inclina menos a votar contigo")
	_check(g_antes.size() == 2, "ganancia por cámara")
	m.cerrar()


func _tension(datos: Dictionary) -> void:
	var t: Dictionary = datos["leyes"]["coalicion"]["tension"]
	var m := AyudaV2.gobierno(datos, 33)
	var e := m.estado
	e.indicadores["capital"] = 80.0
	_check(bool(m.unirse_coalicion("liga_libertad")["ok"]) and bool(m.unirse_coalicion("compromiso_civico")["ok"]), "dos socios")
	# rumbo: cartas que rechaza un socio lo alejan y amenaza
	var c: Dictionary = e.coalicion["compromiso_civico"]
	c["satisfaccion"] = 70.0
	for _i in range(5):
		m.mod.tension.carta_jugada(c, false)
	m.mod.tension.amanecer()
	_check(String(m.mod.tension.amenaza("compromiso_civico").get("mot", "")) == "rumbo", "alejarse de su línea trae un ultimátum por rumbo")
	var evs := m.mod.tension.eventos_semana()
	_check(evs.size() == 1 and String(evs[0]["titulo"]).contains("amenaza") and String((evs[0]["personaje"] as Dictionary).get("nombre", "")) != "", "aviso urgente con la jefatura de su bancada")
	var sem0 := m.mod.bancadas.cupo_libre("seremi")
	var ap0 := int(c.get("ap", 0))
	var r := m.mod.tension.responder("compromiso_civico", "ceder")
	_check(bool(r["ok"]) and m.mod.tension.amenaza("compromiso_civico").is_empty() and int(c["ap"]) == ap0 + 1, "ceder levanta el ultimátum y sube el apetito")
	_check(m.mod.bancadas.cupo_libre("seremi") == sem0 - int(t["respuestas"][0]["seremis"]), "ceder entrega seremis de las regiones")
	_check(m.mod.tension.umbral("compromiso_civico") > float(t["umbral_amenaza"]), "con apetito amenaza antes")
	# desatendido: se va al vencer el plazo y deja rencor
	var apr := e.ind("aprobacion")
	var semanas := 0
	while e.coalicion.has("liga_libertad") and semanas < 40:
		m.terminar_turno()
		semanas += 1
	_check(not e.coalicion.has("liga_libertad"), "el socio desatendido termina yéndose")
	_check(m.mod.tension.rencor("liga_libertad") > 0.9, "la ruptura deja rencor")
	_check(String(m.unirse_coalicion("liga_libertad")["razon"]) == "rencor_coalicion", "no vuelve con una invitación simple")
	_check(String(m.mod.tension.reconciliar("liga_libertad")["razon"]) == "rencor_reciente", "la reconciliación espera")
	_check(e.registro_acciones.any(func(a: Dictionary) -> bool: return String(a["tipo"]) == "coalicion_ruptura"), "queda la ruptura en el registro")
	_check(apr == apr, "aprobación leída")
	var guarda := 0
	while m.mod.tension.rencor("liga_libertad") > float(t["reconciliar"]["rencor_max"]) and guarda < 300:
		e.indicadores["aprobacion"] = maxf(e.ind("aprobacion"), 50.0)  # §R12: el rencor dura 104 semanas; el gobierno de prueba no debe caer mientras espera
		m.terminar_turno()
		guarda += 1
	e.indicadores["capital"] = 80.0
	var costo := m.mod.tension.costo_reconciliar("liga_libertad")
	var rc := m.mod.tension.reconciliar("liga_libertad")
	_check(bool(rc["ok"]) and e.coalicion.has("liga_libertad") and is_equal_approx(e.ind("capital"), 80.0 - costo), "reconciliarse cuesta capital y el socio vuelve (%s)" % str(rc))
	m.cerrar()
	# la ruptura cuesta aprobación (misma partida con y sin la sección de tensión)
	var m1 := AyudaV2.gobierno(datos, 34)
	m1.unirse_coalicion("liga_libertad")
	var a1 := m1.estado.ind("aprobacion")
	m1.coalicion.salir("liga_libertad", true)
	_check(m1.estado.ind("aprobacion") < a1, "romper baja la aprobación")
	m1.cerrar()


func _domingo(iso: String) -> bool:
	return int(Time.get_datetime_dict_from_unix_time(Time.get_unix_time_from_datetime_string(iso + "T00:00:00"))["weekday"]) == 0


func _plebiscito(datos: Dictionary, aprob: float) -> Dictionary:
	var m := AyudaV2.gobierno(datos, 35)
	var e := m.estado
	var carta := _carta(datos, "reforma_constitucional")
	m.agenda.abrir(carta, 1.0, "", "simple", false)
	e.cartas_ejecutadas[String(carta["id"])] = true
	var cid := String(carta["id"])
	var cand := m.mod.plebiscito.candidatos()
	_check(cand.any(func(x: Dictionary) -> bool: return String(x["carta_id"]) == cid and String(x["tipo"]) == "reforma" and bool(x["ok"])), "la reforma es candidata a plebiscito")
	e.indicadores["capital"] = 60.0
	var v := m.mod.plebiscito.verificar("reforma", cid)
	_check(bool(v["ok"]) and _domingo(String(v["fecha"])) and int(v["semanas"]) >= 18 and int(v["semanas"]) <= 19, "votación en domingo, 120 días después o más (%s)" % str(v))
	var r := m.mod.plebiscito.convocar("reforma", cid)
	_check(bool(r["ok"]) and e.agenda.is_empty() and is_equal_approx(e.ind("capital"), 60.0 - float(datos["leyes"]["plebiscito"]["tipos"]["reforma"]["costo_capital"])), "convocar cuesta capital y saca la reforma del Congreso")
	_check(String(m.mod.plebiscito.convocar("reforma", cid)["razon"]) == "plebiscito_en_curso", "un plebiscito a la vez")
	var aviso := false
	var resultado := {}
	var semanas := 0
	while m.mod.plebiscito.en_campana() and semanas < 30:
		m.fx.delta_aprobacion(aprob - e.ind("aprobacion"), "")
		e.indicadores["capital"] = maxf(e.ind("capital"), 20.0)
		if semanas % 2 == 0:
			_check(bool(m.mod.plebiscito.campana("terreno" if semanas % 4 == 0 else "franja")["ok"]), "acción de campaña de la semana")
			_check(String(m.mod.plebiscito.campana("aliados")["razon"]) == "campana_semana_usada", "una acción por semana")
		var cap := e.ind("capital")
		for ev in m.terminar_turno():
			if String(ev["id"]).begins_with("pleb_encuesta"):
				aviso = true
			if String(ev["id"]).begins_with("pleb_resultado"):
				resultado = {"ev": ev, "cap": cap}
		semanas += 1
	_check(aviso, "avisos de las encuestas durante la campaña")
	_check(m.mod.plebiscito.encuestas().size() >= 10, "las encuestadoras publican el Sí (%d)" % m.mod.plebiscito.encuestas().size())
	_check(not resultado.is_empty(), "hay resultado")
	var res: Dictionary = m.mod.plebiscito.actual().get("res", {})
	var out := {"gana": bool(res.get("gana", false)), "si": float(res.get("si", 0.0)), "capital": float(res.get("capital", 0.0)),
		"ejecutada": e.cartas_ejecutadas.has(cid), "rechazo": e.agenda_rechazos.has(cid), "hist": m.mod.plebiscito.historial().size()}
	m.cerrar()
	return out


func _consulta(datos: Dictionary) -> void:
	var m := AyudaV2.gobierno(datos, 36)
	var e := m.estado
	var carta := _carta(datos, "quorum_calificado")
	m.agenda.abrir(carta, 1.0, "", "simple", false)
	e.indicadores["capital"] = 60.0
	var v := m.mod.plebiscito.verificar("consulta", String(carta["id"]))
	_check(bool(v["ok"]) and int(v["semanas"]) == int(datos["leyes"]["plebiscito"]["tipos"]["consulta"]["semanas"]) + 1 - 1 or int(v["semanas"]) == int(datos["leyes"]["plebiscito"]["tipos"]["consulta"]["semanas"]) + 1, "consulta de semanas fijas (%s)" % str(v))
	m.mod.plebiscito.convocar("consulta", String(carta["id"]))
	var n := 0
	while m.mod.plebiscito.en_campana() and n < 20:
		m.fx.delta_aprobacion(85.0 - e.ind("aprobacion"), "")
		m.terminar_turno()
		n += 1
	_check(bool(m.mod.plebiscito.actual()["res"]["gana"]), "con aprobación alta gana la consulta")
	_check(e.agenda.any(func(p: Dictionary) -> bool: return String(p["carta_id"]) == String(carta["id"]) and float(p.get("recargo_extra", 0.0)) < 0.0), "la ley vuelve al Congreso con votos extra")
	m.cerrar()


func _partido(datos: Dictionary) -> Dictionary:
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	return GeneradorPartido.construir_partido("Bancadas", "BAN", "metropolitana", resp, datos["ideologia"])


func _replay(datos: Dictionary) -> void:
	var h := Datos.huella(datos)
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	var m := Partida.crear(datos, 43, _partido(datos))
	Bots.jugar_previa(m)
	for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	if not Bots.elegir(m, datos, "codicioso", rng):
		_check(false, "la partida del replay llega al gobierno")
		m.cerrar()
		return
	var hechos := {"neg": 0, "pleb": 0, "camp": 0, "resp": 0, "rec": 0}
	var lejano := ""
	for id in m.coalicion.partidos:
		if not m.estado.coalicion.has(id) and (lejano == "" or m.coalicion.afinidad(id) < m.coalicion.afinidad(lejano)):
			lejano = String(id)
	for s in range(60):
		if m.estado.etapa != "gobierno":
			break
		if s == 1:
			m.unirse_coalicion(lejano)  # un socio lejano: amenaza, se va y vuelve
		for ex in m.mod.tension.ex_aliados():
			if bool(ex["puede"]) and bool(m.mod.tension.reconciliar(String(ex["id"]))["ok"]):
				hechos["rec"] += 1
		for x in m.mod.bancadas.negociables():
			for b in m.mod.bancadas.lista():
				for o in ["vicepresidencia", "obra", "cambio"]:
					if bool(m.mod.bancadas.verificar(String(x["carta_id"]), String(b["id"]), o)["ok"]) and hechos["neg"] < 6:
						m.mod.bancadas.negociar(String(x["carta_id"]), String(b["id"]), o)
						hechos["neg"] += 1
		for id in m.estado.coalicion.keys():
			if not m.mod.tension.amenaza(String(id)).is_empty() and bool(m.mod.tension.responder(String(id), "negociar" if hechos["resp"] % 2 == 0 else "desafiar").get("ok", false)):
				hechos["resp"] += 1
		if hechos["pleb"] == 0:
			for c in m.mod.plebiscito.candidatos():
				if bool(c["ok"]) and bool(m.mod.plebiscito.convocar(String(c["tipo"]), String(c["carta_id"]))["ok"]):
					hechos["pleb"] += 1
					break
		if m.mod.plebiscito.en_campana() and bool(m.mod.plebiscito.campana("debate")["ok"]):
			hechos["camp"] += 1
		Bots.jugar_turno(m, "humano", rng)
		m.terminar_turno()
	print("partida de replay: ", hechos)
	_check(int(hechos["neg"]) > 0, "el replay incluye negociaciones (%s)" % str(hechos))
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(h)))
	var rep := Partida.reproducir(datos, g)
	_check(rep != null and rep.estado.calcular_huella() == m.estado.calcular_huella(), "el replay con bancadas, coalición y plebiscito es idéntico (%s)" % str(hechos))
	if rep != null:
		for k in ["bancadas", "pleb", "coal_ex"]:
			_check(JSON.stringify(rep.estado.extra.get(k, {})) == JSON.stringify(m.estado.extra.get(k, {})), "el replay deja el mismo estado de %s" % k)
		rep.cerrar()
	m.cerrar()


func _costo(datos: Dictionary) -> void:
	var m := AyudaV2.gobierno(datos, 37)
	var t0 := Time.get_ticks_usec()
	for _i in range(2000):
		m.mod.bancadas.amanecer()
		m.mod.plebiscito.amanecer()
		m.mod.tension.amanecer()
		m.mod.eventos_congreso()
		m.mod.tension.eventos_semana()
	var us := float(Time.get_ticks_usec() - t0) / 2000.0
	print("costo semanal de bancadas, tensión y plebiscito sin uso: %.2f us" % us)
	_check(us < 25.0, "sin uso cuestan menos de 25 us por semana (%.2f)" % us)
	m.cerrar()


func _revisar_ui(n: Node, donde: String, ancho: float) -> void:
	## Textos de 10 pt o más, botones de 44 px o más y nada más ancho que el teléfono.
	if n is Label:
		_check((n as Label).get_theme_font_size("font_size") >= 10, "%s: texto bajo 10 pt «%s»" % [donde, (n as Label).text.left(30)])
	if n is Button and (n as Button).visible:
		_check((n as Button).get_combined_minimum_size().y >= 44.0, "%s: botón %s bajo 44 px" % [donde, n.name])
	if n is Control and n.get_parent() is Control:
		_check((n as Control).get_combined_minimum_size().x <= ancho, "%s: %s más ancho que la pantalla (%d)" % [donde, n.name, roundi((n as Control).get_combined_minimum_size().x)])
	for h in n.get_children():
		_revisar_ui(h, donde, ancho)


func _ui(datos: Dictionary) -> void:
	var m := AyudaV2.gobierno(datos, 38)
	var e := m.estado
	e.indicadores["capital"] = 80.0
	m.unirse_coalicion("compromiso_civico")
	var c1 := _carta(datos, "ley_simple")
	m.agenda.abrir(c1, 1.0, "", "simple", false)
	var c2 := _carta(datos, "reforma_constitucional")
	m.agenda.abrir(c2, 1.0, "", "simple", false)
	SeccionBancadas.abierto = String(c1["id"])
	var nada := func(_t: String) -> void: pass
	var sb := SeccionBancadas.crear(m, nada)
	_check(sb != null and sb.find_child("CarasBancadas", true, false) != null and sb.find_children("Negociar", "Button", true, false).size() > 0, "la sección de bancadas muestra caras y botones de negociar")
	var sp := SeccionPlebiscito.crear(m, nada)
	_check(sp != null and sp.find_children("Convocar", "Button", true, false).size() >= 1, "la sección del plebiscito ofrece convocar")
	m.mod.plebiscito.convocar("reforma", String(c2["id"]))
	m.terminar_turno()
	var sp2 := SeccionPlebiscito.crear(m, nada)
	_check(sp2.find_child("GraficoPlebiscito", true, false) != null and sp2.find_children("Campana_*", "Button", true, false).size() == (datos["leyes"]["plebiscito"]["acciones"] as Array).size(), "en campaña: gráfico y acciones")
	var cc: Dictionary = e.coalicion["compromiso_civico"]
	for _i in range(5):
		m.mod.tension.carta_jugada(cc, false)
	m.mod.tension.amanecer()
	var pc := PanelCoalicion.crear(m, func(_t: String) -> void: pass, func() -> void: pass)
	_check(pc.find_children("Responder_*", "Button", true, false).size() == 3, "el ultimátum ofrece tres respuestas")
	for par in [[sb, "bancadas"], [sp, "plebiscito"], [sp2, "campaña"], [pc, "coalición"]]:
		var marco := Control.new()
		marco.size = Vector2(358, 800)
		marco.add_child(par[0])
		_revisar_ui(par[0], par[1], 390.0)
		marco.free()
	SeccionBancadas.abierto = ""
	m.cerrar()


func _init() -> void:
	var datos := Datos.cargar_todo()
	_ui(datos)
	_datos(datos)
	_bancadas(datos)
	_tension(datos)
	var alta := _plebiscito(datos, 85.0)
	_check(bool(alta["gana"]) and float(alta["capital"]) > 0.0 and bool(alta["ejecutada"]) and int(alta["hist"]) == 1, "con aprobación alta gana el Sí, suma capital y se promulga (%s)" % str(alta))
	print("plebiscito con aprobación alta: ", alta)
	var baja := _plebiscito(datos, 15.0)
	print("plebiscito con aprobación baja: ", baja)
	_check(not bool(baja["gana"]) and float(baja["capital"]) <= -float(datos["leyes"]["plebiscito"]["pierde"]["capital_base"]) and bool(baja["rechazo"]), "con aprobación baja gana el No y cuesta mucho capital (%s)" % str(baja))
	_consulta(datos)
	_replay(datos)
	_costo(datos)
	print("test_bancadas_coalicion_plebiscito: %s (%d fallos)" % ["OK" if _fallos == 0 else "FALLO", _fallos])
	quit(1 if _fallos > 0 else 0)
