extends SceneTree
## Pantalla final de los gobiernos de época (repaso 2 del 28-dic-2026, repaso-conjunto/detalle-2: G-G1, G-G2, G-G3 y D-G2/E12;
## sim/fin_epoca.gd, sim/desenlaces.gd, sim/relato_desenlace.gd, sim/escenario_finales.gd, game/pantallas/pantalla_fin.gd):
## - G-G2: en las épocas no hubo campaña ni promesas; los finales jugados de punta a punta en seis gobiernos de 1557 a 1938 ya no terminan
##   casi todos en «Un presidente intrascendente» (antes, 6 de 6).
## - G-G3: la pantalla final de 1561 y la del golpe de 1973 no hablan del Chile de hoy (art. 25, sucesión en segunda vuelta, Fiscal
##   Nacional, «Cortaste la cinta», «Liderar la oposición», «tu próxima campaña») y el botón principal vuelve al inicio; sin costo de
##   cohesión por «romper con tu sector».
## - G-G1: los finales de reelección solo salen si de verdad puedes postular (2010 con la reforma vigente sí; derogada, no; tampoco hoy).
## - D-G2/E12: elegir renunciar (Ibáñez, 1931, dos caminos) o entregar el poder (Blanche, 1932) termina el gobierno con su final
##   histórico; en 1924 la opción dice «Ofrecer la renuncia» y no termina la partida en la primera semana.

const GOBIERNOS := ["gob_pinto_1827", "gob_aguirre_cerda_1938", "gob_hurtado_1557", "gob_santa_maria_1881", "gob_riesco_1901", "gob_barros_luco_1910"]
const DE_HOY := ["Art. 25 CPR", "Sucesión:", "segunda vuelta", "Fiscal Nacional", "Cortaste la cinta", "Liderar la oposición", "romper con tu sector",
	"próxima campaña", "Qué fue de ellos", "Mirar desde fuera", "Otro sector ocupa", "presidenciable"]

var fallos := 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		print("FALLO: ", msg)


func _cuadros(n: int) -> void:
	for _i in range(n):
		await process_frame


func _motor(datos: Dictionary, gob: String, semilla := 13) -> MotorTurno:
	var respuestas: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		respuestas.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", respuestas, datos["ideologia"])
	partido["escenario"] = Epoca.a_escenario(datos, Epoca.epoca_de(gob), gob)
	var m := Partida.crear(datos, semilla, partido)
	m.elegir_gabinete(m.estado.gabinete.duplicate())
	return m


func _aprobacion(m: MotorTurno, v: float) -> void:
	for id in m.estado.aprobacion_regional.keys():
		m.estado.aprobacion_regional[id] = v
	m.estado.indicadores["aprobacion"] = v


func _textos(n: Node, out: PackedStringArray) -> void:
	if n is Label:
		out.append((n as Label).text)
	elif n is Button:
		out.append((n as Button).text)
	for c in n.get_children():
		_textos(c, out)


func _pantalla(datos: Dictionary, m: MotorTurno, quien: String, cierra: bool) -> String:
	## Arma la pantalla final, aprieta el botón principal (que antes abría «¿Qué quieres ser ahora?») y devuelve todo su texto.
	var pf := PantallaFin.new()
	pf.motor = m
	pf.datos = datos
	var emitidas: Array[String] = []
	pf.otra_vez.connect(func() -> void: emitidas.append("otra_vez"))
	pf.continuar.connect(func() -> void: emitidas.append("continuar"))
	root.add_child(pf)
	await _cuadros(2)
	var b := pf.find_child("SeguirCarrera", true, false) as Button
	var esperado := "Volver al inicio" if cierra else "Seguir tu carrera: pasar a la oposición"  # tras una época sin final histórico la carrera sigue como en main (decide el dueño)
	_check(b != null and b.text == esperado, "%s: el botón principal dice «%s» (%s)" % [quien, esperado, b.text if b != null else "sin botón"])
	if b != null and cierra:  # sin final histórico no se aprieta: abriría «¿Qué quieres ser ahora?», la carrera de hoy que sigue igual que en main
		b.pressed.emit()
		await _cuadros(2)
		_check(emitidas == ["otra_vez"], "%s: el botón principal termina la partida (%s)" % [quien, str(emitidas)])
	var tx := PackedStringArray()
	_textos(pf, tx)
	pf.queue_free()
	await _cuadros(1)
	var todo := "\n".join(tx)
	for x in DE_HOY:
		if not cierra and x == "Mirar desde fuera":
			continue  # la vida después del mandato sigue como en main cuando no hay final histórico (lo decide el dueño)
		_check(not todo.contains(String(x)), "%s: la pantalla final no dice «%s»" % [quien, x])
	return todo


func _distribucion(datos: Dictionary) -> void:
	## G-G2: gobiernos de época jugados enteros por el bot experto.
	var cuenta := {}
	for gob in GOBIERNOS:
		var m := _motor(datos, gob)
		var rng := RandomNumberGenerator.new()
		rng.seed = 13
		var tope := 1500
		while tope > 0 and m.estado.etapa in MotorTurno.ETAPAS_JUEGO:
			tope -= 1
			Bots.jugar_turno(m, "experto", rng)
			m.terminar_turno()
		var id := String(m.mandato.epilogo()["id"])
		_check(id != "", "%s: hay final (%s)" % [gob, m.estado.etapa])
		cuenta[id] = int(cuenta.get(id, 0)) + 1
		m.cerrar()
	print("finales de época: ", cuenta)
	_check(int(cuenta.get("intrascendente", 0)) * 10 <= GOBIERNOS.size() * 8, "a lo más el 80 %% «intrascendente» (%s)" % str(cuenta))
	_check(cuenta.size() >= 2, "al menos dos finales distintos (%s)" % str(cuenta))


func _hurtado_1561(datos: Dictionary) -> void:
	## G-G3: cierre de Hurtado de Mendoza en 1561, con un portazo del Fiscal Nacional (cargo de 1999) y una obra de hoy terminada.
	var m := _motor(datos, "gob_hurtado_1557")
	var e := m.estado
	_check(FinEpoca.de_epoca(m) and FinEpoca.antigua(m) and MotorIndices.anio_inicio(m) == 1557, "1557 es una época anterior a 1990")
	e.turno_actual = m.mandato.turnos_mandato()
	_aprobacion(m, 70.0)  # sobre el umbral: antes, «tu candidato ganó» y romper con tu sector costaba cohesión
	e.promesas_campana.clear()
	e.obras_terminadas.append({"id": "o_hoy", "nombre": "Desaladora para Copiapó"})
	e.extra["personajes_arcos"] = {"vividos": {str(e.ciclo): {"fiscal_alarcon": ["traicion"]}}}
	m.mandato.finalizar("fin_mandato")
	_check(m.mandato.sucesion() == "", "1561: sin sucesión presidencial (%s)" % m.mandato.sucesion())
	_check(not SucesionCarrera.rompe(m), "1561: seguir no es romper con tu sector")
	var coh := e.ind("cohesion")
	SucesionCarrera.al_continuar(m, true)
	_check(is_equal_approx(e.ind("cohesion"), coh), "1561: no se cobra cohesión por romper con tu sector (%.1f → %.1f)" % [coh, e.ind("cohesion")])
	e.extra.erase(SucesionCarrera.CLAVE)
	var epi := m.mandato.epilogo()
	_check(String(epi["id"]) != "intrascendente", "1561: el final no es «intrascendente» por no prometer (%s)" % epi["id"])
	_check((epi["destinos"] as Array).is_empty(), "1561: sin destinos del elenco de hoy (%s)" % str(epi["destinos"]).left(120))
	var relato := " ".join(epi["parrafos"])
	_check(not relato.contains("Alarcón") and not relato.contains("Desaladora"), "1561: el relato no nombra al Fiscal Nacional ni la obra de hoy (%s)" % relato.left(200))
	var todo: String = await _pantalla(datos, m, "1561", false)
	_check(todo.contains("Completaste tu gobierno con"), "1561: la pantalla dice cómo terminaste el gobierno")
	m.cerrar()


func _golpe_1973(datos: Dictionary) -> void:
	## G-G3: el golpe del 11 de septiembre de 1973 cierra la partida con su texto, su fuente y «La historia real».
	var m := _motor(datos, "gob_allende_1970")
	var f: Dictionary = EscenarioFinales.de(m.estado.partido["escenario"])[0]
	m.estado.turno_actual = EscenarioFinales.semana_de(m, f)
	for s in f["si"]:
		m.estado.indicadores[String(s["ind"])] = float(s["bajo"]) - 10.0
	m.mandato.evaluar_crisis()
	_check(m.estado.etapa == "crisis" and FinEpoca.termina(m), "1973: el golpe termina el gobierno (%s)" % m.estado.etapa)
	var todo: String = await _pantalla(datos, m, "golpe de 1973", true)
	_check(todo.contains("Salvador Allende murió en el palacio"), "1973: la pantalla muestra el texto del final histórico")
	_check(todo.contains("La historia real"), "1973: la pantalla muestra «La historia real»")
	_check(not todo.contains("Un gobierno que no resistió"), "1973: sin el final genérico de una caída al lado del golpe")
	m.cerrar()


func _fin(m: MotorTurno, aprob: float) -> String:
	_aprobacion(m, aprob)
	m.estado.turno_actual = m.mandato.turnos_mandato()
	m.mandato.finalizar("fin_mandato")
	return String(m.mandato.epilogo()["id"])


func _linea_reeleccion(m: MotorTurno) -> String:
	return String((m.mandato.epilogo().get("reeleccion", {}) as Dictionary).get("id", ""))


func _reeleccion(datos: Dictionary) -> void:
	## G-G1 junto con G-G2: en 2010 los finales de reelección solo salen si puedes postular de verdad, y nunca «intrascendente».
	var m := _motor(datos, "gob_presidencia_2010")
	_check(FinEpoca.de_epoca(m) and not FinEpoca.antigua(m), "2010 es época, pero ya del Chile de hoy")
	var sin := _fin(m, 70.0)
	_check(not (sin in ["reelegido", "reeleccion_fallida", "intrascendente"]), "2010 sin reforma: ni reelección ni «intrascendente» (%s)" % sin)
	m.estado.cartas_ejecutadas["reforma_reeleccion"] = 1
	var con := _fin(m, 70.0)  # r40: la reelección es una línea aparte del epílogo; el final se elige por los demás ejes
	_check(m.mod.reeleccion.podra_postular() and _linea_reeleccion(m) == "reelegido" and not (con in ["reelegido", "reeleccion_fallida", "intrascendente"]),
		"2010 con la reforma vigente y 70 %%: línea «reelegido», como el botón «Postularte», y un final propio (%s)" % con)
	m.estado.extra["reeleccion_derogada"] = true
	var der := _fin(m, 40.0)
	_check(not m.mod.reeleccion.podra_postular() and not (der in ["reelegido", "reeleccion_fallida", "intrascendente"]) and _linea_reeleccion(m) == "",
		"2010 con la reforma derogada: sin final ni línea de reelección (%s)" % der)
	m.cerrar()
	var hoy := AyudaV2.gobierno(datos, 13)  # hoy: la reforma aprobada y derogada ya no da «Quisiste quedarte»
	_check(not FinEpoca.de_epoca(hoy) and not FinEpoca.antigua(hoy), "una partida de hoy no es época")
	hoy.estado.cartas_ejecutadas["reforma_reeleccion"] = 1
	hoy.estado.extra["reeleccion_derogada"] = true
	for i in range(4):  # con promesas de campaña, como una partida de hoy (sin ellas gana «intrascendente»)
		hoy.estado.promesas_campana.append({"carta_id": "p%d" % i, "titulo": "p%d" % i, "cumplida": i < 2})
	var id := _fin(hoy, 40.0)
	_check(not (id in ["reelegido", "reeleccion_fallida"]) and _linea_reeleccion(hoy) == "", "hoy, con la reforma derogada: sin final ni línea de reelección (%s)" % id)
	hoy.cerrar()


func _semana_de(m: MotorTurno, ev_id: String) -> int:
	for ev in m.catalogo_eventos:
		if String(ev["id"]) == ev_id:
			return int(ev["dia_objetivo"]) / m.estado.dias_por_turno + 1
	return -1


func _renuncia(datos: Dictionary) -> void:
	## D-G2/E12: renunciar termina el gobierno.
	for par in [["esc_ev_1931_caida_ibanez", 2], ["esc_r_h1931_sitio", 0]]:
		var m := _motor(datos, "gob_ibanez_1927")
		var f: Dictionary = EscenarioFinales.por_id(m.estado.partido["escenario"], "renuncia_1931")
		_check(not f.is_empty() and (f.get("al_elegir", []) as Array).size() == 2, "Ibáñez: el final de 1931 trae sus dos renuncias")
		var sem := EscenarioFinales.semana_de(m, f) + (1 if par[0] == "esc_r_h1931_sitio" else 0)  # el estado de sitio llega una semana después
		if par[0] == "esc_r_h1931_sitio":
			m.estado.turno_actual = sem - 1
			m.mandato.evaluar_crisis()  # la semana del final pasa sin renuncia: evitado
			_check(m.estado.etapa == "gobierno" and EscenarioFinales.evitados(m).size() == 1, "Ibáñez: sin renunciar, la semana de 1931 pasa como evitada")
		m.estado.turno_actual = sem
		m.estado.decisiones[String(par[0])] = int(par[1])
		m.mandato.evaluar_crisis()
		_check(m.estado.etapa == "crisis" and String(m.estado.resultado_final.get("final_historico", "")) == "renuncia_1931", "Ibáñez: «%s» opción %d termina el gobierno con la renuncia de 1931 (%s)" % [par[0], par[1], m.estado.etapa])
		_check(EscenarioFinales.evitados(m).is_empty(), "Ibáñez: la renuncia ya no cuenta como final evitado")
		_check(String(EscenarioFinales.historico(m).get("texto", "")).contains("renunciaste"), "Ibáñez: la pantalla dirá que renunciaste")
		m.cerrar()
	var bl := _motor(datos, "gob_blanche_1932")
	var sb := _semana_de(bl, "esc_ev_1932_antofagasta")
	bl.estado.turno_actual = sb
	bl.estado.decisiones["esc_ev_1932_antofagasta"] = 0
	bl.mandato.evaluar_crisis()
	_check(bl.estado.etapa == "crisis" and String(bl.estado.resultado_final.get("final_historico", "")) == "entrega_1932", "Blanche: entregar el poder a un civil termina el gobierno (%s, semana %d)" % [bl.estado.etapa, sb])
	bl.cerrar()
	var bl2 := _motor(datos, "gob_blanche_1932")
	bl2.estado.turno_actual = sb
	bl2.estado.decisiones["esc_ev_1932_antofagasta"] = 1
	bl2.mandato.evaluar_crisis()
	_check(bl2.estado.etapa == "gobierno", "Blanche: reprimir la sublevación no termina el gobierno")
	bl2.cerrar()
	var al := _motor(datos, "gob_alessandri_1924")
	var ev: Dictionary = {}
	for x in al.estado.partido["escenario"]["eventos"]:
		ev = x if String(x["id"]) == "esc_ev_1924_renuncia" else ev
	_check(String(ev.get("opciones", [{}])[0].get("texto", "")).begins_with("Ofrecer la renuncia"), "Alessandri 1924: la opción dice «Ofrecer la renuncia» (%s)" % str(ev.get("opciones", [])).left(120))
	al.estado.turno_actual = _semana_de(al, "esc_ev_1924_renuncia")
	al.estado.decisiones["esc_ev_1924_renuncia"] = 0
	al.mandato.evaluar_crisis()
	_check(al.estado.etapa == "gobierno", "Alessandri 1924: ofrecer la renuncia no termina la partida en la primera semana")
	al.cerrar()


func _allende_1976(datos: Dictionary) -> void:
	## Repaso del 29-dic: un gobierno de 1970 que termina el periodo no nombra la línea de Metro, la empresa, la obra ni a sus ministros de
	## hoy (antes: «Tu línea de Metro, «Nueva línea de Metro suroriente–centro», quedó en el mapa» en 3 de 4 partidas).
	var m := _motor(datos, "gob_allende_1970")
	var e := m.estado
	_check(FinEpoca.antigua(m), "1970 es una época anterior a 1990")
	e.lineas_jugador.append({"id": "L7", "nombre": "Nueva línea de Metro suroriente–centro", "estado": "operativa", "nombres_estaciones": []})
	var sectores: Dictionary = m.mod.empresas.prop.cfg()["sectores"]
	var sec := String(sectores.keys()[0])
	e.extra["empresas_prop"] = {"creadas": {"emp_prueba": sec}}
	e.obras_terminadas.append({"id": "o_hoy", "nombre": "Desaladora para Copiapó"})
	e.registrar_accion("obra_terminada", {"nombre": "Desaladora para Copiapó"})
	for id in e.gabinete:
		if m.mod.profundidad.activo():
			m.mod.profundidad.estado_de(id, true)["relacion"] = 95.0
	e.turno_actual = m.mandato.turnos_mandato()
	_aprobacion(m, 55.0)
	m.mandato.finalizar("fin_mandato")
	var relato := " ".join(m.mandato.epilogo()["parrafos"])
	var empresa := String(sectores[sec].get("nombre", ""))
	_check(not relato.contains("Metro") and not relato.contains("suroriente"), "1970: el relato no nombra la línea de Metro (%s)" % relato.left(240))
	_check(empresa == "" or not relato.contains(empresa), "1970: el relato no nombra la empresa «%s» (%s)" % [empresa, relato.left(240)])
	_check(not relato.contains("Desaladora") and not relato.contains("estuvo a tu lado"), "1970: sin obra ni ministro leal con nombre de hoy (%s)" % relato.left(240))
	e.extra["empresas_prop"] = {"creadas": {}}  # sin empresa, el relato de antes nombraba la línea
	var sin_emp := " ".join(m.mandato.epilogo()["parrafos"])
	_check(not sin_emp.contains("Metro") and not sin_emp.contains("suroriente"), "1970 sin empresa: el relato no nombra la línea de Metro (%s)" % sin_emp.left(240))
	for h in m.mandato.hitos(1000):
		_check(not String(h["texto"]).contains("Desaladora"), "1970: «Hitos» no nombra la obra de hoy (%s)" % h["texto"])
	var hoy := AyudaV2.gobierno(datos, 13)  # hoy el relato sí nombra la línea
	hoy.estado.lineas_jugador.append({"id": "L7", "nombre": "Línea de prueba", "estado": "operativa", "nombres_estaciones": []})
	for i in range(2):
		hoy.estado.promesas_campana.append({"carta_id": "p%d" % i, "titulo": "p%d" % i, "cumplida": true})
	_fin(hoy, 55.0)
	_check(" ".join(hoy.mandato.epilogo()["parrafos"]).contains("Línea de prueba"), "hoy: el relato sigue nombrando tu línea de Metro")
	_check(not " ".join(hoy.mandato.epilogo()["parrafos"]).contains("línea de Metro, «"), "hoy: no llama Metro a una línea que puede ser de buses, tranvía o tren")
	hoy.cerrar()
	var pant: String = await _pantalla(datos, m, "1970", false)  # repaso del 29-dic (20 partidas): la lista de la pantalla tampoco
	_check(not pant.contains("Líneas que creaste") and not pant.contains("Ver tus líneas"), "1970: la pantalla final no lista «Líneas que creaste»")
	m.cerrar()


func _texto_pantalla(datos: Dictionary, m: MotorTurno) -> String:
	## Todo el texto de la pantalla final, sin revisar el botón ni el Chile de hoy (para las partidas de hoy).
	var pf := PantallaFin.new()
	pf.motor = m
	pf.datos = datos
	root.add_child(pf)
	await _cuadros(2)
	var tx := PackedStringArray()
	_textos(pf, tx)
	pf.queue_free()
	await _cuadros(1)
	return "\n".join(tx)


func _sin_promesas(datos: Dictionary) -> void:
	## Repaso del 29-dic (20 partidas): «Un presidente querido» decía «aunque no todas tus promesas llegaron a puerto» y «El mandato del
	## estadista», «Cumpliste 0 de 0 promesas», en gobiernos de época sin campaña (1970 y 2010). Hoy, con promesas, no cambia.
	for gob in ["gob_allende_1970", "gob_presidencia_2010"]:
		var m := _motor(datos, gob)
		m.estado.promesas_campana.clear()
		_fin(m, 70.0)
		var r := Desenlaces.resumen(m)
		for id in ["popular", "estadista"]:
			var ap: String = RelatoDesenlace.parrafos(m, id, r)[0]
			_check(not ap.contains("promesa") and not ap.contains("{"), "%s, «%s» sin promesas: la apertura no habla de promesas (%s)" % [gob, id, ap])
		Idioma.aplicar("en")
		var en: String = RelatoDesenlace.parrafos(m, "popular", r)[0]
		Idioma.aplicar("es")
		_check(not en.contains("promise") and en.begins_with("You finished"), "%s en inglés: «A beloved president» sin promesas (%s)" % [gob, en])
		m.cerrar()
	var hoy := AyudaV2.gobierno(datos, 13)
	for i in range(3):
		hoy.estado.promesas_campana.append({"carta_id": "p%d" % i, "titulo": "p%d" % i, "cumplida": i < 2})
	_fin(hoy, 70.0)
	var rh := Desenlaces.resumen(hoy)
	_check(RelatoDesenlace.parrafos(hoy, "popular", rh)[0].ends_with("aunque no todas tus promesas llegaron a puerto."), "hoy: «Un presidente querido» sigue igual")
	_check(RelatoDesenlace.parrafos(hoy, "estadista", rh)[0].begins_with("Cumpliste 2 de 3 promesas"), "hoy: «El mandato del estadista» sigue igual")
	hoy.estado.lineas_jugador.append({"id": "L7", "nombre": "Línea de prueba", "estado": "operativa", "nombres_estaciones": []})
	var pant: String = await _texto_pantalla(datos, hoy)
	_check(pant.contains("Líneas que creaste"), "hoy: la pantalla final sigue listando tus líneas de Metro")
	var acta := ActaLegado.armar(hoy)
	acta["aliados"] = [{"id": "medios", "nombre": "Medios de comunicación", "relacion": 90.0}]
	acta["enemigos"] = [{"id": "contraloria", "nombre": "Contraloría", "relacion": 5.0}]
	var lin := "\n".join(TarjetaLegado.lineas_acta(acta, hoy))
	_check(lin.contains("Aliados: Medios de comunicación") and lin.contains("Enemigos: Contraloría"), "hoy: «El Chile que dejaste» lista aliados y enemigos (%s)" % lin)
	Idioma.aplicar("en")
	var lin_en := "\n".join(TarjetaLegado.lineas_acta(acta, hoy))
	Idioma.aplicar("es")
	_check(not lin_en.contains("Medios de comunicación") and not lin_en.contains("Contraloría"), "en inglés, los actores de «El Chile que dejaste» van traducidos (%s)" % lin_en)
	hoy.cerrar()
	for gob in ["gob_balmaceda_1886", "gob_ibanez_1927", "gob_allende_1970"]:
		var m := _motor(datos, gob)
		_fin(m, 70.0)
		var a := ActaLegado.armar(m)
		a["aliados"] = acta["aliados"]
		a["enemigos"] = acta["enemigos"]
		var la := "\n".join(TarjetaLegado.lineas_acta(a, m))
		_check(not la.contains("Aliados") and not la.contains("Enemigos") and not la.contains("Medios"), "%s: «El Chile que dejaste» no nombra actores de hoy (%s)" % [gob, la])
		m.cerrar()


func _sobreviviente(datos: Dictionary) -> void:
	## Repaso del 29-dic: en las épocas «sobreviviente» pide aprobación bajo el techo y un gobierno de al menos un año
	## (leyes.json › desenlaces › epoca_condiciones); hoy no cambia.
	var m := _motor(datos, "gob_prieto_1831")
	m.estado.turno_actual = m.mandato.turnos_mandato()
	m.mandato.finalizar("fin_mandato")
	var r := Desenlaces.resumen(m)
	var cond: Dictionary = datos["leyes"]["desenlaces"]["epoca_condiciones"]["sobreviviente"]
	for k in ["obras", "empresas", "traiciones", "rupturas", "rechazos", "region_dif"]:
		r[k] = 0
	r["crisis_ano"] = 6.5
	r["semanas"] = 523
	r["aprobacion"] = float(cond["aprobacion_max"]) - 10.0
	_check(Desenlaces.elegir(r, datos["leyes"]) == "sobreviviente", "1831: muchas emergencias y aprobación baja: «sobreviviente» (%s)" % Desenlaces.elegir(r, datos["leyes"]))
	r["aprobacion"] = 70.0
	_check(Desenlaces.elegir(r, datos["leyes"]) != "sobreviviente", "1831 con 70 %%: no «sobreviviente» (%s)" % Desenlaces.elegir(r, datos["leyes"]))
	r["aprobacion"] = float(cond["aprobacion_max"]) - 10.0
	r["semanas"] = int(cond["semanas_min"]) - 44
	_check(Desenlaces.elegir(r, datos["leyes"]) != "sobreviviente", "8 semanas con una emergencia: no «sobreviviente» (%s)" % Desenlaces.elegir(r, datos["leyes"]))
	r["epoca"] = false
	r["promesas"] = 2  # hoy hubo campaña (sin promesas gana «intrascendente»)
	r["aprobacion"] = 70.0
	_check(Desenlaces.elegir(r, datos["leyes"]) == "sobreviviente", "hoy no cambia: con 70 %% y muchas emergencias sigue «sobreviviente» (%s)" % Desenlaces.elegir(r, datos["leyes"]))
	m.cerrar()


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	var datos := Datos.cargar_todo()
	await _hurtado_1561(datos)
	await _golpe_1973(datos)
	_reeleccion(datos)
	_renuncia(datos)
	await _allende_1976(datos)
	await _sin_promesas(datos)
	_sobreviviente(datos)
	_distribucion(datos)
	if fallos > 0:
		print("test_fin_epoca: %d fallos" % fallos)
		quit(1)
		return
	print("test_fin_epoca OK")
	quit(0)
