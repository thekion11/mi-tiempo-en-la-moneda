class_name ArteRetiro
extends RefCounted
## Los dibujos de retirar un proyecto de ley: la sala con los votos que hoy tendrías y una carta por cada manera de retirarlo (en silencio,
## explicándolo, acordándolo con tus aliados). Formas planas; solo presentación.

const MADERA := Color("#7A4B2F")
const PISO := Color("#6B4F3A")
const ALTO_ESCENA := 118.0
const ALTO_BAJA := 88.0  # teléfono bajo o ventana de 720: el título y las cartas caben sin desplazarse


static func escena(prob: float, retirado: bool) -> Control:
	## La testera, el hemiciclo con los asientos a favor encendidos y el proyecto sobre la mesa (o en la mano de quien se va, si ya lo retiraste).
	var c := Control.new()
	c.name = "Escena"
	c.custom_minimum_size = Vector2(0, ALTO_BAJA if Tema.pantalla_baja() or Disposicion.activa() else ALTO_ESCENA)
	c.clip_contents = true
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void: _sala(c, prob, retirado))
	return c


static func _sala(c: Control, prob: float, retirado: bool) -> void:
	var s := c.size
	c.draw_rect(Rect2(Vector2.ZERO, s), Tema.OCEANO)
	c.draw_rect(Rect2(0, s.y - 14.0, s.x, 14), PISO)
	var m := Vector2(s.x * 0.5, s.y - 20.0)
	var e := minf(1.0, (s.y - 26.0) / 88.0)
	var filas := [[52.0 * e, 11], [68.0 * e, 15], [84.0 * e, 19]]
	for f: Array in filas:
		var n := int(f[1])
		for k in range(n):
			var a := PI + PI * (float(k) + 0.5) / float(n)
			var p := m + Vector2(cos(a) * float(f[0]) * 1.55 / e, sin(a) * float(f[0]))
			var a_favor := (float(k) + 0.5) / float(n) < prob
			c.draw_circle(p, 4.6 * e, Tema.bien() if a_favor else Color(Tema.TEXTO_SUAVE, 0.42))
	c.draw_rect(Rect2(m.x - 34.0, m.y - 14.0, 68, 20), MADERA)
	c.draw_rect(Rect2(m.x - 38.0, m.y - 18.0, 76, 5), MADERA.lightened(0.18))
	if retirado:
		var x := s.x - 58.0
		EscenaLinea.persona(c, Vector2(x, s.y - 6.0), 12, 1.9)
		ArteSalida.papel(c, Rect2(x + 9.0, s.y - 34.0, 15, 20))
	else:
		ArteSalida.papel(c, Rect2(m.x - 8.0, m.y - 36.0, 16, 19))


static func dibujar(c: Control, t: float, manera: String) -> void:
	var s := c.size
	var y := s.y - 12.0
	var m := s.x * 0.5
	CartaServicio.fondo(c, manera == "silencio", PISO)
	match manera:
		"silencio":  # de noche, por la puerta de atrás, con el proyecto bajo el brazo
			c.draw_rect(Rect2(m - 34.0, y - 46.0, 28, 46), MADERA)
			c.draw_rect(Rect2(m - 30.0, y - 42.0, 20, 42), Tema.CREMA)
			var paso := absf(sin(t * 2.4)) * 1.5
			EscenaLinea.persona(c, Vector2(m + 12.0, y + 2.0 - paso), 5, 1.7)
			ArteSalida.papel(c, Rect2(m + 20.0, y - 27.0 - paso, 11, 15))
		"explicar":  # en el atril, con micrófono
			EscenaLinea.persona(c, Vector2(m - 12.0, y - 6.0), 21, 1.9)
			c.draw_rect(Rect2(m - 24.0, y - 19.0, 26, 19), MADERA)
			c.draw_line(Vector2(m - 2.0, y - 19.0), Vector2(m - 6.0, y - 31.0), Tema.TINTA, 2.0)
			c.draw_circle(Vector2(m - 6.0, y - 32.0), 3.0, Tema.TINTA)
			for k in range(3):
				c.draw_arc(Vector2(m + 6.0, y - 34.0), 8.0 + 7.0 * float(k), -0.7, 0.7, 10, Color(Tema.TINTA, 0.9 if fposmod(t * 1.6, 3.0) >= float(k) else 0.25), 2.4)
		_:  # la mesa con los aliados
			ArteSalida.mesa(c, Vector2(m, y))
			ArteSalida.papel(c, Rect2(m - 7.0, y - 36.0 + sin(t * 1.4), 14, 16))
