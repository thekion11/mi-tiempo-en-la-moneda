extends SceneTree
## §R23 «Buscar otro cargo público» (diseño «Qué ser al dejar La Moneda», 4.D y 5): al dejar La Moneda vuelves a la Carrera por semestres,
## con y sin Carrera previa, tras mandato completo y tras caída. Comprueba: edad y semestre de salida (calendario de 4 años), cargos con
## «presidente», esperas por cargo (0 / 4 / 6 semestres), bloque del gobierno que te sucede igual al que dijo el fin, dieta de expresidente
## (solo mandato completo; la suspende un cargo o un trabajo público, la docencia no), guardar y reproducir da la misma vida (también tras
## pasar por JSON), un guardado de carrera anterior (versión 3) se reproduce igual, y al volver a postular a La Moneda la partida nueva
## hereda el legado (estado.carrera) y la reforma de reelección vigente, reproducible desde su guardado.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO OTRO CARGO: ", msg)
		_fallos += 1


static func avanzar(v: CarreraVida) -> void:
	## Un semestre cualquiera: resuelve lo que bloquee (evento, oferta, interpelación, votación, campaña) y avanza con el primer foco válido.
	for _i in range(12):
		match v.bloqueo():
			"decision_pendiente":
				v.decidir(String(v.st["pendiente"]), 0)
			"oferta_pendiente":
				CarreraGobierno.responder(v, "rechazar")
			"interpelacion_pendiente":
				CarreraGobierno.interpelar(v, String((v.cat["gobierno"]["interpelacion"]["opciones"] as Dictionary).keys()[0]))
			"votacion_pendiente":
				CarreraMandato.votar(v, String(v.st["votacion"]), "favor")
			"en_campana":
				CarreraPolitica.campana(v, String((v.cat["campana"]["acciones"] as Dictionary).keys()[0]))
			"":
				var fv := v.focos_validos()
				v.avanzar_semestre(String(fv.keys()[0]))
				return
			_:
				return


func _candidata(cat: Dictionary, coal: Array, semilla: int) -> CarreraVida:
	## Una vida de la Carrera que inscribe su candidatura presidencial a los 35 (primer semestre de un año de elección presidencial).
	var v := CarreraVida.crear(cat, coal, semilla, {"nombre": "Inés Arancibia Soto", "region": "valparaiso", "origen": "medios"})
	v.afiliar("laborismo_austral")
	while not (v.edad(int(v.st["t"]) + 1) >= 35 and CarreraPolitica.inscripcion_abierta(v, "presidencial")) and not v.terminada():
		avanzar(v)
	CarreraRed.agregar(v, "mentor")
	CarreraRed.crear_rival(v)
	CarreraPresidencia.cerrar(v, "partido")
	return v


func _fin(datos: Dictionary, semilla: int, etapa: String, partido: Dictionary, semanas: int = 0) -> MotorTurno:
	## Un gobierno cerrado (completo o caído) con este partido; `semanas`: semanas jugadas antes de caer.
	var m := AyudaV2.gobierno(datos, semilla)
	m.estado.partido = EstadoSimulacion.normalizar(partido)
	if semanas > 0:
		m.estado.turno_actual = semanas + 1
	m.mandato.finalizar(etapa)
	return m


func _misma(cat: Dictionary, coal: Array, v: CarreraVida, msg: String) -> void:
	## Guardar y reproducir (pasando por JSON, como el archivo) da la misma vida.
	var g: Variant = JSON.parse_string(JSON.stringify(v.exportar("x")))
	_check(CarreraGuardado.valido(g), "%s: el guardado es válido" % msg)
	var v2 := CarreraGuardado.reproducir(cat, coal, g)
	_check(v2 != null and JSON.stringify(v2.st) == JSON.stringify(v.st), "%s: guardar y reproducir da la misma vida" % msg)


func _init() -> void:
	var datos := Datos.cargar_todo()
	var cat: Dictionary = datos["carrera_vida"]
	var coal: Array = datos["coalicion"]
	var cfg: Dictionary = datos["leyes"]["expresidente"]["otro_cargo"]
	var spa := int(cat["semestres_por_anio"])

	# 0) Un guardado de carrera anterior (versión 3, sin salida) se reproduce igual que antes.
	var vieja := CarreraVida.crear(cat, coal, 31, {"nombre": "Rut Vidal", "region": "biobio", "origen": "bajos"})
	for _i in range(14):
		avanzar(vieja)
	var gv := vieja.exportar("x")
	gv["version"] = 3
	var rv := CarreraGuardado.reproducir(cat, coal, JSON.parse_string(JSON.stringify(gv)))
	_check(rv != null and JSON.stringify(rv.st) == JSON.stringify(vieja.st) and not CarreraMoneda.activa(rv), "un guardado de versión 3 se reproduce igual, sin salida de La Moneda")
	_check(is_zero_approx(CarreraMoneda.dieta(vieja)), "sin pasar por La Moneda no hay dieta")

	# 1) Sin Carrera previa, mandato completo: 52 años, primer semestre de un año ≡ 2 (mod 4), con tu partido y tu región.
	var gen := GeneradorPartido.construir_partido_afiliado("existente", coal[0], "Partido Uno", "PU", "maule", [], datos["ideologia"], datos["leyes"]["afiliacion"])
	gen["personaje"] = {"nombre": "Tomás Fuenzalida"}
	var m1 := _fin(datos, 5101, "fin_mandato", gen)
	_check(CarreraMoneda.ofrece(m1), "tras un mandato completo se ofrece buscar otro cargo")
	var x1 := CarreraMoneda.desde_motor(m1)
	var v1 := CarreraVida.crear(cat, coal, int(x1["semilla"]), x1["inicio"])
	_check(v1.edad() == int(cfg["edad_sin_carrera"]) and v1.semestre_anio() == 0 and v1.anio() % 4 == 2, "sin Carrera previa sales a los 52, primer semestre de un año ≡ 2 (edad %d, año %d)" % [v1.edad(), v1.anio()])
	_check(String(v1.inicio["nombre"]) == "Tomás Fuenzalida" and v1.region() == "maule" and String(v1.st["partido"]) == String(coal[0]["id"]), "la vida nueva usa tu personaje, tu región y tu partido")
	_check((v1.st["cargos"] as Array).any(func(c: Dictionary) -> bool: return String(c["cargo"]) == "presidente") and CarreraPresidencia.cargo_mayor(v1) == "presidente", "«presidente» queda entre tus cargos")
	_check(not v1.terminada() and (v1.st["candidatura"] as Dictionary).is_empty() and (v1.st["presidencial"] as Dictionary).is_empty(), "la vida sigue: sin fin ni candidatura")
	var px := CarreraMoneda.proximas(v1)
	_check(int(px["municipal"]) == 4 and int(px["presidencial"]) == 6, "esperas: municipales y regionales en 4 semestres, Congreso o La Moneda en 6 (%s)" % px)
	_check(not bool(CarreraPolitica.requisitos(v1, "alcalde")["ok"]) and String(CarreraPolitica.requisitos(v1, "alcalde")["razon"]) == "fuera_de_plazo", "a alcalde no se puede postular al salir")
	var sector_fin := SucesionCarrera.sector_propio(m1)
	var pres1 := CarreraGobierno.presidente(v1)
	_check((String(pres1["bloque"]) == String(coal[0]["alias_bloque"])) == sector_fin, "el gobierno que te sucede es del sector que dijo el fin (%s, tu sector: %s)" % [pres1["bloque"], sector_fin])
	_check(String(CarreraGobierno.presidente_de(v1, CarreraGobierno.ciclo(v1) - 1)["bloque"]) == String(coal[0]["alias_bloque"]), "el gobierno que dejaste es de tu sector")
	_check(is_equal_approx(CarreraMoneda.dieta(v1), float(cat["cargos"][String(cfg["dieta_como"])]["sueldo"])), "tras un mandato completo recibes la dieta de expresidente")
	_misma(cat, coal, v1, "sin Carrera, mandato completo")
	# Dieta: un cargo pagado con fondos públicos la suspende; la docencia no.
	var a0 := float(v1.st["ahorros"])
	var dieta := CarreraMoneda.dieta(v1)
	v1.st["trabajo"] = "docente"
	_check(not CarreraMoneda.suspendida(v1) and is_equal_approx(CarreraMoneda.dieta(v1), dieta), "la docencia (trabajo público) no suspende la dieta")
	v1.st["trabajo"] = "funcionario"
	_check(CarreraMoneda.suspendida(v1) and is_zero_approx(CarreraMoneda.dieta(v1)), "un trabajo pagado con fondos públicos suspende la dieta")
	v1.st["trabajo"] = "profesional_privado"
	_check(not CarreraMoneda.suspendida(v1), "un trabajo privado no la suspende")
	v1.st["trabajo"] = ""
	v1.st["cargo"] = "subsecretario"
	_check(CarreraMoneda.suspendida(v1) and is_zero_approx(CarreraMoneda.dieta(v1)), "un cargo público la suspende")
	v1.st["cargo"] = ""
	_check(is_equal_approx(float(v1.st["ahorros"]), a0), "mirar la dieta no cambia nada")
	var v1b := CarreraVida.crear(cat, coal, int(x1["semilla"]), x1["inicio"])
	var ahorro0 := float(v1b.st["ahorros"])
	var deuda0 := float(v1b.st["deuda"])
	avanzar(v1b)
	_check(float(v1b.st["ahorros"]) - float(v1b.st["deuda"]) > ahorro0 - deuda0, "un semestre con la dieta deja más ahorros")

	# 2) Sin Carrera previa, gobierno caído a las 100 semanas: avanza solo los semestres jugados, gobierna el otro sector, sin dieta.
	var m2 := _fin(datos, 5102, "crisis", gen, 100)
	var x2 := CarreraMoneda.desde_motor(m2)
	var v2 := CarreraVida.crear(cat, coal, int(x2["semilla"]), x2["inicio"])
	var t0 := (int(cfg["edad_sin_carrera"]) - int(cat["edad_inicio"])) * spa - int(cat["calendario"]["presidencial"]["cada_anios"]) * spa
	_check(int(v2.st["t"]) == t0 + ceili(100.0 * 7.0 * spa / 365.25), "tras una caída se avanzan solo los semestres jugados (t %d)" % int(v2.st["t"]))
	_check(String(CarreraGobierno.presidente(v2)["bloque"]) != String(coal[0]["alias_bloque"]), "tras una caída gobierna el otro sector")
	_check(is_zero_approx(CarreraMoneda.dieta(v2)) and String(v2.st["moneda"]["dieta"]) == "", "tras una caída no hay dieta")
	_check(float(v2.st["reputacion"]) < float(m2.estado.ind("aprobacion")) or float(v2.st["reputacion"]) == 0.0, "caer pesa en la reputación")
	_misma(cat, coal, v2, "sin Carrera, caída")
	var indep := GeneradorPartido.construir_partido_afiliado("propio", {}, "Mi Partido Nuevo", "MPN", "aysen", [], datos["ideologia"], datos["leyes"]["afiliacion"])
	var v3 := CarreraVida.crear(cat, coal, 9, CarreraMoneda.desde_motor(_fin(datos, 5103, "fin_mandato", indep))["inicio"])
	_check(String(v3.st["partido"]) == "propio" and CarreraPartido.inscrito(v3) and String(v3.st["partido_cargo"]) == "presidencia", "con partido propio en la partida, en la Carrera lo presides inscrito")

	# 3) Con Carrera previa: la vida sigue desde la copia, con tu historia, contactos y rival.
	var cand := _candidata(cat, coal, 4242)
	var res := CarreraPresidencia.resumen_presidencial(cand, datos["leyes"])
	_check((res["vida"] as Dictionary).has("estado") and int(res["vida"]["estado"]["semilla"]) == 4242, "al inscribir la candidatura se guarda la copia de la vida")
	print("tamaño de la copia de la vida: %d bytes" % JSON.stringify(res["vida"]["estado"]).length())
	var pc := GeneradorPartido.construir_partido_afiliado("existente", coal[0], "X", "X", "valparaiso", [], datos["ideologia"], datos["leyes"]["afiliacion"])
	MotorPersonaje.crear(pc, res["personaje"], datos["leyes"])
	CarreraPresidencia.aplicar_a_partido(pc, res)
	_check(ValidarGuardado.partido_valido(pc) and not pc.has("previo"), "la primera vez no hay legado previo que heredar")
	var t_cand := int(cand.st["t"])
	for etapa in ["fin_mandato", "crisis"]:
		var m := _fin(datos, 5200, etapa, pc, 60 if etapa == "crisis" else 0)
		var x := CarreraMoneda.desde_motor(m)
		var v := CarreraVida.crear(cat, coal, int(x["semilla"]), x["inicio"])
		var tg := CarreraGobierno.inicio(cand, CarreraGobierno.ciclo(cand, t_cand) + 1)
		_check(tg == t_cand + spa, "[%s] asumiste un año después de inscribirte" % etapa)
		var esperado := tg + (8 if etapa == "fin_mandato" else ceili(60.0 * 7.0 * spa / 365.25))
		_check(int(v.st["t"]) == esperado, "[%s] la vida sigue en el semestre que toca (%d, esperado %d)" % [etapa, int(v.st["t"]), esperado])
		_check(v.semilla == 4242 and String(v.inicio["nombre"]) == "Inés Arancibia Soto", "[%s] misma semilla y mismo nombre" % etapa)
		_check(String(v.st["rival"].get("nombre", "")) == String(cand.st["rival"]["nombre"]) and not CarreraRed.contacto(v, "mentor").is_empty(), "[%s] tu rival y tus contactos siguen" % etapa)
		_check((v.st["historia"] as Array).size() > (cand.st["historia"] as Array).size() and String((v.st["historia"] as Array).back()["k"]) == "moneda_sale", "[%s] tu historia sigue y cuenta la salida" % etapa)
		_check(etapa == "crisis" or (v.anio() % 4 == 2 and v.semestre_anio() == 0), "[%s] tras un mandato completo sales en un año ≡ 2, primer semestre" % etapa)
		_check((String(CarreraGobierno.presidente(v)["bloque"]) == String(coal[0]["alias_bloque"])) == SucesionCarrera.sector_propio(m), "[%s] el bloque que gobierna calza con el fin" % etapa)
		_check((CarreraMoneda.dieta(v) > 0.0) == (etapa == "fin_mandato"), "[%s] dieta solo tras mandato completo" % etapa)
		_misma(cat, coal, v, "con Carrera, " + etapa)
		for _i in range(3):
			avanzar(v)
		_misma(cat, coal, v, "con Carrera, %s, tres semestres después" % etapa)

	# 4) Volver a La Moneda: la partida nueva hereda el legado y la reforma vigente, y se reproduce igual desde su guardado.
	var m4 := _fin(datos, 5300, "fin_mandato", pc)
	m4.estado.cartas_ejecutadas[ReformaReeleccion.CARTA] = true
	m4.estado.extra["reeleccion_version"] = "indefinida"
	m4.estado.extra["mandatos_seguidos"] = 2
	var x4 := CarreraMoneda.desde_motor(m4)
	var v4 := CarreraVida.crear(cat, coal, int(x4["semilla"]), x4["inicio"])
	while not CarreraPolitica.inscripcion_abierta(v4, "presidencial") and not v4.terminada():
		avanzar(v4)
	CarreraPresidencia.cerrar(v4, "partido")
	var res4 := CarreraPresidencia.resumen_presidencial(v4, datos["leyes"])
	var oc: Dictionary = datos["leyes"]["expresidente"]["otro_cargo"]
	_check(CarreraPresidencia.cargo_mayor(v4) == "presidente" and String(res4["personaje"]["etapas"]["politica"]) == String(oc["politica_presidente"]), "quien ya fue presidente no vuelve como «outsider» (%s)" % res4["personaje"]["etapas"]["politica"])
	var pcv: Dictionary = cat["presidencia"]
	var ap_esp := (float(v4.st["reputacion"]) - float(pcv["centro"])) * float(pcv["por_reputacion"]) + float(oc["bono_cargo_presidente"])
	_check(is_equal_approx(float(res4["bono_aprobacion"]), snappedf(clampf(ap_esp, -float(pcv["tope_aprobacion"]), float(pcv["tope_aprobacion"])), 0.1)), "«presidente» da el bono del cargo más alto en la segunda campaña (%.1f)" % float(res4["bono_aprobacion"]))
	var p4 := GeneradorPartido.construir_partido_afiliado("existente", coal[0], "X", "X", "valparaiso", [], datos["ideologia"], datos["leyes"]["afiliacion"])
	MotorPersonaje.crear(p4, res4["personaje"], datos["leyes"])
	var ap0 := float(p4["indicadores_iniciales"]["aprobacion"])
	CarreraPresidencia.aplicar_a_partido(p4, res4)
	_check(ValidarGuardado.partido_valido(p4) and p4.has("previo"), "la partida nueva lleva el legado previo")
	var bono := float(LegadoCarrera.resumen(x4["inicio"]["moneda"]["carrera"], datos["leyes"]["legado_carrera"])["bono"])
	_check(is_equal_approx(float(p4["indicadores_iniciales"]["aprobacion"]), clampf(ap0 + float(res4["bono_aprobacion"]) + bono, 0.0, 100.0)), "el legado suma a la aprobación inicial (%.1f)" % bono)
	var mp := Partida.crear(datos, 6060, p4)
	_check(mp.estado.carrera.size() == (x4["inicio"]["moneda"]["carrera"] as Array).size() and String(mp.estado.carrera.back()["resultado"]) == "fin_mandato", "la partida nueva recibe estado.carrera")
	_check(mp.mod.reeleccion.vigente() and mp.mod.reeleccion.version() == "indefinida" and mp.mod.reeleccion.mandatos_seguidos() == 1, "y la reforma de reelección vigente, con la racha desde cero")
	var mr := Partida.reproducir(datos, JSON.parse_string(JSON.stringify(mp.estado.exportar_guardado("h"))))
	_check(mr != null and mr.estado.calcular_huella() == mp.estado.calcular_huella() and mr.estado.carrera.size() == mp.estado.carrera.size(), "la partida nueva se reproduce igual desde su guardado")
	var vez2 := CarreraMoneda.desde_motor(_fin(datos, 5301, "crisis", p4, 20))
	var v5 := CarreraVida.crear(cat, coal, int(vez2["semilla"]), vez2["inicio"])
	_check((v5.st["cargos"] as Array).filter(func(c: Dictionary) -> bool: return String(c["cargo"]) == "presidente").size() == 2 and String(v5.st["moneda"]["dieta"]) != "", "una segunda salida suma otra presidencia y conserva la dieta del primer mandato")
	_check(JSON.stringify(vez2["inicio"]).length() < 4 * JSON.stringify(x4["inicio"]).length(), "la salida no crece sin control de una vuelta a otra")
	_misma(cat, coal, v5, "segunda salida")

	# 5) Modo historia y escenarios: no se ofrece.
	var mh := _fin(datos, 5400, "fin_mandato", gen)
	mh.estado.partido["escenario"] = {"id": "x"}
	_check(not CarreraMoneda.ofrece(mh), "con escenario no se ofrece")
	print("test_otro_cargo: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)
