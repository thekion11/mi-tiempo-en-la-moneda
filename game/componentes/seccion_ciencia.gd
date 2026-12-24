class_name SeccionCiencia
extends RefCounted
## Investigación de tecnologías en la pestaña «Ciencia» del panel Gabinete (V3-25) (docs/DISENO_SISTEMAS_V3.md §B, V3-24; autorizado por el dueño el
## 4-dic-2026). Arriba, siempre a la vista, los cupos y los programas en curso; debajo se desliza el árbol (ArbolTecnologias). Un toque en un nodo
## abre su detalle (DetalleTecnologia), que es donde se investiga o se cancela. Solo lee y llama a motor.mod.tecnologias.

static var _volver: Dictionary = {}  # tras investigar o cancelar el panel se rehace: por dónde iba la lista y qué nodo se tocó


static func crear(motor: MotorTurno, avisar: Callable, al_cambio: Callable) -> Control:
	var mt := motor.mod.tecnologias
	var volver := _volver
	_volver = {}
	var raiz := FilasUI.col(8)
	raiz.name = "SeccionCiencia"
	raiz.size_flags_vertical = Control.SIZE_EXPAND_FILL  # llena el panel: solo se desliza el árbol, no los cupos
	var sc := ScrollContainer.new()
	sc.name = "DeslizarCiencia"
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.follow_focus = true
	sc.custom_minimum_size.y = 180.0
	var abrir := func(id: String) -> void: _abrir(raiz, sc, motor, id, avisar, al_cambio)
	raiz.add_child(_arriba(motor, abrir))
	var col := FilasUI.col(10)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var arbol := ArbolTecnologias.crear(motor, abrir)
	col.add_child(Tema.etiqueta("Al terminar, cada programa desbloquea cartas y empuja la economía. Toca una tecnología para ver su detalle.", 11, Tema.TEXTO_SUAVE))
	col.add_child(_atajos(arbol, sc))
	col.add_child(arbol)
	var nodos: Dictionary = motor.catalogo_leyes.get("puntos_habilidad", {}).get("nodos", {})
	if nodos.has("ges_ciencia") and not motor.mod.habilidad.comprados().has("ges_ciencia"):
		col.add_child(Tema.etiqueta(Idioma.t("El nodo «%s» del árbol de habilidades abre un segundo programa a la vez.") % Idioma.t(String(nodos["ges_ciencia"]["nombre"])), 11, Tema.TEXTO_SUAVE))
	if nodos.has("ges_laboratorio") and not motor.mod.habilidad.comprados().has("ges_laboratorio"):  # §R14
		col.add_child(Tema.etiqueta(Idioma.t("El nodo «%s» abre un tercer programa a la vez y la rama Frontera.") % Idioma.t(String(nodos["ges_laboratorio"]["nombre"])), 11, Tema.TEXTO_SUAVE))
	col.add_child(FilasUI.nota("Programas, plazos y costos ilustrativos."))
	sc.add_child(col)
	raiz.add_child(sc)
	arbol.acomodado.connect(func() -> void: _al_abrir.call_deferred(sc, arbol, volver), CONNECT_ONE_SHOT)
	return raiz


static func _al_abrir(sc: ScrollContainer, arbol: ArbolTecnologias, volver: Dictionary) -> void:
	## Con el árbol ya medido: vuelve a donde estaba, o va a lo recién completado, y recién entonces entra lo que se ve.
	if not is_instance_valid(sc) or not sc.is_inside_tree():
		return
	await sc.get_tree().process_frame
	if not is_instance_valid(sc) or not is_instance_valid(arbol):
		return
	var tocado: Control = arbol.nodos.get(String(volver.get("tec", "")), null)
	if not volver.is_empty():
		sc.scroll_vertical = int(volver["y"])
		if tocado != null:
			Movimiento.latido(tocado, 1.06)
			if Disposicion.escritorio:
				tocado.grab_focus()
	else:
		if not arbol.recientes.is_empty():
			ir_a(sc, arbol.nodos[arbol.recientes[0]], false)
		arbol.entrar()
	arbol.celebrar()


static func ir_a(sc: ScrollContainer, c: Control, suave: bool = true) -> void:
	## Desliza la lista hasta dejar `c` cerca del borde de arriba.
	var y := maxi(0, roundi(c.get_global_rect().position.y - sc.get_global_rect().position.y) + sc.scroll_vertical - 24)
	if suave and Movimiento.intenso():
		sc.create_tween().tween_property(sc, "scroll_vertical", y, Movimiento.BASE + 0.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		sc.scroll_vertical = y


static func _abrir(raiz: Control, sc: ScrollContainer, motor: MotorTurno, id: String, avisar: Callable, al_cambio: Callable) -> void:
	var d := DetalleTecnologia.crear(motor, id, avisar, func(tec: String) -> void:
		if is_instance_valid(sc):
			_volver = {"tec": tec, "y": sc.scroll_vertical}
		al_cambio.call())
	d.cerrado.connect(func(_tec: String) -> void:
		var n := raiz.find_child("Tec_" + id, true, false) as Control if is_instance_valid(raiz) else null
		if n != null and Disposicion.escritorio:  # el foco vuelve al nodo que lo abrió
			n.grab_focus.call_deferred())
	var id_d := d.get_instance_id()  # por número: el detalle suele cerrarse mucho antes que la sección
	raiz.tree_exiting.connect(func() -> void:
		if is_instance_id_valid(id_d):
			(instance_from_id(id_d) as Node).queue_free(), CONNECT_ONE_SHOT)
	var panel: Control = raiz
	while panel.get_parent() is Control and not (panel is PanelGestion):
		panel = panel.get_parent()
	HojasGestion.montar(raiz, d)
	if not panel.is_ancestor_of(d):
		d.desde(panel)


static func _arriba(motor: MotorTurno, abrir: Callable) -> Control:
	## Cupos en uso y programas en curso: una ficha por cupo, tocable si tiene programa.
	var mt := motor.mod.tecnologias
	var baja := Tema.pantalla_baja() and not Disposicion.activa()  # teléfono bajo: una sola línea con las medallas, para que el árbol tenga sitio
	var col: BoxContainer = HBoxContainer.new() if baja or Disposicion.activa() else VBoxContainer.new()
	col.add_theme_constant_override("separation", 12 if col is HBoxContainer else 6)
	var cupo := Tema.etiqueta(Idioma.t("En curso: %d de %s") % [mt.activos().size(), Tema.cuantos(mt.cupos(), "programa", "programas")], 13, Tema.ORO, true)
	cupo.name = "CuposCiencia"
	cupo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if col is HBoxContainer:
		cupo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(cupo)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 6)
	var ids: Array = mt.activos().keys()
	for i in range(maxi(mt.cupos(), ids.size())):
		fila.add_child(_ficha(mt, String(ids[i]), abrir, baja) if i < ids.size() else _libre(baja))
	if not baja:
		fila.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fila.size_flags_stretch_ratio = 3.0
	col.add_child(fila)
	return FilasUI.tarjeta(col, FilasUI.HONDO, Tema.ORO.darkened(0.35))


static func _ficha(mt: MotorTecnologias, id: String, abrir: Callable, chica: bool) -> Button:
	var t := mt.definicion(id)
	var falta := mt.semanas_restantes(id)
	var b := Button.new()
	b.name = "EnCurso_" + id
	b.custom_minimum_size = Vector2(Tema.TACTIL, 48.0)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_contents = true
	for s in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(s, Tema.caja(Tema.PANEL.lightened(0.14 if s == "hover" else 0.06), 12))
	b.add_theme_stylebox_override("focus", Tema.foco())
	var f := HBoxContainer.new()
	f.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	f.offset_left = 5.0
	f.offset_right = -4.0
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.add_theme_constant_override("separation", 6)
	f.add_child(MarcaTecnologia.crear(String(t["rama"]), "activa", 1.0 - float(falta) / maxf(1.0, float(t["semanas"])), 34.0))
	var c := FilasUI.col(0)
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for l in [[Idioma.t(String(t["nombre"])), 11, Tema.TEXTO, true], [Tema.cuantos(falta, "semana", "semanas"), 10, Tema.TEXTO_SUAVE, false]]:
		var e := Tema.etiqueta_corta(l[0], Tema.tam_corta(l[1]), l[2], l[3])
		e.clip_text = true
		e.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		c.add_child(e)
	f.add_child(c)
	c.visible = not chica
	if chica:
		b.custom_minimum_size = Vector2(Tema.TACTIL, Tema.TACTIL)
	b.add_child(f)
	b.accessibility_name = "%s. %s" % [Idioma.t(String(t["nombre"])), NodoTecnologia.dicho(mt, t)]
	b.pressed.connect(func() -> void: abrir.call(id))
	return b


static func _libre(chica: bool) -> Control:
	## Cupo sin programa: hueco punteado.
	var l := Tema.etiqueta("Libre" if chica else "Cupo libre", 10 if chica else 11, Tema.TEXTO_SUAVE)
	l.custom_minimum_size = Vector2(Tema.TACTIL * maxf(1.0, Ajustes.escala_texto()), Tema.TACTIL) if chica else Vector2(0.0, 48.0)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.draw.connect(func() -> void:
		var r := Rect2(Vector2.ONE, l.size - Vector2(2, 2))
		var q := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
		for i in range(4):
			l.draw_dashed_line(q[i], q[(i + 1) % 4], MarcaTecnologia.APAGADO, 1.5, 6.0))
	return l


static func _atajos(arbol: ArbolTecnologias, sc: ScrollContainer) -> Control:
	## Un botón por rama que lleva a su bloque.
	var fila := HBoxContainer.new()
	fila.name = "AtajosRamas"
	fila.add_theme_constant_override("separation", 6)
	for rama in arbol.trazado.ramas:
		var b := Button.new()
		b.name = "IrRama_" + rama
		b.custom_minimum_size = Vector2(Tema.TACTIL, Tema.TACTIL)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for s in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(s, Tema.caja(Tema.PANEL.lightened(0.12) if s == "hover" else Tema.PANEL, 12))
		b.add_theme_stylebox_override("focus", Tema.foco())
		b.draw.connect(func() -> void: MarcaTecnologia.icono(b, rama, b.size * 0.5, 24.0, MarcaTecnologia.color_rama(rama)))
		var cab: Control = arbol._cabeceras[rama]
		b.tooltip_text = Idioma.t("Ir a la rama %s") % String(cab.get_meta("nombre"))
		b.pressed.connect(func() -> void:
			ir_a(sc, cab)
			Movimiento.latido(cab, 1.03))
		fila.add_child(b)
	return fila
