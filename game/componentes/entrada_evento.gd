class_name EntradaEvento
extends RefCounted
## Entrada de la hoja de un evento (la abre EventoDia): la ilustración se asienta, bajo el titular corre una línea dorada y el
## resto llega escalonado (las opciones son cartas que se enderezan: CartaOpcion). Nada espera a la animación: los textos y los
## botones están desde el primer cuadro y se pueden tocar. Con «Reducir movimiento» solo quedan los fundidos.


static func animar(hoja: Control, ev: Dictionary) -> void:
	if not Movimiento.activo() or ev.get("votacion", null) != null:  # la votación tiene su propia entrada
		return
	var sc: Array = hoja.find_children("*", "ScrollContainer", true, false)
	var cuerpo: Control = (sc[0] as ScrollContainer).get_child(0) if not sc.is_empty() else null
	if cuerpo == null:
		return
	if ev.get("opciones", null) == null:  # con opciones ya entra escalonado al armarse (OverlaysDia.evento)
		Movimiento.escalonar(cuerpo, 0.0, Movimiento.PASO, 10)
	if not Movimiento.intenso():
		return
	var arte := hoja.find_child("Ilustracion", true, false) as Control
	if arte != null:
		arte.create_tween().tween_method(func(t: float) -> void:
			arte.pivot_offset = arte.size * 0.5
			arte.scale = Vector2.ONE * lerpf(1.1, 1.0, t), 0.0, 1.0, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if cuerpo.get_child_count() > 1:
		_linea(cuerpo.get_child(1) as Control)


static func _linea(titular: Control) -> void:
	## Línea dorada que se abre desde el centro bajo el titular y se apaga. Es un hijo del rótulo: no reacomoda la columna.
	if titular == null:
		return
	var l := ColorRect.new()
	l.name = "LineaTitular"
	l.color = Tema.ORO
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	titular.add_child(l)
	var tw := l.create_tween()
	tw.tween_method(func(t: float) -> void:
		var w := titular.size.x * 0.7 * t
		l.position = Vector2((titular.size.x - w) * 0.5, titular.size.y + 3.0)
		l.size = Vector2(w, 2.0), 0.0, 1.0, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.3)
	tw.tween_callback(l.queue_free)
