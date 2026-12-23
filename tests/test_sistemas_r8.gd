extends SceneTree
## §R8 (revisión ronda 8): veto con 25-40 mociones distintas, veto parcial y aditivo y consecuencias con los socios; metas internas que
## compiten (tope por año y pares excluyentes); preparación ante el TC (informe y negociación) con replay; combinaciones y castigos de
## cartas; balas que resuelven un problema (urgencia que suma votos, veto blindado, estado de excepción que corta ecos, blindaje ante el TC).

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO SISTEMAS R8: ", msg)


func _gobierno(datos: Dictionary) -> MotorTurno:
	var resp: Array[Dictionary] = []
	for pr in datos["ideologia"]["preguntas"]:
		resp.append(pr["opciones"][1])
	var rng := RandomNumberGenerator.new()
	for sd in range(5550, 5570):
		rng.seed = sd
		var m := Partida.crear(datos, sd, GeneradorPartido.construir_partido("Sis", "SIS", "metropolitana", resp, datos["ideologia"]))
		for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(m, "codicioso", rng)
			m.terminar_turno()
		if Bots.elegir(m, datos, "codicioso", rng) and m.estado.etapa == "gobierno":
			return m
		LiberarMotor.liberar(m)
	return null


func _hasta_mocion(m: MotorTurno) -> void:
	var g := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	while m.mod.veto.pendiente().is_empty() and g < 12 and m.estado.etapa == "gobierno":
		Bots.jugar_turno(m, "completo", rng)  # que el gobierno siga en pie mientras pasan las semanas
		m.terminar_turno()
		g += 1


func _init() -> void:
	var datos := Datos.cargar_todo()
	var cfg: Dictionary = datos["leyes"]["veto"]
	# 1) Catálogo del veto: 25 a 40 mociones distintas, cada una con versión parcial y aditiva y autor.
	var ids := {}
	var efectos := {}
	for mo in cfg["mociones"]:
		ids[String(mo["id"])] = true
		efectos[JSON.stringify(mo["efectos"])] = true
		_check(["coalicion", "oposicion", "transversal"].has(String(mo["autor"])), "%s tiene autor" % mo["id"])
		_check(not (mo["parcial"]["efectos"] as Array).is_empty() and not (mo["aditivo"]["efectos"] as Array).is_empty(), "%s tiene veto parcial y aditivo" % mo["id"])
	_check(ids.size() >= 25 and ids.size() <= 40 and ids.size() == (cfg["mociones"] as Array).size(), "25 a 40 mociones con ids únicos (%d)" % ids.size())
	_check(efectos.size() == ids.size(), "cada moción tiene efectos distintos")
	var m := _gobierno(datos)
	_check(m != null, "un bot llega al gobierno")
	if m == null:
		quit(1)
		return
	var e := m.estado
	var mv: MotorVeto = m.mod.veto
	var s := m.mod.sistemas
	# 1b) Replay: decisiones tomadas sin tocar el estado a mano (veto parcial y preparación ante el TC) se reproducen igual.
	_hasta_mocion(m)
	var hechas := 0
	if bool(mv.verificar("parcial")["ok"]):
		hechas += 1 if bool(mv.decidir("parcial")["ok"]) else 0
	if bool(s.verificar_tc("informe")["ok"]):
		hechas += 1 if bool(s.preparar_tc("informe")["ok"]) else 0
	_check(hechas >= 1, "se pudo tomar al menos una decisión para el replay")
	var g: Dictionary = JSON.parse_string(JSON.stringify(e.exportar_guardado(Datos.huella(datos))))
	var rep := Partida.reproducir(datos, g)
	_check(rep != null and rep.estado.calcular_huella() == e.calcular_huella(), "el replay con veto parcial y preparación ante el TC es idéntico")
	if rep != null:
		LiberarMotor.liberar(rep)
	m.terminar_turno()
	# 2) Veto parcial: cuesta menos capital que el total y promulga la versión recortada o la completa.
	_hasta_mocion(m)
	e.indicadores["capital"] = 40.0
	var kv := mv.costo("vetar", mv.pendiente()["mocion"])
	var kp := mv.costo("parcial", mv.pendiente()["mocion"])
	_check(float(kp["capital"]) < float(kv["capital"]), "el veto parcial cuesta menos capital que el total")
	var r := mv.decidir("parcial")
	_check(bool(r["ok"]) and ["parcial", "parcial_insistida"].has(String(r["resultado"])), "veto parcial resuelto (%s)" % r.get("resultado", r))
	# 3) Veto aditivo: cuesta un movimiento y termina aprobado, insistido o caído.
	_hasta_mocion(m)
	e.indicadores["capital"] = 40.0
	e.pa_actual = 5
	var pa := e.pa_actual
	r = mv.decidir("aditivo")
	_check(bool(r["ok"]) and ["aditiva", "aditiva_insistida", "aditiva_cae"].has(String(r["resultado"])) and e.pa_actual == pa - int(cfg["aditivo_movimientos"]), "veto aditivo resuelto (%s)" % r.get("resultado", r))
	# 4) Socios: vetar una moción de tu coalición baja la cohesión; promulgarla la sube.
	var mo_coal: Dictionary = {}
	for mo in cfg["mociones"]:
		if String(mo["autor"]) == "coalicion":
			mo_coal = mo
			break
	e.indicadores["cohesion"] = 50.0
	mv._socios(mo_coal, true, 1.0)
	var coh_veto := e.ind("cohesion")
	e.indicadores["cohesion"] = 50.0
	mv._socios(mo_coal, false, 1.0)
	_check(coh_veto < 50.0 and e.ind("cohesion") > 50.0, "vetar a tu coalición cuesta cohesión y promulgar su moción la sube")
	# 5) Metas que compiten: cumplir una cierra su rival; tope de metas por año.
	var mm := m.movimientos
	var par: Dictionary = datos["leyes"]["sistemas_r8"]["metas"]["excluyentes"][0]
	e.metas_cumplidas[String(par["a"])] = e.turno_actual
	_check(["meta_excluida", "sector_sin_ministro"].has(mm._motivo_meta(mm.metas[String(par["b"])])), "la meta rival queda cerrada (%s)" % mm._motivo_meta(mm.metas[String(par["b"])]))
	_check(mm.excluida_por(String(par["b"])) == String(par["a"]), "excluida_por nombra a la rival")
	for i in range(mm.tope_anual()):
		e.metas_cumplidas["x%d" % i] = e.turno_actual
	var hay_disp := false
	for meta in mm.metas_disponibles():
		hay_disp = true
	_check(not hay_disp and mm.metas_este_anio() >= mm.tope_anual(), "con el tope del año no hay más metas disponibles")
	for i in range(mm.tope_anual()):
		e.metas_cumplidas.erase("x%d" % i)
	# 6) Preparación ante el TC: el informe sube la probabilidad de éxito; negociar baja la de requerimiento; no se repite.
	e.extra["r8"] = {"inf": -1, "neg": -1, "bli": -1, "cmb": {}, "vis": -1}
	e.pa_actual = 5
	e.indicadores["capital"] = 30.0
	e.indicadores["fiscal"] = 30.0
	var ex0 := s.regla_legal("tc_exito")
	var rc0 := s.regla_legal("tc_recurso")
	_check(bool(s.preparar_tc("informe")["ok"]) and s.regla_legal("tc_exito") > ex0, "el informe en derecho mejora el fallo del TC")
	_check(String(s.preparar_tc("informe").get("razon", "")) == "tc_prep_vigente", "el informe no se repite mientras está vigente")
	_check(bool(s.preparar_tc("negociar")["ok"]) and s.regla_legal("tc_recurso") < rc0, "negociar baja la probabilidad de requerimiento")
	# 7) Combinaciones: dos categorías que se refuerzan jugadas la misma semana dan su efecto al amanecer siguiente (una vez por espera).
	var co: Dictionary = datos["leyes"]["sistemas_r8"]["combos"]["lista"][4]  # gasto eficiente: hacienda + estado, fiscal
	var c_a := ""
	var c_b := ""
	for c in m.catalogo_cartas:
		if c_a == "" and String(c["categoria"]) == String(co["categorias"][0]):
			c_a = String(c["id"])
		if c_b == "" and String(c["categoria"]) == String(co["categorias"][1]):
			c_b = String(c["id"])
	e.turno_actual += 1
	e.registro_acciones.append({"turno": e.turno_actual - 1, "dia": e.dia_actual, "etapa": "gobierno", "tipo": "carta", "detalle": {"id": c_a}})
	e.registro_acciones.append({"turno": e.turno_actual - 1, "dia": e.dia_actual, "etapa": "gobierno", "tipo": "carta", "detalle": {"id": c_b}})
	e.indicadores["fiscal"] = 30.0
	s._cartas_semana()
	_check(e.ind("fiscal") > 30.0 and String(e.registro_acciones.back()["tipo"]) == "combo", "la combinación hacienda + estado suma caja")
	e.indicadores["fiscal"] = 30.0
	s._cartas_semana()
	_check(is_equal_approx(e.ind("fiscal"), 30.0), "la misma combinación espera antes de repetirse")
	# 8) Castigo de una carta dilema: el grupo reacciona (cohesión de la coalición).
	var dil: Dictionary = m._cartas_por_id.get("dil_recorte_ministerios", {})
	_check(not dil.is_empty() and dil.has("castigo"), "la carta dilema está en el catálogo")
	e.indicadores["cohesion"] = 50.0
	s._castigo(dil["castigo"])
	_check(e.ind("cohesion") < 50.0, "el castigo de la carta dilema baja la cohesión")
	# 9) Balas: el estado de excepción corta los ecos negativos de una crisis.
	e.extra["sala"] = {"c": e.ciclo, "n": 1, "ult": 0, "act": {}, "eco": [["aprobacion", -0.3, 9999], ["capital", 0.2, 9999]], "bal": {}, "hist": []}
	_check(s.frenar_crisis() == 1 and (e.extra["sala"]["eco"] as Array).size() == 1, "el estado de excepción corta el eco negativo y deja el positivo")
	# 10) Blindaje ante el TC (bala de nombramiento) dura el mandato.
	var ex1 := s.regla_legal("tc_exito")
	s.blindar_tc()
	_check(s.regla_legal("tc_exito") > ex1, "el nombramiento blinda ante el TC")
	print("FALLOS: %d" % _fallos)
	LiberarMotor.liberar(m)
	quit(1 if _fallos > 0 else 0)
