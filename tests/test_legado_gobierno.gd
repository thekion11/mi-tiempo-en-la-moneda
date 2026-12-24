extends SceneTree
## §R14b: el tramo del último gobierno cerrado sube el ancla de aprobación de todo el gobierno siguiente (data/leyes.json › legado_gobierno);
## el primer gobierno no cambia, un gobierno caído no ayuda y una derrota electoral no borra el gobierno anterior.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	var datos := Datos.cargar_todo()
	var leyes: Dictionary = datos["leyes"]
	var apt: Dictionary = leyes["legado_gobierno"]["ancla_por_tramo"]
	var m := AyudaV2.gobierno(datos, 1499)
	var e := m.estado
	_check(LegadoGobierno.bono_ancla(e, leyes) == 0.0, "primer gobierno: sin bono")
	e.carrera.append({"ciclo": 1, "resultado": "fin_mandato", "puntaje": 2400})
	_check(LegadoGobierno.tramo_anterior(e, leyes) == "recordado" and is_equal_approx(LegadoGobierno.bono_ancla(e, leyes), float(apt["recordado"])), "tras un gobierno recordado suma lo de su tramo")
	_check(float(apt["recordado"]) >= float(apt["correcto"]) and float(apt["correcto"]) >= float(apt["sin_huella"]) and float(apt["sin_huella"]) >= float(apt["caido"]), "mejor tramo, más ayuda")
	_check(float(apt["recordado"]) > 0.0, "un gobierno recordado ayuda al siguiente")
	e.carrera.append({"ciclo": 2, "resultado": "derrota_electoral", "puntaje": 0})
	_check(LegadoGobierno.tramo_anterior(e, leyes) == "recordado", "una derrota electoral no borra el último gobierno")
	e.carrera.append({"ciclo": 3, "resultado": "crisis", "puntaje": 900})
	_check(LegadoGobierno.tramo_anterior(e, leyes) == "caido" and LegadoGobierno.bono_ancla(e, leyes) == float(apt["caido"]), "cuenta el último gobierno: caído")
	_check(float(apt["caido"]) <= 0.0001, "un gobierno caído no ayuda")
	# En la semana: dos gobiernos iguales, uno con un gobierno recordado detrás, se separan por el bono del ancla.
	var a := AyudaV2.gobierno(datos, 1500)
	var b := AyudaV2.gobierno(datos, 1500)
	b.estado.carrera.append({"ciclo": 0, "resultado": "fin_mandato", "puntaje": 2400})
	var a0 := a.estado.ind("aprobacion")
	var b0 := b.estado.ind("aprobacion")
	a.ejecutar_amanecer()
	b.ejecutar_amanecer()
	var dif := (b.estado.ind("aprobacion") - b0) - (a.estado.ind("aprobacion") - a0)
	var esperado := float(apt["recordado"]) * float(leyes["dinamica"]["reversion_semanal"])
	_check(dif > 0.0 and absf(dif - esperado) < 0.05, "el legado sube la aprobación de la semana (%.3f, esperado ~%.3f)" % [dif, esperado])
	# Deuda heredada: el riesgo país perdona la fracción del tramo anterior de la deuda heredada sobre el umbral; el primer gobierno no.
	var dh: Dictionary = leyes["legado_gobierno"]["deuda_heredada_por_tramo"]
	var umbral := float(leyes["fondo_estabilizacion"]["deuda"]["riesgo_pais"]["umbral"])
	var c := AyudaV2.gobierno(datos, 1501)
	c.economia.ajustar({"deuda": 80.0 - c.economia.valor("deuda")})
	LegadoGobierno.al_asumir(c)
	_check(not c.estado.extra.has("deuda_heredada") and LegadoGobierno.holgura_deuda(c, umbral) == 0.0, "primer gobierno: la deuda heredada no se perdona")
	c.estado.carrera.append({"ciclo": 0, "resultado": "fin_mandato", "puntaje": 1700})
	LegadoGobierno.al_asumir(c)
	var hd := float(c.estado.extra.get("deuda_heredada", 0.0))
	_check(absf(hd - c.economia.valor("deuda")) < 0.001, "al asumir queda anotada la deuda heredada (%.1f)" % hd)
	_check(absf(LegadoGobierno.holgura_deuda(c, umbral) - float(dh["correcto"]) * (hd - umbral)) < 0.001, "tras un gobierno correcto se perdona su fracción de la deuda heredada sobre el umbral")
	_check(float(dh["recordado"]) >= float(dh["correcto"]) and float(dh["correcto"]) >= float(dh["sin_huella"]) and float(dh["sin_huella"]) >= float(dh["caido"]), "mejor tramo, más deuda perdonada")
	var d := AyudaV2.gobierno(datos, 1501)  # el mismo gobierno con la misma deuda, sin gobierno anterior: paga el riesgo país completo
	d.economia.ajustar({"deuda": c.economia.valor("deuda") - d.economia.valor("deuda")})
	var dc: Dictionary = leyes["fondo_estabilizacion"]["deuda"]
	var pc := c.estado.ind("aprobacion")
	var pd := d.estado.ind("aprobacion")
	c.mod.fondo._riesgo_pais(c, dc)
	d.mod.fondo._riesgo_pais(d, dc)
	_check(pd - d.estado.ind("aprobacion") > pc - c.estado.ind("aprobacion"), "con deuda heredada el riesgo país resta menos aprobación (%.2f contra %.2f)" % [pc - c.estado.ind("aprobacion"), pd - d.estado.ind("aprobacion")])
	LiberarMotor.liberar(c)
	LiberarMotor.liberar(d)
	LiberarMotor.liberar(m)
	LiberarMotor.liberar(a)
	LiberarMotor.liberar(b)
	if _fallos == 0:
		print("PRUEBA DEL LEGADO DEL GOBIERNO ANTERIOR SUPERADA")
	quit(1 if _fallos > 0 else 0)
