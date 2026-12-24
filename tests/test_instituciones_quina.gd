extends SceneTree
## Instituciones con peso (§IN; dueño, 23-dic-2026: «las instituciones del estado casi no hacen nada, faltan instituciones, la
## desiganacion del poder judicial es interesante y suma dinanismo»). La quina de la Corte Suprema para la Suprema y el Fiscal Nacional:
## cinco personas distintas (una por antigüedad en el cupo de carrera, ninguna externa; las externas solo en el de externos), 33 votos de
## 50 rechazan y 34 aprueban, un rechazado no vuelve, el nombrado aparece en la ficha y sigue al guardar y cargar, remover al Contralor o
## al Fiscal abre su vacante, un Fiscal independiente y uno cercano dan resultados distintos en el mismo caso con la misma semilla, el
## plazo vencido cuesta aprobación con tope, y las correcciones de reglas del diseño (§2). La hoja se arma en vertical y en horizontal.
## (tests/test_instituciones.gd es la de las fichas y reformas de §CZ.)

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO INSTITUCIONES: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _gobierno(datos: Dictionary, desde: int) -> MotorTurno:
	var resp: Array[Dictionary] = []
	for pr in datos["ideologia"]["preguntas"]:
		resp.append(pr["opciones"][1])
	var m: MotorTurno = null
	var rng := RandomNumberGenerator.new()
	for sd in range(desde, desde + 20):
		rng.seed = sd
		m = Partida.crear(datos, sd, GeneradorPartido.construir_partido("Inst", "INS", "metropolitana", resp, datos["ideologia"]))
		for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(m, "codicioso", rng)
			m.terminar_turno()
		if Bots.elegir(m, datos, "codicioso", rng) and m.estado.etapa == "gobierno":
			return m
	return m


func _hasta(m: MotorTurno, semana: int) -> void:
	## Avanza el gobierno con el bot codicioso (no usa la quina) hasta la semana del mandato pedida.
	var rng := RandomNumberGenerator.new()
	rng.seed = semana
	while m.estado.etapa == "gobierno" and LunaDeMiel.semana(m.estado) < semana:
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()


func _correr() -> void:
	var datos := Datos.cargar_todo()
	_reglas(datos)
	for c in datos["leyes"]["remocion"]["autonomos"]:  # en esta prueba la remoción siempre prospera (copias de las leyes por partida)
		c["prob_exito"] = 1.0
	var m := _gobierno(datos, 7300)
	_check(m != null and m.estado.etapa == "gobierno", "un bot llega al gobierno")
	if m == null or m.estado.etapa != "gobierno":
		_fin()
		return
	var nom := m.mod.nom
	_check(nom.activo() and nom.es_quina("ministro_suprema") and nom.es_quina("fiscal_nacional") and not nom.es_quina("contralor"), "la quina corre para la Suprema y el Fiscal")
	_check(not bool(Jefaturas.verificar(m, "ministro_suprema", "consenso")["ok"]), "la Suprema ya no se nombra por perfil")
	_check(nom.vacantes().is_empty(), "en la semana 1 no hay vacante de quina")
	# Remover al Fiscal y al Contralor abre sus vacantes (MotorRemocion.al_remover conectado en ModulosExtra).
	m.mod.trucos.aplicar("capital", 40.0)
	_check(bool(m.mod.remocion.iniciar_legal("fiscal_nacional")["ok"]), "se inicia la remoción del Fiscal")
	_check(bool(m.mod.remocion.iniciar_legal("contralor")["ok"]), "se inicia la remoción del Contralor")
	_hasta(m, LunaDeMiel.semana(m.estado) + 11)
	var vf := nom.vacante("fiscal_nacional")
	_check(not vf.is_empty() and String(vf.get("motivo", "")) == "destituido" and String(vf.get("cupo", "")) == "fiscal", "la remoción del Fiscal abre su quina (%s)" % str(vf))
	_check(bool(Jefaturas.ventana(m, "contralor")["abierta"]), "la remoción del Contralor abre su vacante")
	if not vf.is_empty():
		_quina_fiscal(m, vf)
	_hasta(m, int(Jefaturas.cargo(m, "ministro_suprema")["semanas"][0]))
	var vs := nom.vacante("ministro_suprema")
	_check(not vs.is_empty() and String(vs.get("cupo", "")) == "judicial", "en la semana de la vacante se abre el cupo de carrera de la Suprema")
	if not vs.is_empty():
		_quina_carrera(m, vs)
	_ui(m)
	_guardado(datos)
	_huella_fiscal(datos)
	_externos(datos)
	_atraso(datos)
	_sillas(datos)
	_toma_razon(datos)
	_nuevas(datos)
	_apagado(datos)
	_fin()


func _panel(nom: Nombramientos, prefijo: String) -> Dictionary:
	## Ritmo: la terna, el informe del Consejo Fiscal y el reparo llegan como aviso breve (sin pantalla) y se responden en la pestaña.
	var evs := nom.eventos_semana()
	var pantalla := evs.any(func(e: Dictionary) -> bool: return String(e["id"]).begins_with(prefijo))
	var aviso := evs.any(func(e: Dictionary) -> bool: return bool(e.get("menor", false)) and e.get("opciones", null) == null)
	for e in nom.pendientes():
		if String(e["id"]).begins_with(prefijo):
			_check(aviso and not pantalla, "%s: llega un aviso breve, no una pantalla con decisión" % prefijo)
			return e
	return {}


func _nuevas(datos: Dictionary) -> void:
	## Paso 3: las cuatro instituciones nuevas tienen ficha y llegan como evento con decisión en su semana.
	var ids := (datos["instituciones"] as Array).map(func(i: Dictionary) -> String: return String(i["id"]))
	for id in ["cortesapelaciones", "tribunalesambientales", "consejofiscal", "librecompetencia"]:
		_check(ids.has(id), "la ficha de %s existe" % id)
	var m := AyudaV2.gobierno(datos, 8300)
	var nom := m.mod.nom
	var cf := InstitucionesNuevas.cfg(m)
	nom.eventos_semana()
	m.estado.turno_actual = int(InstitucionesNuevas.evento_def(m, "terna_apelaciones")["semanas"][0])
	nom.amanecer()
	var t := _panel(nom, InstitucionesNuevas.PREFIJO + "terna_apelaciones")
	_check(not t.is_empty() and (t["opciones"] as Array).size() == 3 and String(t.get("region", "")) != "", "la terna de una Corte de Apelaciones llega con su región")
	if not t.is_empty():
		var reg := String(t["region"])
		var a0 := float(m.estado.aprobacion_regional.get(reg, 0.0))
		_check(bool(m.eventos.decidir(String(t["id"]), 1)["ok"]), "se elige de la terna")
		_check(float(m.estado.aprobacion_regional.get(reg, 0.0)) > a0, "quien conoce la región sube la aprobación en esa región")
		_check(not bool(m.eventos.decidir(String(t["id"]), 0)["ok"]), "se decide una vez")
	var w_cfa := int(InstitucionesNuevas.evento_def(m, "informe_consejo_fiscal")["semanas"][1])
	m.estado.turno_actual = w_cfa
	m.estado.indicadores["fiscal"] = 80.0
	nom.amanecer()
	_check(_panel(nom, InstitucionesNuevas.PREFIJO + "informe_consejo_fiscal").is_empty(), "con la caja sana el Consejo Fiscal no habla")
	m.estado.turno_actual = int(InstitucionesNuevas.evento_def(m, "informe_consejo_fiscal")["semanas"][2])
	m.estado.indicadores["fiscal"] = float(InstitucionesNuevas.evento_def(m, "informe_consejo_fiscal")["caja_baja"]) - 10.0
	nom.amanecer()
	var cfa := _panel(nom, InstitucionesNuevas.PREFIJO + "informe_consejo_fiscal")
	_check(not cfa.is_empty(), "con la caja baja llega el informe del Consejo Fiscal")
	if not cfa.is_empty():
		_ui_panel(m, String(cfa["id"]), (cfa["opciones"] as Array).size())
		var inf0 := m.economia.valor("inflacion")
		_check(bool(m.eventos.decidir(String(cfa["id"]), 2)["ok"]) and m.economia.valor("inflacion") > inf0, "decir que son proyecciones sube las expectativas de inflación")
	# Sin respuesta, la terna vence y el hecho sigue sin ti (sin efectos).
	m.estado.turno_actual = int(InstitucionesNuevas.evento_def(m, "terna_apelaciones")["semanas"][1])
	nom.amanecer()
	var t2 := _panel(nom, InstitucionesNuevas.PREFIJO + "terna_apelaciones")
	_check(not t2.is_empty() and int(t2["vence"]) - m.eventos.semana_abs() == int(cf["plazo_panel_semanas"]), "la terna se puede responder durante %d semanas" % int(cf["plazo_panel_semanas"]))
	var ap0 := m.estado.ind("aprobacion")
	for _i in int(cf["plazo_panel_semanas"]) + 1:
		m.estado.turno_actual += 1
		nom.amanecer()
	_check(nom.pendientes().is_empty() and is_equal_approx(m.estado.ind("aprobacion"), ap0), "vencida sin respuesta, la terna sigue sin ti")
	var amb := InstitucionesNuevas.evento_def(m, "reclamo_ambiental")
	var p0 := float(amb["prob"])
	amb["prob"] = 1.0
	var obra: Dictionary = {}
	for x in datos["cartas"]:
		if x.has("obra"):
			obra = x
			break
	nom.al_dictar(obra, 1.0, "", true, false)
	amb["prob"] = p0
	m.estado.obras_en_curso.append({"id": "obra_prueba", "carta_id": String(obra["id"]), "dias_totales": 100, "dias_avanzados": 0, "efectos_final": []})
	m.estado.turno_actual += 1
	nom.amanecer()
	var rec := InstitucionesNuevas.pendiente(nom)
	_check(String(rec.get("tipo", "")) == "reclamo_ambiental", "una obra grande puede ir al Tribunal Ambiental")
	if not rec.is_empty():
		_check(bool(m.eventos.decidir(String(rec["id"]), 0)["ok"]) and int(m.estado.obras_en_curso[-1]["dias_totales"]) == 100 + int(amb["opciones"][0]["obra_dias"]), "esperar el fallo atrasa la obra")
	_check(cf.has("eventos"), "datos de las instituciones nuevas")


func _ui_panel(m: MotorTurno, id: String, n: int) -> void:
	## La pestaña de instituciones muestra lo pendiente con un botón por opción.
	var p := PanelDecisionesInst.crear(m, Callable(), func() -> void: pass)
	var botones := p.find_children("*", "Button", true, false).filter(func(b: Node) -> bool: return String(b.get_meta("decision_inst", "")).begins_with(id + ":"))
	_check(botones.size() == n, "la pestaña muestra %d opciones para %s (%d)" % [n, id, botones.size()])
	p.free()


func _sillas(datos: Dictionary) -> void:
	## Paso 2: las diez sillas del Tribunal; designar la del Presidente cambia tc_exito por la silla (0 mientras ninguna cambia).
	var m := AyudaV2.gobierno(datos, 8100)
	var nom := m.mod.nom
	var c := SillasTC.cfg(m)
	_check(SillasTC.sillas(m, nom).size() == 10 and SillasTC.aporte(m, nom) == 0.0, "diez sillas, sin efecto al empezar")
	var base := m.mod.sistemas.regla_legal("tc_exito")
	var w := -1
	for r in c["renovaciones"]:
		if String(c["origenes"][int(r["silla"])]) == "presidente":
			w = int(r["semana"])
	m.estado.turno_actual = w
	var p := SillasTC.pendiente(m, nom)
	_check(not p.is_empty(), "en la semana %d te toca designar una silla" % w)
	var silla := int(p.get("silla", 0))
	var antes := bool(SillasTC.sillas(m, nom)[silla]["favorable"])
	var r := SillasTC.designar(m, nom, "afin")
	_check(bool(r["ok"]) and bool(SillasTC.sillas(m, nom)[silla]["favorable"]), "la silla designada queda favorable")
	var esperado := 0.0 if antes else float(c["por_silla"])
	_check(is_equal_approx(m.mod.sistemas.regla_legal("tc_exito") - base, esperado), "una silla favorable más suma %.2f a tc_exito" % esperado)
	_check(not bool(SillasTC.designar(m, nom, "independiente")["ok"]), "la silla se designa una vez")


func _toma_razon(datos: Dictionary) -> void:
	## Paso 2: la Contraloría devuelve un decreto; con reparo constitucional no se puede insistir, solo corregir o ir al Tribunal.
	var carta: Dictionary = {}
	for x in datos["cartas"]:
		if x["requisitos"]["ley"] == null and x.get("abre_propuesta_comite") == null and not x.has("obra") and float(x.get("riesgo", {}).get("prob", 0.0)) >= 0.3:
			carta = x
			break
	_check(not carta.is_empty(), "hay un decreto con riesgo alto en el mazo")
	for cons in [true, false]:
		var m := AyudaV2.gobierno(datos, 8200)
		var nom := m.mod.nom
		var c := TomaRazon.cfg(m)
		var antes := [c["prob"], c["prob_constitucional"]]
		c["prob"] = 1.0
		c["prob_constitucional"] = 1.0 if cons else 0.0
		_check(TomaRazon.interceptar(m, nom, carta, 1.0, ""), "la Contraloría representa el decreto")
		var d := TomaRazon.pendiente(nom)
		_check((d["ops"] as Array).has("insistir") != cons and (d["ops"] as Array).has("tribunal") == cons, "con reparo constitucional no se puede insistir (const=%s: %s)" % [str(cons), str(d["ops"])])
		m.terminar_turno()
		var ev: Array = m.ultimos_eventos.filter(func(e: Dictionary) -> bool: return String(e["id"]) == String(d["id"]))
		var avisos: Array = m.ultimos_eventos.filter(func(e: Dictionary) -> bool: return bool(e.get("menor", false)) and String(e["titulo"]) == String(c["evento"]["titulo"]))
		var pe: Array = nom.pendientes().filter(func(e: Dictionary) -> bool: return String(e["id"]) == String(d["id"]))
		_check(ev.is_empty() and avisos.size() == 1 and pe.size() == 1 and (pe[0]["opciones"] as Array).size() == 2, "el reparo llega como aviso breve y espera en la pestaña con dos opciones")
		var r := m.eventos.decidir(String(d["id"]), 0)
		_check(bool(r["ok"]) and String(TomaRazon.pendiente(nom).get("fase", "")) == "corrige", "corregir deja el decreto en revisión")
		var g := m.estado.exportar_guardado()
		for _i in int(c["corregir"]["semanas"]) + 1:
			m.terminar_turno()
		_check(TomaRazon.pendiente(nom).is_empty(), "corregido, rige y el reparo se cierra")
		c["prob"] = antes[0]
		c["prob_constitucional"] = antes[1]
		_check((g["entradas"] as Array).any(func(e: Dictionary) -> bool: return String(e.get("tipo", "")) == "ext" and String(e.get("accion", "")) == "quina_decidir"), "la respuesta queda en el guardado")


func _guardado(datos: Dictionary) -> void:
	## Una partida jugada solo con acciones (sin tocar el estado): remoción del Fiscal, quina con gestiones y votos hasta nombrar a alguien.
	## Guardar y cargar reproduce todo igual y el nombrado sigue en la ficha.
	var tr: Dictionary = datos["leyes"]["instituciones"]["toma_razon"]
	var p0 := float(tr["prob"])
	tr["prob"] = 1.0  # cada decreto con riesgo alto que juega el bot vuelve de la Contraloría (y el bot responde el evento)
	var m := _gobierno(datos, 7400)
	tr["prob"] = p0
	if m == null or m.estado.etapa != "gobierno":
		_check(false, "un bot llega al gobierno (guardado)")
		return
	var nom := m.mod.nom
	m.mod.trucos.aplicar("capital", 40.0)
	m.mod.remocion.iniciar_legal("fiscal_nacional")
	_hasta(m, LunaDeMiel.semana(m.estado) + 11)
	for _i in 8:
		var v := nom.vacante("fiscal_nacional")
		if v.is_empty() or m.estado.etapa != "gobierno":
			break
		m.mod.trucos.aplicar("movimientos", 4.0)
		var q := nom.quina(v)
		var a := String(q[0]["id"])
		if bool(nom.proponer("fiscal_nacional", a)["ok"]):
			nom.gestion("fiscal_nacional", a, "defender_en_comision")
			nom.gestion("fiscal_nacional", a, "reunion_privada")
			nom.votar("fiscal_nacional")
		_hasta(m, LunaDeMiel.semana(m.estado) + 1)
	_check(m.estado.registro_acciones.any(func(a: Dictionary) -> bool: return String(a["tipo"]) == "toma_razon"), "la Contraloría devolvió algún decreto del bot")
	var h := m.estado.calcular_huella()
	tr["prob"] = 1.0
	var rep := Partida.reproducir(datos, m.estado.exportar_guardado())
	tr["prob"] = p0
	_check(rep.estado.calcular_huella() == h, "guardar y cargar reproduce la quina igual")
	_check(not nom.cara("ministeriopublico").is_empty(), "alguien quedó nombrado en ocho intentos")
	_check(rep.mod.nom.cara("ministeriopublico") == nom.cara("ministeriopublico"), "el Fiscal nombrado sigue en la ficha tras cargar")


func _reglas(datos: Dictionary) -> void:
	## §2 del diseño: las cuatro correcciones de reglas.
	var cargos := {}
	for c in datos["leyes"]["instituciones"]["jefaturas"]["cargos"]:
		cargos[String(c["id"])] = c
	var cmf: Dictionary = cargos["comisionado_cmf"]
	_check(String(cmf["quorum"]["regla"]) == "fraccion" and int(cmf["quorum"]["fraccion"]["num"]) == 4 and int(cmf["quorum"]["fraccion"]["den"]) == 7
		and String(cmf["quorum"]["base_quorum"]) == "en_ejercicio" and bool(cmf["verificado"]), "CMF: 4/7 en ejercicio, verificado (ley 21.000, art. 9)")
	var adp: Dictionary = cargos["consejero_adp"]
	_check(String(adp["quorum"]["regla"]) == "mayoria" and bool(adp["verificado"]), "ADP: el art. 43 solo pide la ratificación del Senado")
	var fichas := {}
	for i in datos["instituciones"]:
		fichas[String(i["id"])] = i
	_check(bool(fichas["cmf"].get("verificado", true)) and String(fichas["cmf"]["como_se_nombra"]).contains("cuatro séptimos"), "ficha CMF verificada")
	_check(bool(fichas["defensorianinez"].get("verificado", true)) and String(fichas["defensorianinez"]["como_se_nombra"]).contains("dos tercios"), "ficha Defensoría de la Niñez verificada")
	var leg := MotorLegal.new()
	leg.leyes = datos["leyes"]
	_check(leg.umbral(cargos["ministro_suprema"]["quorum"], 50) == 34 and leg.umbral(cargos["fiscal_nacional"]["quorum"], 50) == 34, "dos tercios de 50 son 34")


func _sin_ruido(m: MotorTurno) -> Array:
	var antes := [m.catalogo_leyes["congreso"]["ruido_votos"], m.catalogo_leyes["instituciones"]["quina"]["votos"]["ruido_extra"]]
	m.catalogo_leyes["congreso"]["ruido_votos"] = 0
	m.catalogo_leyes["instituciones"]["quina"]["votos"]["ruido_extra"] = 0
	return antes


func _quina_fiscal(m: MotorTurno, v: Dictionary) -> void:
	## Con el ruido en cero: 33 votos rechazan y 34 aprueban; el rechazado no vuelve; el nombrado encabeza la ficha.
	var nom := m.mod.nom
	var q := nom.quina(v)
	var ids := q.map(func(x: Dictionary) -> String: return String(x["id"]))
	_check(q.size() == 5 and ids.filter(func(i: String) -> bool: return ids.count(i) > 1).is_empty(), "la quina trae cinco personas distintas")
	_check(q.all(func(x: Dictionary) -> bool: return String(x["origen"]) == "fiscal"), "la quina del Fiscal es de fiscales")
	var r0 := nom.votar("fiscal_nacional")
	_check(not bool(r0["ok"]) and String(r0["razon"]) == "quina_sin_propuesta", "sin proponer no se vota")
	m.mod.trucos.aplicar("movimientos", 10.0)
	var a := String(q[0]["id"])
	_check(bool(nom.gestion("fiscal_nacional", a, "audiencia_previa")["ok"]), "revisar antecedentes antes de proponer")
	_check(bool(nom.quina(v)[0]["visto"]), "la sombra queda a la vista")
	_check(bool(nom.proponer("fiscal_nacional", a)["ok"]), "se propone a la primera")
	_check(String(nom.proponer("fiscal_nacional", String(q[1]["id"])).get("razon", "")) == "quina_ya_propuesto", "una a la vez")
	_check(bool(nom.gestion("fiscal_nacional", a, "defender_en_comision")["ok"]), "segunda gestión")
	_check(String(nom.gestion("fiscal_nacional", a, "reunion_privada").get("razon", "")) == "quina_sin_gestiones", "hasta dos gestiones")
	var antes := _sin_ruido(m)
	var d := nom.datos_vac(v)
	var vv := NombramientosSenado.votos(m, nom, v, nom.candidato(a))
	d["votos"][a] = int(d["votos"].get(a, 0)) + 33 - int(vv["total"])  # deja la cuenta justo en 33
	_check(int(NombramientosSenado.votos(m, nom, v, nom.candidato(a))["total"]) == 33, "la cuenta queda en 33")
	var r1 := nom.votar("fiscal_nacional")
	_check(bool(r1["ok"]) and not bool(r1["aprobada"]) and int(r1["voto"]["senado"]) == 33 and bool(r1["falto_uno"]), "con 33 de 50 se rechaza y faltó un voto (%s)" % str(r1))
	_check(not nom.quina(v).any(func(x: Dictionary) -> bool: return String(x["id"]) == a), "el rechazado no vuelve a la quina")
	_check(nom.quina(v).size() == 5, "la Corte completa la quina")
	_check(String(nom.proponer("fiscal_nacional", String(nom.quina(v)[0]["id"])).get("razon", "")) == "quina_espera", "tras un rechazo se esperan semanas")
	_check(bool(nom.reaccionar("fiscal_nacional", 1)["ok"]) and not bool(nom.reaccionar("fiscal_nacional", 2)["ok"]), "una sola reacción a «Faltó un voto»")
	_hasta(m, LunaDeMiel.semana(m.estado) + int(nom.cfg()["espera_rechazo"]))
	var b := String(nom.quina(v)[0]["id"])
	m.mod.trucos.aplicar("movimientos", 4.0)
	_check(bool(nom.proponer("fiscal_nacional", b)["ok"]), "pasada la espera se propone otro nombre")
	vv = NombramientosSenado.votos(m, nom, v, nom.candidato(b))
	d = nom.datos_vac(v)
	d["votos"][b] = int(d["votos"].get(b, 0)) + 34 - int(vv["total"])
	var r2 := nom.votar("fiscal_nacional")
	_check(bool(r2["ok"]) and bool(r2["aprobada"]) and int(r2["voto"]["senado"]) == 34, "con 34 de 50 se aprueba (%s)" % str(r2.get("voto", {})))
	_check(nom.vacante("fiscal_nacional").is_empty(), "la vacante se cierra")
	_check(String(nom.cara("ministeriopublico").get("nombre", "")) == String(nom.candidato(b)["nombre"]), "el nombrado encabeza la ficha del Ministerio Público")
	var fila: Array = m.mod.autoridades.vista().filter(func(j: Dictionary) -> bool: return String(j["institucion"]) == "ministeriopublico")
	_check(fila.size() == 1 and String(fila[0]["nombre"]) == String(nom.candidato(b)["nombre"]) and bool(fila[0].get("nombrado", false)), "la vista «Quién encabeza» muestra a quien nombraste")
	_check(not (m.estado.extra.get("remocion", {}).get("vacantes", []) as Array).has("fiscal_nacional"), "la vacante de la remoción queda cubierta")
	m.catalogo_leyes["congreso"]["ruido_votos"] = antes[0]
	m.catalogo_leyes["instituciones"]["quina"]["votos"]["ruido_extra"] = antes[1]


func _quina_carrera(m: MotorTurno, v: Dictionary) -> void:
	var nom := m.mod.nom
	var q := nom.quina(v)
	var ant := q.filter(func(x: Dictionary) -> bool: return bool(x["antiguedad_sello"]))
	_check(q.size() == 5, "la quina de carrera trae cinco personas")
	_check(ant.size() == 1, "una lleva el sello «Por antigüedad» (%d)" % ant.size())
	_check(q.all(func(x: Dictionary) -> bool: return String(x["origen"]) == "judicial"), "ninguna externa en el cupo de carrera")
	_check(q == nom.quina(v), "la quina es la misma cada vez que se mira")


func _externos(datos: Dictionary) -> void:
	## La segunda vacante fija de la Suprema es de externos: solo abogadas y abogados externos.
	var m := AyudaV2.gobierno(datos, 7700)
	var nom := m.mod.nom
	var w: Array = Jefaturas.cargo(m, "ministro_suprema")["semanas"]
	m.estado.turno_actual = int(w[1])
	var v := nom.vacante("ministro_suprema")
	_check(not v.is_empty() and String(v.get("cupo", "")) == "externo", "la vacante de la semana %d es de externos" % int(w[1]))
	if not v.is_empty():
		var q := nom.quina(v)
		_check(q.size() == 5 and q.all(func(x: Dictionary) -> bool: return String(x["origen"]) == "externo") and not q.any(func(x: Dictionary) -> bool: return bool(x["antiguedad_sello"])), "la quina de externos es solo de externos")


func _atraso(datos: Dictionary) -> void:
	## Vencido el plazo, cada semana cuesta aprobación hasta el tope; después el cargo sigue con un suplente y no hay más costo.
	var m := AyudaV2.gobierno(datos, 7800)
	var nom := m.mod.nom
	var c := nom.cfg()
	var w := int(Jefaturas.cargo(m, "ministro_suprema")["semanas"][0])
	var plazo := int(m.catalogo_leyes["instituciones"]["jefaturas"]["plazo_semanas"])
	var tope := int(c["atraso"]["tope_semanas"])
	var cobros := 0
	nom.eventos_semana()
	var avisos: Array[Dictionary] = []
	for s in range(w, w + plazo + tope + 3):
		m.estado.turno_actual = s
		var a0 := m.estado.ind("aprobacion")
		nom.amanecer()
		cobros += 1 if m.estado.ind("aprobacion") < a0 else 0
		avisos.append_array(nom.eventos_semana())
	_check(cobros == tope, "el plazo vencido cuesta %d semanas, no más (%d)" % [tope, cobros])
	_check(nom.vacante("ministro_suprema").is_empty(), "después queda un suplente")
	_check(avisos.any(func(e: Dictionary) -> bool: return String(e["id"]).begins_with("nom_vac_ministro_suprema")) and avisos.all(func(e: Dictionary) -> bool: return bool(e["menor"])), "avisos menores de la vacante y del atraso")


func _huella_fiscal(datos: Dictionary) -> void:
	## Mismo caso y misma semilla: con un Fiscal independiente la auditoría termina antes que con uno cercano.
	var fins: Array[int] = []
	for perfil in ["independiente", "cercano"]:
		var m := AyudaV2.gobierno(datos, 7900)
		m.mod.nom.st()["jefes"]["fiscal_nacional"] = {"id": "f_x", "nombre": "X", "cargo": "Fiscal Nacional", "sem": 1, "perfil": perfil, "indep": 50, "cerc": 50, "merito": 70, "c": 1, "rem": false}
		var cs := m.mod.casos
		var mid := String(m.estado.gabinete[0])
		cs._abrir(m, cs.cfg(), mid, "azar", m.eventos.semana_abs())
		var act := cs.abierto()
		cs.decidir(String(act["id"]), CasosCorrupcion.OPCIONES.find("auditoria"))
		fins.append(int(cs.abierto()["fin"]))
	_check(fins[0] < fins[1], "el Fiscal independiente aclara el caso antes que el cercano (%s)" % str(fins))


func _ui(m: MotorTurno) -> void:
	## La hoja de instituciones se arma con la quina en vertical (390) y en horizontal (1280) sin errores.
	for ancho in [390.0, 1280.0]:
		var raiz := Control.new()
		raiz.size = Vector2(ancho, 844.0 if ancho < 500.0 else 720.0)
		get_root().add_child(raiz)
		var p := PanelInstituciones.crear(m, Callable())
		raiz.add_child(p)
		_check(p.find_child("PanelQuina", true, false) != null, "la hoja trae la quina (%d px)" % int(ancho))
		raiz.queue_free()


func _apagado(datos: Dictionary) -> void:
	## Sin Congreso o antes de 1998 la quina queda apagada y los cargos vuelven a los perfiles de Jefaturas.
	var antes: Dictionary = datos.duplicate(true)
	antes["leyes"]["calendario"]["fecha_inicio_mandato"] = "1994-03-11"
	var sin: Dictionary = datos.duplicate(true)
	sin["leyes"]["hemiciclo"][EscenarioCamaras.SIN] = true
	var resp: Array[Dictionary] = []
	for pr in datos["ideologia"]["preguntas"]:
		resp.append(pr["opciones"][1])
	for d: Dictionary in [antes, sin]:
		var m := Partida.crear(d, 7301, GeneradorPartido.construir_partido("Inst", "INS", "metropolitana", resp, d["ideologia"]))
		_check(not m.mod.nom.activo() and not m.mod.nom.es_quina("ministro_suprema") and not m.mod.nom.es_quina("fiscal_nacional"), "la quina queda apagada")
		m.mod.nom.amanecer()
		_check(m.mod.nom.vacantes().is_empty() and m.mod.nom.eventos_semana().is_empty(), "apagada no abre vacantes ni eventos")


func _fin() -> void:
	if _fallos == 0:
		print("INSTITUCIONES QUINA OK")
	quit(0 if _fallos == 0 else 1)
