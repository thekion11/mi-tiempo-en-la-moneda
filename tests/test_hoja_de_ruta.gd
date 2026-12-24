extends SceneTree
## Hoja de ruta (§HR, sim/hoja_de_ruta.gd): catálogo válido; se abre en la semana de apertura y solo gobernando; elegir un camino cierra los
## otros; el nivel 3 cierra su par; pausa sola sin capital y retoma; «adelantado» parte por la mitad; cambio de camino una sola vez; al
## terminar un paso entran sus efectos, sus reglas, sus cartas, su titular (aviso menor) y su decisión la semana siguiente; la huella no se
## suma dos veces; las reglas desaparecen en el gobierno siguiente; apagada en las épocas; replay idéntico; sin elegir, igual que sin el módulo.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	var datos := Datos.cargar_todo()
	_catalogo(datos)
	_logica(datos)
	_huella_y_ciclo(datos)
	_replay(datos)
	_sin_elegir(datos)
	print("test_hoja_de_ruta: ", "OK" if _fallos == 0 else "FALLO")
	quit(1 if _fallos > 0 else 0)


func _catalogo(datos: Dictionary) -> void:
	var cfg: Dictionary = datos["leyes"]["hoja_de_ruta"]
	var cartas := {}
	for c in datos["cartas"]:
		cartas[String(c["id"])] = true
	var eventos := {}
	for e in datos["eventos"]:
		eventos[String(e["id"])] = e
	var ids := {}
	var por_camino := {}
	for p: Dictionary in cfg["pasos"]:
		_check(not ids.has(String(p["id"])), "id único: %s" % p["id"])
		ids[String(p["id"])] = p
		_check(cfg["caminos"].has(String(p["camino"])), "camino conocido: %s" % p["id"])
		if not String(p["id"]).ends_with("b"):  # una ruta por camino: el segundo paso del nivel 3 es la alternativa
			por_camino[String(p["camino"])] = int(por_camino.get(String(p["camino"]), 0)) + int(p["semanas"])
		for cid in p.get("desbloquea", []):
			_check(cartas.has(String(cid)), "carta desbloqueada existe: %s" % cid)
		if p.has("evento"):
			var ev: Dictionary = eventos.get(String(p["evento"]), {})
			_check(String(ev.get("tipo", "")) == "cadena" and float(ev.get("peso_sorteo", 1.0)) == 0.0, "decisión %s: cadena que nunca se sortea" % p["evento"])
		for k in p.get("reglas", {}):
			_check(k in ["riesgo_regen", "economia_semanal", "fiscal_semanal", "aprobacion_regiones_bajas", "aprobacion_regiones", "aprobacion_semanal",
				"velocidad_obras", "velocidad_obras_regionales", "apoyo_congreso", "fallo_delegacion", "tc_recurso", "tc_exito", "riesgo_cartas",
				"desgaste_aprobacion", "insistencia_veto"], "regla conocida por ReglasVigentes: %s" % k)
	_check(ids.size() == 36, "36 pasos (%d)" % ids.size())
	for p: Dictionary in cfg["pasos"]:
		for r in p.get("requisitos", []):
			for alt in String(r).split("|"):
				_check(ids.has(alt), "requisito existe: %s" % alt)
		for x in p.get("excluye", []):
			_check(ids.has(String(x)) and (ids[String(x)]["excluye"] as Array).has(p["id"]), "exclusión simétrica: %s" % p["id"])
	for c in cfg["caminos"]:
		var tipo := String(cfg["caminos"][c]["tipo"])
		_check(int(por_camino[c]) == (70 if tipo == "camino" else 52), "semanas de %s: %d" % [c, int(por_camino[c])])
	var campos := Desenlaces.resumen(AyudaV2.gobierno(datos, 3))
	for p: Dictionary in cfg["pasos"]:
		for k in (p.get("pide", {}) as Dictionary).keys() + (p.get("adelantado", {}) as Dictionary).keys():
			_check(String(k).ends_with("_min") and campos.has(String(k).trim_suffix("_min")), "campo del resumen: %s" % k)
	for pa in datos["coalicion"]:  # los 15 partidos tienen al menos un camino cercano
		var cerca := false
		for c in cfg["caminos"]:
			var cc: Dictionary = cfg["caminos"][c]
			if String(cc["tipo"]) == "camino":
				var d := Vector2(float(pa["ideologia"]["eco"]) - float(cc["eje_eco"]), float(pa["ideologia"]["inst"]) - float(cc["eje_inst"])).length()
				cerca = cerca or d <= float(cfg["afinidad"]["cerca"])
		_check(cerca, "%s tiene un camino cercano" % pa["id"])


func _motor(datos: Dictionary, semilla: int) -> MotorTurno:
	var m := AyudaV2.gobierno(datos, semilla)
	m.estado.turno_actual = int(datos["leyes"]["hoja_de_ruta"]["semana_apertura"])
	m.estado.indicadores["capital"] = 60.0
	return m


func _logica(datos: Dictionary) -> void:
	var cfg: Dictionary = datos["leyes"]["hoja_de_ruta"]
	var m := AyudaV2.gobierno(datos, 11)
	var hr: HojaDeRuta = m.mod.ruta
	_check(hr.hay() and not hr.abierta(), "en la semana 1 aún no se abre")
	_check(String(hr.iniciar("est_1")["razon"]) == "ruta_aun_no" and not m.estado.extra.has("ruta"), "antes de la apertura no se empieza ni crea la clave")
	m = _motor(datos, 11)
	hr = m.mod.ruta
	_check(hr.abierta(), "se abre en la semana %d" % int(cfg["semana_apertura"]))
	_check(String(hr.iniciar("est_2")["razon"]) == "ruta_sin_requisitos", "sin el paso anterior no se empieza")
	_check(String(hr.iniciar("nada")["razon"]) == "ruta_desconocida", "paso desconocido")
	_check(String(hr.pausar()["razon"]) == "ruta_sin_paso", "no se pausa sin paso")
	_check(bool(hr.iniciar("est_1")["ok"]) and hr.camino() == "estado", "el primer paso elige el camino")
	_check(hr.estado_de("emp_1") == "cerrado" and String(hr.iniciar("emp_1")["razon"]) == "ruta_cerrado", "elegir un camino cierra los otros")
	_check(hr.estado_de("seg_1") == "disponible", "las ramas siguen abiertas")
	# Un paso a la vez: empezar una rama detiene el paso del camino con su avance.
	var cap0 := m.estado.ind("capital")
	hr.amanecer()
	_check(hr.avance("est_1") == 1 and is_equal_approx(m.estado.ind("capital"), cap0 - float(cfg["capital_semanal"])), "avanza una semana y cobra capital")
	_check(bool(hr.iniciar("seg_1")["ok"]) and hr.estado_de("est_1") == "detenido" and hr.avance("est_1") == 1, "otro paso detiene el anterior sin perder lo avanzado")
	_check(bool(hr.iniciar("est_1")["ok"]) and hr.avance("est_1") == 1 and hr.avance("seg_1") == 0, "se retoma donde quedó")
	# Sin capital se pausa sola y no cobra; con capital retoma.
	m.estado.indicadores["capital"] = float(cfg["capital_minimo"]) - 1.0
	cap0 = m.estado.ind("capital")
	hr.amanecer()
	_check(hr.sin_capital() and hr.avance("est_1") == 1 and m.estado.ind("capital") == cap0, "sin capital se pausa sola, sin cobrar")
	m.estado.indicadores["capital"] = 60.0
	hr.amanecer()
	_check(not hr.sin_capital() and hr.avance("est_1") == 2, "con capital retoma")
	# Terminar: efectos, reglas, cartas, titular y decisión.
	var e: Dictionary = m.estado.extra["ruta"]
	e["prog"]["est_1"] = int(e["dur"]["est_1"]) - 1
	var regen0 := m.mod.reglas.suma("riesgo_regen")
	hr.amanecer()
	_check(hr.estado_de("est_1") == "hecho" and hr.activo() == "", "el paso se termina")
	_check(is_equal_approx(m.mod.reglas.suma("riesgo_regen") - regen0, 0.15), "su regla entra en ReglasVigentes")
	var tit := hr.eventos_semana()
	_check(tit.size() == 1 and bool(tit[0]["menor"]) and String(tit[0]["titulo"]) == String(hr.paso("est_1")["titular"]), "su titular va como aviso menor")
	_check(hr.eventos_semana().is_empty(), "el titular sale una sola vez")
	var registro := false
	for a in m.estado.registro_acciones:
		registro = registro or (String(a["tipo"]) == "ruta" and String(a["detalle"].get("accion", "")) == "completa" and a["detalle"].has("cartas"))
	_check(registro, "queda registrado, con las cartas que pasaron al mazo")
	# Nivel 3: elegir uno cierra el otro.
	e["hechos"].append("est_2")
	_check(bool(hr.iniciar("est_3a")["ok"]) and hr.estado_de("est_3b") == "cerrado", "el nivel 3 cierra su par")
	_check(hr.estado_de("est_4") == "bloqueado", "el nivel 4 espera al 3")
	# Último paso con condición: pide una empresa creada.
	e["hechos"].append("est_3a")
	e["hechos"].append("est_4")
	e["act"] = ""
	m.mod.reglas.invalidar()
	var f := hr.faltan("est_5")
	_check(f.size() == 1 and String(f[0]["tipo"]) == "pide" and String(f[0]["campo"]) == "empresas", "el último paso dice qué condición falta")
	_check(String(hr.iniciar("est_5")["razon"]) == "ruta_falta_condicion", "sin la condición no se empieza")
	# Decisión la semana siguiente: la del último paso de una rama (sin condición).
	for id in ["seg_1", "seg_2", "seg_3"]:
		e["hechos"].append(id)
	_check(bool(hr.iniciar("seg_4")["ok"]), "se empieza el último paso de una rama")
	e["prog"]["seg_4"] = int(e["dur"]["seg_4"]) - 1
	var sem := m.eventos.semana_abs()
	hr.amanecer()
	var hay := false
	for p in m.estado.pendientes:
		hay = hay or (String(p.get("evento", "")) == "evt_hr_tranquilos" and int(p["semana"]) == sem + 1)
	_check(hay, "la decisión de la rama queda para la semana siguiente")
	# Adelantado: con la caja sobre 70, «Pagar a tiempo» parte por la mitad.
	var m2 := _motor(datos, 12)
	var h2: HojaDeRuta = m2.mod.ruta
	h2.iniciar("emp_1")
	(m2.estado.extra["ruta"]["hechos"] as Array).append("emp_1")
	m2.estado.extra["ruta"]["act"] = ""
	m2.estado.indicadores["fiscal"] = 75.0
	_check(h2.adelantado("emp_2") and bool(h2.iniciar("emp_2")["ok"]), "con la caja alta el paso va adelantado")
	_check(h2.avance("emp_2") == floori(float(h2.total_semanas("emp_2")) * float(cfg["adelantado_factor"])), "parte por la mitad (%d de %d)" % [h2.avance("emp_2"), h2.total_semanas("emp_2")])
	# Cambio de camino: una sola vez, con costo, espera y sin las reglas del camino viejo.
	var vel0 := m2.mod.reglas.suma("velocidad_obras")
	_check(vel0 > 0.0, "el paso hecho del camino da su regla")
	var cap1 := m2.estado.ind("capital")
	var coh1 := m2.estado.ind("cohesion")
	_check(String(h2.cambiar("emprende")["razon"]) == "ruta_mismo_camino", "no se cambia al mismo camino")
	_check(bool(h2.cambiar("acuerdo")["ok"]) and h2.camino() == "acuerdo", "se cambia de camino")
	_check(is_equal_approx(m2.estado.ind("capital"), cap1 + float(cfg["cambio_de_camino"]["capital"])) and m2.estado.ind("cohesion") < coh1, "cambiar cuesta capital y cohesión")
	_check(is_equal_approx(m2.mod.reglas.suma("velocidad_obras"), 0.0) and h2.estado_de("emp_1") == "perdido", "las reglas del camino viejo se van")
	_check(h2.activo() == "" and h2.espera() == int(cfg["cambio_de_camino"]["semanas_espera"]), "el paso del camino viejo se detiene y hay semanas de espera")
	_check(String(h2.cambiar("estado")["razon"]) == "ruta_sin_cambios", "el cambio es una sola vez")
	_check(bool(h2.iniciar("acu_1")["ok"]), "se empieza el nuevo camino")
	for _i in range(int(cfg["cambio_de_camino"]["semanas_espera"])):
		h2.amanecer()
	_check(h2.avance("acu_1") == 0 and h2.espera() == 0, "durante la espera no se avanza")
	h2.amanecer()
	_check(h2.avance("acu_1") == 1, "después de la espera se avanza")
	# Afinidad: partido cercano, pasos más cortos; lejano, cohesión por paso.
	m2.estado.partido["eje_eco"] = -0.6
	m2.estado.partido["eje_inst"] = 0.1
	_check(h2.afinidad("estado") == "cerca" and h2.duracion("est_1") < int(h2.paso("est_1")["semanas"]), "un partido cercano hace pasos más cortos")
	_check(h2.afinidad("emprende") == "lejos", "y el camino opuesto le queda lejos")
	# Épocas: apagada.
	var m3 := _motor(datos, 13)
	m3.estado.partido["escenario"] = {"id": Epoca.PREFIJO + "prueba", "titulo": "x"}
	_check(not m3.mod.ruta.hay() and String(m3.mod.ruta.iniciar("est_1")["razon"]) == "ruta_no_en_epoca", "en una época histórica no hay hoja de ruta")
	# Campaña: no se juega.
	var m4 := _motor(datos, 14)
	m4.estado.etapa = "campana"
	_check(String(m4.mod.ruta.iniciar("est_1")["razon"]) == "ruta_solo_gobierno", "en campaña no se juega")


func _huella_y_ciclo(datos: Dictionary) -> void:
	var m := _motor(datos, 21)
	var hr: HojaDeRuta = m.mod.ruta
	hr.iniciar("acu_1")
	var e: Dictionary = m.estado.extra["ruta"]
	for id in ["acu_1", "acu_2", "acu_3a", "acu_4"]:
		e["hechos"].append(id)
	e["act"] = ""
	e["prog"].clear()
	m.estado.indicadores["cohesion"] = 80.0
	for _i in range(9):  # «Lo que queda cuando te vas» pide 8 leyes del periodo: se simulan en el registro
		m.estado.registrar_accion("votacion", {"aprobada": true, "carta_id": "cur_politica_mesa_oposicion_%d" % _i})
	var f := hr.faltan("acu_5")
	if not f.is_empty():  # el registro de leyes del periodo puede pedir más campos: se fuerza el paso para probar la huella
		e["act"] = "acu_5"
		e["dur"]["acu_5"] = 1
		e["prog"]["acu_5"] = 0
	else:
		hr.iniciar("acu_5")
		e["prog"]["acu_5"] = int(e["dur"]["acu_5"]) - 1
	m.mod.reglas.invalidar()
	var apoyo_gob := m.mod.reglas.suma("apoyo_congreso")
	hr.amanecer()
	_check(hr.estado_de("acu_5") == "hecho" and (e["huellas"] as Dictionary).has("acuerdo"), "el último paso deja su huella")
	_check(hr.huellas().is_empty(), "la huella no vale en el mismo gobierno (ya están las reglas completas)")
	_check(m.mod.reglas.suma("apoyo_congreso") > apoyo_gob, "las reglas del último paso entran")
	# El acta del legado anota el camino y si lo completaste (la pantalla final lo dice).
	var et := m.estado.etapa
	m.estado.etapa = "fin_mandato"
	var acta := ActaLegado.armar(m)
	m.estado.etapa = et
	_check(acta.get("ruta", {}) == {"camino": "acuerdo", "pasos": 5, "completo": true}, "el acta del legado anota el camino completo: %s" % str(acta.get("ruta")))
	var lineas := TarjetaLegado.lineas_acta(acta, m)
	_check(lineas.any(func(l: String) -> bool: return l.contains("Gran acuerdo") and l.contains("completa")), "la pantalla final dice qué camino y si se completó")
	_check(TarjetaLegado.herencia(m, String(acta["tramo"]), acta).any(func(l: String) -> bool: return l.contains("Gran acuerdo")), "y que su huella sigue")
	# Gobierno siguiente: las reglas se van, la huella queda.
	m.estado.ciclo += 2
	_check(hr.hechos().is_empty() and hr.huellas() == ["acuerdo"], "en el gobierno siguiente el árbol se reinicia y queda la huella")
	var huella_apoyo := float(hr.paso("acu_5")["huella"]["apoyo_congreso"])
	_check(is_equal_approx(m.mod.reglas.suma("apoyo_congreso"), huella_apoyo), "solo la huella sigue (%.3f)" % m.mod.reglas.suma("apoyo_congreso"))
	# Terminar el mismo camino otra vez no suma la huella dos veces.
	m.estado.turno_actual = int(datos["leyes"]["hoja_de_ruta"]["semana_apertura"])
	hr.iniciar("acu_1")
	var e2: Dictionary = m.estado.extra["ruta"]
	_check(e2 != e and (e2["huellas"] as Dictionary).has("acuerdo"), "el árbol nuevo conserva las huellas")
	for id in ["acu_1", "acu_2", "acu_3b", "acu_4"]:
		e2["hechos"].append(id)
	e2["act"] = "acu_5"
	e2["dur"]["acu_5"] = 1
	e2["prog"]["acu_5"] = 0
	hr.amanecer()
	m.estado.ciclo += 2
	_check(hr.huellas() == ["acuerdo"] and is_equal_approx(m.mod.reglas.suma("apoyo_congreso"), huella_apoyo), "la huella no se suma dos veces")


func _gobierno_real(datos: Dictionary, semilla: int) -> MotorTurno:
	var resp: Array[Dictionary] = []
	for pr in datos["ideologia"]["preguntas"]:
		resp.append(pr["opciones"][1])
	var rng := RandomNumberGenerator.new()
	for sd in range(semilla, semilla + 20):
		rng.seed = sd
		var m := Partida.crear(datos, sd, GeneradorPartido.construir_partido("Ruta", "RUT", "metropolitana", resp, datos["ideologia"]))
		Bots.jugar_previa(m)
		for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(m, "codicioso", rng)
			m.terminar_turno()
		if Bots.elegir(m, datos, "codicioso", rng) and m.estado.etapa == "gobierno":
			return m
	return null


func _replay(datos: Dictionary) -> void:
	var m := _gobierno_real(datos, 8100)
	_check(m != null, "un bot llega al gobierno")
	if m == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var hr: HojaDeRuta = m.mod.ruta
	while m.estado.etapa == "gobierno" and not hr.abierta():
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	_check(bool(hr.iniciar("reg_1")["ok"]), "se empieza un camino en una partida real")
	var hubo_titular := false
	var hubo_decision := false
	for s in range(200):
		if m.estado.etapa != "gobierno":
			break
		if hr.activo() == "":
			for id in hr.pasos_de("regiones") + hr.pasos_de("vida"):
				if hr.estado_de(String(id)) == "disponible" and bool(hr.iniciar(String(id))["ok"]):
					break
		if s == 20:
			hr.pausar()
		if s == 22:
			hr.iniciar("vid_1")
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
		for ev in m.ultimos_eventos:
			hubo_titular = hubo_titular or String(ev.get("id", "")).begins_with("ruta_")
			hubo_decision = hubo_decision or String(ev.get("id", "")).begins_with("evt_hr_")
	_check(hubo_titular, "el titular de un paso terminado llega a la cinta de la semana")
	_check(hr.hechos().size() >= 3, "se terminan pasos en una partida real (%d)" % hr.hechos().size())
	_check(hubo_decision, "la decisión de un paso terminado llega como evento con opciones")
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(datos))))
	var rep := Partida.reproducir(datos, g)
	_check(rep != null and rep.estado.calcular_huella() == m.estado.calcular_huella(), "el replay con hoja de ruta es idéntico")
	_check(rep != null and rep.mod.ruta.hechos() == hr.hechos() and rep.mod.ruta.activo() == hr.activo(), "el replay recupera la hoja de ruta")
	print("test_hoja_de_ruta: %d pasos hechos, decisión vista: %s" % [hr.hechos().size(), str(hubo_decision)])


func _sin_elegir(datos: Dictionary) -> void:
	## Sin elegir, la partida es la misma que sin la hoja de ruta en los datos: los bots no la tocan y no cambia nada.
	var sin := datos.duplicate()
	sin["leyes"] = (datos["leyes"] as Dictionary).duplicate()
	(sin["leyes"] as Dictionary).erase("hoja_de_ruta")
	sin["eventos"] = (datos["eventos"] as Array).filter(func(e: Dictionary) -> bool: return not String(e["id"]).begins_with("evt_hr_"))
	for sd in [41, 42]:
		var a := Bots.partida_completa(datos, sd, "codicioso")
		var b := Bots.partida_completa(sin, sd, "codicioso")
		_check(a.estado.indicadores == b.estado.indicadores and a.estado.registro_acciones.size() == b.estado.registro_acciones.size() \
			and a.estado.etapa == b.estado.etapa, "semilla %d: sin elegir, el mismo resultado que sin la hoja de ruta" % sd)
		_check(not a.estado.extra.has("ruta"), "los bots no crean la hoja de ruta")
		_check((a.estado.extra.get("actas_legado", []) as Array).all(func(x: Dictionary) -> bool: return not x.has("ruta")), "sin elegir, el acta del legado no cambia")
