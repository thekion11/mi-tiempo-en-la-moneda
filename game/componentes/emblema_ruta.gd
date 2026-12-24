class_name EmblemaRuta
extends Control
## Emblema vectorial propio de cada camino y rama de la hoja de ruta (§HR): edificio con engranaje (Estado protagonista), local con toldo
## (País emprendedor), mapa con puntos (Regiones con poder), dos sillas (Gran acuerdo), farol (Vivir tranquilos), olla (La vida de todos los
## días) y faro (Chile en el mundo). Trazos de la paleta sobre un disco; sin texto. Solo presentación.

const COLORES := {"estado": Color("#5BC0EB"), "emprende": Color("#F2C14E"), "regiones": Color("#4CC38A"), "acuerdo": Color("#E8D067"),
	"tranquilos": Color("#F0A857"), "vida": Color("#EE9483"), "mundo": Color("#8FD3F0")}

var clave := ""
var apagado := false  # camino cerrado: el emblema en gris


static func crear(p_clave: String, lado: float = 40.0, p_apagado: bool = false) -> EmblemaRuta:
	var e := EmblemaRuta.new()
	e.clave = p_clave
	e.apagado = p_apagado
	e.custom_minimum_size = Vector2(lado, lado)
	e.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return e


static func color_de(p_clave: String) -> Color:
	return COLORES.get(p_clave, Tema.ORO)


func _draw() -> void:
	var l := minf(size.x, size.y)
	var o := (size - Vector2(l, l)) * 0.5
	var c := Tema.TEXTO_SUAVE if apagado else color_de(clave)
	draw_circle(o + Vector2(l, l) * 0.5, l * 0.5, Color(Tema.OCEANO, 0.85))
	draw_arc(o + Vector2(l, l) * 0.5, l * 0.5 - 1.0, 0.0, TAU, 40, Color(c, 0.9), maxf(1.5, l / 20.0), true)
	var k := l / 24.0  # se dibuja en una grilla de 24 x 24
	var t := maxf(1.4, l / 18.0)
	var p := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * k
	match clave:
		"estado":  # edificio con columnas y un engranaje
			draw_polyline(PackedVector2Array([p.call(5, 10), p.call(12, 5.5), p.call(19, 10)]), c, t, true)
			for x in [7.5, 11.0, 14.5]:
				draw_line(p.call(x, 11), p.call(x, 17), c, t, true)
			draw_line(p.call(5.5, 18.5), p.call(18.5, 18.5), c, t, true)
			draw_arc(p.call(17.5, 15.5), 2.2 * k, 0.0, TAU, 16, c, t * 0.8, true)
		"emprende":  # local con toldo a rayas
			draw_line(p.call(5, 9), p.call(19, 9), c, t, true)
			for i in range(4):
				draw_arc(p.call(6.75 + 3.5 * i, 9), 1.75 * k, 0.0, PI, 8, c, t * 0.8, true)
			draw_rect(Rect2(p.call(6.5, 12), Vector2(11, 6.5) * k), c, false, t)
			draw_rect(Rect2(p.call(10.5, 14), Vector2(3, 4.5) * k), c, false, t * 0.8)
		"regiones":  # mapa plegado con puntos de norte a sur
			draw_polyline(PackedVector2Array([p.call(5, 6), p.call(10, 4.5), p.call(14, 6), p.call(19, 4.5), p.call(19, 18), p.call(14, 19.5), p.call(10, 18), p.call(5, 19.5), p.call(5, 6)]), c, t, true)
			for i in range(6):
				draw_circle(p.call(12.0 + (1.2 if i % 2 == 0 else -1.2), 7.0 + 2.1 * i), 0.9 * k, c)
		"acuerdo":  # dos sillas enfrentadas y una mesa
			draw_polyline(PackedVector2Array([p.call(5, 7), p.call(5, 17), p.call(5, 13), p.call(9, 13), p.call(9, 17)]), c, t, true)
			draw_polyline(PackedVector2Array([p.call(19, 7), p.call(19, 17), p.call(19, 13), p.call(15, 13), p.call(15, 17)]), c, t, true)
			draw_line(p.call(10, 11), p.call(14, 11), c, t, true)
			draw_line(p.call(12, 11), p.call(12, 17), c, t * 0.8, true)
		"tranquilos":  # farol de plaza
			draw_line(p.call(12, 10), p.call(12, 19.5), c, t, true)
			draw_line(p.call(9, 19.5), p.call(15, 19.5), c, t, true)
			draw_polyline(PackedVector2Array([p.call(9, 10), p.call(10, 5), p.call(14, 5), p.call(15, 10), p.call(9, 10)]), c, t, true)
			draw_circle(p.call(12, 7.6), 1.2 * k, Color(c, 0.7))
		"vida":  # olla con vapor
			draw_polyline(PackedVector2Array([p.call(6, 11), p.call(7, 18), p.call(17, 18), p.call(18, 11), p.call(6, 11)]), c, t, true)
			draw_line(p.call(4.5, 12), p.call(6, 12), c, t, true)
			draw_line(p.call(18, 12), p.call(19.5, 12), c, t, true)
			for x in [9.5, 12.0, 14.5]:
				draw_arc(p.call(x, 7.5), 1.2 * k, PI * 0.5, PI * 1.5, 6, c, t * 0.7, true)
		"mundo":  # faro con su haz
			draw_polyline(PackedVector2Array([p.call(10, 19.5), p.call(11, 9), p.call(13, 9), p.call(14, 19.5)]), c, t, true)
			draw_line(p.call(8, 19.5), p.call(16, 19.5), c, t, true)
			draw_rect(Rect2(p.call(10.5, 6), Vector2(3, 3) * k), c, false, t * 0.8)
			draw_line(p.call(14, 7), p.call(19.5, 5), Color(c, 0.75), t * 0.8, true)
			draw_line(p.call(14, 8), p.call(19.5, 10), Color(c, 0.75), t * 0.8, true)
		_:
			draw_circle(p.call(12, 12), 3.0 * k, c)
