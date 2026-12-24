extends SceneTree
## Tendencia del día (redes) y política exterior con los vecinos (15-dic-2026, ideas 5 y 6 del dueño). Comprueba: (1) datos y textos
## completos, fuentes citadas y cupo compartido con la fuente «exterior»; (2) la tendencia sale de los hechos (un traspié gana a lo demás),
## sin hechos es un rumor o un tema liviano, es estable y no toca el azar de la partida; (3) las respuestas cambian el riesgo como dicen
## los datos, cuestan lo anunciado y se dan una vez; (4) lo viral tiene tope, llega a la prensa como hecho «viral» y resuelve una sola vez;
## (5) la tensión resta relación en el mapa, deriva a su base, los gestos la mueven y respetan su espera; (6) incidentes con decisión,
## reacción del líder y vencimiento; (7) cumbres una vez al año; (8) tratados por rondas con postura y ratificación; (9) cambio de líder
## tras la elección vecina; (10) partida del bot con todo esto: replay idéntico; (11) interfaz: tarjeta del muro y vista Vecinos.

var _fallos := 0
var _n := 0


func _check(c: bool, msg: String) -> void:
	_n += 1
	if not c:
		_fallos += 1
		print("FALLO REDES EXTERIOR: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _datos(datos: Dictionary) -> void:
	var L: Dictionary = datos["leyes"]
	var td: Dictionary = L["redes"]["tendencia"]
	var tx := TextosTendencia.datos()
	for tipo in td["tipos"]:
		var t: Dictionary = tx["tipos"].get(tipo, {})
		_check(not (t.get("etiquetas", []) as Array).is_empty() and String(t.get("origen", "")) != "", "la tendencia «%s» tiene etiquetas y origen" % tipo)
		for e in t.get("etiquetas", []):
			_check(String(e).begins_with("#") and not String(e).contains(" "), "etiqueta con # y sin espacios: %s" % e)
		_check(tx["clases"].has(String(td["tipos"][tipo]["clase"])), "la clase de «%s» tiene nombre" % tipo)
	for r in td["respuestas"]:
		_check(tx["respuestas"].has(String(r["id"])), "la respuesta %s tiene texto" % r["id"])
		for cl in ["error", "crisis", "bulo"]:
			_check((r["clases"] as Dictionary).has(cl), "la respuesta %s define la clase %s" % [r["id"], cl])
	var ex: Dictionary = L["exterior"]
	for iso in ex["vecinos"]:
		_check((ex["vecinos"][iso]["lideres"] as Dictionary).has("actual"), "%s tiene líder actual" % iso)
		for nv in ["calma", "roce", "tension", "crisis"]:
			_check(not (ex["textos"]["lineas"][iso][nv] as Array).is_empty(), "el líder de %s tiene líneas de %s" % [iso, nv])
		_check(not (ex["incidentes"]["lista"][iso] as Array).is_empty(), "%s tiene incidentes" % iso)
		var el := String(ex["vecinos"][iso]["eleccion"])
		if el != "":
			_check((L["elecciones_vecinas"]["lista"] as Array).any(func(x: Dictionary) -> bool: return String(x["id"]) == el), "la elección que cambia al líder de %s existe" % iso)
	for o in ex["incidentes"]["opciones"]:
		_check(ex["textos"]["opciones"].has(String(o["id"])), "texto de la opción %s" % o["id"])
	for cu in ex["cumbres"]:
		_check(ex["textos"]["cumbres"].has(String(cu["id"])), "texto de la cumbre %s" % cu["id"])
		var org: Array = (datos["mundo"]["organismos"] as Array).filter(func(x: Dictionary) -> bool: return String(x["id"]) == String(cu["organismo"]))
		_check(org.size() == 1 and String(org[0]["estado_chile"]) in ["miembro", "asociado"], "la cumbre %s es de un foro donde Chile participa" % cu["id"])
	for t in ex["tratados"]:
		_check(ex["textos"]["tratados"].has(String(t["id"])) and ex["vecinos"].has(String(t["iso"])), "el tratado %s tiene texto y vecino" % t["id"])
	var fuentes := {}
	for f in datos["fuentes"]:
		fuentes[String(f["id"])] = f
	for id in ex["fuentes"]:
		_check(fuentes.has(String(id)) and String(fuentes[id]["url"]).begins_with("https://"), "la fuente %s está en data/fuentes.json" % id)
	var cc: Dictionary = L["director_eventos"]["cupo_compartido"]
	var suma := 0.0
	for k in cc["orden"]:  # las fuentes que se turnan en el cupo; «conflicto» (ronda 14) abre solo y su cuota es un tope aparte
		suma += float(cc["cuotas"][k])
	_check((cc["orden"] as Array).has("exterior") and absf(suma - 1.0) < 0.001, "el cupo compartido incluye «exterior» y las cuotas de su orden suman 1")
	_check(L["prensa"]["hechos"].has("viral") and TextosPrensa.datos()["titulares"]["base"].has("viral"), "la prensa sabe titular lo viral")


func _a_semana(m: MotorTurno) -> void:
	## Avanza una semana sin que el gobierno caiga por abandono (las pruebas no juegan cartas).
	for k in ["aprobacion", "capital", "cohesion", "fiscal"]:
		m.estado.indicadores[k] = maxf(m.estado.ind(k), 50.0)
	m.terminar_turno()


func _tendencia(datos: Dictionary) -> void:
	var m := AyudaV2.gobierno(datos, 501)
	var td := m.mod.tendencia
	_check(td.activa(), "la tendencia está activa en gobierno")
	# (2) Un traspié de la vocería gana a una carta impopular.
	m.estado.registrar_accion("carta", {"id": String(datos["cartas"][0]["id"]), "costo": 1, "delegada": false, "ministro": ""})
	m.estado.registrar_accion("voceria", {"mal": true})
	_a_semana(m)
	var t := td.actual()
	_check(String(t.get("tipo", "")) == "traspie", "el traspié de la vocería es la tendencia (%s)" % t.get("tipo", ""))
	var et := TextosTendencia.etiqueta(t)
	_check(et.begins_with("#") and not et.contains("{") and not et.contains(" "), "la etiqueta se arma bien: %s" % et)
	_check(not TextosTendencia.origen(t).contains("{"), "el origen se arma bien")
	var azar := m.rng.state
	var p0 := td.prob_viral()
	_check(td.prob_viral("disculpas") < p0 and td.prob_viral("desmentir") > p0, "ante un error, disculparse baja el riesgo y desmentir lo sube")
	_check(m.rng.state == azar, "mirar la tendencia no consume el azar de la partida")
	var cap := m.estado.ind("capital")
	var r := td.responder("disculpas")
	_check(bool(r["ok"]) and is_equal_approx(m.estado.ind("capital"), cap - 0.4), "pedir disculpas cuesta 0,4 de capital")
	_check(not bool(td.responder("ignorar")["ok"]), "una sola respuesta por semana")
	_check(td.reacciones().size() == 3, "tres periodistas reaccionan")
	var cfg: Dictionary = m.catalogo_leyes["redes"]["tendencia"]
	for ef in td.efectos_viral("desmentir"):
		if String(ef["ind"]) == "aprobacion":
			_check(absf(float(ef["delta"])) <= float(cfg["tope_aprobacion"]) + 0.001, "lo viral tiene tope de aprobación")
	# (4) Forzar lo viral: la semana siguiente se resuelve una vez y llega a la prensa.
	var pmin := float(cfg["prob_min"])
	cfg["prob_min"] = 1.0
	var apr := m.estado.ind("aprobacion")
	_a_semana(m)
	cfg["prob_min"] = pmin
	var ant := td.anterior()
	_check(bool(ant.get("viral", false)) and String(ant["resp"]) == "disculpas", "la tendencia pasada se volvió viral con tu respuesta")
	_check(m.estado.ind("aprobacion") < apr + 1.0, "lo viral resta aprobación")
	var hay := false
	for a in m.estado.registro_acciones:
		hay = hay or String(a["tipo"]) == "tendencia_viral"
	_check(hay, "lo viral queda en el registro")
	var ed: Dictionary = m.mod.prensa.ultima()
	_check((ed.get("hechos", []) as Array).any(func(h: Dictionary) -> bool: return String(h["tipo"]) == "viral"), "la prensa trae el hecho «viral»")
	_check(TextosTendencia.resultado(ant, "x") != "" and not TextosTendencia.resultado(ant, "x").contains("{"), "el resultado de la semana pasada se lee")
	# Sin hechos: rumor o tema liviano, sin respuesta si no hay riesgo.
	_a_semana(m)
	var t2 := td.actual()
	_check(not t2.is_empty(), "siempre hay tendencia en gobierno")
	if String(t2["tipo"]) == "tema_libre":
		_check(not bool(td.verificar("ignorar")["ok"]), "un tema liviano no pide respuesta")
	var m2 := AyudaV2.gobierno(datos, 501)
	m2.estado.registrar_accion("carta", {"id": String(datos["cartas"][0]["id"]), "costo": 1, "delegada": false, "ministro": ""})
	m2.estado.registrar_accion("voceria", {"mal": true})
	m2.terminar_turno()
	_check(str(m2.mod.tendencia.actual()) == str(t), "misma semilla y hechos: misma tendencia")
	m2.cerrar()
	m.cerrar()


func _exterior(datos: Dictionary) -> void:
	var m := AyudaV2.gobierno(datos, 777)
	var ex := m.mod.exterior
	_check(ex.activo() and ex.vecinos().size() == 3, "tres vecinos con tensión")
	var lider0 := ex.lider_clave("PER")
	var base_rel := m.eventos.relacion_exterior("BOL", 38.0)
	ex.sumar_tension("BOL", 30.0)
	_check(m.eventos.relacion_exterior("BOL", 38.0) < base_rel - 4.0, "la tensión resta relación en el mapa y en Mundo")
	_check(ex.nivel("BOL") in ["tension", "crisis"], "con 30 puntos más, Bolivia pasa a tensión (%s)" % ex.nivel("BOL"))
	var t0 := ex.tension("BOL")
	_a_semana(m)
	_check(ex.tension("BOL") < t0, "la tensión deriva hacia su base")
	# (5) Gestos.
	m.estado.pa_actual = 5
	var tb := ex.tension("BOL")
	var g := ex.gesto("BOL", "llamar")
	_check(bool(g["ok"]) and ex.tension("BOL") < tb and m.estado.pa_actual == 4, "llamar al líder baja la tensión y cuesta un movimiento")
	_check(String(ex.verificar_gesto("BOL", "endurecer")["razon"]) == "exterior_gesto_reciente", "hay que esperar para el siguiente gesto")
	var ta := ex.tension("ARG")
	_check(bool(ex.gesto("ARG", "endurecer")["ok"]) and ex.tension("ARG") > ta, "endurecer el tono sube la tensión")
	# (6) Incidente forzado: decisión con la cara del líder, reacción y no se decide dos veces.
	var ic: Dictionary = m.catalogo_leyes["exterior"]["incidentes"]
	var pb := float(ic["prob_base"])
	var sm := int(ic["semana_minima"])
	ic["prob_base"] = 1.0
	ic["semana_minima"] = 0
	var evs := ex.incidente([])
	ic["prob_base"] = pb
	ic["semana_minima"] = sm
	_check(evs.size() == 1, "sale un incidente")
	if evs.size() == 1:
		var ev: Dictionary = evs[0]
		_check(String(ev["id"]).begins_with("exg_") and (ev["opciones"] as Array).size() == 4 and String(ev["personaje"]["grupo"]) == "exterior", "el incidente trae cuatro opciones y al líder")
		var iso := String(ev["pais"])
		var ti := ex.tension(iso)
		var d := m.eventos.decidir(String(ev["id"]), 0)
		_check(bool(d["ok"]) and ex.tension(iso) < ti, "el diálogo baja la tensión")
		_check(not m.mod.exterior.reaccion(String(ev["id"]), 0).is_empty(), "el líder reacciona a tu respuesta")
		_check(not bool(m.eventos.decidir(String(ev["id"]), 1)["ok"]), "no se decide dos veces")
	# (8) Tratado: rondas, postura y cierre.
	m.estado.pa_actual = 5
	var neg := ex.tratados.negociar("migracion_per")
	_check(bool(neg["ok"]), "empieza la negociación del tratado migratorio")
	_check(not bool(ex.tratados.negociar("comercio_per")["ok"]), "una negociación a la vez")
	_check(ex.tratados.prob_ronda("ceder") > ex.tratados.prob_ronda("firme"), "ceder facilita la ronda más que la postura firme")
	_check(bool(ex.tratados.postura("ceder")["ok"]) and String(ex.tratados.negociacion()["post"]) == "ceder", "se elige la postura")
	var semanas := 0
	while not ex.tratados.negociacion().is_empty() and semanas < 30 and m.estado.etapa == "gobierno":
		_a_semana(m)
		semanas += 1
	var est := String(ex.tratados.lista("PER")[0]["estado"])
	_check(est in ["vigente", "fracaso", "rechazado"], "el tratado termina (%s) en %d semanas" % [est, semanas])
	# (7) y (9): cumbres una vez al año y cambio de líder en el Perú tras su segunda vuelta.
	var vistas := {}
	for _s in range(56):
		if m.estado.etapa != "gobierno":
			break
		for e in m.ultimos_eventos:
			if String(e.get("id", "")).begins_with("exg_cum_"):
				var k := String(e["id"]).get_slice("_", 2)
				vistas[k] = int(vistas.get(k, 0)) + 1
				m.eventos.decidir(String(e["id"]), 2)
		_a_semana(m)
	_check(vistas.size() == 3 and vistas.values().all(func(x: int) -> bool: return x >= 1 and x <= 2), "las tres cumbres llegan en un año (%s)" % str(vistas))
	_check(lider0 == "actual" and ex.lider_clave("PER") != "actual", "el Perú cambia de líder tras su elección (%s)" % ex.lider_clave("PER"))
	m.cerrar()


func _bot(datos: Dictionary, semilla: int, semanas: int) -> MotorTurno:
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var m := Partida.crear(datos, semilla, GeneradorPartido.construir_partido("Exterior", "EXT", "metropolitana", resp, datos["ideologia"]))
	Bots.jugar_previa(m)
	for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	if not Bots.elegir(m, datos, "codicioso", rng):
		m.cerrar()
		return null
	var resps := ["desmentir", "disculpas", "contraatacar", "ignorar"]
	for w in range(semanas):
		if m.estado.etapa != "gobierno":
			break
		m.mod.tendencia.responder(resps[w % 4])
		if w % 5 == 1:
			m.mod.exterior.gesto(["PER", "BOL", "ARG"][w % 3], "llamar" if w % 2 == 0 else "endurecer")
		if w % 9 == 3:
			m.mod.exterior.tratados.negociar(["pasos_arg", "aguas_bol", "comercio_per"][w % 3])
		if w % 4 == 2:
			m.mod.exterior.tratados.postura(["ceder", "firme", "equilibrio"][w % 3])
		for e in m.ultimos_eventos:
			if String(e.get("id", "")).begins_with("exg_"):
				m.eventos.decidir(String(e["id"]), w % 4)
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	return m


func _replay(datos: Dictionary) -> void:
	var m := _bot(datos, 4242, 60)
	_check(m != null and m.estado.etapa == "gobierno", "el bot gobierna 60 semanas")
	if m == null:
		return
	var tipos := {}
	for a in m.estado.registro_acciones:
		tipos[String(a["tipo"])] = true
	_check(tipos.has("tendencia_respuesta") and tipos.has("exterior_gesto") and tipos.has("tratado"), "el bot respondió tendencias, hizo gestos y negoció (%s)" % str(tipos.keys().filter(func(k: String) -> bool: return k.begins_with("tend") or k.begins_with("exter") or k.begins_with("trat"))))
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(datos))))
	var re := Partida.reproducir(datos, g)
	_check(re != null and re.estado.calcular_huella() == m.estado.calcular_huella(), "el replay da el mismo estado")
	if re != null:
		_check(str(re.estado.extra.get("tendencia")) == str(m.estado.extra.get("tendencia")) and str(re.estado.extra.get("exterior")) == str(m.estado.extra.get("exterior")), "el replay da la misma tendencia y la misma política exterior")
		re.cerrar()
	var m2 := _bot(datos, 4242, 60)
	_check(m2 != null and str(m2.estado.extra.get("exterior")) == str(m.estado.extra.get("exterior")), "misma semilla y jugadas: mismo exterior")
	if m2 != null:
		m2.cerrar()
	m.cerrar()


func _pantalla(datos: Dictionary) -> void:
	var m := AyudaV2.gobierno(datos, 909)
	m.estado.registrar_accion("voceria", {"mal": true})
	m.terminar_turno()
	var muro := PanelRedes.crear(m, Callable())
	root.add_child(muro)
	await process_frame
	var tj := muro.find_child("TendenciaDelDia", true, false)
	_check(tj != null, "el muro trae la tarjeta de la tendencia")
	var et: Label = muro.find_child("EtiquetaTendencia", true, false)
	_check(et != null and et.text.begins_with("#"), "la tarjeta muestra la etiqueta")
	var botones := muro.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.has_meta("respuesta"))
	_check(botones.size() == 4 and botones.all(func(b: Button) -> bool: return b.custom_minimum_size.y >= 44.0), "cuatro respuestas de al menos 44 px")
	if not botones.is_empty():
		(botones[1] as Button).pressed.emit()
		await process_frame
		_check(m.mod.tendencia.respuesta() != "" and muro.find_child("RespuestaDada", true, false) != null, "responder desde la tarjeta funciona y se ve")
	muro.queue_free()
	var col := FilasUI.col(8)
	root.add_child(col)
	PanelExterior.crear(col, m, func(_t: String) -> void: pass)
	await process_frame
	_check(col.find_child("Vecino_PER", true, false) != null and col.find_child("Vecino_BOL", true, false) != null and col.find_child("Vecino_ARG", true, false) != null, "la vista Vecinos trae a los tres vecinos")
	_check(col.find_children("*", "PersonajePixel", true, false).size() >= 3, "cada vecino tiene la cara de su líder")
	var bs := col.find_children("*", "Button", true, false)
	_check(not bs.is_empty() and bs.all(func(b: Button) -> bool: return b.custom_minimum_size.y >= 44.0), "botones de al menos 44 px")
	var notas := col.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.has_meta("nota_legal"))
	_check(notas.size() == 1 and (notas[0] as Label).text.contains("ficticios"), "la vista lleva la nota de ficción al pie")
	col.queue_free()
	m.cerrar()


func _correr() -> void:
	var datos := Datos.cargar_todo()
	_datos(datos)
	_tendencia(datos)
	_exterior(datos)
	_replay(datos)
	await _pantalla(datos)
	print("REDES Y EXTERIOR: %s (%d comprobaciones)" % ["OK" if _fallos == 0 else "%d fallos" % _fallos, _n])
	quit(1 if _fallos > 0 else 0)
