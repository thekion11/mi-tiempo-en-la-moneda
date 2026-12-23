extends SceneTree
## Gabinete en crisis (dueño, 14-dic-2026: «cambios de gabinete con entrevistas a candidatos, cada uno con fortalezas y riesgos»):
## detonantes (aprobación baja, escándalos seguidos, derrota de mitad de mandato, a pedido del jugador; no antes de primera_semana ni en
## el enfriamiento) y crisis que vence sin cambio; terna de 3 candidatos distintos por ministerio (con la figura del elenco que calza);
## la entrevista revela lo justo (polémicas destapa el riesgo de escándalo oculto; experiencia, la competencia; dos preguntas); las
## consecuencias (capital, aprobación con y sin crisis, cuota del aliado, luna de miel, ficha viva, salida a la oposición); replay e
## instantánea idénticos con una figura del elenco nombrada; partidas de bots (y un bot que responde a la crisis) sin romperse;
## la pestaña «Cambio» se arma con caras y sin desbordes a 390 px.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO CRISIS_GABINETE: ", msg)
		_fallos += 1


func _init() -> void:
	var datos := Datos.cargar_todo()
	_detonantes(datos)
	_ternas(datos)
	_entrevista(datos)
	_consecuencias(datos)
	_replay_e_instantanea(datos)
	_bots(datos)
	await _interfaz(datos)
	print("test_crisis_gabinete: ", "OK" if _fallos == 0 else "%d fallos" % _fallos)
	quit(1 if _fallos > 0 else 0)


func _cfg(datos: Dictionary) -> Dictionary:
	return datos["leyes"]["crisis_gabinete"]


func _gob(datos: Dictionary, semilla: int, hasta_turno: int) -> MotorTurno:
	var m := AyudaV2.gobierno(datos, semilla)
	while m.estado.turno_actual < hasta_turno and m.estado.etapa == "gobierno":
		m.terminar_turno()
	return m


func _subir_aprobacion(m: MotorTurno) -> void:
	_aprobacion(m, 80.0)


func _aprobacion(m: MotorTurno, v: float) -> void:
	## Fija la aprobación (sin llegar a cero: con la aprobación por el suelo el gobierno cae y la partida termina).
	m.fx.sumar_ind("aprobacion", v - m.estado.ind("aprobacion"))


func _hubo_evento(m: MotorTurno, prefijo: String) -> bool:
	return m.ultimos_eventos.any(func(e: Dictionary) -> bool: return String(e.get("id", "")).begins_with(prefijo))


func _detonantes(datos: Dictionary) -> void:
	var c := _cfg(datos)
	var primera := int(c["primera_semana"])
	# antes de primera_semana no se abre aunque la aprobación esté por el suelo
	var m := _gob(datos, 3, 2)
	_aprobacion(m, 20.0)
	m.terminar_turno()
	_check(m.mod.crisis_gab.crisis().is_empty(), "no hay crisis antes de la semana %d" % primera)
	# aprobación baja
	while m.estado.turno_actual < primera and m.estado.etapa == "gobierno":
		_aprobacion(m, 50.0)
		m.terminar_turno()
	_aprobacion(m, 20.0)
	_check(m.estado.ind("aprobacion") < float(c["detonantes"]["aprobacion_bajo"]), "la aprobación quedó bajo el umbral (%.1f)" % m.estado.ind("aprobacion"))
	m.terminar_turno()
	var cr := m.mod.crisis_gab.crisis()
	_check(String(cr.get("motivo", "")) == "aprobacion", "la aprobación baja abre la crisis (%s)" % str(cr))
	_check(_hubo_evento(m, "crisis_gab_"), "la crisis llega como aviso de la semana")
	_check(m.estado.registro_acciones.any(func(a: Dictionary) -> bool: return String(a["tipo"]) == "crisis_gabinete"), "queda en el registro")
	# vence sin cambio: costo y enfriamiento
	var coh := m.estado.ind("cohesion")
	for _i in range(int(c["plazo_semanas"])):
		_aprobacion(m, 40.0)
		m.terminar_turno()
	_check(m.mod.crisis_gab.crisis().is_empty(), "la crisis vence a las %d semanas" % int(c["plazo_semanas"]))
	_check(m.estado.registro_acciones.any(func(a: Dictionary) -> bool: return String(a["tipo"]) == "crisis_gabinete" and String(a["detalle"].get("fase", "")) == "ignorada"), "vencida sin cambio se anota como ignorada")
	_check(m.estado.ind("cohesion") < coh, "ignorarla baja la cohesión (%.1f -> %.1f)" % [coh, m.estado.ind("cohesion")])
	_aprobacion(m, 20.0)
	m.terminar_turno()
	_check(m.mod.crisis_gab.crisis().is_empty(), "en el enfriamiento no se abre otra")
	# escándalos seguidos
	var m2 := _gob(datos, 5, primera)
	_subir_aprobacion(m2)
	for i in range(int(c["detonantes"]["golpes_minimo"])):
		m2.estado.registrar_accion(String(c["detonantes"]["golpes"][0]), {"ministro": m2.estado.gabinete[i], "nuevo": ""})
	m2.terminar_turno()
	_check(String(m2.mod.crisis_gab.crisis().get("motivo", "")) == "escandalos", "varios escándalos seguidos abren la crisis (%s)" % str(m2.mod.crisis_gab.crisis()))
	# derrota en la elección de mitad de mandato
	var m3 := _gob(datos, 7, primera)
	_subir_aprobacion(m3)
	m3.estado.intermedias = {"veredicto": "castigo", "turno": m3.estado.turno_actual, "vuelta": 1}
	m3.terminar_turno()
	_check(String(m3.mod.crisis_gab.crisis().get("motivo", "")) == "intermedias", "la derrota de mitad de mandato abre la crisis")
	var m4 := _gob(datos, 9, primera)
	_subir_aprobacion(m4)
	m4.estado.intermedias = {"veredicto": "ganada", "turno": m4.estado.turno_actual, "vuelta": 1}
	m4.terminar_turno()
	_check(m4.mod.crisis_gab.crisis().is_empty(), "ganar la de mitad de mandato no abre crisis")
	# a pedido del jugador: sin crisis
	_check(bool(m4.mod.crisis_gab.abrir(["min_salud"])["ok"]), "el jugador abre un cambio cuando quiere")
	_check(m4.mod.crisis_gab.crisis().is_empty() and not m4.mod.crisis_gab.cambio().is_empty(), "abrirlo no inventa una crisis")
	_check(not bool(m4.mod.crisis_gab.abrir(["min_obras"])["ok"]), "no se abren dos cambios a la vez")
	_check(bool(m4.mod.crisis_gab.cancelar()["ok"]) and m4.mod.crisis_gab.cambio().is_empty(), "se puede cancelar")
	var demasiados: Array = []
	for mid in m4.estado.gabinete.slice(0, int(c["max_carteras"]) + 1):
		demasiados.append(m4.gabinete.slot_de(mid))
	_check(String(m4.mod.crisis_gab.abrir(demasiados).get("razon", "")) == "crisis_carteras_invalidas", "no más de %d ministerios" % int(c["max_carteras"]))
	_check(String(m4.mod.crisis_gab.abrir(["min_salud", "min_salud"]).get("razon", "")) == "crisis_carteras_invalidas", "sin repetir ministerios")
	var m5 := _gob(datos, 9, 1)
	_check(String(m5.mod.crisis_gab.abrir(["min_salud"]).get("razon", "")) == "crisis_fuera_de_etapa", "en la primera semana se usa el selector de gabinete")


func _ternas(datos: Dictionary) -> void:
	var m := _gob(datos, 11, 3)
	var con_elenco := 0
	for mid in m.estado.gabinete:
		var slot := m.gabinete.slot_de(mid)
		var t := EntrevistasGabinete.terna(m, slot)
		_check(t.size() == int(_cfg(datos)["terna"]), "terna de 3 en %s (%s)" % [slot, str(t)])
		var vistos := {}
		for id in t:
			_check(not vistos.has(id), "candidatos distintos en %s" % slot)
			vistos[id] = true
			_check(not m.estado.gabinete.has(id), "nadie de la terna está ya en el gabinete (%s)" % id)
			_check(not m.catalogo_ministros.has(id) or m.gabinete.slot_de(id) == slot, "los de ministros.json son del mismo ministerio (%s)" % id)
			con_elenco += 1 if not m.catalogo_ministros.has(id) else 0
	_check(con_elenco >= 20, "las figuras del elenco aparecen en las ternas (%d)" % con_elenco)


func _entrevista(datos: Dictionary) -> void:
	var m := _gob(datos, 13, 3)
	var cg := m.mod.crisis_gab
	var e: Dictionary = _cfg(datos)["entrevista"]
	# busca un candidato con riesgo de escándalo alto y otro limpio
	var slot_r := ""
	var cand_r := ""
	var slot_l := ""
	var cand_l := ""
	for mid in m.estado.gabinete:
		var slot := m.gabinete.slot_de(mid)
		for id in EntrevistasGabinete.terna(m, slot):
			var d := EntrevistasGabinete.datos(m, slot, id)
			if cand_r == "" and float(d["riesgo"]) >= float(e["riesgo_alto"]):
				slot_r = slot
				cand_r = id
			if cand_l == "" and float(d["riesgo"]) <= float(e["riesgo_bajo"]) and not (e["rasgos_riesgosos"] as Array).has(String(d["rasgo"])) and slot != slot_r:
				slot_l = slot
				cand_l = id
	_check(cand_r != "" and cand_l != "", "hay candidatos riesgosos y limpios (%s, %s)" % [cand_r, cand_l])
	_check(bool(cg.abrir([slot_r, slot_l])["ok"]), "abre el cambio")
	_check(cg.entrevista(slot_r, cand_r).is_empty(), "antes de preguntar no se sabe nada (el riesgo está oculto)")
	var r := cg.preguntar(slot_r, cand_r, "polemicas")
	_check(bool(r["ok"]), "se pregunta por las polémicas")
	var res: Dictionary = r.get("respuesta", {})
	_check(String(res.get("nivel", "")) == "baja" and String(res.get("riesgo", "")).to_lower().contains("escándalo"), "la buena pregunta destapa el riesgo de escándalo (%s)" % str(res))
	_check(String(res.get("respuesta", "")) != "" and String(res.get("revela", "")).contains("alto"), "con respuesta en su voz y la ficha revelada")
	var r2 := cg.preguntar(slot_r, cand_r, "experiencia")
	var d := EntrevistasGabinete.datos(m, slot_r, cand_r)
	_check(bool(r2["ok"]) and String(r2["respuesta"]["revela"]).contains(str(roundi(float(d["competencia"])))), "experiencia revela la competencia (%s)" % str(r2.get("respuesta", {})))
	_check(String(cg.preguntar(slot_r, cand_r, "lealtad").get("razon", "")) == "crisis_sin_preguntas", "solo dos preguntas por candidato")
	_check(cg.quedan_preguntas(cand_r) == 0 and cg.entrevista(slot_r, cand_r).size() == 2, "las dos respuestas quedan en la entrevista")
	var rl := cg.preguntar(slot_l, cand_l, "polemicas")
	_check(String(rl["respuesta"]["fortaleza"]) != "" and String(rl["respuesta"]["riesgo"]) == "", "el limpio muestra su hoja limpia (%s)" % str(rl["respuesta"]))
	_check(String(cg.preguntar(slot_l, cand_l, "polemicas").get("razon", "")) == "crisis_sin_preguntas", "no se repite la pregunta")
	_check(String(cg.preguntar(slot_l, cand_l, "chisme").get("razon", "")) == "crisis_pregunta_invalida", "pregunta inexistente")
	_check(String(cg.preguntar(slot_l, cand_r, "lealtad").get("razon", "")) == "crisis_candidato_invalido", "el candidato debe ser de esa terna")
	var resumen := EntrevistasGabinete.resumen(cg.entrevista(slot_r, cand_r))
	_check(resumen.to_lower().contains("escándalo"), "el resumen dice fortalezas y riesgos (%s)" % resumen)
	# lealtad de alguien con la relación rota y prioridades que chocan con el partido
	var otro := String(EntrevistasGabinete.terna(m, slot_l)[1])
	var st := m.mod.profundidad.estado_de(otro, true)
	st["relacion"] = 10.0
	_check(EntrevistasGabinete.responder(m, slot_l, otro, "lealtad")["nivel"] == "rota", "lealtad deja ver una relación rota")
	var dd := EntrevistasGabinete.datos(m, slot_l, otro)
	dd["afinidad"] = 0.1
	_check(EntrevistasGabinete.nivel(m, dd, "prioridades") == "baja", "prioridades deja ver el choque con el partido")


func _consecuencias(datos: Dictionary) -> void:
	var c := _cfg(datos)
	var m := _gob(datos, 15, int(c["primera_semana"]))
	var cg := m.mod.crisis_gab
	m.fx.sumar_ind("capital", 40.0)
	_aprobacion(m, 20.0)
	m.terminar_turno()
	_check(not cg.crisis().is_empty(), "hay crisis para cambiar el gabinete")
	_aprobacion(m, 50.0)  # aprobación media: el bono se ve
	var slot_a := "min_hacienda"
	var slot_b := "min_salud"
	var sale_a := m.gabinete.de_ministerio(slot_a)
	var sale_b := m.gabinete.de_ministerio(slot_b)
	var st_b := m.mod.profundidad.estado_de(sale_b, true)
	st_b["ambicion"] = 90.0
	st_b["lealtad"] = 20.0
	# cuota de un aliado en Salud
	var pids: Array = m.coalicion.partidos.keys()
	pids.sort()
	var pid := String(pids[0])
	m.estado.coalicion[pid] = {"satisfaccion": 50.0, "ministros": [slot_b], "asesores": []}
	_check(bool(cg.abrir([slot_a, slot_b])["ok"]), "abre el cambio en la crisis")
	var elenco := EntrevistasGabinete.del_elenco(m, slot_a)
	var cast := String(elenco.get("id", ""))
	_check(cast != "" and (cg.cambio()["ternas"][slot_a] as Array).has(cast), "la figura del elenco está en la terna de Hacienda")
	var entra_b := String(cg.cambio()["ternas"][slot_b][0])
	_check(bool(cg.elegir(slot_a, cast)["ok"]) and bool(cg.elegir(slot_b, entra_b)["ok"]), "elige candidatos")
	_check(String(cg.elegir(slot_a, "min_interior").get("razon", "")) == "crisis_candidato_invalido", "no se elige fuera de la terna")
	var pv := cg.previa()
	var d_a := EntrevistasGabinete.datos(m, slot_b, entra_b)
	var d_s := EntrevistasGabinete.datos(m, slot_b, sale_b)
	var sat_esp := 50.0 + float(c["cuotas"]["satisfaccion_cambio"]) + float(c["cuotas"]["satisfaccion_por_afinidad"]) * (float(d_a["afinidad_aliado"]) - float(d_s["afinidad_aliado"]))
	var cap := m.estado.ind("capital")
	var apr := m.estado.ind("aprobacion")
	var r := cg.confirmar()
	_check(bool(r["ok"]) and (r["cambios"] as Array).size() == 2, "confirma dos cambios (%s)" % str(r))
	_check(m.gabinete.de_ministerio(slot_a) == cast and m.gabinete.de_ministerio(slot_b) == entra_b, "asumen los elegidos")
	_check(m.catalogo_ministros.has(cast) and m.gabinete.slot_de(cast) == slot_a, "la figura del elenco entra al catálogo del motor con su ministerio")
	_check(String(m.mod.profundidad.ficha(cast).get("tipo", "")) == "ministro", "y su ficha pasa a ser de ministra o ministro")
	_check(is_equal_approx(m.estado.ind("capital") - cap, float(pv["capital"])), "cobra el capital previsto (%.2f vs %.2f)" % [m.estado.ind("capital") - cap, float(pv["capital"])])
	_check(m.estado.ind("aprobacion") > apr, "con crisis, el cambio sube la aprobación (%.2f -> %.2f)" % [apr, m.estado.ind("aprobacion")])
	_check(is_equal_approx(float(r["aprobacion"]), ConsecuenciasGabinete.aprobacion(c, 2, true)), "bono de aprobación de la tabla")
	_check(cg.crisis().is_empty(), "el cambio cierra la crisis")
	_check(is_equal_approx(float(m.estado.coalicion[pid]["satisfaccion"]), clampf(sat_esp, 0.0, 100.0)), "la cuota del aliado mueve su satisfacción (%.2f vs %.2f)" % [float(m.estado.coalicion[pid]["satisfaccion"]), sat_esp])
	var st: Dictionary = m.estado.extra["crisis_gab"]
	_check((st["luna"] as Dictionary).has(cast) and (st["luna"] as Dictionary).has(entra_b), "los nuevos tienen luna de miel")
	_check(String(st["salientes"].get(sale_b, {}).get("tipo", "")) == "oposicion", "el ambicioso y desleal que sale se pasa a la oposición (%s)" % str(st["salientes"]))
	_check(m.estado.registro_acciones.filter(func(a: Dictionary) -> bool: return String(a["tipo"]) == "remocion_ministro").size() == 2, "se anotan como remociones")
	_check(m.mod.profundidad.memoria(entra_b).any(func(x: Dictionary) -> bool: return String(x["tipo"]) == "nombramiento"), "el nuevo recuerda su nombramiento")
	m.terminar_turno()
	_check(m.ultimos_eventos.any(func(e: Dictionary) -> bool: return String(e.get("saliente", "")) == sale_b), "la salida a la oposición es noticia")
	for _i in range(int(datos["leyes"]["personajes_profundidad"]["lectura_semanas"])):
		_aprobacion(m, 50.0)
		m.terminar_turno()
	_check(m.mod.profundidad.estado_de(sale_a).has("fuera"), "el que sale queda fuera para la profundidad de personajes")
	# sin crisis: el cambio voluntario no da bono
	_check(ConsecuenciasGabinete.aprobacion(c, 1, false) <= 0.0, "sin crisis el cambio no sube la aprobación")
	_check(ConsecuenciasGabinete.aprobacion(c, 5, true) < ConsecuenciasGabinete.aprobacion(c, 3, true) + 0.01, "cambiar demasiados ministerios resta")


func _partida(datos: Dictionary, sd: int) -> Array:
	var resp: Array[Dictionary] = []
	for pr in datos["ideologia"]["preguntas"]:
		resp.append(pr["opciones"][1])
	var rng := RandomNumberGenerator.new()
	for s in range(sd, sd + 20):
		rng.seed = s
		var m := Partida.crear(datos, s, GeneradorPartido.construir_partido("Cri", "CRI", "metropolitana", resp, datos["ideologia"]))
		Bots.jugar_previa(m)
		for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(m, "codicioso", rng)
			m.terminar_turno()
		if Bots.elegir(m, datos, "codicioso", rng) and m.estado.etapa == "gobierno":
			return [m, rng]
	return [null, rng]


func _responder(m: MotorTurno) -> void:
	## Bot que responde a la crisis: cambia a los dos ministros menos leales, pregunta polémicas y experiencia y elige al de menos riesgo.
	var cg := m.mod.crisis_gab
	if cg.crisis().is_empty() or not cg.cambio().is_empty():
		return
	var orden: Array = m.estado.gabinete.duplicate()
	orden.sort_custom(func(a: String, b: String) -> bool: return float(m.mod.profundidad.estado_de(a).get("lealtad", 50.0)) < float(m.mod.profundidad.estado_de(b).get("lealtad", 50.0)))
	var slots: Array = [m.gabinete.slot_de(orden[0]), m.gabinete.slot_de(orden[1])]
	if not bool(cg.abrir(slots)["ok"]):
		return
	for slot in slots:
		var mejor := ""
		var mejor_p := -INF
		for id in cg.cambio()["ternas"][slot]:
			var pts := 0.0
			for p in ["polemicas", "experiencia"]:
				var r := cg.preguntar(String(slot), String(id), p)
				pts += {"alta": 1.0, "media": 0.0, "baja": -1.0}.get(String(r.get("respuesta", {}).get("nivel", "")), 0.0)
			if pts > mejor_p:
				mejor_p = pts
				mejor = String(id)
		cg.elegir(String(slot), mejor)
	cg.confirmar()


func _replay_e_instantanea(datos: Dictionary) -> void:
	var par := _partida(datos, 6100)
	var m: MotorTurno = par[0]
	var rng: RandomNumberGenerator = par[1]
	_check(m != null, "llega al gobierno")
	if m == null:
		return
	for _s in range(8):
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	var cg := m.mod.crisis_gab
	var slot := "min_cultura"
	var cast := String(EntrevistasGabinete.del_elenco(m, slot).get("id", ""))
	_check(bool(cg.abrir([slot])["ok"]) and bool(cg.preguntar(slot, cast, "lealtad")["ok"]) and bool(cg.elegir(slot, cast)["ok"]) and bool(cg.confirmar()["ok"]), "nombra a una figura del elenco")
	for _s in range(40):
		Bots.jugar_turno(m, "codicioso", rng)
		_responder(m)
		m.terminar_turno()
		if m.estado.etapa != "gobierno":
			break
	var huella := Datos.huella(datos)
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(huella)))
	_check(ValidarGuardado.guardado_valido(g), "el guardado con cambios de gabinete es válido")
	var re := Partida.reproducir(datos, g)
	_check(re != null and re.estado.calcular_huella() == m.estado.calcular_huella(), "el replay con cambios de gabinete es idéntico")
	if re != null:
		_check(str(re.estado.extra.get("crisis_gab", {})) == str(m.estado.extra.get("crisis_gab", {})), "mismo estado de crisis tras el replay")
		_check(re.catalogo_ministros.has(cast), "el replay vuelve a nombrar a la figura del elenco")
	var bytes := Instantanea.tomar(m, huella, "sha")
	var rest := Instantanea.restaurar(datos, m.estado.semilla, Instantanea.leer(bytes))
	_check(rest.catalogo_ministros.has(cast) and rest.estado.gabinete.has(cast) == m.estado.gabinete.has(cast), "la instantánea repone a la figura del elenco en el catálogo")
	if m.estado.etapa == "gobierno":
		m.terminar_turno()
		rest.terminar_turno()
		_check(rest.estado.calcular_huella() == m.estado.calcular_huella(), "tras la instantánea sigue igual que la partida viva")


func _bots(datos: Dictionary) -> void:
	var crisis := 0
	# Las tres primeras partidas se revisan siempre; las de reserva solo se juegan si aún no hubo crisis (la crisis depende del
	# azar de cada partida: con las rondas 7 a 11 juntas las tres primeras gobiernan sin caer bajo 30 ni juntar tres golpes).
	var lista := [[3, "codicioso"], [5, "humano"], [11, "azar"], [4, "codicioso"], [4, "humano"], [1, "codicioso"]]
	for i in range(lista.size()):
		var par: Array = lista[i]
		if i >= 3 and crisis >= 1:
			break
		var m := Bots.partida_completa(datos, int(par[0]), String(par[1]))
		var slots := {}
		for mid in m.estado.gabinete:
			slots[m.gabinete.slot_de(mid)] = true
		_check(slots.size() == m.estado.gabinete.size(), "gabinete sin ministerios repetidos (%s)" % par[1])
		crisis += m.estado.registro_acciones.filter(func(a: Dictionary) -> bool: return String(a["tipo"]) == "crisis_gabinete" and String(a["detalle"].get("fase", "")) == "abre").size()
		var st: Dictionary = m.estado.extra.get("crisis_gab", {})
		_check(st.is_empty() or (st["cambio"] as Dictionary).is_empty(), "los bots no dejan cambios abiertos (%s)" % par[1])
	_check(crisis >= 1, "en partidas de bots ocurre al menos una crisis de gabinete (%d)" % crisis)


func _interfaz(datos: Dictionary) -> void:
	var m := _gob(datos, 17, int(_cfg(datos)["primera_semana"]))
	_aprobacion(m, 20.0)
	m.terminar_turno()
	var cg := m.mod.crisis_gab
	for ancho in [390, 1280]:
		get_root().size = Vector2i(ancho, 844 if ancho == 390 else 720)
		if not cg.cambio().is_empty():
			cg.cancelar()
		var hoja := PanelCambioGabinete.crear(m, func(_t: String) -> void: pass, func() -> void: pass)
		get_root().add_child(hoja)
		hoja.size = Vector2(float(ancho), 700.0)
		await process_frame
		await process_frame
		_check(hoja.find_children("Marcar_*", "Button", true, false).size() == m.estado.gabinete.size(), "una fila por ministerio (%d px)" % ancho)
		_check(hoja.find_children("*", "PersonajePixel", true, false).size() >= m.estado.gabinete.size(), "cada ministro con su cara (%d px)" % ancho)
		_desborde(hoja, ancho)
		hoja.queue_free()
		await process_frame
		if cg.cambio().is_empty():
			_check(bool(cg.abrir(["min_hacienda", "min_salud"])["ok"]), "abre el cambio para la hoja de entrevistas")
			cg.preguntar("min_hacienda", String(cg.cambio()["ternas"]["min_hacienda"][0]), "polemicas")
		var hoja2 := PanelCambioGabinete.crear(m, func(_t: String) -> void: pass, func() -> void: pass)
		get_root().add_child(hoja2)
		hoja2.size = Vector2(float(ancho), 700.0)
		await process_frame
		await process_frame
		_check(hoja2.find_children("Elegir_*", "Button", true, false).size() == 6, "dos ternas de tres candidatos (%d px)" % ancho)
		_check(hoja2.find_children("Preguntar_*", "Button", true, false).size() >= 20, "preguntas por hacer (%d px)" % ancho)
		for b in hoja2.find_children("*", "Button", true, false):
			if (b as Control).is_visible_in_tree():
				_check((b as Control).size.y >= 44.0, "botón táctil de al menos 44 px: %s" % (b as Control).name)
		_desborde(hoja2, ancho)
		var ternas := hoja2.find_children("Terna_*", "HFlowContainer", true, false)
		if ancho == 1280 and not ternas.is_empty():
			var hijos := (ternas[0] as Control).get_children()
			_check((hijos[0] as Control).position.y == (hijos[2] as Control).position.y, "en escritorio la terna va lado a lado")
		hoja2.queue_free()
		await process_frame


func _desborde(hoja: Control, ancho: int) -> void:
	for c in hoja.find_children("*", "Control", true, false):
		if (c as Control).is_visible_in_tree() and (c as Control).get_global_rect().end.x > float(ancho) + 1.0:
			_check(false, "desborde a %d px: %s %s" % [ancho, (c as Control).name, str((c as Control).get_global_rect())])
			return
