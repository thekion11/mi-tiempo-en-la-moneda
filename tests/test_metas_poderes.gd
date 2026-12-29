extends SceneTree
## Week items 19 and 20 (29-dec-2026).
## 19: every goal in the internal-moves panel says how many cards it really unlocks (the cards whose availability names it, the same
## source buscar_meta grants from), how many of those enter the deck right now when some open only in later years, and a goal that
## unlocks none says so instead of claiming cards; also in English.
## 20: when a character power becomes ready, the day screen shows a notice once per readiness (not again while it stays ready, again after
## it is used and recharged); it waits while something covers the day; tapping it opens the powers, usable with 44 px targets at 390 and
## 1280 px; with «Reducir movimiento» the view has no staggered entrance. UI only: the game state is untouched by the notice.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO METAS_PODERES: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _cuadros(n: int) -> void:
	for i in range(n):
		await process_frame


func _correr() -> void:
	Tutorial.ruta = "user://preferencias_metas_poderes.json"
	var datos := Datos.cargar_todo()
	await _metas(datos)
	await _poderes(datos)
	await _dia(datos)
	print("PRUEBA METAS Y PODERES SUPERADA" if _fallos == 0 else "PRUEBA METAS Y PODERES: %d fallos" % _fallos)
	quit(1 if _fallos > 0 else 0)


func _esperadas(m: MotorTurno, meta_id: String) -> int:
	## Independent count: catalog cards whose availability names the goal, not played, whose year window is not over.
	var anio := m.gabinete.anio_gobierno()
	var n := 0
	for c: Dictionary in m.catalogo_cartas:
		var d: Variant = c.get("disponibilidad", null)
		if not d is Dictionary or d.get("meta", null) == null or String(d["meta"]) != meta_id or m.estado.cartas_ejecutadas.has(String(c["id"])):
			continue
		if d.get("anio_hasta", null) != null and anio > int(d["anio_hasta"]):
			continue
		n += 1
	return n


func _rotulos(panel: Node) -> Array:
	return panel.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.has_meta("cartas_meta"))


func _metas(datos: Dictionary) -> void:
	var m := AyudaV2.gobierno(datos, 1919)
	var con := 0
	var sin := 0
	var total := 0
	for id in m.movimientos.metas:
		var n := _esperadas(m, String(id))
		_check(m.movimientos.cartas_de_meta(String(id)).size() == n, "«%s»: cartas_de_meta da %d, el catálogo %d" % [id, m.movimientos.cartas_de_meta(String(id)).size(), n])
		total += n
		if n > 0:
			con += 1
		else:
			sin += 1
	print("metas con cartas: %d (%d cartas); sin cartas: %d" % [con, total, sin])
	_check(con > 0 and sin > 0 and total > con, "hay metas que dan varias cartas y metas que no dan ninguna")
	var panel: Control = PanelInternos.crear(m, func(_t: String) -> void: pass, func() -> void: pass)
	root.add_child(panel)
	await _cuadros(1)
	var disp := m.movimientos.metas_disponibles()
	var rot := _rotulos(panel)
	_check(rot.size() == disp.size(), "cada meta disponible tiene su rótulo de cartas (%d de %d)" % [rot.size(), disp.size()])
	var vio_cero := false
	var vio_mas := false
	var vio_parcial := false
	for i in range(mini(rot.size(), disp.size())):
		var n := _esperadas(m, String(disp[i]["id"]))
		var t := String((rot[i] as Label).text)
		_check(int(rot[i].get_meta("cartas_meta")) == n, "«%s» muestra %d cartas y da %d" % [disp[i]["id"], int(rot[i].get_meta("cartas_meta")), n])
		var ya := int(rot[i].get_meta("cartas_meta_ya"))
		_check(ya == m.movimientos.cartas_de_meta_ya(String(disp[i]["id"])).size() and ya <= n, "«%s»: %d ya disponibles de %d" % [disp[i]["id"], ya, n])
		if n > 0 and ya < n:
			vio_parcial = true
			_check(t.ends_with(" · desbloquea %s (%s; el resto, en años siguientes)" % [Tema.cuantos(n, "carta", "cartas"), Tema.cuantos(ya, "ya disponible", "ya disponibles")]), "«%s» (parcial): «%s»" % [disp[i]["id"], t])
		elif n > 0:
			vio_mas = true
			_check(t.ends_with(" · desbloquea " + Tema.cuantos(n, "carta", "cartas")), "«%s»: «%s»" % [disp[i]["id"], t])
		else:
			vio_cero = true
			_check(t.ends_with(" · no desbloquea cartas") and not t.contains(" · desbloquea "), "«%s» no da cartas y dice: «%s»" % [disp[i]["id"], t])
	_check(vio_cero and vio_mas, "entre las disponibles hay metas con y sin cartas")
	print("metas con cartas que se abren en años siguientes: %s" % ("sí" if vio_parcial else "no en este año"))
	var todos := panel.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	_check(not todos.any(func(t: String) -> bool: return t.contains("Cumplirlas desbloquea cartas")), "el panel ya no dice que todas desbloquean cartas")
	panel.queue_free()
	# The count is what buscar_meta really grants: every counted card open this year enters the deck, nothing else does.
	var elegida := ""
	for meta in disp:
		if _esperadas(m, String(meta["id"])) > 0:
			elegida = String(meta["id"])
			break
	m.estado.internos_actual = 9
	m.estado.indicadores["capital"] = 90.0
	var previstas := m.movimientos.cartas_de_meta(elegida)
	var previstas_ya := m.movimientos.cartas_de_meta_ya(elegida)
	var r := m.buscar_meta(elegida)
	_check(bool(r["ok"]), "se cumple «%s» (%s)" % [elegida, r])
	var dadas: Array = r.get("desbloqueadas", [])
	_check(dadas.all(func(c: String) -> bool: return previstas.has(c)), "lo que entrega está contado (%s ⊆ %s)" % [dadas, previstas])
	_check(dadas.size() == previstas_ya.size() and dadas.all(func(c: String) -> bool: return previstas_ya.has(c)), "«ya disponibles» es justo lo que entra al mazo (%s = %s)" % [dadas, previstas_ya])
	var anio := m.gabinete.anio_gobierno()
	for c in previstas:
		var d: Dictionary = m._cartas_por_id[c]["disponibilidad"]
		if d.get("anio_desde", null) == null or int(d["anio_desde"]) <= anio:
			_check(dadas.has(c), "la carta contada «%s», abierta este año, entra al mazo" % c)
	# English: no Spanish left in the new texts.
	Idioma.aplicar("en")
	var m2 := AyudaV2.gobierno(datos, 1920)
	var pe: Control = PanelInternos.crear(m2, func(_t: String) -> void: pass, func() -> void: pass)
	root.add_child(pe)
	await _cuadros(1)
	for l: Label in _rotulos(pe):
		_check(not l.text.contains("desbloquea") and not l.text.contains("disponible") and not l.text.contains("años") and l.text.contains("unlocks"), "en inglés: «%s»" % l.text)
		if int(l.get_meta("cartas_meta_ya")) < int(l.get_meta("cartas_meta")):
			_check(l.text.contains("available now; the rest in later years)"), "en inglés, parcial: «%s»" % l.text)
	_check(pe.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text.contains("Some unlock cards")), "la cabecera de metas está en inglés")
	pe.queue_free()
	Idioma.aplicar("es")
	LiberarMotor.liberar(m2)
	LiberarMotor.liberar(m)


func _motor_poder(datos: Dictionary, semilla: int) -> MotorTurno:
	var m := AyudaV2.gobierno(datos, semilla)
	for _i in range(2):  # past the first-day government help
		m.terminar_turno()
	m.estado.extra["habilidad"] = {"nodos": ["ges_1", "ges_2", "ges_3", "ges_4", "ges_5"], "hitos": {}}
	return m


func _poderes(datos: Dictionary) -> void:
	var m := _motor_poder(datos, 2020)
	var capa := Control.new()
	capa.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(capa)
	var avisos: Array = []
	var cambios := [0]
	var avisar := func(t: String, destino: Callable = Callable()) -> void: avisos.append([t, destino])
	var cambio := func() -> void: cambios[0] += 1
	var huella := m.estado.calcular_huella()
	var nombre := String(m.mod.maestria.poderes()[0]["nombre"])
	AvisoPoderes.anunciar(m, avisar, capa, cambio)
	_check(avisos.size() == 1 and String(avisos[0][0]).contains(nombre) and (avisos[0][1] as Callable).is_valid(), "un poder listo se avisa y el aviso se toca (%s)" % [avisos])
	_check(m.estado.calcular_huella() == huella, "el aviso no toca el estado")
	AvisoPoderes.anunciar(m, avisar, capa, cambio)
	m.terminar_turno()
	AvisoPoderes.anunciar(m, avisar, capa, cambio)
	_check(avisos.size() == 1, "mientras sigue listo no se repite, ni a la semana siguiente (%d avisos)" % avisos.size())
	# Tap: the powers open, usable.
	for tam: Vector2i in [Vector2i(390, 844), Vector2i(1280, 720)]:
		Disposicion.escritorio = tam.x > 700
		root.content_scale_size = Disposicion.base(tam) if tam.x > tam.y else tam
		root.size = tam
		var vista: Control = (avisos[0][1] as Callable).call()
		await _cuadros(3)
		_check(vista != null and vista.get_parent() == capa and vista.name == "PoderesListos", "%s: tocar el aviso abre los poderes" % tam)
		var bs: Array = vista.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.has_meta("poder"))
		_check(bs.size() == 1 and not (bs[0] as Button).disabled, "%s: el poder se puede usar desde ahí" % tam)
		for b: Button in vista.find_children("*", "Button", true, false):
			if b.is_visible_in_tree() and (b.has_meta("poder") or b.name == "CerrarPoderes"):
				var r := b.get_global_rect()
				_check(r.size.y >= 44.0 and r.size.x >= 44.0 and r.end.x <= root.content_scale_size.x + 1.0, "%s: «%s» mide %s y cabe" % [tam, b.name, r])
		(vista.find_child("CerrarPoderes", true, false) as Button).pressed.emit()
		await _cuadros(2)
	Disposicion.escritorio = false
	_check(cambios[0] == 2, "cerrar la vista redibuja el día (%d)" % cambios[0])
	# Use the power: no notice while it recharges, a new one when it is back.
	_check(bool(m.mod.maestria.usar_poder("ges_5")["ok"]), "se usa el poder")
	AvisoPoderes.anunciar(m, avisar, capa, cambio)
	_check(avisos.size() == 1, "recargando no se avisa")
	var tope := m.mod.maestria.recarga_restante("ges_5") + 2
	while m.mod.maestria.recarga_restante("ges_5") > 0 and tope > 0 and m.estado.etapa == "gobierno":
		m.terminar_turno()
		tope -= 1
	_check(m.mod.maestria.recarga_restante("ges_5") == 0, "el poder vuelve")
	var tapa := ColorRect.new()
	capa.add_child(tapa)
	AvisoPoderes.anunciar(m, avisar, capa, cambio)
	AvisoPoderes.anunciar(m, avisar, capa, cambio)
	_check(avisos.size() == 1, "con algo encima del día, el aviso espera")
	tapa.queue_free()
	await _cuadros(3)
	_check(avisos.size() == 2 and String(avisos[1][0]).contains(nombre), "al cerrarse lo de encima, el poder de vuelta se avisa una vez (%d)" % avisos.size())
	# Reduced motion: no staggered entrance.
	Movimiento.forzado = 1
	Ajustes.reducir = true
	var v2: Control = AvisoPoderes.abrir(capa, m, cambio)
	var sec: Array = v2.find_children("*", "VBoxContainer", true, false).filter(func(n: Node) -> bool: return n.has_meta("habilidades"))
	_check(sec.size() == 1 and not bool(sec[0].get_meta("animar")), "con «Reducir movimiento» la vista entra sin escalonar")
	Ajustes.reducir = false
	Movimiento.forzado = -1
	v2.queue_free()
	# Outside government there are no powers to announce.
	var mc := _motor_poder(datos, 2021)
	mc.estado.etapa = "campana"
	_check(AvisoPoderes.listos(mc).is_empty(), "en campaña no hay poderes que avisar")
	capa.queue_free()
	await _cuadros(1)
	LiberarMotor.liberar(mc)
	LiberarMotor.liberar(m)


func _dia(datos: Dictionary) -> void:
	## The real day screen shows the notice on its ribbon, and tapping it opens the powers over the day.
	var m := _motor_poder(datos, 2022)
	var nombre := Idioma.t(String(m.mod.maestria.poderes()[0]["nombre"]))
	for tam: Vector2i in [Vector2i(390, 844), Vector2i(1280, 720)]:
		Disposicion.escritorio = tam.x > 700
		root.content_scale_size = Disposicion.base(tam) if tam.x > tam.y else tam
		root.size = tam
		var d := PantallaDia.new()
		d.reabrir = true
		d.motor = m
		d.datos = datos
		d.geo = Datos.leer_json("res://data/geo/regiones_mapa.json")
		root.add_child(d)
		d.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		await _cuadros(5)
		var t := d._toast
		if tam.x < 700:
			_check(t.visible and t.text.contains(nombre) and t.mouse_filter == Control.MOUSE_FILTER_STOP, "%s: el día avisa el poder listo («%s»)" % [tam, t.text])
			var ev := InputEventMouseButton.new()
			ev.button_index = MOUSE_BUTTON_LEFT
			ev.pressed = false
			t._gui_input(ev)
			await _cuadros(2)
			_check(d._capa.find_child("PoderesListos", false, false) != null, "%s: tocar el aviso abre los poderes sobre el día" % tam)
		else:
			_check(not (t.visible and t.text.contains(nombre)), "%s: rearmar el día no repite el aviso" % tam)
		d.queue_free()
		await _cuadros(2)
	Disposicion.escritorio = false
	LiberarMotor.liberar(m)
