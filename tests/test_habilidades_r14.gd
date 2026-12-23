extends SceneTree
## §R14 (revisión 23-dic-2026; dueño: «el arbol de habiliades y del tecnologia merecen mas profunidad, poder hacer qe el persoanje pueda ser
## maxiado si lo hacen bien y se esfuezan mucho haciendo que tengan bonos sobre humanos» y «los logros tendran tope pero las habiliades del
## perosanje tendra una oculta para sacar el tope»): tope de los logros encendido, habilidad oculta que se revela con esfuerzo y quita el tope,
## poderes (acciones nuevas) con recarga y reglas temporales que se reproducen igual al cargar, Prócer que rompe la especialización y deja pasar
## el tope de los efectos, sinergias, semestres brillantes, gancho de puntos externos, tecnologías de frontera que piden un nodo de habilidad,
## maximizar que no cabe en un mandato, y delegación (4) y visitas (cada 3 semanas) como pidió el dueño.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _logros(m: MotorTurno, n: int, semana: int) -> void:
	var ids := {}
	var cat: Array = m.catalogo_leyes["logros"]["catalogo"]
	for i in range(n):
		if String(cat[i]["id"]) != String(m.catalogo_leyes["logros"]["id_promesas"]):
			ids[String(cat[i]["id"])] = semana + i
	m.estado.extra["logros"] = ids


func _init() -> void:
	var datos := Datos.cargar_todo()
	var leyes: Dictionary = datos["leyes"]
	var ph: Dictionary = leyes["puntos_habilidad"]
	# 1. Tope de los logros encendido: con muchos logros cada uno suma menos que el anterior.
	var rd: Dictionary = leyes["logros"]["rendimiento"]
	_check(int(rd.get("semanas_completo", 0)) > 0 or float(rd.get("factor_por_logro", 1.0)) < 1.0 or float(rd.get("tope_semanal", 0.0)) > 0.0, "los logros tienen tope (decisión del dueño, 23-dic)")
	var m := AyudaV2.gobierno(datos, 1401)
	var e := m.estado
	_logros(m, 9, m.eventos.semana_abs() - 150)
	var bpl := float(leyes["logros"]["bono_por_logro"])
	var con_tope := m.mod.logros.bono_semanal()
	_check(con_tope < 8.0 * bpl - 0.5, "con 8 logros el bono queda bajo su suma completa (%.2f < %.2f)" % [con_tope, 8.0 * bpl])
	# 2. La habilidad oculta: «???», no se compra, y se revela solo con todas sus señales a la vez.
	var oc: Dictionary = ph["oculta"]
	var id_oc := String(oc["id"])
	var nodo_oc: Dictionary = {}
	for n in m.mod.habilidad.arbol():
		if String(n["id"]) == id_oc:
			nodo_oc = n
	_check(bool(nodo_oc.get("oculto", false)) and String(nodo_oc["nombre"]) == String(oc["nombre_oculto"]), "la habilidad oculta se ve como «???»")
	_check(String(m.mod.habilidad.verificar(id_oc).get("razon", "")) == "hab_oculta", "la habilidad oculta no se compra sin revelarse")
	_check(int(m.mod.maestria.senales()["total"]) == (oc["condiciones"] as Array).size(), "las señales cuentan todas las condiciones")
	e.extra["habilidad"] = {"nodos": ["ges_1", "ges_2", "ges_3", "ges_4", "neg_1", "neg_2", "neg_3", "neg_4", "hac_1", "com_1"], "hitos": {}}
	e.carrera.append({"ciclo": 0, "resultado": "fin_mandato", "puntaje": 2400, "aprobacion": 66.0, "turnos": 208})
	e.extra["habilidad"]["brillo"] = {str(e.ciclo): [1, 2, 3]}
	e.indicadores["aprobacion"] = 50.0
	m.mod.maestria.amanecer()
	_check(not m.mod.maestria.revelada(), "con la aprobación baja no se revela (faltan señales: %d de %d)" % [int(m.mod.maestria.senales()["cumplidas"]), int(m.mod.maestria.senales()["total"])])
	e.indicadores["aprobacion"] = 66.0
	m.mod.maestria.amanecer()
	_check(m.mod.maestria.revelada(), "con todas las señales a la vez se revela")
	var avisos := m.mod.maestria.eventos_semana()
	_check(avisos.size() == 1 and String(avisos[0]["titulo"]) == String(oc["titulo_aviso"]), "se anuncia con un aviso")
	_check(e.registro_acciones.any(func(a: Dictionary) -> bool: return String(a["tipo"]) == "habilidad" and String(a["detalle"].get("accion", "")) == "revelada"), "queda en el registro")
	e.indicadores["aprobacion"] = 30.0
	m.mod.maestria.amanecer()
	_check(m.mod.maestria.revelada() and m.mod.maestria.eventos_semana().is_empty(), "revelada es para siempre y no se anuncia dos veces")
	var visto := m.mod.habilidad.arbol().filter(func(n: Dictionary) -> bool: return String(n["id"]) == id_oc)[0] as Dictionary
	_check(String(visto["nombre"]) == String(ph["nodos"][id_oc]["nombre"]) and not bool(visto["oculto"]), "revelada, muestra su nombre")
	m.mod.habilidad.fijar_externos("prueba", 40)
	_check(bool(m.mod.habilidad.comprar(id_oc)["ok"]), "revelada y con puntos se compra")
	_logros(m, 9, m.eventos.semana_abs() - 150)
	var sin_tope := m.mod.logros.bono_semanal()
	_check(absf(sin_tope - 8.0 * bpl) < 0.001, "la habilidad oculta quita el tope de los logros (%.2f = %.2f)" % [sin_tope, 8.0 * bpl])
	m.catalogo_leyes["logros"]["modo"] = "unico"  # integración: con el modo «unico» de R1 la habilidad oculta también quita el tope (vuelve el bono semanal)
	_check(not m.mod.logros.unico() and m.mod.logros.bono_semanal() > 0.0, "en modo «unico» la habilidad oculta devuelve el bono semanal")
	m.catalogo_leyes["logros"]["modo"] = "semanal"
	LiberarMotor.liberar(m)
	# 3. Poderes: acción nueva con efectos grandes, recarga y reglas temporales.
	m = AyudaV2.gobierno(datos, 1402)
	e = m.estado
	e.extra["habilidad"] = {"nodos": ["ges_1", "ges_2", "ges_3", "ges_4", "ges_5", "neg_1", "neg_2", "neg_3", "neg_4", "neg_5"], "hitos": {}}
	var ids_poder: Array = m.mod.maestria.poderes().map(func(p: Dictionary) -> String: return String(p["id"]))
	_check(ids_poder.has("ges_5") and ids_poder.has("neg_5"), "los nodos de maestría dan poderes (%s)" % [ids_poder])
	e.indicadores["riesgo_ejecucion"] = 40.0
	var pa0 := e.pa_actual
	_check(bool(m.mod.maestria.usar_poder("ges_5")["ok"]), "Golpe de timón se usa")
	var gp: Dictionary = ph["nodos"]["ges_5"]["poder"]
	_check(e.pa_actual == pa0 + int(gp["movimientos"]) - int(gp["costo_movimientos"]), "Golpe de timón da movimientos al momento")
	_check(e.ind("riesgo_ejecucion") < 40.0 - 5.0, "y baja mucho el riesgo de ejecución")
	_check(String(m.mod.maestria.verificar_poder("ges_5").get("razon", "")) == "hab_poder_recargando", "después queda en recarga")
	var ap0 := m.mod.reglas.suma("apoyo_congreso")
	e.pa_actual = 10
	_check(bool(m.mod.maestria.usar_poder("neg_5")["ok"]), "Gran acuerdo nacional se usa")
	var temp := float(ph["nodos"]["neg_5"]["poder"]["temporal"]["reglas"]["apoyo_congreso"])
	_check(absf(m.mod.reglas.suma("apoyo_congreso") - ap0 - temp) < 0.001, "su regla temporal sube el apoyo en el Congreso")
	for _i in range(int(ph["nodos"]["neg_5"]["poder"]["temporal"]["semanas"]) + 1):
		m.terminar_turno()
		if e.etapa != "gobierno":
			break
	_check(absf(m.mod.reglas.suma("apoyo_congreso") - ap0) < 0.001, "pasadas sus semanas la regla temporal se apaga")
	_check(String(m.mod.maestria.verificar_poder("com_5").get("razon", "")) == "hab_poder_invalido", "un poder de un nodo que no tienes no se usa")
	LiberarMotor.liberar(m)
	# 4. Prócer: rompe la especialización y deja pasar el tope de los efectos; pide dos ramas hasta el nivel 4.
	m = AyudaV2.gobierno(datos, 1403)
	e = m.estado
	e.extra["habilidad"] = {"nodos": ["neg_1", "neg_2", "neg_3", "com_1", "com_2"], "hitos": {}}
	_check(String(m.mod.habilidad.verificar("com_3").get("razon", "")) == "hab_excluida", "sin Prócer sigue la especialización")
	e.extra["habilidad"]["nodos"] = ["neg_1", "neg_2", "neg_3", "neg_4", "pj_curtido", "pj_estadista", "pj_carisma"]
	_check(String(m.mod.habilidad.verificar("pj_procer").get("razon", "")) in ["hab_sin_carrera", "hab_sin_experiencia"], "Prócer pide dos ramas hasta el nivel 4 (y experiencia)")
	_check(not m.mod.maestria.cumple(ph["nodos"]["pj_procer"]["req_cond"][0]), "con una sola rama al nivel 4 no cumple")
	e.extra["habilidad"]["nodos"] = ["neg_1", "neg_2", "neg_3", "neg_4", "ges_1", "ges_2", "ges_3", "ges_4", "pj_curtido", "pj_estadista", "pj_carisma", "pj_procer", "com_1", "com_2"]
	_check(m.mod.maestria.cumple(ph["nodos"]["pj_procer"]["req_cond"][0]), "con dos ramas al nivel 4 cumple")
	_check(String(m.mod.habilidad.verificar("com_3").get("razon", "")) != "hab_excluida", "con Prócer el nivel avanzado rival se abre")
	e.extra["habilidad"]["nodos"] += ["com_3", "com_5", "com_4"]
	_check(m.mod.habilidad.mod("aprobacion_desgaste") < -float(ph["tope_mod_indicador"]) - 0.05, "con Prócer el desgaste puede bajar más allá del tope (%.2f)" % m.mod.habilidad.mod("aprobacion_desgaste"))
	# 5. Sinergias: piden el nivel 3 de dos ramas.
	e.extra["habilidad"]["nodos"] = ["neg_1", "neg_2", "neg_3", "ges_1", "ges_2"]
	_check(String(m.mod.habilidad.verificar("sin_neg_ges").get("razon", "")) == "hab_sin_requisito", "la sinergia pide el nivel 3 de las dos ramas")
	e.extra["habilidad"]["nodos"] += ["ges_3"]
	m.mod.habilidad.fijar_externos("prueba", 60)
	_check(bool(m.mod.habilidad.verificar("sin_neg_ges")["ok"]), "con ambas ramas al nivel 3 la sinergia se abre")
	# 6. Semestre brillante: cerrar un semestre con buena aprobación da un punto más (una vez).
	e.extra["habilidad"] = {"nodos": [], "hitos": {}}
	var h0 := m.mod.habilidad.hitos_actuales()
	e.turno_actual = int(ph["semanas_semestre"])
	e.indicadores["aprobacion"] = float(ph["semestre_brillante"]["umbral_aprobacion"]) + 5.0
	m.mod.habilidad.amanecer()
	m.mod.habilidad.amanecer()
	_check(m.mod.habilidad.brillo_actual() == 1, "el semestre brillante se anota una vez")
	_check(m.mod.habilidad.hitos_actuales() >= h0 + int(ph["semestre_brillante"]["por_semestre"]), "y da su punto")
	# 7. Gancho para el modo carrera: puntos externos que se fijan (idempotente).
	var g0 := m.mod.habilidad.puntos_ganados()
	m.mod.habilidad.fijar_externos("carrera", 3)
	m.mod.habilidad.fijar_externos("carrera", 3)
	_check(m.mod.habilidad.puntos_ganados() == g0 + 3, "fijar_externos suma una vez")
	LiberarMotor.liberar(m)
	# 8. Tecnologías de frontera: piden un nodo de habilidad; el Laboratorio da el tercer programa.
	m = AyudaV2.gobierno(datos, 1404)
	e = m.estado
	var ast: Dictionary = m.mod.tecnologias.definicion("astronomia_datos")
	e.extra["tec"] = {"activos": {}, "completas": Array(ast["requisitos"])}
	_check(m.mod.tecnologias.estado_de("astronomia_datos") == "bloqueada", "sin el Laboratorio nacional la frontera está bloqueada")
	_check(m.mod.tecnologias.faltan("astronomia_datos").has(String(ph["nodos"]["ges_laboratorio"]["nombre"])), "la ficha dice que falta el Laboratorio")
	e.extra["habilidad"] = {"nodos": ["ges_1", "ges_2", "ges_ciencia", "ges_laboratorio"], "hitos": {}}
	_check(m.mod.tecnologias.estado_de("astronomia_datos") == "disponible", "con el Laboratorio se abre")
	_check(m.mod.tecnologias.cupos() == 3, "Ciencia y Laboratorio dan tres programas a la vez (%d)" % m.mod.tecnologias.cupos())
	_check(m.mod.tecnologias.abre("ia_publica").size() >= 2, "la ficha dice qué abre cada tecnología")
	_check((leyes["tecnologias"]["catalogo"] as Array).size() >= 34, "el árbol de tecnologías creció (%d)" % (leyes["tecnologias"]["catalogo"] as Array).size())
	LiberarMotor.liberar(m)
	# 9. Maximizar no cabe en un mandato: el árbol cuesta más del doble de lo que da el mejor mandato.
	var total := 0
	for id in ph["nodos"]:
		total += int(ph["nodos"][id]["costo"])
	var mejor_mandato := int(ph["tope_semestres_mandato"]) * int(ph["por_semestre"]) + int(ph["tope_hitos_mandato"]) * int(ph["por_hito"]) \
			+ int(ph["semestre_brillante"]["tope_mandato"]) * int(ph["semestre_brillante"]["por_semestre"]) + floori(float(ph["por_tramo"]["recordado"]) * float(ph["mult_puntos"]["dificil"]))
	_check(total > 3 * mejor_mandato, "maximizar cuesta más de tres mandatos excelentes (%d puntos frente a %d por mandato)" % [total, mejor_mandato])
	# 10. Decisiones del dueño que la ronda 12 había contrariado.
	_check(int(leyes["delegacion"]["max_por_turno"]) == 4, "delegación: 4 por semana (§FB)")
	_check(int(leyes["mundo"]["visita"]["semanas_entre_visitas"]) <= 4 and float(leyes["mundo"]["visita"]["rendimiento_repetida"]) < 1.0, "visitas cada 3-4 semanas con rendimiento decreciente por país (§DF)")
	# 11. Reproducción: comprar y usar poderes queda en el guardado y se reproduce igual.
	var d2: Dictionary = datos.duplicate(true)
	for id in ["ges_1", "ges_2", "ges_3", "ges_4", "ges_5", "com_1", "com_2", "com_3", "com_4", "com_5"]:
		d2["leyes"]["puntos_habilidad"]["nodos"][id]["costo"] = 0
	var resp: Array[Dictionary] = []
	for p in d2["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var rng := RandomNumberGenerator.new()
	rng.seed = 1405
	m = Partida.crear(d2, 1405, GeneradorPartido.construir_partido("R", "RRR", "metropolitana", resp, d2["ideologia"]))
	for _t in range(8):
		Bots.jugar_turno(m, "experto", rng)
		m.terminar_turno()
	if Bots.elegir(m, d2, "experto", rng):
		for id in ["ges_1", "ges_2", "ges_3", "ges_4", "ges_5", "com_1", "com_2", "com_3", "com_4", "com_5"]:
			m.mod.habilidad.comprar(id)
		_check(bool(m.mod.maestria.usar_poder("com_5")["ok"]) and bool(m.mod.maestria.usar_poder("ges_5")["ok"]), "los poderes se usan en una partida real")
		for _t in range(4):
			Bots.jugar_turno(m, "experto", rng)
			m.terminar_turno()
		var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(d2))))
		_check(Partida.reproducir(d2, g).estado.calcular_huella() == m.estado.calcular_huella(), "el guardado con poderes se reproduce con la misma huella")
	else:
		print("aviso: la semilla 1405 no ganó la elección; se omite la reproducción")
	print("test_habilidades_r14: ", "OK" if _fallos == 0 else "FALLO")
	quit(0 if _fallos == 0 else 1)
