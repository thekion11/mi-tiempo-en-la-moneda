class_name VidaIconos
extends RefCounted
## Leves movimientos de íconos: el de la pestaña que se abre, la insignia del menú y los distintivos con número. Cada uno ocurre una
## vez por un motivo (se eligió, se entró, llegó algo nuevo); no hay bucles. Con «Reducir movimiento» o sin animaciones quedan quietos.

const LATIDOS := 3  # veces que late un distintivo cuando hay algo nuevo


static func pestana(b: Control, ic: Control) -> void:
	## Pestaña abierta: el filo dorado se abre desde el centro y el ícono da un salto pequeño.
	b.set_meta("filo", 1.0)
	b.draw.connect(func() -> void:
		var w := 28.0 * float(b.get_meta("filo"))
		b.draw_rect(Rect2((b.size.x - w) * 0.5, 0, w, 3), Tema.ORO))
	if not Movimiento.intenso():
		return
	b.set_meta("filo", 0.0)
	b.tree_entered.connect(func() -> void:
		var tw := b.create_tween().set_parallel(true)
		tw.tween_method(func(t: float) -> void:
			b.set_meta("filo", t)
			b.queue_redraw(), 0.0, 1.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_method(func(t: float) -> void:
			ic.pivot_offset = ic.size * 0.5
			ic.scale = Vector2.ONE * (1.0 + 0.22 * sin(PI * t)), 0.0, 1.0, 0.34).set_trans(Tween.TRANS_SINE), CONNECT_ONE_SHOT)


static func insignia(c: Control) -> void:
	## La estrella de la insignia del menú gira hasta su sitio al entrar.
	var st := c.get_child(0) as Control if c.get_child_count() > 0 else null
	if st == null or not Movimiento.intenso():
		return
	st.pivot_offset = st.size * 0.5
	st.rotation = -TAU * 0.4
	st.scale = Vector2.ONE * 0.4
	c.tree_entered.connect(func() -> void:
		var tw := st.create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(st, "rotation", 0.0, 0.7).set_delay(0.2)
		tw.tween_property(st, "scale", Vector2.ONE, 0.7).set_delay(0.2), CONNECT_ONE_SHOT)


static func atencion(d: Control) -> void:
	## El distintivo late LATIDOS veces y se queda quieto. Con «Reducir movimiento» solo cambia un instante de tono.
	if d == null or not d.is_inside_tree() or not Movimiento.activo():
		return
	if d.has_meta("_tw_atencion") and is_instance_valid(d.get_meta("_tw_atencion")):
		(d.get_meta("_tw_atencion") as Tween).kill()
	d.scale = Vector2.ONE
	d.self_modulate = Color.WHITE
	var tw := d.create_tween()
	d.set_meta("_tw_atencion", tw)
	if not Movimiento.intenso():
		tw.tween_property(d, "self_modulate", Color(1.25, 1.25, 1.25), 0.2)
		tw.tween_property(d, "self_modulate", Color.WHITE, 0.5)
		return
	for i in range(LATIDOS):
		tw.tween_method(func(t: float) -> void:
			d.pivot_offset = d.size * 0.5
			d.scale = Vector2.ONE * (1.0 + 0.28 * sin(PI * t)), 0.0, 1.0, 0.32)
		tw.tween_interval(0.22)
	tw.tween_callback(func() -> void: d.scale = Vector2.ONE)
