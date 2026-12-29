extends SceneTree
## Logros de ahorro alcanzables (repaso 28-dic-2026): «Planilla impecable», «La cuadratura del círculo» y «Caja de acero» pedían caja fiscal
## sobre 70 u 85, y la regla de ahorro (leyes › exigencia › fiscal › ahorro) traspasa al FEES parte de la caja sobre 28: en 97 mandatos de
## bots la caja final no pasó de 33 y nadie los lograba. Ahora piden `ahorro` = caja más el saldo del FEES (Desenlaces.resumen).
## 1) resumen trae ahorro = caja + FEES. 2) Con caja baja y un FEES grande se logran; sin el FEES, no. 3) Ningún logro pide una caja que la
## regla de ahorro no deja alcanzar. 4) «Caja de acero» pide más de lo que trae un gobierno al empezar.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO AHORRO: ", msg)


func _fin(datos: Dictionary, caja: float, fees: float, aprob: float) -> MotorTurno:
	var m := AyudaV2.gobierno(datos, 52)
	var e := m.estado
	e.etapa = "fin_mandato"
	e.turno_actual = 209
	for id in e.aprobacion_regional.keys():
		e.aprobacion_regional[id] = aprob
	e.indicadores["aprobacion"] = aprob
	e.indicadores["fiscal"] = caja
	var st: Dictionary = (e.extra.get("fees", {}) as Dictionary).duplicate()
	st["monto"] = fees
	e.extra["fees"] = st
	e.registro_acciones.clear()
	e.resultado_final = {"motivo": "fin_mandato", "puntaje": 0}
	return m


func _init() -> void:
	var datos := Datos.cargar_todo()
	var leyes: Dictionary = datos["leyes"]
	var r := Desenlaces.resumen(_fin(datos, 30.0, 75.0, 65.0))
	_check(is_equal_approx(float(r.get("ahorro", -1.0)), 105.0), "resumen › ahorro = caja + FEES (%s)" % r.get("ahorro"))
	var con := LogrosCarrera.cumplidos(r, leyes)
	for id in ["planilla_impecable", "cuadratura_del_circulo", "caja_de_acero"]:
		_check(con.has(id), "con caja 30 y FEES 75 se logra %s (%s)" % [id, con])
	var sin := LogrosCarrera.cumplidos(Desenlaces.resumen(_fin(datos, 30.0, 0.0, 65.0)), leyes)
	for id in ["planilla_impecable", "cuadratura_del_circulo", "caja_de_acero"]:
		_check(not sin.has(id), "con caja 30 y el FEES vacío no se logra %s" % id)
	# 2b) partida corta o un periodo que no terminó el mandato: ni se logran ni cuentan como progreso (repaso 28-dic: en una partida corta bastaba no gastar)
	var corta := _fin(datos, 30.0, 75.0, 65.0)
	corta.estado.turno_actual = 53
	var rc := Desenlaces.resumen(corta)
	var con_c := LogrosCarrera.cumplidos(rc, leyes)
	for id in ["planilla_impecable", "cuadratura_del_circulo", "caja_de_acero"]:
		_check(not con_c.has(id), "en una partida corta (53 semanas) no se logra %s" % id)
	_check(not LogrosCarrera.mejores({}, rc, leyes).has("ahorro"), "una partida corta no cuenta como progreso de «Caja de acero»")
	var der := _fin(datos, 59.0, 0.0, 40.0)
	der.estado.etapa = "derrota_electoral"
	der.estado.resultado_final = {"motivo": "derrota_electoral", "puntaje": 0}
	_check(not LogrosCarrera.mejores({}, Desenlaces.resumen(der), leyes).has("ahorro"), "perder la elección no cuenta como progreso de «Caja de acero»")
	_check(float(LogrosCarrera.mejores({}, r, leyes).get("ahorro", 0.0)) == 105.0, "un mandato completo sí cuenta como progreso (105)")
	for l in LogrosCarrera.catalogo(leyes):
		if String(l["id"]) == "caja_de_acero":
			_check(LogrosCarrera.meta(l).get("campo", "") == "ahorro", "«Caja de acero» sigue mostrando su progreso de ahorro (%s)" % LogrosCarrera.meta(l))
	# 2c) el FEES pasa de un gobierno al siguiente: lo que dejó el anterior no cuenta (segundo repaso 28-dic: el segundo gobierno partía con ~135)
	var seg := _fin(datos, 30.0, 18.0, 65.0)
	var st2: Dictionary = seg.estado.extra["fees"]
	st2["monto"] = 88.0
	LegadoGobierno.al_asumir(seg)
	seg.estado.etapa = "fin_mandato"
	seg.estado.turno_actual = 209
	_check(is_equal_approx(float(seg.estado.extra.get("fees_heredado", 0.0)), 70.0), "al asumir se anota el FEES heredado sobre el inicial (%s)" % seg.estado.extra.get("fees_heredado"))
	var rs := Desenlaces.resumen(seg)
	_check(is_equal_approx(float(rs["ahorro"]), 48.0), "el ahorro de un segundo gobierno descuenta lo heredado (caja 30 + FEES 88 − 70 = 48; da %s)" % rs["ahorro"])
	_check(not LogrosCarrera.cumplidos(rs, leyes).has("caja_de_acero"), "heredar un FEES grande y no ahorrar no logra «Caja de acero»")
	st2["monto"] = 18.0
	LegadoGobierno.al_asumir(seg)
	_check(not seg.estado.extra.has("fees_heredado"), "sin FEES heredado sobre el inicial no queda la marca")
	# 3) la regla de ahorro deja la caja cerca de su umbral: ningún logro puede pedir una caja muy por encima
	var umbral := float(leyes["exigencia"]["fiscal"]["ahorro"]["umbral"])
	for l in LogrosCarrera.catalogo(leyes):
		var req: Dictionary = l["requisitos"]
		_check(float(req.get("fiscal_min", 0.0)) <= umbral + 15.0, "%s no pide una caja que la regla de ahorro no deja alcanzar (%s)" % [l["id"], req.get("fiscal_min")])
	# 4) «Caja de acero» pide dejar más ahorro del que trae un gobierno al empezar
	var ini := AyudaV2.gobierno(datos, 52)
	var al_empezar := ini.estado.ind("fiscal") + ini.mod.fondo.monto()
	var acero := 0.0
	for l in LogrosCarrera.catalogo(leyes):
		if String(l["id"]) == "caja_de_acero":
			acero = float((l["requisitos"] as Dictionary).get("ahorro_min", 0.0))
	_check(acero > al_empezar, "«Caja de acero» (%.0f) pide más que el ahorro con que se empieza (%.1f)" % [acero, al_empezar])
	print("test_logros_ahorro: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)
