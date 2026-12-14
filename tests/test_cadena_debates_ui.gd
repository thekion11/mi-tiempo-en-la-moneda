extends SceneTree
## Cadena nacional y debate por la interfaz (game/componentes/cadena_debate_ui.gd): el aviso de la cola abre la charla, los tres pasos
## del discurso terminan en una cadena dada (la aprobación cambia y la cola sigue una sola vez), el debate se juega ronda a ronda hasta
## el resultado con caras del elenco (moderadora y rival con su id) y el Despacho ofrece la carta «Cadena nacional y debates».

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO CADENA UI: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _dlg(dia: PantallaDia) -> DialogoPersonaje:
	var res: DialogoPersonaje = null
	for h in dia._capa.get_children():
		if h is DialogoPersonaje and not h.is_queued_for_deletion():
			res = h
	return res


func _elegir(dia: PantallaDia, k: int) -> void:
	var d := _dlg(dia)
	_check(d != null, "hay una charla abierta para elegir %d" % k)
	if d == null:
		return
	if not d.con_opciones():
		d.saltar()  # con las opciones ya a la vista, «Saltar» cierra
	_check(d.con_opciones() and d.opciones.size() > k, "la charla muestra sus opciones")
	d.elegir(k)
	await process_frame
	await process_frame


func _terminar(dia: PantallaDia) -> void:
	for _i in range(12):
		var d := _dlg(dia)
		if d == null:
			return
		d.saltar()
		await process_frame
		await process_frame


func _correr() -> void:
	Tutorial.marcar_visto()
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var m := AyudaV2.gobierno(main.datos, 7)
	m.mod.agendas.cargar(main.datos["elenco_ampliado"])
	for _i in range(6):
		m.terminar_turno()
	m.ultimos_eventos = []
	main.motor = m
	main.mostrar_dia()
	await process_frame
	var dia: PantallaDia = main._pantalla
	# Cadena ofrecida tras una crisis: aviso -> tema -> tono -> cierre -> discurso -> la cola sigue una vez.
	m.mod.cadena._st()["ult_op"] = -1000
	var ev: Dictionary = m.mod.cadena.eventos_semana([{"id": "evt_ext_terremoto", "titulo": "Terremoto en la zona central"}])[0]
	var veces := [0]
	var fin := func() -> void: veces[0] += 1
	var ap := m.estado.ind("aprobacion")
	CadenaDebateUI.aviso(dia, ev, fin)
	await process_frame
	await _elegir(dia, 0)
	_check(_dlg(dia) != null and veces[0] == 0, "preparar el discurso abre los temas sin seguir la cola")
	await _elegir(dia, 0)
	await _elegir(dia, 0)
	await _elegir(dia, 2)
	_check(m.estado.extra["cadena"]["op"].is_empty() and (m.estado.extra["cadena"]["hist"] as Array).size() >= 1, "el discurso se dio")
	_check(not is_equal_approx(m.estado.ind("aprobacion"), ap), "la aprobación cambió con la cadena")
	var d := _dlg(dia)
	var con_cara := false
	if d != null:
		for k in range(8):
			d.tocar()
			d.tocar()
			if d.personaje() != null and d.personaje().id != "" and d.personaje().id != "jugador":
				con_cara = true
	_check(con_cara, "reacciona un personaje del elenco con su cara")
	await _terminar(dia)
	_check(veces[0] == 1, "la cola sigue una sola vez tras la cadena (%d)" % veces[0])
	# Debate: aceptar, tres rondas, resultado.
	var sem := m.eventos.semana_abs()
	m.mod.debate._st()["pend"] = {"id": "deb_proyecto_%d" % sem, "motivo": "proyecto", "ref": "Sala cuna universal", "rival": "irarrazabal",
		"temas": ["proyecto", "economia", "regiones"], "sem": sem, "vence": sem + 1, "ronda": 0, "pts": 0.0, "tonos": [], "etapa": "gobierno"}
	veces[0] = 0
	CadenaDebateUI.aviso(dia, {"id": "debate_x", "descripcion": "Te retan a un debate.", "debate": {"id": "x", "motivo": "proyecto", "rival": "irarrazabal"}}, fin)
	await process_frame
	_check(_dlg(dia).opciones.size() == 3, "la invitación ofrece aceptar, más tarde y rechazar")
	await _elegir(dia, 0)
	var vio_rival := false
	d = _dlg(dia)
	for _k in range(3):
		d.tocar()
		vio_rival = vio_rival or (d.personaje() != null and d.personaje().id == "irarrazabal")
	_check(vio_rival, "el ataque lo dice la rival con su cara")
	for r in range(3):
		await _elegir(dia, 3)  # tender la mano
		if r < 2:
			await _elegir(dia, 0)  # siguiente ronda
	_check(m.mod.debate.pendiente().is_empty(), "el debate terminó")
	var hubo := false
	for a in m.estado.registro_acciones:
		if String(a["tipo"]) == "debate":
			hubo = true
	_check(hubo, "el resultado del debate quedó en el registro")
	await _terminar(dia)
	_check(veces[0] == 1, "la cola sigue una sola vez tras el debate (%d)" % veces[0])
	# Despacho: la carta de la cadena está entre las áreas.
	_check(Despacho.areas(m).any(func(a: Dictionary) -> bool: return String(a["id"]) == "cadena"), "el Despacho ofrece la cadena nacional")
	_check(not CadenaDebateUI.opciones_despacho(dia).is_empty(), "el Despacho tiene opciones de cadena")
	print("test_cadena_debates_ui: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)
