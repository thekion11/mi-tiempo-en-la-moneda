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
	m.mod.fondo._st()["monto"] = fees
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
	# 3) la regla de ahorro deja la caja cerca de su umbral: ningún logro puede pedir una caja muy por encima
	var umbral := float(leyes["exigencia"]["fiscal"]["ahorro"]["umbral"])
	for l in LogrosCarrera.catalogo(leyes):
		var req: Dictionary = l["requisitos"]
		_check(float(req.get("fiscal_min", 0.0)) <= umbral + 15.0, "%s no pide una caja que la regla de ahorro no deja alcanzar (%s)" % [l["id"], req.get("fiscal_min")])
	# 4) «Caja de acero» pide dejar más ahorro del que trae un gobierno al empezar
	var ini := AyudaV2.gobierno(datos, 52)
	var al_empezar := ini.estado.ind("fiscal") + float(ini.mod.fondo._st()["monto"])
	var acero := 0.0
	for l in LogrosCarrera.catalogo(leyes):
		if String(l["id"]) == "caja_de_acero":
			acero = float((l["requisitos"] as Dictionary).get("ahorro_min", 0.0))
	_check(acero > al_empezar, "«Caja de acero» (%.0f) pide más que el ahorro con que se empieza (%.1f)" % [acero, al_empezar])
	print("test_logros_ahorro: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)
