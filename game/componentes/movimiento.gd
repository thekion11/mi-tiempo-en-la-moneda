class_name Movimiento
extends RefCounted
## Sistema de movimiento de la dirección visual v4 (lienzo de Claude Design «Dirección visual v4», 25-nov-2026):
## entradas escalonadas, presión de botones, halo del botón principal, cifras que cuentan, barras que se llenan.
## Solo presentación (nunca toca sim/). Se apaga con Ajustes › Animaciones, con «Ahorro de batería» y en modo headless: las pruebas
## miden siempre el estado final, sin escalas ni desplazamientos a medio camino.

const RAPIDO := 0.12  # toque, presión de botón
const BASE := 0.26  # entrar a una pantalla, hojas
const ENFASIS := 0.7  # cifras que cuentan, barras que se llenan
const PASO := 0.04  # separación entre hijos de una entrada escalonada
const HUNDIDO := 0.95  # escala de un botón presionado
const ALZA := 16.0  # píxeles que sube una pantalla al entrar


static var forzado: int = -1  # solo pruebas: -1 automático, 0 apagado, 1 encendido (tests/test_movimiento.gd)


static func activo() -> bool:
	if Ajustes.ahorro:  # ahorro de batería: sin animaciones decorativas, ni siquiera forzadas
		return false
	if forzado >= 0:
		return forzado == 1
	return Ajustes.animaciones and DisplayServer.get_name() != "headless"


static func intenso() -> bool:
	## Efectos fuertes (temblores, golpes de cámara, destellos, partículas). Ajustes › «Reducir movimiento» los quita
	## y deja las animaciones suaves (fundidos, cifras que cuentan, barras).
	return activo() and not Ajustes.reducir


static func lector() -> bool:
	## Hay un lector de pantalla activo: las cifras no cuentan (cada cuadro sería un anuncio distinto), se pone el valor final.
	return Ajustes.lector_activo()


static func toca_redibujar(nodo: Object, delta: float, hz: float = 30.0) -> bool:
	## Limita el redibujado de las capas animadas (pulsos, focos, motas) a `hz` cuadros por segundo: en teléfonos
	## de 60 o 120 Hz no hace falta repintar todo cada cuadro. Guarda el acumulado en el propio nodo.
	if Ajustes.ahorro:  # ahorro de batería: las capas vivas se repintan a lo sumo 10 veces por segundo
		hz = minf(hz, 10.0)
	var acum := float(nodo.get_meta("_acum_redibujo", 0.0)) + delta
	if acum < 1.0 / hz:
		nodo.set_meta("_acum_redibujo", acum)
		return false
	nodo.set_meta("_acum_redibujo", 0.0)
	return true


static func entrar_pantalla(p: Control) -> void:
	## La pantalla nueva se funde y sube unos píxeles (salida cúbica). Sin animaciones, aparece de inmediato.
	if not activo():
		p.modulate.a = 1.0
		return
	p.modulate.a = 0.0
	var tw := p.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(p, "modulate:a", 1.0, BASE)
	if not intenso():  # «Reducir movimiento»: solo el fundido
		return
	p.position.y = ALZA
	tw.tween_property(p, "position:y", 0.0, BASE + 0.08)


static func aparecer(c: Control, demora: float = 0.0, dur: float = BASE) -> void:
	## Un bloque se funde y crece de 0,96 a 1 desde su centro (seguro dentro de contenedores: no toca su posición).
	if c == null:
		return
	if c.has_meta("_tw_aparecer"):  # repetida antes de terminar: parte del estado final de la anterior, no de donde iba
		var viejo: Variant = c.get_meta("_tw_aparecer")
		if is_instance_valid(viejo) and (viejo as Tween).is_valid():
			c.modulate.a = float(c.get_meta("_alfa_aparecer", 1.0))
			c.scale = Vector2.ONE
		_matar(c, "_tw_aparecer")
	if not activo():
		return
	var alfa := c.modulate.a
	c.modulate.a = 0.0
	var tw := c.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	c.set_meta("_tw_aparecer", tw)
	c.set_meta("_alfa_aparecer", alfa)
	tw.tween_property(c, "modulate:a", alfa, dur).set_delay(demora)
	if not intenso():  # «Reducir movimiento»: solo el fundido
		return
	tw.tween_method(func(t: float) -> void:
		c.pivot_offset = c.size * 0.5
		c.scale = Vector2.ONE * lerpf(0.96, 1.0, t), 0.0, 1.0, dur).set_delay(demora)


static func escalonar(cont: Node, demora: float = 0.0, paso: float = PASO, max_hijos: int = 14) -> void:
	## Entrada escalonada de los hijos visibles de un contenedor (los que pasan de `max_hijos` entran juntos).
	if not activo() or cont == null:
		return
	var i := 0
	for h in cont.get_children():
		if h is Control and (h as Control).visible:
			aparecer(h, demora + paso * float(mini(i, max_hijos)))
			i += 1


static func presion(b: BaseButton) -> void:
	## El botón se hunde a 0,95 al tocarlo y rebota al soltarlo. Se engancha una vez por botón (main.gd lo hace con todos).
	if b.has_meta("_presion") or b.has_meta("sin_presion"):
		return
	b.set_meta("_presion", true)
	b.button_down.connect(func() -> void: _escalar(b, HUNDIDO, RAPIDO, false))
	b.button_up.connect(func() -> void: _soltar(b))
	if not (b is Button and (b as Button).flat):  # las pestañas de la barra ya responden con su filo dorado (VidaIconos)
		EcoBoton.al_pulsar(b)


static func _soltar(b: BaseButton) -> void:
	## Vuelve a su sitio: el del ratón encima si sigue ahí. Un toque muy corto (el dedo apenas roza) alcanza a hundirse antes de volver.
	if not is_instance_valid(b) or not b.is_inside_tree():
		return
	if b.disabled:  # la acción lo dejó deshabilitado: tampoco conserva el realce del ratón
		_realce_raton(b, false)
	var reposo := 1.03 if bool(b.get_meta("_encima", false)) and _cabe(b, 0.015) else 1.0
	var falta := clampf((b.scale.x - HUNDIDO) / (1.0 - HUNDIDO), 0.0, 1.0) * 0.06
	_escalar(b, reposo, 0.24, true, falta)


static func _escalar(c: Control, e: float, dur: float, rebote: bool, hundir: float = 0.0) -> void:
	## `hundir`: segundos para terminar de hundirse antes de ir a `e` (0 = directo).
	if not is_instance_valid(c) or not c.is_inside_tree():
		return
	_matar(c, "_tw_escala")
	if not intenso():  # apagado o «Reducir movimiento»: el botón conserva su tamaño (el cambio de color del estilo ya avisa del toque)
		c.scale = Vector2.ONE
		return
	c.pivot_offset = c.size * 0.5
	var tw := c.create_tween()
	c.set_meta("_tw_escala", tw)
	if hundir > 0.005:
		tw.tween_property(c, "scale", Vector2.ONE * HUNDIDO, hundir)
	tw.tween_property(c, "scale", Vector2.ONE * e, dur).set_trans(Tween.TRANS_BACK if rebote else Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


static func _matar(n: Object, clave: String) -> void:
	## Detiene la animación anterior del mismo tipo: dos a la vez sobre la misma propiedad dejarían el nodo a medio camino.
	if n.has_meta(clave):
		var tw: Variant = n.get_meta(clave)
		if is_instance_valid(tw):
			(tw as Tween).kill()
		n.remove_meta(clave)


static func sobrevolar(b: BaseButton) -> void:
	## Ratón encima o foco del teclado: el botón crece un 3 % y se aclara un poco; al salir vuelve. Una vez por botón (main.gd).
	if b.has_meta("_sobrevuelo") or b.has_meta("sin_presion"):
		return
	b.set_meta("_sobrevuelo", true)
	b.mouse_entered.connect(func() -> void:
		if not b.disabled:
			_realce_raton(b, true))
	b.mouse_exited.connect(func() -> void: _realce_raton(b, false))
	b.focus_entered.connect(func() -> void:
		if b.has_focus(true) and not b.disabled:  # solo el foco visible (teclado o mando); el del toque no cuenta
			_realce_raton(b, true))
	b.focus_exited.connect(func() -> void: _realce_raton(b, false))


static func _realce_raton(b: BaseButton, encima: bool) -> void:
	if not is_instance_valid(b) or not b.is_inside_tree() or bool(b.get_meta("_encima", false)) == encima:
		return
	b.set_meta("_encima", encima)
	_matar(b, "_tw_luz")
	var luz := Color(1.1, 1.1, 1.1) if encima else Color.WHITE
	if not activo():
		b.self_modulate = Color.WHITE
		return
	var tw := b.create_tween()
	b.set_meta("_tw_luz", tw)
	tw.tween_property(b, "self_modulate", luz, RAPIDO)
	_escalar(b, 1.03 if encima and _cabe(b, 0.015) else 1.0, RAPIDO, false)


static func _cabe(c: Control, crece: float) -> bool:
	## ¿Puede crecer esa fracción por lado sin que lo corte una lista desplazable o una caja que recorta? (Si no, solo se aclara.)
	var r := c.get_global_rect()
	r = r.grow_individual(r.size.x * crece, r.size.y * crece, r.size.x * crece, r.size.y * crece)
	var p := c.get_parent()
	while p is Control:
		if (p is ScrollContainer or (p as Control).clip_contents) and not (p as Control).get_global_rect().grow(1.0).encloses(r):
			return false
		p = p.get_parent()
	return true


static func deslizar(c: Control, desde: Vector2, demora: float = 0.0, dur: float = BASE) -> void:
	## Entra desplazándose desde `desde` (píxeles respecto de su sitio) mientras se funde. Solo para nodos FUERA de contenedores.
	## Con «Reducir movimiento» queda solo el fundido.
	if c == null:
		return
	if c.has_meta("_tw_deslizar"):  # repetida a medio camino: parte de su sitio, no de donde iba (se corría un poco cada vez)
		var viejo: Variant = c.get_meta("_tw_deslizar")
		if is_instance_valid(viejo) and (viejo as Tween).is_valid():
			c.modulate.a = float(c.get_meta("_alfa_deslizar", 1.0))
			c.position = c.get_meta("_sitio_deslizar", c.position)
		_matar(c, "_tw_deslizar")
	if not activo():
		return
	var alfa := c.modulate.a
	c.modulate.a = 0.0
	var tw := c.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	c.set_meta("_tw_deslizar", tw)
	c.set_meta("_alfa_deslizar", alfa)
	c.set_meta("_sitio_deslizar", c.position)
	tw.tween_property(c, "modulate:a", alfa, dur).set_delay(demora)
	if not intenso():
		return
	var sitio := c.position
	c.position = sitio + desde
	tw.tween_property(c, "position", sitio, dur + 0.06).set_delay(demora)


static func salir(c: Control, hacia: Vector2 = Vector2.ZERO, dur: float = 0.16) -> void:
	## Se despide con un fundido (y un leve desplazamiento) y se libera. Desde el primer cuadro no recibe toques ni procesa:
	## lo que haya debajo responde de inmediato. Sin animaciones se libera al instante.
	if c == null or not is_instance_valid(c) or c.is_queued_for_deletion():
		return
	if not activo() or not c.is_inside_tree():
		c.queue_free()
		return
	c.set_meta("_saliendo", true)
	for clave: String in ["_tw_deslizar", "_tw_aparecer"]:  # si aún estaba entrando, las dos animaciones pelearían por la opacidad
		_matar(c, clave)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	c.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	c.process_mode = Node.PROCESS_MODE_DISABLED
	var tw := c.get_tree().create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(c, "modulate:a", 0.0, dur)
	if intenso() and hacia != Vector2.ZERO:
		tw.tween_property(c, "position", c.position + hacia, dur)
	tw.chain().tween_callback(c.queue_free)


static func variacion(sobre: Control, texto: String, bueno: bool) -> void:
	## «+1,2» o «−0,4» que sube y se desvanece junto a la cifra que cambió. Adorno: la cifra nueva ya está escrita en su sitio,
	## y el lector de pantalla no lo anuncia. Con «Reducir movimiento» no sube, solo se desvanece.
	if not activo() or sobre == null or not sobre.is_inside_tree() or not sobre.is_visible_in_tree():
		return
	var l := Label.new()
	l.text = texto
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", Tema.fuente_titulo())
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Tema.bien() if bueno else Tema.mal())
	l.add_theme_color_override("font_outline_color", Tema.OCEANO)
	l.add_theme_constant_override("outline_size", 5)
	l.top_level = true
	l.z_index = 20
	sobre.add_child(l)
	var r := sobre.get_global_rect()
	var ancho_l := l.get_minimum_size().x
	l.global_position = Vector2(clampf(r.get_center().x - ancho_l * 0.5, 2.0, maxf(2.0, sobre.get_viewport_rect().size.x - ancho_l - 2.0)), r.end.y - 4.0)
	var tw := l.create_tween().set_parallel(true)
	if intenso():
		tw.tween_property(l, "global_position:y", l.global_position.y - 16.0, 1.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.45).set_delay(0.75)
	tw.chain().tween_callback(l.queue_free)


static func latido(c: Control, fuerza: float = 1.12) -> void:
	## Pulso breve (cambió la cifra que muestra: movimientos, contador).
	if not intenso() or c == null or not c.is_inside_tree():
		return
	_matar(c, "_tw_escala")  # un segundo latido (o soltar el botón) no pelea con el primero
	c.pivot_offset = c.size * 0.5
	var tw := c.create_tween()
	c.set_meta("_tw_escala", tw)
	tw.tween_property(c, "scale", Vector2.ONE * fuerza, 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


static func halo(b: Control, color: Color = Tema.ORO, radio: int = 27) -> void:
	## Halo que respira detrás del botón principal. Es un hijo dibujado detrás: el rectángulo del botón no cambia
	## (regla del botón principal fijo, tests/test_ui_humo.gd).
	if not activo() or b.has_meta("_halo"):
		return
	b.set_meta("_halo", true)
	var h := Panel.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.show_behind_parent = true
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	for lado in ["offset_left", "offset_top"]:
		h.set(lado, -3.0)
	for lado in ["offset_right", "offset_bottom"]:
		h.set(lado, 3.0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(color, 0.0)
	sb.draw_center = false
	sb.set_corner_radius_all(radio + 3)
	sb.border_color = Color(color, 0.55)
	sb.set_border_width_all(2)
	sb.shadow_color = Color(color, 0.42)
	sb.shadow_size = 12
	h.add_theme_stylebox_override("panel", sb)
	b.add_child(h)
	b.move_child(h, 0)
	b.set_meta("_halo_panel", h)
	_respirar(h, false)
	if b is BaseButton:  # deshabilitado no brilla: cambiar de estado repinta el botón, y ahí se apaga o vuelve a respirar
		b.draw.connect(func() -> void: _halo_segun(b as BaseButton, h))


static func _halo_segun(b: BaseButton, h: Panel) -> void:
	if h.visible != b.disabled:
		return
	h.visible = not b.disabled
	if b.disabled:
		_matar(h, "_tw")
	elif activo():
		_respirar(h, bool(b.get_meta("_intenso", false)))
	else:
		h.modulate.a = 0.6


static func _respirar(h: Panel, intenso: bool) -> void:
	if h.has_meta("_tw") and is_instance_valid(h.get_meta("_tw")):
		(h.get_meta("_tw") as Tween).kill()
	var sb := h.get_theme_stylebox("panel") as StyleBoxFlat
	if sb != null:
		sb.shadow_size = 22 if intenso else 12
		sb.set_border_width_all(3 if intenso else 2)
	var d := 0.42 if intenso else 1.2
	h.modulate.a = 0.35 if intenso else 0.1
	var tw := h.create_tween().set_loops()
	tw.tween_property(h, "modulate:a", 1.0 if intenso else 0.9, d).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(h, "modulate:a", 0.35 if intenso else 0.1, d).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void:
		if not activo():  # se encendió el ahorro de batería (o se apagaron las animaciones) con el halo ya respirando: queda quieto
			h.modulate.a = 0.6
			tw.kill())
	h.set_meta("_tw", tw)


static func realzar(b: Control, intenso: bool) -> void:
	## El halo del botón principal pulsa más rápido y fuerte (p. ej. sin movimientos: toca terminar la semana).
	if not activo() or not b.has_meta("_halo_panel"):
		return
	var h := b.get_meta("_halo_panel") as Panel
	var respira: Variant = h.get_meta("_tw") if h.has_meta("_tw") else null
	if bool(b.get_meta("_intenso", false)) == intenso and is_instance_valid(respira) and (respira as Tween).is_valid():
		return
	b.set_meta("_intenso", intenso)
	if not h.visible:  # deshabilitado: tomará este ritmo cuando vuelva a estar disponible
		return
	_respirar(h, intenso)


static func movimientos(pastilla: Control, boton: Control, quedan: int, cambio: bool) -> void:
	## Pastilla de movimientos: late al cambiar; al llegar a 0 se sacude, se apaga y el botón principal se realza.
	var previo := int(pastilla.get_meta("_quedan", quedan))
	pastilla.set_meta("_quedan", quedan)
	realzar(boton, quedan == 0)
	if not activo():
		return
	if quedan == 0 and previo > 0:
		latido(pastilla, 1.22)
		GolpePrensa.temblar(pastilla, 5.0)
	elif cambio:
		latido(pastilla)
	pastilla.create_tween().tween_property(pastilla, "modulate", Color(0.62, 0.62, 0.66) if quedan == 0 else Color.WHITE, 0.4)


static func contar(l: Label, hasta: float, formato: Callable, desde: float = 0.0, dur: float = ENFASIS, demora: float = 0.0) -> void:
	## La cifra cuenta de `desde` a `hasta`. `formato` recibe el número y devuelve el texto. Sin animaciones, pone el final.
	_matar(l, "_tw_contar")  # la cuenta anterior de la misma etiqueta no pisa la cifra nueva
	_soltar_ancho(l)
	if not activo() or lector() or is_equal_approx(desde, hasta):
		l.text = formato.call(hasta)
		return
	_reservar_ancho(l, formato.call(hasta))
	l.text = formato.call(desde)
	var tw := l.create_tween()
	l.set_meta("_tw_contar", tw)
	tw.tween_method(func(v: float) -> void: l.text = formato.call(v), desde, hasta, dur).set_delay(demora).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void: _soltar_ancho(l))


static func _reservar_ancho(l: Label, final: String) -> void:
	## Mientras cuenta, la etiqueta ya ocupa el ancho de la cifra final: de «9» a «1.240» sus vecinos no se corren en cada cuadro.
	if l.autowrap_mode != TextServer.AUTOWRAP_OFF or l.clip_text or not (l.get_parent() is Container):
		return
	var w := l.get_theme_font("font").get_string_size(Idioma.t(final), HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
	l.set_meta("_ancho_antes", l.custom_minimum_size.x)
	l.custom_minimum_size.x = maxf(l.custom_minimum_size.x, ceilf(w))


static func _soltar_ancho(l: Label) -> void:
	if l.has_meta("_ancho_antes"):
		l.custom_minimum_size.x = float(l.get_meta("_ancho_antes"))
		l.remove_meta("_ancho_antes")


static func destello(c: CanvasItem, color: Color, dur: float = 0.6) -> void:
	## Tiñe el elemento un instante (verde si subió, coral si bajó) y vuelve a su color.
	if not activo() or c == null:
		return
	_matar(c, "_tw_destello")
	c.modulate = Color.WHITE.lerp(color, 0.65)
	var tw := c.create_tween()
	c.set_meta("_tw_destello", tw)
	tw.tween_property(c, "modulate", Color.WHITE, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


static func barra(b: Range, valor: float, desde: float = -1.0, dur: float = ENFASIS) -> void:
	## Barra que se llena hasta `valor` (desde su valor actual, o desde `desde` si se indica).
	_matar(b, "_tw_barra")
	if not activo():
		b.value = valor
		return
	if desde >= 0.0:
		b.value = desde
	var tw := b.create_tween()
	b.set_meta("_tw_barra", tw)
	tw.tween_property(b, "value", valor, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


static func ancho(c: Control, w: float, demora: float = 0.0, dur: float = ENFASIS) -> void:
	## Un relleno (ColorRect u otro Control fuera de contenedores) crece desde 0 hasta `w` de ancho.
	_matar(c, "_tw_ancho")
	if not activo():
		c.size.x = w
		return
	c.size.x = 0.0
	var tw := c.create_tween()
	c.set_meta("_tw_ancho", tw)
	tw.tween_property(c, "size:x", w, dur).set_delay(demora).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


static func mecer(c: Control, y: float, amplitud: float = 3.0, demora: float = 0.45) -> void:
	## Vaivén vertical suave y continuo (la carta elegida de la mano). El tween muere con el nodo.
	if not intenso():
		return
	var tw := c.create_tween().set_loops()
	tw.tween_interval(demora)
	tw.tween_property(c, "position:y", y - amplitud, 1.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(c, "position:y", y, 1.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void:
		if not intenso():  # se encendió el ahorro o «Reducir movimiento» con la carta ya meciéndose: se queda en su sitio
			tw.kill())
