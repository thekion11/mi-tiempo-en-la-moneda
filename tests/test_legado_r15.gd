extends SceneTree
## §R15 (dueño, 23-dic-2026: «legado debe ser mas importante» e idea «El Chile que dejaste»): sello del legado elegible al cerrar un
## gobierno (entrada «ext» del módulo legado, que el replay reproduce), acta del gobierno guardada al seguir la carrera (los datos que leerá
## «Expresidente»), y lo que hereda el gobierno siguiente: reglas del sello según el tramo, obras recordadas por región y la memoria de
## aliados y enemigos sus primeras semanas. Un gobierno caído no deja sello.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	var datos := Datos.cargar_todo()
	var leyes: Dictionary = datos["leyes"]
	var lg: Dictionary = leyes["legado_gobierno"]
	var m := AyudaV2.gobierno(datos, 1515)
	var e := m.estado
	_check(LegadoGobierno.ciclo_para_sello(m) == -1, "en gobierno no se elige sello")
	_check(not bool(LegadoGobierno.elegir_sello(m, "partido")["ok"]), "en gobierno elegir el sello se rechaza")
	# Cierra un gobierno recordado con dos obras terminadas en una región.
	var region := String(m.regiones.catalogo[0]["id"])
	e.extra["obras_base"] = e.obras_terminadas.size()
	e.obras_terminadas.append({"nombre": "Hospital A", "region": region})
	e.obras_terminadas.append({"nombre": "Liceo B", "region": region})
	e.etapa = "fin_mandato"
	e.resultado_final = {"puntaje": 2400}
	_check(LegadoGobierno.ciclo_para_sello(m) == e.ciclo, "al cerrar sin caer se elige el sello de este gobierno")
	_check(LegadoGobierno.sello_de(e, e.ciclo, leyes) == String(lg["sellos"]["defecto"]), "sin elegir vale el sello de defecto")
	_check(not bool(LegadoGobierno.elegir_sello(m, "no_existe")["ok"]), "un sello que no existe se rechaza")
	var n0 := e.entradas.size()
	_check(bool(LegadoGobierno.elegir_sello(m, "partido")["ok"]), "se elige el sello")
	_check(e.entradas.size() == n0 + 1 and String(e.entradas[-1]["modulo"]) == "legado", "elegir el sello queda en el guardado (entrada ext del módulo legado)")
	_check(LegadoGobierno.sello_de(e, e.ciclo, leyes) == "partido", "el sello elegido queda anotado")
	var acta := ActaLegado.armar(m)
	for k in ["ciclo", "resultado", "tramo", "puntaje", "sello", "obras", "obras_en_curso", "deuda_inicio", "deuda_fin", "leyes", "reformas", "aliados", "enemigos", "regiones"]:
		_check(acta.has(k), "el acta trae «%s»" % k)
	_check(String(acta["tramo"]) == "recordado" and (acta["obras"] as Array).size() == 2 and String(acta["sello"]) == "partido", "el acta tiene el tramo, las obras del periodo y el sello")
	var ciclo := e.ciclo
	m.continuar_carrera()
	var actas: Array = e.extra.get("actas_legado", [])
	_check(actas.size() == 1 and int(actas[0]["ciclo"]) == ciclo, "seguir la carrera guarda el acta del gobierno cerrado")
	_check(LegadoGobierno.ciclo_para_sello(m) == ciclo, "en la oposición todavía se puede cambiar el sello del último gobierno")
	# El gobierno siguiente hereda.
	e.etapa = "gobierno"
	var ap0 := float(e.aprobacion_regional[region])
	LegadoGobierno.al_asumir(m)
	var act: Dictionary = e.extra.get("legado_activo", {})
	var mult := float(lg["sellos"]["mult_por_tramo"]["recordado"])
	_check(String(act.get("sello", "")) == "partido" and absf(float(act["reglas"]["apoyo_congreso"]) - float(lg["sellos"]["lista"]["partido"]["reglas"]["apoyo_congreso"]) * mult) < 0.0001,
			"el sello vale × el multiplicador del tramo recordado")
	_check(absf(m.mod.reglas.suma("apoyo_congreso") - float(act["reglas"]["apoyo_congreso"])) < 0.0001 or m.mod.reglas.suma("apoyo_congreso") > float(act["reglas"]["apoyo_congreso"]) - 0.0001,
			"las reglas vigentes suman el sello del legado")
	var esperado := minf(float(lg["obras_recordadas"]["por_obra"]) * 2.0, float(lg["obras_recordadas"]["tope_region"]))
	_check(float(e.aprobacion_regional[region]) - ap0 > esperado * 0.5, "la región de tus obras te recuerda al asumir (+%.2f)" % (float(e.aprobacion_regional[region]) - ap0))
	# Memoria de un enemigo sin consecuencia propia: estorba con la de defecto sus primeras semanas.
	act["memoria"] = [{"id": "actor_x", "tipo": "hostil"}]
	var ind := String(lg["memoria_actores"]["defecto"]["ind"])
	var v0 := e.ind(ind)
	LegadoGobierno.amanecer(m)
	_check(e.ind(ind) < v0, "un enemigo heredado estorba en las primeras semanas")
	e.turno_actual = int(act["hasta"]) + 1
	var v1 := e.ind(ind)
	LegadoGobierno.amanecer(m)
	_check(is_equal_approx(e.ind(ind), v1), "pasadas sus semanas, la memoria se apaga")
	# Replay del sello.
	var r := AyudaV2.gobierno(datos, 1516)
	LegadoGobierno.reproducir(r, {"modulo": "legado", "accion": "sello", "a": "cuentas", "b": "3"})
	_check(LegadoGobierno.sello_de(r.estado, 3, leyes) == "cuentas", "el replay reproduce el sello")
	# Un gobierno caído no deja sello y resta ancla.
	var c := AyudaV2.gobierno(datos, 1517)
	c.estado.etapa = "crisis"
	c.estado.resultado_final = {"puntaje": 900}
	_check(LegadoGobierno.ciclo_para_sello(c) == -1, "un gobierno caído no deja sello")
	_check(float(lg["ancla_por_tramo"]["caido"]) < 0.0, "un gobierno caído resta ancla al siguiente")
	print("PRUEBA DEL LEGADO §R15 ", "SUPERADA" if _fallos == 0 else "CON %d FALLOS" % _fallos)
	quit(0 if _fallos == 0 else 1)
