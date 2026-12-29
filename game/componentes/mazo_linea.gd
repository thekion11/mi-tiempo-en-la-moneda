class_name MazoLinea
extends Control
## Las cartas ya elegidas para una línea, chicas y juntas sobre el mapa: el proyecto se va armando con ellas. La recién elegida vuela desde la mano.

const ESC := 0.36
const PASO := 30.0

var _hay := 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func pintar(cartas: Array, desde: Vector2 = Vector2.INF) -> void:
	## `desde`: de dónde parte la última (posición en pantalla), si se acaba de elegir.
	for h in get_children():
		remove_child(h)
		h.queue_free()
	for k in range(cartas.size()):
		var c := CartaLinea.crear(cartas[k])
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.size = Vector2(ManoUI.ANCHO, ManoUI.ALTO)
		c.scale = Vector2.ONE * ESC
		c.position = Vector2(PASO * k, 0)
		c.rotation_degrees = -3.0 + 2.0 * k
		add_child(c)
		if k == cartas.size() - 1 and k >= _hay and desde != Vector2.INF and Movimiento.activo():
			var fin := c.position
			c.position = desde - global_position
			c.scale = Vector2.ONE * 1.2
			var tw := c.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
			tw.tween_property(c, "position", fin, 0.42)
			tw.tween_property(c, "scale", Vector2.ONE * ESC, 0.42)
	_hay = cartas.size()
