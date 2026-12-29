class_name AvisoPoderes
extends RefCounted
## Week item 20 (29-dec-2026): the character's powers (mastery nodes, §R14) lived only inside the skill tree and nothing said when one was
## ready. The day screen now shows a one-line notice (the usual Toast ribbon over the hand) when a power becomes ready, once per readiness:
## it is not repeated while the power stays ready, and comes back only after the power is used and its recharge ends. Tapping it opens
## the powers (the read-only skill tree, whose powers card sits right under its header). It waits while something covers the day (the week curtain, the news,
## an event, the weekly assistant) and is shown when that closes. Presentation only: reads the engine, never writes the game state.

static var _motor_id := 0  # game the record below belongs to (a new or loaded game starts over)
static var _avisados: Dictionary = {}  # power id -> true: already announced and still ready


static func listos(motor: MotorTurno) -> Array[Dictionary]:
	## Powers ready to use now (government only): the ones the tree shows as «Usar».
	var res: Array[Dictionary] = []
	if motor.estado.etapa != "gobierno":
		return res
	for p in motor.mod.maestria.poderes():
		if int(p["semanas"]) == 0:
			res.append(p)
	return res


static func nuevos(motor: MotorTurno) -> Array[Dictionary]:
	## Ready powers not yet announced in this readiness. Forgets the ones that stopped being ready (used, recharging), so they are
	## announced again when they come back.
	if _motor_id != motor.get_instance_id():
		_motor_id = motor.get_instance_id()
		_avisados.clear()
	var ahora := listos(motor)
	var ids := {}
	for p in ahora:
		ids[String(p["id"])] = true
	for id in _avisados.keys():
		if not ids.has(id):
			_avisados.erase(id)
	return ahora.filter(func(p: Dictionary) -> bool: return not _avisados.has(String(p["id"])))


static func texto(lista: Array[Dictionary]) -> String:
	if lista.size() == 1:
		return Idioma.t("Tu poder «%s» está listo. Toca para usarlo.") % Idioma.t(String(lista[0]["nombre"]))
	return Idioma.t("Tienes %d poderes listos. Toca para verlos.") % lista.size()


static func en_dia(d: PantallaDia) -> void:
	## PantallaDia calls this (deferred) on every refresh. Using a power from the notice saves the game and redraws the day.
	if is_instance_valid(d) and d.is_inside_tree():
		anunciar(d.motor, d._avisar, d._capa, func() -> void:
			if is_instance_valid(d):
				d.accion_hecha.emit()
				d._refrescar())


static func anunciar(motor: MotorTurno, avisar: Callable, capa: Control, cambio: Callable) -> void:
	## Shows the notice if a power just became ready and nothing covers the day; otherwise waits for the cover to close.
	if not is_instance_valid(capa) or not capa.is_inside_tree():
		return
	var lista := nuevos(motor)
	if lista.is_empty():
		return
	var tapa := _tapa(capa)
	if tapa != null:
		if not tapa.has_meta("espera_poderes"):  # one retry per cover, however many refreshes happen under it
			tapa.set_meta("espera_poderes", true)
			tapa.tree_exited.connect(AvisoPoderes._reintentar.bind(motor, avisar, capa, cambio), CONNECT_ONE_SHOT)
		return
	if not Desbloqueos.pendientes(motor).is_empty():
		return  # the «Nuevo: …» tutorial notice goes first; this one comes at the next refresh
	for p in lista:
		_avisados[String(p["id"])] = true
	avisar.call(texto(lista), abrir.bind(capa, motor, cambio))


static func _reintentar(motor: MotorTurno, avisar: Callable, capa: Control, cambio: Callable) -> void:
	(func() -> void: anunciar(motor, avisar, capa, cambio)).call_deferred()  # the cover is still a child while it exits


static func _tapa(capa: Control) -> Control:
	## Something covering the day: any visible child of the overlay layer except the notice ribbon itself.
	for c in capa.get_children():
		if c is Control and not c is Toast and (c as Control).visible and not c.is_queued_for_deletion():
			return c
	return null


static func abrir(capa: Control, motor: MotorTurno, cambio: Callable) -> Control:
	## Full-screen view of the powers: the read-only skill tree (its powers card right under the header) and a close button.
	if not is_instance_valid(capa):
		return null
	var raiz := FilasUI.capa_opaca()
	raiz.name = "PoderesListos"
	var cerrar := func() -> void:
		raiz.queue_free()
		cambio.call()  # using a power spends moves: the day redraws
	raiz.set_meta("atras", cerrar)
	var mc := MarginContainer.new()
	mc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var lado := 20.0
	if Disposicion.activa():  # landscape: a centred reading column, like the day's panels
		lado = maxf(lado, (capa.get_viewport_rect().size.x - MarcoPanel.ANCHO_LECTURA) * 0.5)
	for l in ["left", "right"]:
		mc.add_theme_constant_override("margin_" + l, roundi(lado))
	mc.add_theme_constant_override("margin_top", roundi(maxf(24.0, Tema.margen_superior())))
	mc.add_theme_constant_override("margin_bottom", roundi(maxf(16.0, Tema.margen_inferior())))
	raiz.add_child(mc)
	var v := FilasUI.col(8)
	mc.add_child(v)
	var sec := SeccionHabilidades.crear(motor, false, Movimiento.intenso())  # «Reducir movimiento»: no staggered entrance
	sec.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sc := FilasUI.scroll(sec)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sc)
	var b := Tema.boton("Cerrar", Tema.PANEL, Tema.TEXTO, 15, 48)
	b.name = "CerrarPoderes"
	b.pressed.connect(cerrar)
	v.add_child(b)
	capa.add_child(raiz)
	return raiz
