extends SceneTree
## Inauguraciones con detalle (dueño, 23-dic-2026: «cuando un proyecto se inagura debemos ir a romper el liston o ver en una cinematica
## el proyecto a detalle, sobretodo el trasnporte publico»): toda obra del catálogo cae en una familia, las del Comité en la de la tabla,
## los botones y textos por familia, marcadores reemplazados en los dos idiomas (con nombres del jugador con llaves o «%»), una sola
## cinemática por semana, saltar con un toque y `al_terminar` una vez, nada que bloquee sin animaciones, maquetas dentro del tope y nada
## de esto entra en la huella ni cambia el motor.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _foto(m: MotorTurno) -> String:
	return JSON.stringify([m.estado.obras_en_curso, m.estado.obras_terminadas, m.estado.indicadores, m.estado.lineas_jugador, m.obras.rng.state, m.estado.entradas.size()])


func _correr() -> void:
	Idioma.aplicar("es")
	var d := Datos.cargar_todo()
	var m := AyudaV2.gobierno(d, 20261223)
	var huella := Datos.huella(d)
	var familias := FamiliaObra.ids()
	_check(familias.size() == 32 and familias.has("generica") and familias.has("metro_subterraneo"), "las 32 familias del diseño (%d)" % familias.size())

	# --- 1. Toda obra del catálogo cae en una familia existente; las del Comité, en la de la tabla ---
	var cuenta := {}
	var cine := 0
	var n := 0
	for c in d["cartas"]:
		if not c.has("obra") or c["obra"] == null:
			continue
		var fid := FamiliaObra.de({"id": "c_" + String(c["id"]), "nombre": String(c["obra"]["nombre"]), "carta_id": String(c["id"])}, m)
		_check(familias.has(fid), "la carta %s cae en una familia (%s)" % [c["id"], fid])
		cuenta[fid] = int(cuenta.get(fid, 0)) + 1
		cine += 1 if FamiliaObra.cinematica(fid) else 0
		n += 1
	for ci in d["sectra"]["ciudades"]:
		if String(ci.get("region_id", "")) == "":
			continue
		for i in range(ci.get("proyectos", []).size()):
			var p: Dictionary = ci["proyectos"][i]
			var fid := FamiliaObra.de({"id": "s_%s_%d" % [ci["id"], i], "nombre": String(p["nombre"]), "sectra": "x"}, m)
			_check(familias.has(fid) and bool(FamiliaObra.familia(fid)["para_sectra"]), "SECTRA «%s» cae en una familia de calles (%s)" % [p["nombre"], fid])
			cuenta[fid] = int(cuenta.get(fid, 0)) + 1
			cine += 1 if FamiliaObra.cinematica(fid) else 0
			n += 1
	var tabla := {"prop_metro_suroriente": ["metro_subterraneo", "metro_viaducto", "metro_subterraneo"], "prop_metro_norte": ["metro_subterraneo", "metro_viaducto", "metro_subterraneo"],
		"prop_tren_valparaiso": ["tren_rapido", "tren", "corredor_buses"], "prop_buses_maipu": ["corredor_buses", "corredor_buses", "corredor_buses"],
		"prop_tranvia_oriente": ["tranvia", "tranvia", "tranvia"]}
	var variantes := 0
	for prop in tabla:
		for k in range(3):
			var v: String = ["A", "B", "C"][k]
			var fid := FamiliaObra.de({"id": "p_%s_%s" % [prop, v], "nombre": "Obra · %s" % v, "propuesta": prop, "variante": v}, m)
			_check(fid == String(tabla[prop][k]), "%s variante %s es %s (%s)" % [prop, v, tabla[prop][k], fid])
			cine += 1 if FamiliaObra.cinematica(fid) else 0
			variantes += 1
	_check(variantes == 15, "las 15 variantes del Comité")
	_check(not cuenta.has("generica"), "ninguna obra del catálogo queda en la genérica (%s)" % [cuenta.get("generica", 0)])
	_check(n + variantes >= 1000 and cine >= 100, "más de mil obras y un centenar con cinemática (%d obras, %d con cinemática)" % [n + variantes, cine])
	m.estado.entradas.append({"tipo": "aprobar_propuesta", "prop": "prop_metro_norte", "variante": "M", "custom": {"base": "B"}})
	_check(FamiliaObra.de({"id": "pm", "nombre": "Mi trazado", "propuesta": "prop_metro_norte", "variante": "M"}, m) == "metro_viaducto", "la «M» usa la familia de su base")
	m.estado.entradas.pop_back()

	# --- 2. Casos cuidados y botones ---
	var casos := {"Nuevo medio de pago del transporte": "gestion", "Estudio de prefactibilidad del tren": "estudio", "Construcción Nuevo Cementerio Municipal": "cementerio",
		"Hospital de Puente Alto": "hospital", "Liceo Bicentenario de Ovalle": "escuela", "Extensión Línea 7 del Metro": "metro_subterraneo", "Teleférico Bicentenario": "teleferico"}
	for nom in casos:
		_check(FamiliaObra.por_nombre(nom) == String(casos[nom]), "«%s» es %s (%s)" % [nom, casos[nom], FamiliaObra.por_nombre(nom)])
	for fid in ["gestion", "estudio"]:
		_check(FamiliaObra.boton(fid) != Idioma.t("Cortar la cinta"), "%s no dice «Cortar la cinta» (%s)" % [fid, FamiliaObra.boton(fid)])
		_check(not FamiliaObra.cinematica(fid), "%s no lleva cinemática" % fid)
	_check(FamiliaObra.boton("escuela") == "Tocar la campana" and FamiliaObra.boton("buses_electricos") == "Dar el primer viaje", "botones por familia")
	_check(FamiliaObra.sobria(m, "cementerio") and not FamiliaObra.sobria(m, "hospital"), "el cementerio va sobrio; un hospital en gobierno normal, no")

	# --- 3 y 4. Marcadores: ninguno sin reemplazar, en los dos idiomas, con y sin estaciones; nombres con llaves o «%» intactos ---
	m.estado.lineas_jugador.append({"id": "P1", "nombre": "Línea {ultima} 100%", "nombre_propio": true, "prop": "prop_metro_suroriente", "variante": "A",
		"nombres_estaciones": ["Plaza {primera}", "50% Norte", "%s{linea}", "Los Aromos"], "trazado": [[0.2, 0.3], [0.5, 0.5], [0.7, 0.8]], "estaciones": [], "estado": "operativa"})
	var antes := _foto(m)
	var comite := {"id": "obra_c", "nombre": "Metro suroriente · A", "propuesta": "prop_metro_suroriente", "variante": "A", "linea": "P1", "region": "metropolitana",
		"dias_totales": 2100, "retrasos": 2}
	var carta := {"id": "obra_k", "nombre": "Nuevo Tranvía de Prueba (etapa 1)", "region": "valparaiso", "dias_totales": 140, "retrasos": 5}
	var vals_con := FamiliaObra.valores(comite, m)
	var vals_sin := FamiliaObra.valores(carta, m)
	_check(bool(vals_con["con_estaciones"]) and not bool(vals_sin["con_estaciones"]), "la obra del Comité trae estaciones y la carta no")
	_check(String(vals_con["linea"]) == "Línea {ultima} 100%" and String(vals_con["primera"]) == "Plaza {primera}", "los nombres del jugador pasan tal cual")
	_check(String(vals_sin["linea"]) == "Tranvía de Prueba", "{linea} de una carta: sin paréntesis ni «Nuevo» (%s)" % vals_sin["linea"])
	for idioma in ["es", "en"]:
		Idioma.aplicar(idioma)
		for fid in familias:
			var fam := FamiliaObra.familia(fid)
			for vals in [vals_con, vals_sin]:
				var textos: Array[String] = [FamiliaObra.corto(fid, vals)]
				for tm in fam.get("tomas", []):
					textos.append(FamiliaObra.texto_toma(tm, vals))
				for txt in textos:
					var limpio := txt
					for nom in ["Línea {ultima} 100%", "Plaza {primera}", "%s{linea}"]:
						limpio = limpio.replace(nom, "")
					_check(txt != "" and not limpio.contains("{") and not limpio.contains("}"), "[%s] %s sin marcadores sueltos: «%s»" % [idioma, fid, txt])
				if idioma == "en" and not fam.get("tomas", []).is_empty():
					_check(FamiliaObra.texto_toma(fam["tomas"][0], vals) != String(fam["tomas"][0]["texto"]) or not String(fam["tomas"][0]["texto"]).contains(" "), "[en] %s traducido" % fid)
		for cual in [true, false]:
			var r := FamiliaObra.remate(carta, m, cual)
			_check(r != "" and not r.contains("{"), "[%s] remate sin marcadores (%s)" % [idioma, r])
	Idioma.aplicar("es")
	var t_sub := FamiliaObra.texto_toma(FamiliaObra.familia("metro_subterraneo")["tomas"][3], vals_con)
	_check(t_sub == "4 estaciones, de Plaza {primera} a Los Aromos.", "el túnel nombra tus estaciones tal cual (%s)" % t_sub)
	_check(FamiliaObra.llenar("{linea} y {ultima}", {"linea": "{ultima}", "ultima": "Fin"}) == "{ultima} y Fin", "una sola pasada: el nombre no se vuelve a reemplazar")
	_check(FamiliaObra.remate(carta, m, true) == "La obra queda en servicio.", "tono sobrio: solo el remate sobrio")
	_check(FamiliaObra.remate(carta, m, false) == "Con 5 semanas de retraso, pero llegó.", "retraso de 5 semanas: «Con 5 semanas de retraso…» (%s)" % FamiliaObra.remate(carta, m, false))

	# --- Maquetas: tope de cajas, cámaras por toma, tomas sin huecos ---
	for fid in familias:
		var p := MaquetaPiezas.construir(fid)
		_check(p.total() <= MaquetaPiezas.MAX_CAJAS, "%s: %d cajas (tope %d)" % [fid, p.total(), MaquetaPiezas.MAX_CAJAS])
		_check(p.vacia() == (fid == "generica"), "%s trae maqueta propia (la genérica usa la de siempre)" % fid)
		var tomas: Array = FamiliaObra.familia(fid).get("tomas", [])
		_check(tomas.is_empty() != FamiliaObra.cinematica(fid), "%s: tomas solo si lleva cinemática" % fid)
		var hasta := 0.0
		for tm in tomas:
			_check(is_equal_approx(float(tm["desde"]), hasta), "%s: las tomas siguen sin huecos" % fid)
			hasta = float(tm["hasta"])
			_check(p.camaras.has(String(tm["camara"])), "%s: hay cámara para la toma «%s»" % [fid, tm["camara"]])
		_check(tomas.is_empty() or is_equal_approx(hasta, 1.0), "%s: las tomas llegan a 1" % fid)
	var vista := MaquetaObra.crear("metro_subterraneo")
	root.add_child(vista)
	vista.poner_t(0.5)
	vista.camara_toma("tunel", 0.5)
	_check(vista.llamadas() <= 12, "la maqueta del Metro dibuja en %d llamadas (tope 12)" % vista.llamadas())
	_check(vista.find_children("*", "SubViewport", true, false).size() == 1, "un solo SubViewport por maqueta")
	vista.queue_free()

	# --- 6. Tres obras en una semana: una sola cinemática (la de más días) ---
	var semana := [{"id": "a", "nombre": "Hospital Regional", "dias_totales": 900}, {"id": "b", "nombre": "Nuevo tren a Melipilla", "dias_totales": 300},
		{"id": "c", "nombre": "Corredor de buses Gran Avenida", "dias_totales": 700}]
	_check(FamiliaObra.elegir_cinematica(semana, m) == 2, "de tres obras, la cinemática es la del corredor (la de transporte más larga)")
	var con := 0
	for i in range(semana.size()):
		var ina := Inauguracion.crear(m, semana[i], i, 3, [], Callable(), i == FamiliaObra.elegir_cinematica(semana, m))
		con += 1 if ina.con_cinematica else 0
		ina.free()
	_check(con == 1, "una sola ceremonia de la semana lleva cinemática (%d)" % con)

	# --- 5. Tocar salta y al_terminar corre una vez ---
	Movimiento.forzado = 1
	var capa := Control.new()
	capa.size = Vector2(390, 844)
	root.add_child(capa)
	var veces := [0]
	var cin := CinematicaObra.mostrar(capa, m, comite, func() -> void: veces[0] += 1)
	_check(cin != null, "con animaciones, el Metro del Comité abre su cinemática")
	await process_frame
	if cin != null:
		_check(cin.completa and cin.duracion() == CinematicaObra.DURACION_COMPLETA, "la obra del Comité va completa")
		var toque := InputEventMouseButton.new()
		toque.button_index = MOUSE_BUTTON_LEFT
		toque.pressed = true
		cin.gui_input.emit(toque)
		cin.salir()
		cin.gui_input.emit(toque)
	await create_timer(0.6).timeout
	_check(veces[0] == 1, "al_terminar corre una sola vez (%d)" % veces[0])
	_check(capa.get_child_count() == 0, "la cinemática se libera al saltarla")
	var corta := CinematicaObra.tramos_de(FamiliaObra.familia("metro_subterraneo")["tomas"], false, false)
	_check(corta.size() == 3 and String(corta[1]["toma"]["camara"]) == "tren_entra", "la corta: primera, la del medio y la última toma")
	var dos := CinematicaObra.tramos_de(FamiliaObra.familia("ciclovia")["tomas"], false, false)
	_check(dos.size() == 2, "con dos tomas, la corta no repite ninguna")

	# --- 7. Sin animaciones y sin pantalla no se abre nada que bloquee ---
	Movimiento.forzado = 0
	var listo := [false]
	_check(CinematicaObra.mostrar(capa, m, comite, func() -> void: listo[0] = true) == null and bool(listo[0]), "sin animaciones no hay cinemática y la semana sigue al tiro")
	var cer := Inauguracion.crear(m, comite, 0, 1, [], func() -> void: listo[0] = false, true)
	capa.add_child(cer)
	await process_frame
	var b := cer.find_child("BotonCinta", true, false) as Button
	_check(b != null and b.text == "Cortar la cinta", "el Metro corta la cinta")
	b.pressed.emit()
	await process_frame
	_check(capa.find_child("CinematicaObra", true, false) == null and b.text == "Seguir", "sin animaciones, cortar no abre la cinemática y queda «Seguir»")
	b.pressed.emit()
	_check(not bool(listo[0]), "«Seguir» continúa")
	var hosp := Inauguracion.crear(m, {"id": "h", "nombre": "Hospital de Prueba", "region": "antofagasta", "dias_totales": 400}, 0, 1, [], Callable())
	capa.add_child(hosp)
	await process_frame
	_check(hosp.find_child("VerDetalle", true, false) != null, "un hospital ofrece «Ver a detalle»")
	_check((hosp.find_child("BotonCinta", true, false) as Button).text == "Abrir las puertas", "el hospital abre las puertas")
	_check((hosp.find_child("TextoCorto", true, false) as Label).text == "Se atiende al primer paciente.", "y dice su texto corto")
	hosp.queue_free()
	Movimiento.forzado = -1
	capa.queue_free()
	var vacia := Control.new()
	root.add_child(vacia)
	var fin_directo := [false]
	Inauguracion.mostrar(vacia, m, func() -> void: fin_directo[0] = true)
	_check(bool(fin_directo[0]) and vacia.get_child_count() == 0, "sin pantalla (headless) no se abre la ceremonia")
	vacia.queue_free()

	# --- 8. Solo presentación: el motor y la huella no cambian ---
	_check(_foto(m) == antes, "clasificar, armar maquetas, ceremonias y cinemáticas no cambia el motor")
	m.estado.lineas_jugador.pop_back()
	_check(Datos.huella(Datos.cargar_todo()) == huella, "la huella de los datos no cambia")
	_check(not Datos.ARCHIVOS.has("inauguraciones") and not Datos.EXTRAS.has("inauguraciones.json"), "data/inauguraciones.json queda fuera de la huella")
	await process_frame
	if _fallos == 0:
		print("INAUGURACIONES OK")
	quit(0 if _fallos == 0 else 1)
