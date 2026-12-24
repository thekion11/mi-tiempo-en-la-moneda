class_name EmblemaEmpresa
extends Control
## Emblema de una empresa del Estado (r12, dueño 16-dic-2026: «las empresas del estado son practicamente puros numeros, sin
## profundidad y sin estetica»): placa redondeada del color de la empresa con un ícono dibujado con primitivas (mina, refinería,
## banco, tren, Metro, sobre, moneda, ancla, avión, grúa de puerto, gota, moai…). Ícono y color salen de data/empresas_perfil.json
## (PerfilEmpresa); los colores son de la paleta congelada (Tema) o mezclas de ella. Solo presentación.

const ICONOS: Array[String] = ["mina", "pico", "refineria", "banco", "tv", "ancla", "avion", "engranaje", "tren", "metro", "sobre", "moneda",
	"loteria", "zona", "espiga", "gota", "isla", "puerto", "litio", "rayo"]

var icono: String = "engranaje":
	set(v):
		icono = v
		queue_redraw()
var tono: String = "crema":
	set(v):
		tono = v
		queue_redraw()
var lado: float = 56.0:
	set(v):
		lado = v
		custom_minimum_size = Vector2(v, v)
		queue_redraw()


static func color_de(t: String) -> Color:
	## Color de placa por nombre (todos de la paleta congelada o mezclas de dos de ella).
	match t:
		"cobre":
			return Tema.ESCALA_APROBACION[1].lerp(Tema.ROJO, 0.3)
		"naranja":
			return Tema.ESCALA_APROBACION[1]
		"amarillo":
			return Tema.ESCALA_APROBACION[2]
		"verde":
			return Tema.SUBE
		"rojo":
			return Tema.ROJO
		"celeste":
			return Tema.CELESTE
		"oro":
			return Tema.ORO
	return Tema.CREMA


static func crear(p_icono: String, p_tono: String, p_lado: float = 56.0) -> EmblemaEmpresa:
	## Emblema listo para agregar a un contenedor.
	var e := EmblemaEmpresa.new()
	e.name = "Emblema"
	e.icono = p_icono
	e.tono = p_tono
	e.lado = p_lado
	e.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return e


func _p(x: float, y: float) -> Vector2:
	return Vector2(x, y) * lado


func _draw() -> void:
	var fondo := color_de(tono)
	var tinta := Tema.TINTA if fondo.get_luminance() > 0.45 else Tema.CREMA
	draw_style_box(Tema.caja(fondo, int(lado * 0.24), fondo.darkened(0.35), maxi(1, int(lado / 28.0))), Rect2(Vector2.ZERO, Vector2(lado, lado)))
	draw_rect(Rect2(_p(0.1, 0.78), _p(0.8, 0.06)), fondo.darkened(0.18))  # suelo: da peso al ícono
	var g := maxf(1.5, lado / 22.0)  # grosor de línea
	match icono:
		"mina":
			draw_colored_polygon(PackedVector2Array([_p(0.12, 0.78), _p(0.42, 0.26), _p(0.58, 0.48), _p(0.68, 0.36), _p(0.88, 0.78)]), tinta)
			draw_circle(_p(0.5, 0.74), lado * 0.12, fondo)
			draw_rect(Rect2(_p(0.38, 0.74), _p(0.24, 0.04)), fondo)
			draw_circle(_p(0.7, 0.24), lado * 0.06, Tema.ORO)
		"pico":
			draw_line(_p(0.28, 0.8), _p(0.66, 0.3), tinta, g * 1.3)
			draw_arc(_p(0.62, 0.42), lado * 0.26, -PI * 0.95, -PI * 0.15, 12, tinta, g * 1.6)
			draw_circle(_p(0.3, 0.3), lado * 0.07, Tema.ORO)
		"refineria":
			draw_rect(Rect2(_p(0.2, 0.38), _p(0.14, 0.42)), tinta)
			draw_rect(Rect2(_p(0.42, 0.24), _p(0.14, 0.56)), tinta)
			draw_rect(Rect2(_p(0.62, 0.52), _p(0.22, 0.28)), tinta)
			draw_line(_p(0.34, 0.56), _p(0.62, 0.62), tinta, g)
			draw_colored_polygon(PackedVector2Array([_p(0.49, 0.06), _p(0.56, 0.2), _p(0.49, 0.24), _p(0.42, 0.2)]), Tema.ROJO)
		"banco":
			draw_colored_polygon(PackedVector2Array([_p(0.14, 0.34), _p(0.5, 0.14), _p(0.86, 0.34)]), tinta)
			for i in 4:
				draw_rect(Rect2(_p(0.2 + 0.17 * i, 0.38), _p(0.08, 0.32)), tinta)
			draw_rect(Rect2(_p(0.14, 0.72), _p(0.72, 0.07)), tinta)
		"tv":
			draw_style_box(Tema.caja(tinta, int(lado * 0.08)), Rect2(_p(0.16, 0.3), _p(0.68, 0.44)))
			draw_rect(Rect2(_p(0.22, 0.36), _p(0.56, 0.32)), fondo.lightened(0.25))
			draw_line(_p(0.5, 0.3), _p(0.34, 0.12), tinta, g)
			draw_line(_p(0.5, 0.3), _p(0.66, 0.12), tinta, g)
		"ancla":
			draw_arc(_p(0.5, 0.2), lado * 0.07, 0.0, TAU, 12, tinta, g)
			draw_line(_p(0.5, 0.27), _p(0.5, 0.78), tinta, g * 1.3)
			draw_line(_p(0.34, 0.38), _p(0.66, 0.38), tinta, g * 1.2)
			draw_arc(_p(0.5, 0.52), lado * 0.26, PI * 0.15, PI * 0.85, 14, tinta, g * 1.3)
		"avion":
			draw_line(_p(0.5, 0.14), _p(0.5, 0.8), tinta, g * 2.0)
			draw_colored_polygon(PackedVector2Array([_p(0.12, 0.52), _p(0.5, 0.34), _p(0.88, 0.52), _p(0.5, 0.46)]), tinta)
			draw_colored_polygon(PackedVector2Array([_p(0.34, 0.8), _p(0.5, 0.68), _p(0.66, 0.8)]), tinta)
		"engranaje":
			for i in 8:
				var ang := TAU * float(i) / 8.0
				draw_line(_p(0.5, 0.48) + Vector2.from_angle(ang) * lado * 0.2, _p(0.5, 0.48) + Vector2.from_angle(ang) * lado * 0.34, tinta, lado * 0.1)
			draw_circle(_p(0.5, 0.48), lado * 0.24, tinta)
			draw_circle(_p(0.5, 0.48), lado * 0.09, fondo)
		"tren":
			draw_style_box(Tema.caja(tinta, int(lado * 0.1)), Rect2(_p(0.2, 0.2), _p(0.6, 0.46)))
			draw_rect(Rect2(_p(0.27, 0.27), _p(0.46, 0.16)), fondo.lightened(0.25))
			draw_circle(_p(0.32, 0.56), lado * 0.04, Tema.ORO)
			draw_circle(_p(0.68, 0.56), lado * 0.04, Tema.ORO)
			draw_line(_p(0.3, 0.66), _p(0.2, 0.78), tinta, g)
			draw_line(_p(0.7, 0.66), _p(0.8, 0.78), tinta, g)
		"metro":
			draw_colored_polygon(PackedVector2Array([_p(0.5, 0.1), _p(0.86, 0.46), _p(0.5, 0.82), _p(0.14, 0.46)]), tinta)
			draw_polyline(PackedVector2Array([_p(0.33, 0.6), _p(0.33, 0.34), _p(0.5, 0.5), _p(0.67, 0.34), _p(0.67, 0.6)]), fondo, g * 1.4)
		"sobre":
			draw_rect(Rect2(_p(0.14, 0.28), _p(0.72, 0.46)), tinta)
			draw_polyline(PackedVector2Array([_p(0.14, 0.28), _p(0.5, 0.56), _p(0.86, 0.28)]), fondo, g * 1.2)
		"moneda":
			for i in 3:
				draw_circle(_p(0.5, 0.7 - 0.12 * i), lado * 0.24, tinta)
				draw_arc(_p(0.5, 0.7 - 0.12 * i), lado * 0.24, 0.0, PI, 10, fondo, g * 0.6)
			draw_circle(_p(0.5, 0.42), lado * 0.13, Tema.ORO)
		"loteria":
			for b in [[0.3, 0.6], [0.7, 0.6], [0.5, 0.32]]:
				draw_circle(_p(b[0], b[1]), lado * 0.15, tinta)
				draw_circle(_p(b[0], b[1]), lado * 0.06, fondo.lightened(0.3))
		"zona":
			draw_rect(Rect2(_p(0.14, 0.56), _p(0.34, 0.2)), tinta)
			draw_rect(Rect2(_p(0.52, 0.56), _p(0.34, 0.2)), tinta)
			draw_rect(Rect2(_p(0.32, 0.32), _p(0.36, 0.2)), tinta)
			for x in [0.22, 0.31, 0.4, 0.6, 0.69, 0.78]:
				draw_line(_p(x, 0.59), _p(x, 0.73), fondo, maxf(1.0, g * 0.5))
		"espiga":
			draw_line(_p(0.5, 0.82), _p(0.5, 0.16), tinta, g)
			for i in 4:
				var y := 0.24 + 0.13 * float(i)
				draw_set_transform(_p(0.42, y), -0.6, Vector2(1.0, 0.55))
				draw_circle(Vector2.ZERO, lado * 0.1, tinta)
				draw_set_transform(_p(0.58, y), 0.6, Vector2(1.0, 0.55))
				draw_circle(Vector2.ZERO, lado * 0.1, tinta)
			draw_set_transform(Vector2.ZERO)
		"gota":
			draw_colored_polygon(PackedVector2Array([_p(0.5, 0.12), _p(0.72, 0.5), _p(0.28, 0.5)]), tinta)
			draw_circle(_p(0.5, 0.56), lado * 0.23, tinta)
			draw_circle(_p(0.42, 0.56), lado * 0.06, fondo.lightened(0.35))
		"isla":
			draw_colored_polygon(PackedVector2Array([_p(0.34, 0.8), _p(0.34, 0.22), _p(0.46, 0.14), _p(0.64, 0.16), _p(0.66, 0.36),
				_p(0.58, 0.42), _p(0.66, 0.52), _p(0.6, 0.8)]), tinta)
			draw_rect(Rect2(_p(0.42, 0.3), _p(0.14, 0.04)), fondo)
		"puerto":
			draw_line(_p(0.3, 0.68), _p(0.3, 0.14), tinta, g * 1.3)
			draw_line(_p(0.22, 0.16), _p(0.82, 0.16), tinta, g * 1.3)
			draw_line(_p(0.72, 0.16), _p(0.72, 0.4), tinta, maxf(1.0, g * 0.6))
			draw_rect(Rect2(_p(0.64, 0.4), _p(0.16, 0.1)), Tema.ORO)
			draw_colored_polygon(PackedVector2Array([_p(0.14, 0.62), _p(0.88, 0.62), _p(0.78, 0.76), _p(0.22, 0.76)]), tinta)
		"litio":
			var hex := PackedVector2Array()
			for i in 6:
				hex.append(_p(0.5, 0.48) + Vector2.from_angle(TAU * float(i) / 6.0 + PI / 6.0) * lado * 0.3)
			draw_colored_polygon(hex, tinta)
			draw_circle(_p(0.5, 0.48), lado * 0.1, fondo)
		"rayo":
			draw_colored_polygon(PackedVector2Array([_p(0.56, 0.1), _p(0.28, 0.52), _p(0.48, 0.52), _p(0.42, 0.84), _p(0.72, 0.4), _p(0.52, 0.4)]), tinta)
		_:
			draw_circle(_p(0.5, 0.48), lado * 0.2, tinta)
