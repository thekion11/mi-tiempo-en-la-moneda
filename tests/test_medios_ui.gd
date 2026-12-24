extends SceneTree
## Medios interactivos en la pestaña Prensa (docs/DECISIONES.md › «Medios interactivos»): la filtración con sus tres respuestas, la franja de
## relación con cada medio, cada titular con su pieza de estilo propio y su nota que se abre, la réplica y el avisaje que se registran como
## entradas «ext» del módulo medios, el resultado que aparece arriba, toques de 44 px o más, coma decimal, inglés sin fugas y «Reducir
## movimiento» sin latidos.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO MEDIOS UI: ", msg)


func _gobierno(d: Dictionary) -> MotorTurno:
	## Bot hasta una semana con una filtración abierta y un titular hostil (o la semana 120).
	var resp: Array[Dictionary] = []
	for p in d["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	var m := Partida.crear(d, 33, GeneradorPartido.construir_partido("Movimiento Cívico Austral", "MCA", "metropolitana", resp, d["ideologia"]))
	Bots.jugar_previa(m)
	for _s in range(int(d["leyes"]["hemiciclo"]["semanas_campana"])):
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	Bots.elegir(m, d, "codicioso", rng)
	while m.estado.etapa == "gobierno" and m.estado.turno_actual < 120:
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
		var f := m.mod.medios.filtracion()
		var hostil := m.mod.prensa.titulares(m.mod.prensa.ultima()).any(func(t: Dictionary) -> bool: return String(t["tono"]) == "hostil")
		if not f.is_empty() and String(f["r"]) == "" and hostil:
			break
	m.estado.pa_actual = maxi(m.estado.pa_actual, 4)
	return m


func _botones_44(nodo: Node, donde: String) -> void:
	for b in nodo.find_children("*", "Button", true, false):
		if (b as Button).visible:
			_check((b as Button).get_combined_minimum_size().y >= 44.0, "%s: «%s» mide menos de 44 px" % [donde, (b as Button).name])


func _ext_medios(m: MotorTurno) -> int:
	return m.estado.entradas.filter(func(e: Dictionary) -> bool: return String(e.get("tipo", "")) == "ext" and String(e.get("modulo", "")) == "medios").size()


func _correr() -> void:
	var d := Datos.cargar_todo()
	var m := _gobierno(d)
	var f := m.mod.medios.filtracion()
	_check(not f.is_empty() and String(f["r"]) == "", "la partida de prueba llega a una filtración abierta")
	var hostil := ""
	for t in m.mod.prensa.titulares(m.mod.prensa.ultima()):
		if String(t["tono"]) == "hostil" and hostil == "":
			hostil = String(t["medio"])
	_check(hostil != "", "hay un titular hostil")
	var vista := PanelPrensa.crear_vista(m, func(_t: String) -> void: pass)
	root.add_child(vista)
	var pest := vista.find_child("PestanaPrensa", true, false) as Button
	_check(pest != null and pest.find_child("Marca", false, false) != null, "la pestaña Prensa lleva la marca de algo por responder")
	pest.pressed.emit()
	await process_frame
	var panel := vista.find_child("PanelPrensa", true, false)
	_check(panel.find_child("Filtracion", true, false) != null, "la tarjeta de la filtración está arriba")
	for op in MediosAccion.RESPUESTAS:
		_check(panel.find_child("Filtracion_" + op, true, false) is Button, "respuesta «%s»" % op)
	var rel := panel.find_child("RelacionMedios", true, false)
	_check(rel != null and rel.find_children("Relacion_*", "", true, false).size() == (m.mod.prensa.cfg()["medios"] as Array).size(), "una celda de relación por medio")
	_check(panel.find_child("Portada", true, false) != null and panel.find_children("Pieza_*", "", true, false).size() == (m.mod.prensa.cfg()["medios"] as Array).size() - 1, "portada y una pieza por cada otro medio")
	_botones_44(panel, "prensa")
	_check((panel as Control).get_combined_minimum_size().x <= 360.0, "la pestaña cabe en 390 px de ancho (mínimo %d)" % roundi((panel as Control).get_combined_minimum_size().x))
	# la nota del titular hostil se abre y trae la réplica con su probabilidad
	var ab := panel.find_child("AbrirNota_" + hostil, true, false) as Button
	_check(ab != null, "el titular hostil se puede abrir")
	ab.pressed.emit()
	await process_frame
	var br := panel.find_child("Replica_" + hostil, true, false) as Button
	_check(br != null and not br.disabled, "la nota abierta ofrece la réplica")
	_check(panel.find_child("Avisaje_" + hostil, true, false) is Button, "y el avisaje")
	_botones_44(panel, "nota abierta")
	_check((panel as Control).get_combined_minimum_size().x <= 360.0, "con la nota abierta también cabe en 390 px (mínimo %d)" % roundi((panel as Control).get_combined_minimum_size().x))
	var antes := _ext_medios(m)
	br.pressed.emit()
	await process_frame
	_check(_ext_medios(m) == antes + 1, "la réplica queda en el registro como entrada ext del módulo medios")
	_check(panel.find_child("ResultadoMedios", true, false) != null, "el resultado aparece arriba")
	_check(m.mod.medios.replicas().has(hostil), "la réplica cuenta para esta semana")
	_check(panel.find_child("Replica_" + hostil, true, false) == null, "no se puede pedir dos veces al mismo medio")
	var bf := panel.find_child("Filtracion_explicar", true, false) as Button
	if bf != null and not bf.disabled:
		bf.pressed.emit()
		await process_frame
		_check(m.mod.medios.filtracion().is_empty(), "explicar con datos cierra la filtración")
		_check(panel.find_child("Filtracion", true, false) == null, "la tarjeta de la filtración desaparece")
		_check(not (pest.find_child("Marca", false, false) as Control).visible, "y la marca de la pestaña se apaga")
		_check(m.mod.medios.historial().any(func(x: Dictionary) -> bool: return String(x["k"]) == "explicar"), "y queda en el historial")
	var punto := RegEx.create_from_string("\\d\\.\\d(?!\\d)|\\d\\.\\d\\d(?!\\d)")
	for l in panel.find_children("*", "Label", true, false):
		_check(punto.search((l as Label).text) == null, "sin punto decimal: «%s»" % (l as Label).text.left(60))
	vista.queue_free()
	# el replay da lo mismo
	var rep := Partida.reproducir(d, m.estado.exportar_guardado())
	_check(rep.estado.calcular_huella() == m.estado.calcular_huella(), "el replay de la partida con réplica y filtración da la misma huella")
	rep.cerrar()
	# inglés: la pestaña sin fugas de español en lo nuevo
	Idioma.aplicar("en")
	MediosAccionUI.abierta = hostil
	var en := PanelPrensa.crear(m)
	root.add_child(en)
	var textos := ""
	for l in en.find_children("*", "Label", true, false):
		textos += (l as Label).text + "\n"
	for s in ["Tu relación con los medios", "Poner avisaje estatal", "Leer la nota", "Cerrar la nota", "Lo último con los medios", "Relación con"]:
		_check(not textos.contains(s), "inglés: sin «%s»" % s)
	_check(textos.contains("Your relationship with the media"), "inglés: la franja traducida")
	en.queue_free()
	Idioma.aplicar("es")
	MediosAccionUI.abierta = ""
	# letra ×1,5 (Android «Máxima»): la pestaña con una nota abierta sigue cabiendo en 390 px
	Ajustes.escala_prueba = 1.5
	MediosAccionUI.abierta = hostil
	var grande := PanelPrensa.crear(m)
	root.add_child(grande)
	var col_g := grande.find_child("PanelPrensa", true, false) as Control
	_check(col_g.get_combined_minimum_size().x <= 360.0, "con letra ×1,5 cabe en 390 px (mínimo %d)" % roundi(col_g.get_combined_minimum_size().x))
	grande.queue_free()
	Ajustes.escala_prueba = 0.0
	MediosAccionUI.abierta = ""
	# «Reducir movimiento»: nada late
	Movimiento.forzado = 1
	Ajustes.reducir = true
	_check(not Movimiento.intenso(), "con «Reducir movimiento» no hay efectos fuertes")
	Ajustes.reducir = false
	Movimiento.forzado = -1
	m.cerrar()
	print("test_medios_ui: %s (%d fallos)" % ["OK" if _fallos == 0 else "FALLA", _fallos])
	quit(0 if _fallos == 0 else 1)


func _init() -> void:
	_correr.call_deferred()
