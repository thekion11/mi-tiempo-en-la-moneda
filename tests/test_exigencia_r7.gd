extends SceneTree
## §R7 (revisión 22-dic-2026, «decisiones con costo real»): Congreso que cobra la falta de mayoría, recorte obligado y crisis de deuda con la
## caja vacía, regla de ahorro que llena el FEES, choques económicos por gobierno, reglas de la dificultad, crisis seguras, tope del bono de
## movimientos, fallo de delegación que daña al ministro, Ley de Presupuestos que puede caer y aviso previo del legado. Y que el replay
## reproduce todo igual.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _gobierno(datos: Dictionary, semilla: int, dificultad: String = "normal") -> MotorTurno:
	for sd in range(semilla, semilla + 20):
		var rng := RandomNumberGenerator.new()
		rng.seed = sd
		var resp: Array[Dictionary] = []
		for pr in datos["ideologia"]["preguntas"]:
			resp.append(pr["opciones"][1])
		var partido := GeneradorPartido.construir_partido("Exige", "EXI", "metropolitana", resp, datos["ideologia"])
		partido["dificultad"] = dificultad
		var m := Partida.crear(datos, sd, partido)
		Bots.jugar_previa(m)
		for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(m, "codicioso", rng)
			m.terminar_turno()
		if Bots.elegir(m, datos, "codicioso", rng) and m.estado.etapa == "gobierno":
			return m
		LiberarMotor.liberar(m)
	return null


func _accion(m: MotorTurno, tipo: String) -> int:
	var n := 0
	for a in m.estado.registro_acciones:
		if String(a["tipo"]) == tipo:
			n += 1
	return n


func _init() -> void:
	var datos := Datos.cargar_todo()
	var leyes: Dictionary = datos["leyes"]
	var m := _gobierno(datos, 700)
	_check(m != null, "se llega al gobierno")
	if m == null:
		quit(1)
		return
	var e := m.estado
	# 7. Tope del bono de movimientos por aprobación.
	for id in e.aprobacion_regional.keys():
		e.aprobacion_regional[id] = 95.0
	m.regiones.recalcular(e)
	_check(m.movimientos.bono_aprobacion() == int(leyes["bono_movimientos"]["tope"]), "con 95 de aprobación el bono queda en su tope (%d)" % m.movimientos.bono_aprobacion())
	# 1. Congreso: sin aliados y en minoría el resto apoya menos.
	var est: Dictionary = leyes["congreso"]["estructura"]
	e.coalicion.clear()
	var sin := m.legal.apoyo_base(e)
	e.coalicion["prueba"] = {}
	var con := m.legal.apoyo_base(e)
	e.coalicion.erase("prueba")
	_check(con >= 1.0 or (con > sin and absf(con - sin - float(est["penal_sin_coalicion"])) < 0.0001), "gobernar sin aliados resta apoyo (%.3f vs %.3f)" % [sin, con])
	_check(is_equal_approx(m.legal._apoyo_camara(e, 20, 50, 0.5), 0.5 * float(est["factor_minoria"])), "en minoría en una cámara el apoyo se multiplica por factor_minoria")
	_check(is_equal_approx(m.legal._apoyo_camara(e, 30, 50, 0.5), 0.5), "con mayoría propia no cambia")
	var p_con := m.legal.prob_aprobacion(e, "ley_simple")
	leyes["congreso"].erase("estructura")
	var p_sin := m.legal.prob_aprobacion(e, "ley_simple")
	leyes["congreso"]["estructura"] = est
	_check(float(p_con["senado"]) <= float(p_sin["senado"]), "la falta de mayoría no sube la probabilidad en el Senado")
	# 5. Reglas por dificultad.
	var reg: Dictionary = leyes["dificultad"]["niveles"]["normal"]["reglas"]
	_check(int(m.mod.exigencia.regla("crisis_min", 1)) == int(reg["crisis_min"]) and float(m.mod.exigencia.regla("congreso_apoyo", 0.0)) == float(reg["congreso_apoyo"]), "normal lee sus reglas de los datos")
	_check(float(m.mod.exigencia.regla("crisis_prob_mult", 1.0)) == 1.0, "y no toca la frecuencia de las crisis")
	e.partido["escenario"] = {"id": Epoca.PREFIJO + "prieto_1831"}
	_check(int(m.mod.exigencia.regla("crisis_min", 1)) == 1 and int(m.mod.exigencia.regla("choques_extra", 0)) == 0, "un gobierno de época en normal sigue sin reglas: los choques son de hoy")
	e.partido["escenario"]["id"] = "otro"
	_check(int(m.mod.exigencia.regla("choques_extra", 0)) == int(reg["choques_extra"]), "un escenario de hoy, sí")
	e.partido.erase("escenario")
	e.partido["dificultad"] = "dificil"
	_check(int(m.mod.exigencia.regla("crisis_min", 1)) == 2 and float(m.mod.exigencia.regla("congreso_apoyo", 0.0)) < 0.0, "difícil cambia las reglas (crisis seguras y Congreso)")
	_check(m.legal.apoyo_base(e) < sin + 0.0001, "en difícil el Congreso apoya menos")
	e.partido["dificultad"] = "normal"
	# 2. Caja vacía: recorte obligado y, con deuda alta, crisis de deuda.
	var f: Dictionary = leyes["exigencia"]["fiscal"]
	var rec0 := _accion(m, "recorte_obligado")
	for _w in range(int(f["semanas_caja_vacia"])):
		e.indicadores["fiscal"] = 0.0
		m.mod.exigencia.amanecer()
	_check(_accion(m, "recorte_obligado") == rec0 + 1 and e.ind("fiscal") > 0.0, "tras %d semanas con la caja vacía llega un recorte obligado" % int(f["semanas_caja_vacia"]))
	var avisos := m.mod.exigencia.eventos_semana()
	_check(avisos.any(func(a: Dictionary) -> bool: return String(a["id"]).begins_with("exig_recorte_obligado")), "el recorte llega con aviso")
	m.economia.ajustar({"deuda": float(f["crisis_deuda"]["deuda_min"]) + 5.0 - m.economia.valor("deuda")})
	var deu0 := _accion(m, "crisis_deuda")
	var riesgo0 := m.economia.valor("riesgo")
	for _w in range(int(f["semanas_caja_vacia"])):
		e.indicadores["fiscal"] = 0.0
		m.mod.exigencia.amanecer()
	_check(_accion(m, "crisis_deuda") == deu0 + 1 and m.economia.valor("riesgo") > riesgo0, "con la deuda alta, la caja vacía termina en crisis de deuda")
	# Regla de ahorro: la caja sobre el umbral llena el FEES.
	var ah: Dictionary = f["ahorro"]
	e.extra["exig"]["eco"] = []  # §R12: sin la secuela de la crisis de deuda de arriba (también resta caja cada semana)
	e.indicadores["fiscal"] = float(ah["umbral"]) + 20.0
	var fees0 := m.mod.fondo.monto()
	m.mod.exigencia.amanecer()
	var traspaso := m.mod.fondo.monto() - fees0
	_check(traspaso > 0.0 and absf(e.ind("fiscal") - (float(ah["umbral"]) + 20.0 - traspaso)) < 0.0001, "la caja sobre el umbral se traspasa al FEES (%.2f)" % traspaso)
	_check(traspaso <= float(ah["tope_semana"]) + 0.0001, "con tope semanal")
	# 6. Choques: entre por_gobierno[0] y [1] (más la regla de la dificultad), dentro de sus semanas.
	var ch: Dictionary = leyes["exigencia"]["choques"]
	var lista: Array = e.extra["exig"]["choques"]
	_check(lista.size() >= int(ch["por_gobierno"][0]) and lista.size() <= int(ch["por_gobierno"][1]) + int(m.mod.exigencia.regla("choques_extra", 0)), "choques por gobierno en rango (%d)" % lista.size())
	for c in lista:
		_check(ch["lista"].has(String(c[0])) and int(c[1]) >= int(ch["primera_semana"]) and int(c[1]) <= int(ch["ultima_semana"]), "choque válido %s" % [c])
	# 4. Crisis seguras.
	var g: Dictionary = leyes["sala_crisis"]["garantia"]
	var turno0 := e.turno_actual
	e.turno_actual = int(g["desde_semana"])
	_check(m.mod.sala._garantizada(m, null), "a desde_semana, sin crisis en el gobierno, la crisis es segura")
	e.turno_actual = int(g["desde_semana"]) - 1
	_check(not m.mod.sala._garantizada(m, null), "antes de desde_semana no se fuerza")
	e.turno_actual = turno0
	_check((leyes["sala_crisis"]["orden"] as Array).size() >= 6, "hay más tipos de crisis")
	# 9. Delegación fallida daña la relación con el ministro.
	var mid := String(e.gabinete[0])
	var leal0 := m.mod.consultas.lealtad(m.gabinete.slot_de(mid))
	m.mod.consultas.golpe_delegacion(mid)
	_check(m.mod.consultas.lealtad(m.gabinete.slot_de(mid)) < leal0, "un fallo baja la lealtad del ministro")
	for _i in range(6):
		m.mod.consultas.golpe_delegacion(mid)
	_check(m.mod.consultas.recargo_delegacion(mid) > 0.0, "un ministro resentido falla más")
	# 2b. Ley de Presupuestos rechazada: no da el alza de aprobación del gasto expansivo.
	var apr0 := e.ind("aprobacion")
	var r := m.mod.ley_presupuestos.aplicar(2027, "expansivo", -1.0)
	_check(not bool(r["aprobada"]) and e.ind("aprobacion") < apr0, "rechazada, la Ley de Presupuestos expansiva resta aprobación en vez de sumar")
	# 3. Aviso del legado antes del cobro.
	var lg: Dictionary = leyes["legado"]["gradual"]
	e.promesas_campana.append({"carta_id": "p_r7", "titulo": "Promesa", "cumplida": false})
	e.turno_actual = int(leyes["legado"]["turnos_evaluacion"][0]) - int(lg["cuotas"]) - int(lg["aviso_semanas"]) + 1
	m.mod.exigencia.amanecer()
	_check(m.mod.exigencia.eventos_semana().any(func(a: Dictionary) -> bool: return String(a["id"]).begins_with("exig_legado")), "el legado avisa antes de cobrar")
	LiberarMotor.liberar(m)
	# Replay idéntico de un gobierno jugado por el bot (choques, recortes y crisis incluidos), en difícil.
	var d := _gobierno(datos, 730, "dificil")
	if d != null:
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		for _w in range(60):
			if d.estado.etapa != "gobierno":
				break
			Bots.jugar_turno(d, "experto", rng)
			d.terminar_turno()
		var gu: Dictionary = JSON.parse_string(JSON.stringify(d.estado.exportar_guardado(Datos.huella(datos))))
		var rep := Partida.reproducir(datos, gu)
		_check(rep.estado.calcular_huella() == d.estado.calcular_huella(), "replay idéntico con choques, recortes y crisis")
		LiberarMotor.liberar(rep)
		LiberarMotor.liberar(d)
	print("test_exigencia_r7: ", "OK" if _fallos == 0 else "%d fallos" % _fallos)
	quit(1 if _fallos > 0 else 0)
