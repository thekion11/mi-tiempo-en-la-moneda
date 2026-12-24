class_name CarreraAnimar
extends RefCounted
## Entradas del modo «Carrera desde cero», cada una acorde a su importancia: un evento cae y se asienta, un resultado de elección crece, la
## llamada de La Moneda hace sonar el teléfono, la interpelación sacude, el epílogo se escribe de a poco. Se mueve `offset_transform` (solo
## dibujo): nada cambia de lugar para el toque ni para el contenedor, y los botones responden desde el primer cuadro. Cada entrada ocurre
## una vez (PantallaCarrera.vistas). Con «Reducir movimiento», solo fundidos; sin animaciones, el estado final.


static func tarjeta(c: Control, tipo: String, demora: float = 0.0) -> void:
	if not Movimiento.activo():
		return
	match tipo:
		"evento":
			_mover(c, Vector2(0.0, -26.0), -1.6, 1.0, 0.42, demora)
		"votacion", "campana":
			_mover(c, Vector2(26.0, 0.0), 0.0, 1.0, 0.34, demora)
		"resultado":
			_mover(c, Vector2.ZERO, 0.0, 0.84, 0.5, demora)
		"oferta":
			_mover(c, Vector2(0.0, 26.0), 0.0, 0.97, 0.4, demora)
			sonar_telefono(c.find_child("Medallon", true, false) as Control)
		"interpelacion":
			_mover(c, Vector2.ZERO, 0.0, 1.05, 0.3, demora)
			_sacudir(c)
		"epilogo":
			_fundir(c, demora, 0.5)
			var col := c.find_child("Contenido", true, false)
			if col != null:
				Movimiento.escalonar(col, demora + 0.15, 0.1)
			return
		_:
			_mover(c, Vector2(0.0, 14.0), 0.0, 1.0, 0.3, demora)
	_opciones(c, demora + 0.1)


static func _opciones(c: Control, demora: float) -> void:
	## Las filas que se eligen llegan de a una, sin esperar a que termine la tarjeta.
	var i := 0
	for f in c.find_children("*", "CarreraFila", true, false):
		_mover(f as Control, Vector2(18.0, 0.0), 0.0, 1.0, 0.24, demora + 0.045 * float(mini(i, 7)))
		i += 1


static func _fundir(c: Control, demora: float, dur: float) -> void:
	c.modulate.a = 0.0
	c.create_tween().tween_property(c, "modulate:a", 1.0, dur).set_delay(demora)


static func _mover(c: Control, desde: Vector2, grados: float, escala: float, dur: float, demora: float) -> void:
	_fundir(c, demora, minf(dur, Movimiento.BASE))
	if not Movimiento.intenso():
		return
	c.offset_transform_enabled = true
	var poner := func(t: float) -> void:
		c.offset_transform_pivot = c.size * 0.5
		c.offset_transform_position = desde * (1.0 - t)
		c.offset_transform_rotation = deg_to_rad(grados) * (1.0 - t)
		c.offset_transform_scale = Vector2.ONE * lerpf(escala, 1.0, t)
	poner.call(0.0)
	var tw := c.create_tween()
	tw.tween_method(poner, 0.0, 1.0, dur).set_delay(demora).set_trans(Tween.TRANS_BACK if escala < 1.0 or grados != 0.0 else Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void: c.offset_transform_enabled = false)


static func _sacudir(c: Control) -> void:
	## Golpe de alarma: la tarjeta tiembla dos veces y se tiñe de coral un instante.
	if not Movimiento.intenso():
		return
	c.self_modulate = Color.WHITE.lerp(Tema.BAJA, 0.55)
	var tw := c.create_tween()
	tw.tween_property(c, "self_modulate", Color.WHITE, 0.8)
	var m := c.find_child("Contenido", true, false) as Control
	if m == null:
		return
	m.offset_transform_enabled = true
	var t2 := m.create_tween()
	t2.tween_method(func(t: float) -> void: m.offset_transform_position = Vector2(sin(t * TAU * 4.0) * 5.0 * (1.0 - t), 0.0), 0.0, 1.0, 0.45)
	t2.tween_callback(func() -> void: m.offset_transform_enabled = false)


static func sonar_telefono(m: Control) -> void:
	## El medallón tiembla dos veces, como un teléfono.
	if m == null or not Movimiento.intenso():
		return
	m.offset_transform_enabled = true
	var tw := m.create_tween()
	tw.tween_interval(0.35)
	tw.tween_method(func(t: float) -> void:
		m.offset_transform_pivot = m.size * 0.5
		var golpe := 1.0 if fmod(t, 0.5) < 0.3 else 0.0
		m.offset_transform_rotation = deg_to_rad(13.0) * sin(t * TAU * 11.0) * golpe * (1.0 - t * 0.5), 0.0, 1.0, 1.1)
	tw.tween_callback(func() -> void: m.offset_transform_enabled = false)


static func golpe(c: Control, demora: float = 0.0) -> void:
	## Un distintivo cae desde grande y se asienta (medallón de un hito, logro nuevo).
	if Movimiento.activo() and c != null:
		_mover(c, Vector2.ZERO, -14.0, 2.0, 0.36, demora)


static func barrido(p: Control, desde_y: float) -> void:
	## Pasó un semestre: una franja de luz cruza la pantalla bajo la cabecera, sin recibir toques.
	if not Movimiento.intenso():
		return
	var caja := Control.new()
	caja.name = "Barrido"
	caja.clip_contents = true
	caja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caja.position = Vector2(0.0, desde_y)
	caja.size = Vector2(p.size.x, maxf(0.0, p.size.y - desde_y))
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.offsets = PackedFloat32Array([0.0, 0.85, 1.0])
	g.gradient.colors = PackedColorArray([Color(Tema.ORO, 0.0), Color(Tema.ORO, 0.2), Color(Tema.CREMA, 0.0)])
	var luz := TextureRect.new()
	luz.texture = g
	luz.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	luz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	luz.size = Vector2(190.0, caja.size.y)
	luz.position.x = -190.0
	caja.add_child(luz)
	p.add_child(caja)
	var tw := caja.create_tween()
	tw.tween_property(luz, "position:x", caja.size.x, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(caja.queue_free)


static func al_ver(c: Control, accion: Callable) -> void:
	## Hace `accion` cuando el control ya está a la vista (lo que quedó más abajo en la lista espera a que se llegue a él). Sin animaciones, al tiro.
	if not Movimiento.activo():
		accion.call()
		return
	var lanzar := func() -> void:
		var tw := c.create_tween().set_loops()
		tw.tween_callback(func() -> void:
			if a_la_vista(c):
				tw.kill()
				accion.call())
		tw.tween_interval(0.08)
	if c.is_inside_tree():
		lanzar.call()
	else:
		c.tree_entered.connect(lanzar, CONNECT_ONE_SHOT)


static func a_la_vista(c: Control) -> bool:
	if not c.is_visible_in_tree() or c.size.y < 1.0:
		return false
	var r := c.get_global_rect()
	var y := r.position.y + minf(r.size.y * 0.5, 60.0)
	if y < 0.0 or y > c.get_viewport_rect().size.y:
		return false
	var p := c.get_parent()
	while p != null:
		if p is ScrollContainer:
			var v := (p as Control).get_global_rect()
			return y >= v.position.y and y <= v.end.y
		p = p.get_parent()
	return true


static func pestana(b: Control) -> void:
	## La pestaña que se abre: su ícono da un salto pequeño.
	if b == null or not Movimiento.intenso():
		return
	var ic := b.find_children("*", "TextureRect", true, false)
	if not ic.is_empty():
		_mover(ic[0] as Control, Vector2(0.0, -5.0), 0.0, 0.7, 0.3, 0.0)


static func novedad(fila: Control, demora: float, hito: bool) -> void:
	## Un hecho nuevo de tu vida se suma a la lista cuando la tarjeta está a la vista; un hito además golpea su medallón.
	if not Movimiento.activo():
		return
	fila.modulate.a = 0.0
	al_ver(fila, func() -> void:
		_mover(fila, Vector2(-16.0, 0.0), 0.0, 1.0, 0.3, demora)
		if hito:
			golpe(fila.find_child("Medallon", true, false) as Control, demora + 0.12))


static func paso(p: Control, cabecera: Control) -> void:
	## Cierre de semestre: la franja de luz cruza la pantalla y la fecha nueva entra desde la derecha.
	if not Movimiento.activo():
		return
	barrido(p, cabecera.get_global_rect().end.y - p.get_global_rect().position.y)
	var sem := cabecera.find_child("Semestre", true, false) as Control
	if sem != null:
		_mover(sem, Vector2(30.0, 0.0), 0.0, 1.0, 0.4, 0.05)
		sem.self_modulate = Tema.ORO
		sem.create_tween().tween_property(sem, "self_modulate", Color.WHITE, 1.2)
