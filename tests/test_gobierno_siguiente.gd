extends SceneTree
## «Jugar el gobierno siguiente» (semana del 29-dic, ítem 10; game/componentes/seccion_historia.gd, sim/epoca_modos.gd › siguiente):
## - el gobierno siguiente es el mismo que nombra «La historia real»: 1561 (Hurtado de Mendoza) → 1592 (Óñez de Loyola), 1970 (Allende) →
##   la Junta de 1973; solo el gobierno de hoy (el último de la colección) no tiene uno;
## - la pantalla final de 1561 y la del golpe de 1973 (un final histórico que cierra la partida) muestran el botón; el botón principal
##   del pie no cambia («Seguir tu carrera…» en 1561, «Volver al inicio» tras el golpe); el gobierno de hoy y una partida sin escenario no;
## - apretarlo abre la hoja de la lista de épocas (HojaInicio) y, al elegir, main arma una partida nueva del gobierno siguiente como desde
##   la lista (FlujoEscenarios.jugar: afiliación), sin el guardado de la partida terminada y sin heredar nada de ella.

var fallos := 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		print("FALLO: ", msg)


func _cuadros(n: int) -> void:
	for _i in range(n):
		await process_frame


func _motor(datos: Dictionary, gob: String) -> MotorTurno:
	var respuestas: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		respuestas.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", respuestas, datos["ideologia"])
	partido["escenario"] = Epoca.a_escenario(datos, Epoca.epoca_de(gob), gob)
	var m := Partida.crear(datos, 13, partido)
	m.elegir_gabinete(m.estado.gabinete.duplicate())
	return m


func _terminar(m: MotorTurno) -> void:
	for id in m.estado.aprobacion_regional.keys():
		m.estado.aprobacion_regional[id] = 70.0
	m.estado.indicadores["aprobacion"] = 70.0
	m.estado.turno_actual = m.mandato.turnos_mandato()
	m.mandato.finalizar("fin_mandato")


func _golpe(m: MotorTurno) -> void:
	var f: Dictionary = EscenarioFinales.de(m.estado.partido["escenario"])[0]
	m.estado.turno_actual = EscenarioFinales.semana_de(m, f)
	for s in f["si"]:
		m.estado.indicadores[String(s["ind"])] = float(s["bajo"]) - 10.0
	m.mandato.evaluar_crisis()


func _sim() -> void:
	_check(EpocaModos.gobierno_siguiente("gob_hurtado_1557") == "gob_onez_loyola_1592", "1561 → 1592 (%s)" % EpocaModos.gobierno_siguiente("gob_hurtado_1557"))
	_check(EpocaModos.gobierno_siguiente("gob_allende_1970") == "gob_junta_1973", "Allende → la Junta (%s)" % EpocaModos.gobierno_siguiente("gob_allende_1970"))
	_check(EpocaModos.gobierno_siguiente("gob_presidencia_2026") == "", "hoy no tiene gobierno siguiente")
	_check(EpocaModos.gobierno_siguiente("") == "" and EpocaModos.gobierno_siguiente("gob_inventado") == "", "sin gobierno de las épocas, no hay siguiente")
	var sin: Array[String] = []
	for e in Epoca.indice().get("epocas", []):
		for g in e.get("gobiernos", []):
			if EpocaModos.gobierno_siguiente(String(g["id"])) == "":
				sin.append(String(g["id"]))
	_check(sin == ["gob_presidencia_2026"], "solo el gobierno de hoy no tiene siguiente (%s)" % str(sin))


func _pantalla(datos: Dictionary, m: MotorTurno, quien: String, principal: String, siguiente: String) -> PantallaFin:
	## Arma la pantalla final y revisa el botón «Jugar el gobierno siguiente» y el principal del pie; devuelve la pantalla abierta.
	var pf := PantallaFin.new()
	pf.motor = m
	pf.datos = datos
	root.add_child(pf)
	await _cuadros(2)
	var b := pf.find_child("SeguirCarrera", true, false) as Button
	_check(principal == "" or (b != null and b.text == principal), "%s: el botón principal sigue diciendo «%s» (%s)" % [quien, principal, b.text if b != null else "sin botón"])
	var js := pf.find_child("JugarSiguiente", true, false) as Button
	_check((js != null) == (siguiente != ""), "%s: «Jugar el gobierno siguiente» %s" % [quien, "está" if siguiente != "" else "no está"])
	if js != null:
		var anio := String(Epoca.gobierno(Epoca.epoca_de(siguiente), siguiente).get("desde", "")).left(4)
		_check(js.text.contains(anio), "%s: el botón dice el año del gobierno siguiente (%s: %s)" % [quien, anio, js.text])
	return pf


func _elegir(pf: PantallaFin, quien: String, desde: String) -> Dictionary:
	## Aprieta el botón, revisa la hoja de la lista de épocas y elige «desde el gobierno» o «desde la campaña»; devuelve el escenario emitido.
	var emitido := {}
	pf.jugar_siguiente.connect(func(esc: Dictionary) -> void: emitido.merge(esc))
	(pf.find_child("JugarSiguiente", true, false) as Button).pressed.emit()
	await _cuadros(2)
	var hoja := pf.find_child("HojaInicio", true, false)
	_check(hoja != null, "%s: se abre la hoja «¿Desde dónde quieres jugar?» de la lista de épocas" % quien)
	if hoja == null:
		return emitido
	var cancelar := hoja.find_child("CancelarInicio", true, false) as Button
	_check(cancelar != null, "%s: la hoja se puede cancelar y volver a la pantalla final" % quien)
	var op := hoja.find_child("JugarDesde_" + desde, true, false) as Button
	_check(op != null, "%s: la hoja ofrece jugar desde «%s»" % [quien, desde])
	if op != null:
		op.pressed.emit()
		await _cuadros(2)
	return emitido


func _de(esc: Dictionary) -> String:
	return EpocaModos.gobierno_del_escenario(Escenario._s(esc.get("id")))


func _hurtado(datos: Dictionary) -> void:
	var m := _motor(datos, "gob_hurtado_1557")
	_terminar(m)
	var pf: PantallaFin = await _pantalla(datos, m, "1561", "Seguir tu carrera: pasar a la oposición", "gob_onez_loyola_1592")
	var esc: Dictionary = await _elegir(pf, "1561", "gobierno")
	_check(_de(esc) == "gob_onez_loyola_1592", "1561: se juega el gobierno de 1592 (%s)" % _de(esc))
	_check(String(esc.get("inicio", "")) == "gobierno", "1561: con el inicio elegido en la hoja (%s)" % str(esc.get("inicio")))
	_check(esc == HojaInicio.con_inicio(Epoca.a_escenario(datos, Epoca.epoca_de("gob_onez_loyola_1592"), "gob_onez_loyola_1592"), "gobierno"),
		"1561: el mismo escenario que «Jugar» en la lista de épocas (sin herencia de la partida)")
	pf.queue_free()
	m.cerrar()
	await _cuadros(1)


func _allende(datos: Dictionary) -> void:
	## El golpe cierra la partida, pero se puede jugar la Junta; de punta a punta con main: la partida nueva sale de la afiliación.
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await _cuadros(2)
	var m := _motor(main.datos, "gob_allende_1970")
	_golpe(m)
	_check(m.estado.etapa == "crisis" and FinEpoca.termina(m), "1973: el golpe termina el gobierno (%s)" % m.estado.etapa)
	main.motor = m
	main.mostrar_fin()
	await _cuadros(3)
	var pf: Variant = main._pantalla
	_check(pf is PantallaFin, "1973: main muestra la pantalla final")
	if not (pf is PantallaFin):
		return
	var b := pf.find_child("SeguirCarrera", true, false) as Button
	_check(b != null and b.text == "Volver al inicio", "1973: el golpe cierra la partida: el principal vuelve al inicio (%s)" % (b.text if b != null else "sin botón"))
	_check(pf.find_child("JugarSiguiente", true, false) != null, "1973: tras el golpe se puede jugar el gobierno siguiente")
	_check(FileAccess.file_exists(main.RUTA_GUARDADO), "1973: la partida terminada quedó guardada")
	var esc: Dictionary = await _elegir(pf, "1973", "gobierno")
	_check(_de(esc) == "gob_junta_1973", "1973: se juega la Junta de Gobierno (%s)" % _de(esc))
	await _cuadros(3)
	_check(main._pantalla is PantallaAfiliacion, "1973: main sigue con la afiliación, como desde la lista de épocas (%s)" % str(main._pantalla))
	_check(_de(FlujoEscenarios.elegido if FlujoEscenarios.elegido is Dictionary else {}) == "gob_junta_1973", "1973: el escenario elegido es el de la Junta")
	_check(not FileAccess.file_exists(main.RUTA_GUARDADO), "1973: la partida terminada se borra: «Continuar» no la vuelve a abrir")
	var nueva := Partida.crear(FlujoEscenarios.datos(main.datos), 13, FlujoEscenarios.al_iniciar(GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", _respuestas(main.datos), main.datos["ideologia"])))
	_check(MotorIndices.anio_inicio(nueva) == 1973, "1973: la partida nueva empieza en 1973 (%d)" % MotorIndices.anio_inicio(nueva))
	_check(nueva.estado.turno_actual <= 1 and nueva.estado.obras_terminadas.is_empty(), "1973: la partida nueva parte de cero (sin herencia)")
	nueva.cerrar()
	FlujoEscenarios.elegir(null)
	m.cerrar()
	main.queue_free()
	await _cuadros(2)


func _respuestas(datos: Dictionary) -> Array[Dictionary]:
	var r: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		r.append(p["opciones"][1])
	return r


func _sin_boton(datos: Dictionary) -> void:
	var hoy := _motor(datos, "gob_presidencia_2026")
	_terminar(hoy)
	var pf: PantallaFin = await _pantalla(datos, hoy, "hoy (2026)", "", "")  # el pie de hoy no cambia (pasar a la oposición o romper con tu sector)
	pf.queue_free()
	hoy.cerrar()
	var libre := AyudaV2.gobierno(datos, 13)  # una partida de hoy, sin escenario
	_terminar(libre)
	var pl := PantallaFin.new()
	pl.motor = libre
	pl.datos = datos
	root.add_child(pl)
	await _cuadros(2)
	_check(pl.find_child("JugarSiguiente", true, false) == null, "una partida sin escenario no ofrece gobierno siguiente")
	pl.queue_free()
	libre.cerrar()
	await _cuadros(1)


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	var datos := Datos.cargar_todo()
	_sim()
	await _hurtado(datos)
	await _sin_boton(datos)
	await _allende(datos)
	print("test_gobierno_siguiente: ", "OK" if fallos == 0 else "%d fallos" % fallos)
	quit(1 if fallos > 0 else 0)
