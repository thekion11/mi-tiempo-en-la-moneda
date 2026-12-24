extends SceneTree
## §R8 (revisión ronda 8): cada reforma institucional vigente cambia una regla que la simulación lee (no solo la pantalla). Para cada
## reforma se activa su regla y se mide la parte de la simulación que la lee: apoyo y ruido del Congreso, el Tribunal Constitucional,
## los nombramientos judiciales, las balas, el veto, los movimientos internos, el riesgo de las cartas, la delegación, las obras y los
## efectos semanales. También: los nodos de habilidad y las tecnologías que abren opciones usan el mismo agregador.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO REGLAS R8: ", msg)


func _vigente(m: MotorTurno, ids: Array) -> void:
	var v := {}
	for id in ids:
		v[id] = 1
	m.estado.extra["inst"] = {"vigentes": v, "rechazadas": {}, "ultima": -1000}


func _frac_recurso(m: MotorTurno, tipo: String) -> float:
	var n := 0
	for _i in range(400):
		if bool(m.legal.resolver_tc(tipo)["recurso"]):
			n += 1
	return float(n) / 400.0


func _p_exito(m: MotorTurno) -> float:
	## prob_exito que usa el TC ante un requerimiento contra una ley orgánica (la primera tirada con requerimiento).
	for _i in range(200):
		var r := m.legal.resolver_tc("ley_organica_constitucional")
		if bool(r.get("requerimiento", false)):
			return float(r["prob_exito"])
	return -1.0


func _semanal(m: MotorTurno, ind: String) -> float:
	## Cambio del indicador en un paso semanal de las reglas (misma semana, mismo estado salvo la regla).
	var a := m.estado.ind(ind)
	m.mod.reglas.amanecer()
	return m.estado.ind(ind) - a


func _sondeo(m: MotorTurno, clave: String) -> bool:
	## ¿La simulación lee esta regla? Compara la lectura con la regla puesta y sin ella (sin_fn quita la regla).
	var e := m.estado
	var guardado: Dictionary = e.extra.get("inst", {}).duplicate(true)
	var sin := func() -> void: e.extra["inst"] = {"vigentes": {}, "rechazadas": {}, "ultima": -1000}
	var con := func() -> void: e.extra["inst"] = guardado.duplicate(true)
	match clave:
		"apoyo_congreso":
			sin.call()
			var a := m.legal.apoyo_base(e)
			con.call()
			return m.legal.apoyo_base(e) > a
		"ruido_votos":
			sin.call()
			var r0 := int(m.legal._bases(e)["ruido"])
			con.call()
			return int(m.legal._bases(e)["ruido"]) < r0
		"balas_vedadas":
			con.call()
			return String(m.balas._verificar(m.balas.definicion("bala_urgencia"), -1, false).get("razon", "")) == "bala_vedada"
		"peso_mociones_gasto":
			var cuenta := func() -> int:
				var n := 0
				for ini in range(3, 603, 6):
					n += 1 if bool(m.mod.veto.mocion_de(ini).get("gasto", false)) else 0
				return n
			sin.call()
			var g0: int = cuenta.call()
			con.call()
			return int(cuenta.call()) > g0
		"tc_sin_control":
			sin.call()
			var f0 := _frac_recurso(m, "ley_organica_constitucional")
			con.call()
			return f0 > 0.99 and _frac_recurso(m, "ley_organica_constitucional") < 0.8
		"tc_exito":
			sin.call()
			var p0 := _p_exito(m)
			con.call()
			return _p_exito(m) > p0
		"bono_jefaturas_judiciales":
			con.call()
			return Jefaturas.bono_reglas(m, Jefaturas.cargo(m, "ministro_suprema")) > 0 and Jefaturas.bono_reglas(m, Jefaturas.cargo(m, "contralor")) == 0
		"internos_extra":
			sin.call()
			m.movimientos.amanecer()
			var i0 := e.internos_actual
			con.call()
			m.movimientos.amanecer()
			return e.internos_actual > i0
		"riesgo_cartas":
			con.call()
			return m.mod.reglas.factor("riesgo_cartas") < 1.0
		"fallo_delegacion":
			var mid := String(e.gabinete[0]) if not e.gabinete.is_empty() else ""
			if mid == "":
				return false
			var carta: Dictionary = m.catalogo_cartas[0]
			sin.call()
			var f0 := m.gabinete.prob_fallo(carta, mid)
			con.call()
			return m.gabinete.prob_fallo(carta, mid) < f0
		"velocidad_obras":
			sin.call()
			var v0 := float(m.obras.bono.call().get("velocidad", 0.0))
			con.call()
			return float(m.obras.bono.call().get("velocidad", 0.0)) > v0
		"velocidad_obras_regionales":
			sin.call()
			var c0 := float(m.obras.coop.call().get("biobio", 0.0))
			con.call()
			return float(m.obras.coop.call().get("biobio", 0.0)) > c0 and float(m.obras.coop.call().get("metropolitana", 0.0)) == float(m.obras.coop.call().get("metropolitana", 0.0))
		"fiscal_semanal":
			con.call()
			e.indicadores["fiscal"] = 50.0
			return _semanal(m, "fiscal") < 0.0
		"riesgo_regen":
			con.call()
			e.indicadores["riesgo_ejecucion"] = 50.0
			return _semanal(m, "riesgo_ejecucion") < 0.0
		"aprobacion_semanal", "aprobacion_regiones", "aprobacion_regiones_bajas", "desgaste_aprobacion":
			con.call()
			return _semanal(m, "aprobacion") > 0.0
		"economia_semanal":
			con.call()
			var d0 := m.economia.valor("desempleo")
			m.mod.reglas.amanecer()
			return m.economia.valor("desempleo") < d0
	if clave.begins_with("riesgo_bala"):
		var def := m.balas.definicion(clave.trim_prefix("riesgo_"))
		e.indicadores["aprobacion"] = 50.0  # lejos de los topes del riesgo
		e.indicadores["cohesion"] = 50.0
		e.indicadores["capital"] = 50.0
		sin.call()
		var r0 := m.balas.riesgo_estimado(def)
		con.call()
		return not is_equal_approx(m.balas.riesgo_estimado(def), r0)
	return false


func _init() -> void:
	var datos := Datos.cargar_todo()
	var reformas: Array = datos["leyes"]["instituciones"]["reformas"]
	_check(reformas.size() >= 20, "hay al menos 20 reformas")
	var m := AyudaV2.gobierno(datos, 31, [])
	var e := m.estado
	e.indicadores["aprobacion"] = 45.0
	# 1) Cada reforma deja al menos una regla y cada regla la lee la simulación.
	for r in reformas:
		var reglas: Dictionary = r.get("reglas", {})
		_check(not reglas.is_empty() and String(r.get("regla_texto", "")) != "", "la reforma %s tiene regla y texto" % r["id"])
		for clave in reglas:
			_vigente(m, [r["id"]])
			_check(_sondeo(m, String(clave)), "la reforma %s cambia la regla %s en la simulación" % [r["id"], clave])
	_vigente(m, [])
	# 2) Sin reformas, el paso semanal de las reglas no toca nada.
	var h0 := e.calcular_huella()
	m.mod.reglas.amanecer()
	_check(e.calcular_huella() == h0, "sin reglas vigentes el paso semanal no cambia el estado")
	# 3) Habilidades y tecnologías usan el mismo agregador: un nodo que abre una acción y una tecnología con economía semanal.
	e.extra["habilidad"] = {"nodos": ["ges_1", "ges_2", "ges_3", "ges_4"], "hitos": {}}
	_check(int(m.mod.reglas.suma("movimientos_extra")) == 1 and int(m.mod.reglas.suma("internos_extra")) == 1, "los nodos de Gestión abren un movimiento y un movimiento interno")
	e.extra["habilidad"] = {"nodos": [], "hitos": {}}
	e.pa_actual = 0
	m.movimientos.fijar_movimientos()
	var sin_nodo := e.pa_actual
	e.extra["habilidad"] = {"nodos": ["ges_1", "ges_2", "ges_3", "ges_4"], "hitos": {}}
	e.pa_actual = 0
	m.movimientos.fijar_movimientos()
	_check(e.pa_actual == sin_nodo + 1, "con «Gestión por resultados» la semana trae un movimiento más (%d vs %d)" % [e.pa_actual, sin_nodo])
	e.extra["habilidad"] = {"nodos": [], "hitos": {}}
	e.extra["tec"] = {"activos": {}, "completas": ["hidrogeno_verde"]}
	var x0 := m.economia.valor("exportaciones")
	m.mod.reglas.amanecer()
	_check(m.economia.valor("exportaciones") > x0, "el hidrógeno verde empuja las exportaciones cada semana")
	e.extra["tec"] = {"activos": {}, "completas": []}
	# 4) Puntos de habilidad dentro del primer mandato: uno por semestre.
	e.turno_actual = 53
	_check(m.mod.habilidad.puntos_semestres() == 2, "en la semana 53 ya hay 2 puntos por semestres (%d)" % m.mod.habilidad.puntos_semestres())
	print("FALLOS: %d" % _fallos)
	LiberarMotor.liberar(m)
	quit(1 if _fallos > 0 else 0)
