class_name ArteAcuerdo
extends RefCounted
## Los dibujos de un acuerdo comercial en tensión: el puerto con el barco cargando (o parado, si está suspendido) y una carta por respuesta:
## la delegación que viaja, la mesa donde se cede, el atril donde te plantas y el portazo de dejarlo. Formas planas; solo presentación.

const MADERA := Color("#7A4B2F")
const PISO := Color("#6B4F3A")
const GRUA := Color("#C2553D")


static func escena(parado: bool) -> Control:
	var c := Control.new()
	c.name = "Escena"
	c.custom_minimum_size = Vector2(0, ArteRetiro.ALTO_BAJA if Tema.pantalla_baja() or Disposicion.activa() else ArteRetiro.ALTO_ESCENA)
	c.clip_contents = true
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void: _puerto(c, parado))
	return c


static func _puerto(c: Control, parado: bool) -> void:
	var s := c.size
	var y := s.y - 22.0
	c.draw_rect(Rect2(Vector2.ZERO, s), Tema.OCEANO)
	for k in range(5):
		c.draw_rect(Rect2(0, y * float(k) / 5.0, s.x, y / 5.0 + 1.0), Tema.OCEANO.lerp(Color("#7FB4D0"), (0.10 if parado else 0.22) * float(k)))
	c.draw_rect(Rect2(0, y, s.x, 22), Tema.OCEANO.lerp(Tema.PANEL, 0.6))
	c.draw_rect(Rect2(0, y - 4.0, s.x * 0.36, 26), PISO)  # muelle
	var g := s.x * 0.27  # grúa
	c.draw_rect(Rect2(g - 4.0, y - 66.0, 7, 62), GRUA)
	c.draw_rect(Rect2(g - 30.0, y - 70.0, 120, 6), GRUA)
	var tonos := [Tema.ORO, Tema.bien(), GRUA, Color("#7FB4D0")]
	for k in range(4):  # contenedores en el muelle
		c.draw_rect(Rect2(14.0 + 27.0 * float(k % 2), y - 18.0 - 15.0 * float(k / 2), 25, 13), tonos[k])
	var bx := g + 44.0  # barco
	c.draw_colored_polygon(PackedVector2Array([Vector2(bx, y - 12), Vector2(bx + 150, y - 12), Vector2(bx + 136, y + 10), Vector2(bx + 12, y + 10)]), Tema.CREMA)
	c.draw_rect(Rect2(bx + 116.0, y - 38.0, 22, 26), Color("#E4EFF0"))
	for k in range(3 if parado else 6):
		c.draw_rect(Rect2(bx + 14.0 + 32.0 * float(k % 3), y - 25.0 - 14.0 * float(k / 3), 30, 12), tonos[(k + 1) % 4])
	c.draw_line(Vector2(g + 62.0, y - 64.0), Vector2(g + 62.0, y - (54.0 if parado else 50.0)), Tema.TINTA, 2.0)
	if parado:  # nadie carga: la barrera abajo
		var x := s.x * 0.36 - 6.0
		c.draw_rect(Rect2(x - 3.0, y - 24.0, 6, 22), Tema.CREMA)
		for k in range(4):
			c.draw_rect(Rect2(x - 62.0 + 15.0 * float(k), y - 24.0, 15, 6), Tema.ROJO if k % 2 == 0 else Tema.CREMA)
	else:
		c.draw_rect(Rect2(g + 48.0, y - 50.0, 28, 12), Tema.ORO)


static func dibujar(c: Control, t: float, respuesta: String) -> void:
	var s := c.size
	var y := s.y - 12.0
	var m := s.x * 0.5
	CartaServicio.fondo(c, respuesta == "dejar", PISO)
	match respuesta:
		"delegacion":  # el avión despega con la delegación
			var p := Vector2(m, y - 34.0 + sin(t * 1.6) * 2.0)
			c.draw_set_transform(p, -0.22)
			c.draw_rect(Rect2(-24, -5, 44, 10), Tema.CREMA)
			c.draw_circle(Vector2(20, 0), 5.0, Tema.CREMA)
			c.draw_colored_polygon(PackedVector2Array([Vector2(-24, -5), Vector2(-32, -18), Vector2(-16, -5)]), Tema.ROJO)
			c.draw_colored_polygon(PackedVector2Array([Vector2(-4, 2), Vector2(-16, 17), Vector2(10, 2)]), Tema.PANEL)
			for k in range(4):
				c.draw_circle(Vector2(-12.0 + 8.0 * float(k), -1.0), 1.6, Tema.PANEL)
			c.draw_set_transform(Vector2.ZERO)
			for k in range(3):
				c.draw_line(Vector2(m - 44.0 + 6.0 * float(k), y - 18.0 + 5.0 * float(k)), Vector2(m - 30.0 + 6.0 * float(k), y - 21.0 + 5.0 * float(k)), Color(Tema.TINTA, 0.35), 1.6)
		"ceder":  # la mesa: un papel cruza al otro lado
			ArteSalida.mesa(c, Vector2(m, y))
			ArteSalida.papel(c, Rect2(m - 7.0 + 6.0 * sin(t * 1.2), y - 36.0, 14, 16))
		"firme":  # en el atril, con la bandera
			c.draw_line(Vector2(m + 20.0, y), Vector2(m + 20.0, y - 50.0), Tema.TINTA, 2.0)
			var o := sin(t * 3.0) * 1.5
			c.draw_colored_polygon(PackedVector2Array([Vector2(m + 21, y - 50), Vector2(m + 42, y - 48 + o), Vector2(m + 42, y - 41 + o), Vector2(m + 21, y - 42)]), Tema.CREMA)
			c.draw_colored_polygon(PackedVector2Array([Vector2(m + 21, y - 42), Vector2(m + 42, y - 41 + o), Vector2(m + 42, y - 33 + o), Vector2(m + 21, y - 34)]), Tema.ROJO)
			c.draw_rect(Rect2(m + 21.0, y - 50.0, 8, 8), Tema.PANEL)
			EscenaLinea.persona(c, Vector2(m - 12.0, y - 6.0), 21, 1.9)
			c.draw_rect(Rect2(m - 25.0, y - 19.0, 26, 19), MADERA)
		_:  # dejarlo: el papel partido en dos
			var d := 4.0 + 2.0 * absf(sin(t * 1.3))
			ArteSalida.papel(c, Rect2(m - 18.0 - d, y - 48.0, 18, 40))
			ArteSalida.papel(c, Rect2(m + d, y - 44.0, 18, 40))
