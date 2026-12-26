extends SceneTree
## §R12 (revisión 23-dic-2026, «mecánicas y balance»): deuda que cuesta (tramo alto del riesgo país, crisis de deuda con secuela y con
## caja baja), delegación sin anular, metas con costo de capital, habilidades que se excluyen, costo oculto en la sala de crisis,
## caída en el TC que cuesta aprobación, renuncia tras posponer consultas seguidas e interruptor
## de rendimiento de los logros (apagado y encendido; §R14 lo deja encendido por decisión del dueño).

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _accion(m: MotorTurno, tipo: String) -> int:
	var n := 0
	for a in m.estado.registro_acciones:
		if String(a["tipo"]) == tipo:
			n += 1
	return n


func _init() -> void:
	var datos := Datos.cargar_todo()
	var leyes: Dictionary = datos["leyes"]
	# 1. Riesgo país: desde el tramo alto cada punto cuesta además su aprobación.
	var m := AyudaV2.gobierno(datos, 31)
	var e := m.estado
	var rp: Dictionary = leyes["fondo_estabilizacion"]["deuda"]["riesgo_pais"]
	_check(float(rp["tramo_alto"]["desde"]) == 65.0, "el tramo alto del riesgo país parte en 65 % del PIB")
	m.economia.ajustar({"deuda": 72.0 - m.economia.valor("deuda")})
	var a0 := e.ind("aprobacion")
	m.mod.fondo._riesgo_pais(m, leyes["fondo_estabilizacion"]["deuda"])
	var sobre := m.economia.valor("deuda") - float(rp["umbral"])
	var alto := m.economia.valor("deuda") - float(rp["tramo_alto"]["desde"])
	var esperado := minf(sobre * float(rp["aprobacion_por_punto"]) + alto * float(rp["tramo_alto"]["aprobacion_por_punto"]), float(rp["tope_aprobacion"]))
	_check(absf((a0 - e.ind("aprobacion")) - esperado) < 0.05, "a %.0f %% del PIB el riesgo país resta %.2f (restó %.2f)" % [m.economia.valor("deuda"), esperado, a0 - e.ind("aprobacion")])
	# 2. Crisis de deuda: con la deuda alta basta la caja baja (no vacía) y deja una secuela de varias semanas.
	var cd: Dictionary = leyes["exigencia"]["fiscal"]["crisis_deuda"]
	e.indicadores["fiscal"] = float(cd["umbral_caja"]) - 1.0
	for _i in range(int(leyes["exigencia"]["fiscal"]["semanas_caja_vacia"]) + 2):
		e.indicadores["fiscal"] = float(cd["umbral_caja"]) - 1.0
		m.mod.fondo._st()["monto"] = 0.0  # sin FEES que rescate la caja
		m.economia.ajustar({"deuda": 72.0 - m.economia.valor("deuda")})
		m.terminar_turno()
	_check(_accion(m, "crisis_deuda") == 1, "la caja baja con deuda alta trae la crisis de deuda (%d)" % _accion(m, "crisis_deuda"))
	var eco: Array = e.extra.get("exig", {}).get("eco", [])
	_check(eco.size() == (cd["eco"] as Array).size(), "la crisis de deuda deja su secuela semanal")
	if not eco.is_empty():
		_check(int(eco[0][2]) - e.turno_actual >= int(cd["eco"][0]["semanas"]) - 2, "la secuela dura unas %d semanas" % int(cd["eco"][0]["semanas"]))
	LiberarMotor.liberar(m)
	# 3. Delegación: tope 2, el fallo nunca anula la carta y rinde a escala 0,6.
	var d: Dictionary = leyes["delegacion"]
	_check(int(d["max_por_turno"]) == 4 and float(d["prob_anula_si_falla"]) == 0.0 and float(d["escala_si_falla"]) == 0.6, "delegación: 4 por semana (§R14 vuelve a §FB), sin anular, escala 0,6")
	m = AyudaV2.gobierno(datos, 32)
	e = m.estado
	var afin := 0.0
	for mid in e.gabinete:
		for i in range(e.mano.size()):
			if m.catalogo_ministros[mid]["categoria_afin"] == e.mano[i]["categoria"]:
				afin = m.prob_fallo_delegacion(i, String(mid))
	_check(afin == 0.0 or (afin >= 0.05 and afin <= 0.25), "un ministro de su área falla entre 5 y 25 %% de las veces (%.2f)" % afin)
	for _k in range(40):
		e.indicadores["capital"] = 60.0
		e.delegadas_turno = 0
		if not e.mano.is_empty():
			m.delegar_carta(0, String(e.gabinete[0]))
		m.terminar_turno()
	_check(_accion(m, "delegacion_anulada") == 0, "ninguna carta delegada se anula")
	LiberarMotor.liberar(m)
	# 4. Metas: cuestan capital (1 desde R25), tope anual 5, efectos dobles en los datos.
	m = AyudaV2.gobierno(datos, 33)
	e = m.estado
	_check(m.movimientos.tope_anual() == 5 and m.movimientos.costo_capital_meta() == 1.0, "metas: 5 por año y 1 de capital cada una (R25)")
	var disp := m.movimientos.metas_disponibles()
	if not disp.is_empty():
		e.internos_actual = 9
		e.indicadores["capital"] = 1.0
		_check(String(m.buscar_meta(String(disp[0]["id"])).get("razon", "")) == "meta_sin_capital", "sin capital la meta no se cumple")
		e.indicadores["capital"] = 50.0
		var c0 := e.ind("capital")
		var r := m.buscar_meta(String(disp[0]["id"]))
		_check(bool(r["ok"]), "con capital la meta se cumple")
		var gana := 0.0
		for ef in disp[0]["efectos"]:
			if String(ef["ind"]) == "capital":
				gana += float(ef["delta"])
		_check(absf(e.ind("capital") - (c0 - m.movimientos.costo_capital_meta() + gana)) < 0.6, "la meta cobra su capital (%.1f → %.1f)" % [c0, e.ind("capital")])
	# 5. Habilidades: el nivel avanzado de una rama cierra el de su rival.
	var hab := m.mod.habilidad
	hab._asegurar()["nodos"] = ["neg_1", "neg_2", "neg_3", "com_1", "com_2"]
	_check(String(hab.verificar("com_3").get("razon", "")) == "hab_excluida", "con Operador político, el nivel avanzado de Comunicación queda cerrado")
	hab._asegurar()["nodos"] = ["com_1", "com_2"]
	_check(String(hab.verificar("com_3").get("razon", "")) != "hab_excluida", "sin especializarse, Comunicación avanzada sigue abierta")
	hab._asegurar()["nodos"] = []
	# 6. Caída en el TC: capital y aprobación.
	var ap1 := e.ind("aprobacion")
	var cap1 := e.ind("capital")
	m.mod.sistemas.cae_tc()
	_check(absf(ap1 - e.ind("aprobacion") - float(leyes["tc"]["aprobacion_si_cae"])) < 0.05 or e.ind("aprobacion") <= 0.5, "una ley que cae en el TC cuesta aprobación")
	_check(cap1 - e.ind("capital") > 0.0, "una ley que cae en el TC cuesta capital")
	LiberarMotor.liberar(m)
	# 8. Consultas: la tercera pospuesta seguida hace renunciar al ministro.
	m = AyudaV2.gobierno(datos, 34)
	e = m.estado
	var renuncias := 0
	for _k in range(int(leyes["consultas_ministros"]["cada_semanas"]) * 4):
		e.indicadores["aprobacion"] = maxf(e.ind("aprobacion"), 50.0)
		m.terminar_turno()
		if e.etapa != "gobierno":
			break
	renuncias = _accion(m, "renuncia")
	_check(renuncias >= 1, "dejar vencer tres consultas seguidas hace renunciar a un ministro (%d)" % renuncias)
	LiberarMotor.liberar(m)
	# 9. Sala de crisis: la opción tentadora deja un costo oculto que empieza más tarde.
	var tent := 0
	for t in leyes["sala_crisis"]["tipos"].values():
		for et in t["etapas"]:
			for o in et["opciones"]:
				if o.has("oculto"):
					tent += 1
					_check(int(o.get("calidad", 0)) < 0 and float(o["oculto"]["delta"]) < 0.0, "la opción con costo oculto es de mala calidad")
	_check(tent >= 4, "hay opciones tentadoras con costo oculto (%d)" % tent)
	m = AyudaV2.gobierno(datos, 35)
	e = m.estado
	var f := m.mod.sala.forzar("terremoto")
	_check(bool(f.get("ok", true)), "se puede abrir una crisis de prueba")
	m.mod.sala.decidir(0)
	var idx := -1
	var ops: Array = m.mod.sala.tipo("terremoto")["etapas"][1]["opciones"]
	for i in range(ops.size()):
		if (ops[i] as Dictionary).has("oculto"):
			idx = i
	if idx >= 0:
		m.mod.sala.decidir(idx)
		var hay := false
		for x in m.mod.sala._st()["eco"]:
			if (x as Array).size() >= 4 and int(x[3]) > m.eventos.semana_abs():
				hay = true
		_check(hay, "el costo oculto queda pendiente y empieza semanas después")
	LiberarMotor.liberar(m)
	# 10. Interruptor de los logros: apagado no cambia nada; encendido, el bono baja con el tiempo (§R14: el dueño lo encendió).
	m = AyudaV2.gobierno(datos, 36)
	e = m.estado
	var apagado: Dictionary = leyes["logros"].duplicate(true)
	apagado["rendimiento"] = {"semanas_completo": 0, "factor_despues": 1.0, "incluye_promesas": false, "tope_semanal": 0.0}
	m.catalogo_leyes["logros"] = apagado
	m.mod.logros._cfg_c = apagado
	e.extra["logros"] = {"primer_anio": 1, "primera_obra": 1}
	var b0 := m.mod.logros.bono_semanal()
	_check(absf(b0 - 2.0 * float(leyes["logros"]["bono_por_logro"])) < 0.001, "apagado: cada logro suma su bono completo")
	var copia: Dictionary = leyes["logros"].duplicate(true)
	copia["rendimiento"] = {"semanas_completo": 26, "factor_despues": 0.25, "incluye_promesas": false, "tope_semanal": 0.0}
	m.catalogo_leyes["logros"] = copia
	m.mod.logros._cfg_c = copia
	e.extra["logros"] = {"primer_anio": m.eventos.semana_abs() - 100, "primera_obra": m.eventos.semana_abs()}
	var b1 := m.mod.logros.bono_semanal()
	_check(absf(b1 - 1.25 * float(leyes["logros"]["bono_por_logro"])) < 0.001, "encendido: un logro viejo rinde un cuarto (%.2f)" % b1)
	_check(m.mod.logros.bono_semanal() == b1, "la caché del rendimiento da la misma suma la misma semana")
	e.turno_actual += 26  # el logro nuevo también cruza semanas_completo: la caché no debe dar la suma vieja (§R12-R14 rendimiento)
	var b2 := m.mod.logros.bono_semanal()
	_check(absf(b2 - 0.5 * float(leyes["logros"]["bono_por_logro"])) < 0.001, "al pasar el plazo los dos logros rinden un cuarto (%.2f)" % b2)
	LiberarMotor.liberar(m)
	if _fallos == 0:
		print("MECANICAS R12 OK")
	quit(0 if _fallos == 0 else 1)
