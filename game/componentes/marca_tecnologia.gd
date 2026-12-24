class_name MarcaTecnologia
extends Control
## La medalla de una tecnología: el ícono de su rama (dibujado por código) y su estado, que se distingue sin mirar el color:
## completa = disco lleno con un visto; en curso = anillo que se llena con el avance; disponible = anillo entero con un «más»;
## bloqueada = anillo punteado con un candado. La usan el árbol, las fichas de arriba y el detalle. Solo dibuja: no recibe toques.

const APAGADO := Color("#5D7A94")  # anillo y punteado de lo bloqueado (el mismo filo de los campos de texto)

var estado: String = "disponible"
var rama: String = ""
var avance: float = 0.0


static func crear(p_rama: String, p_estado: String, p_avance: float, lado: float) -> MarcaTecnologia:
	var m := MarcaTecnologia.new()
	m.rama = p_rama
	m.estado = p_estado
	m.avance = p_avance
	m.custom_minimum_size = Vector2(lado, lado)
	m.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return m


func _draw() -> void:
	dibujar(self, size * 0.5, minf(size.x, size.y) * 0.5 - 2.0, rama, estado, avance)


static func color_rama(p_rama: String) -> Color:
	## Color de cada rama, solo de la paleta. Una rama nueva en los datos sale en crema.
	match p_rama:
		"energia":
			return Tema.ORO
		"mineria":
			return Tema.ESCALA_APROBACION[1]
		"digital":
			return Tema.CELESTE
		"agro":
			return Tema.SUBE
		"frontera":
			return Tema.BAJA_TEXTO
	return Tema.CREMA


static func dibujar(ci: CanvasItem, c: Vector2, r: float, p_rama: String, p_estado: String, p_avance: float) -> void:
	var color := color_rama(p_rama)
	var insignia := c + Vector2(r, r) * 0.72
	var ri := maxf(6.0, r * 0.4)
	match p_estado:
		"completa":
			ci.draw_circle(c, r, color, true, -1.0, true)
			icono(ci, p_rama, c, r * 1.15, Tema.TINTA)
			ci.draw_circle(insignia, ri + 1.5, Tema.TINTA, true, -1.0, true)
			ci.draw_circle(insignia, ri, Tema.CREMA, true, -1.0, true)
			ci.draw_polyline(PackedVector2Array([insignia + Vector2(-0.5, 0.0) * ri, insignia + Vector2(-0.12, 0.4) * ri, insignia + Vector2(0.52, -0.38) * ri]), Tema.TINTA, 2.0, true)
		"activa":
			ci.draw_circle(c, r, Tema.OCEANO, true, -1.0, true)
			ci.draw_arc(c, r - 2.0, 0.0, TAU, 40, Color(color, 0.28), 4.0, true)
			ci.draw_arc(c, r - 2.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(p_avance, 0.04, 1.0), 40, color, 4.0, true)
			icono(ci, p_rama, c, r * 1.02, color)
		"disponible":
			ci.draw_circle(c, r, FilasUI.HONDO, true, -1.0, true)
			ci.draw_arc(c, r - 1.2, 0.0, TAU, 40, color, 2.4, true)
			icono(ci, p_rama, c, r * 1.15, color)
			ci.draw_circle(insignia, ri + 1.5, Tema.TINTA, true, -1.0, true)
			ci.draw_circle(insignia, ri, color, true, -1.0, true)
			ci.draw_line(insignia + Vector2(-0.55, 0.0) * ri, insignia + Vector2(0.55, 0.0) * ri, Tema.TINTA, 2.0)
			ci.draw_line(insignia + Vector2(0.0, -0.55) * ri, insignia + Vector2(0.0, 0.55) * ri, Tema.TINTA, 2.0)
		_:
			ci.draw_circle(c, r, Tema.OCEANO, true, -1.0, true)
			for i in range(10):
				ci.draw_arc(c, r - 1.0, float(i) * TAU / 10.0, (float(i) + 0.55) * TAU / 10.0, 5, APAGADO, 1.8, true)
			icono(ci, p_rama, c, r * 1.1, APAGADO)
			ci.draw_circle(insignia, ri + 1.0, Tema.OCEANO, true, -1.0, true)
			ci.draw_rect(Rect2(insignia + Vector2(-0.6, -0.1) * ri, Vector2(1.2, 0.95) * ri), Tema.TEXTO_SUAVE)  # candado: cuerpo y asa
			ci.draw_arc(insignia + Vector2(0.0, -0.1) * ri, 0.42 * ri, PI, TAU, 10, Tema.TEXTO_SUAVE, 1.6, true)


static func icono(ci: CanvasItem, p_rama: String, c: Vector2, lado: float, color: Color) -> void:
	## Ícono de la rama centrado en `c`, en una cuadrícula de 24 como Icono.
	var u := lado / 24.0
	var w := maxf(1.4, 2.0 * u)
	var p := func(x: float, y: float) -> Vector2: return c + Vector2(x - 12.0, y - 12.0) * u
	match p_rama:
		"energia":  # rayo
			ci.draw_colored_polygon(PackedVector2Array([p.call(13, 2), p.call(5, 13.5), p.call(11, 13.5), p.call(9.5, 22), p.call(19, 9.5), p.call(13, 9.5)]), color)
		"mineria":  # picota
			ci.draw_line(p.call(6, 21), p.call(14.5, 8), color, w * 1.3, true)
			ci.draw_polyline(PackedVector2Array([p.call(4, 8), p.call(8.5, 4.6), p.call(13.5, 4.4), p.call(18, 7), p.call(21, 12)]), color, w * 1.6, true)
		"digital":  # chip con sus patas
			ci.draw_rect(Rect2(p.call(6, 6), Vector2(12, 12) * u), color, false, w)
			ci.draw_rect(Rect2(p.call(10, 10), Vector2(4, 4) * u), color)
			for k in [9.0, 15.0]:
				ci.draw_line(p.call(k, 2), p.call(k, 6), color, w)
				ci.draw_line(p.call(k, 18), p.call(k, 22), color, w)
				ci.draw_line(p.call(2, k), p.call(6, k), color, w)
				ci.draw_line(p.call(18, k), p.call(22, k), color, w)
		"agro":  # gota con una hoja dentro
			var gota := PackedVector2Array([p.call(12, 2)])
			for k in range(13):
				var a := lerpf(-0.18 * PI, 1.18 * PI, float(k) / 12.0)
				gota.append(p.call(12.0 + cos(a) * 7.0, 14.6 + sin(a) * 7.0))
			gota.append(p.call(12, 2))
			ci.draw_polyline(gota, color, w, true)
			ci.draw_line(p.call(12, 19), p.call(12, 11), color, w, true)
			ci.draw_line(p.call(12, 15.5), p.call(15.5, 12.5), color, w, true)
		"frontera":  # planeta con su anillo y una estrella
			ci.draw_circle(p.call(11, 13), 5.2 * u, color, true, -1.0, true)
			var anillo := PackedVector2Array()
			for k in range(25):
				var v := Vector2(cos(float(k) * TAU / 24.0) * 10.0, sin(float(k) * TAU / 24.0) * 3.4).rotated(-0.45)
				anillo.append(p.call(11.0 + v.x, 13.0 + v.y))
			ci.draw_polyline(anillo, color, w * 0.8, true)
			ci.draw_circle(p.call(20, 4.5), 1.7 * u, color, true, -1.0, true)
		_:  # rama nueva: matraz
			ci.draw_polyline(PackedVector2Array([p.call(9, 3), p.call(9, 10), p.call(4, 20), p.call(20, 20), p.call(15, 10), p.call(15, 3)]), color, w, true)
			ci.draw_line(p.call(7.5, 3), p.call(16.5, 3), color, w)
			ci.draw_line(p.call(7, 15), p.call(17, 15), color, w)
