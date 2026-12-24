class_name ManoVuelo
extends RefCounted
## Jugar una carta (dirección visual v4): una copia de la carta elegida sale de la mano, vuela hasta la región
## del mapa girando y encogiéndose, y al llegar el mapa reacciona (MapaChile.reaccionar). Solo presentación:
## la jugada ya se resolvió en el motor antes del vuelo. Sin animaciones, `al_llegar` corre al instante; con «Reducir
## movimiento» la carta se desvanece en su sitio y el mapa reacciona de inmediato.

const DURACION := 0.42


static func datos(motor: MotorTurno, sel: int, mano: Control) -> Dictionary:
	## La carta elegida y su transformación en pantalla, leídas antes de que el motor la saque de la mano.
	if sel < 0 or sel >= motor.estado.mano.size():
		return {}
	for c in mano.get_children():
		if c is CartaUI and (c as CartaUI).elegida:
			return {"carta": motor.estado.mano[sel], "costo": (c as CartaUI).costo, "transform": (c as CartaUI).get_global_transform(),
					"etapa": (c as CartaUI).etapa, "valor_campana": (c as CartaUI).valor_campana}
	return {}


static func lanzar(capa: Control, d: Dictionary, mapa: MapaChile, region: String, color: Color, al_llegar: Callable) -> void:
	var destino := mapa.posicion_global(region)
	if not Movimiento.activo() or d.is_empty():
		al_llegar.call(destino)
		return
	var c := CartaUI.new()
	c.etapa = String(d.get("etapa", "gobierno"))  # la copia muestra los mismos efectos que la carta de la mano
	c.valor_campana = float(d.get("valor_campana", 0.0))
	c.configurar(d["carta"], int(d["costo"]))
	c.elegida = true
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.size = Vector2(ManoUI.ANCHO, ManoUI.ALTO)
	c.pivot_offset = c.size * 0.5
	capa.add_child(c)
	var t: Transform2D = d["transform"]
	var inv := capa.get_global_transform().affine_inverse()
	var esc := t.get_scale().x
	c.scale = Vector2.ONE * esc
	c.rotation = t.get_rotation()
	# mismo lugar en pantalla que la carta de la mano (allí gira desde su base; aquí, desde su centro)
	c.position = inv * t.origin - c.pivot_offset + Transform2D(c.rotation, c.scale, 0.0, Vector2.ZERO) * c.pivot_offset
	if not Movimiento.intenso():
		var fin := c.create_tween()
		fin.tween_property(c, "modulate:a", 0.0, 0.2)
		fin.tween_callback(c.queue_free)
		mapa.reaccionar(region, color)
		al_llegar.call(destino)
		return
	var salida := c.position
	var llegada := inv * destino - c.size * 0.5
	var codo := salida.lerp(llegada, 0.35) + Vector2(70.0 if llegada.x <= salida.x else -70.0, -30.0)  # vuela en arco, como lanzada con la mano
	var tw := c.create_tween().set_parallel(true)
	tw.tween_method(func(t: float) -> void: c.position = salida.lerp(codo, t).lerp(codo.lerp(llegada, t), t), 0.0, 1.0, DURACION).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(c, "scale", Vector2.ONE * 0.22, DURACION).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(c, "rotation", c.rotation + deg_to_rad(16.0), DURACION).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_property(c, "modulate", Color(color.lightened(0.4), 0.0), 0.12).set_delay(DURACION - 0.06)
	tw.chain().tween_callback(func() -> void:
		mapa.reaccionar(region, color)
		EfectoCartaMapa.lanzar(capa, mapa, region, d["carta"], color)  # §FB: íconos del tema de la carta sobre el país
		al_llegar.call(destino)
		c.queue_free())
