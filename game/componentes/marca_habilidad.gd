class_name MarcaHabilidad
extends Control
## §R15 (dueño, 23-dic-2026: «el arbol de habilidades debe tener una estetica mejor»): la marca de un nodo en la escalera de su rama.
## Un círculo con el estado del nodo (tienes: relleno con el color de la rama y un visto; a la venta: anillo de la rama con el nivel;
## bloqueado: gris con candado; oculto: anillo dorado con «?») y la línea que lo une con el nodo anterior y el siguiente, de color cuando el
## tramo ya está comprado. Solo dibuja: no recibe toques (el botón del nodo está al lado).

const ANCHO := 40.0
const RADIO := 15.0
const GRIS := Color("#274A66")  # línea y anillo apagados (el fondo de las barras de FilasUI.chip_barra)

var color: Color = Tema.ORO
var estado: String = "libre"  # tiene | libre | bloqueada | oculta
var nivel: int = 1
var arriba: bool = false  # hay un nodo antes en la escalera
var abajo: bool = false  # hay un nodo después
var arriba_activa: bool = false  # el nodo anterior ya se compró
var _fuente: Font


static func crear(p_color: Color, p_estado: String, p_nivel: int, p_arriba: bool, p_abajo: bool, p_arriba_activa: bool) -> MarcaHabilidad:
	var m := MarcaHabilidad.new()
	m.color = p_color
	m.estado = p_estado
	m.nivel = p_nivel
	m.arriba = p_arriba
	m.abajo = p_abajo
	m.arriba_activa = p_arriba_activa
	m.custom_minimum_size = Vector2(ANCHO, 52.0)
	m.size_flags_vertical = Control.SIZE_FILL
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return m


func _draw() -> void:
	var c := Vector2(ANCHO * 0.5, 26.0)  # a la altura del título del botón del nodo (alto 52)
	if arriba:
		draw_line(Vector2(c.x, 0.0), Vector2(c.x, c.y - RADIO), color if arriba_activa else GRIS, 3.0)
	if abajo:
		draw_line(Vector2(c.x, c.y + RADIO), Vector2(c.x, size.y), color if estado == "tiene" else GRIS, 3.0)
	if _fuente == null:
		_fuente = Tema.fuente_titulo()
	match estado:
		"tiene":
			draw_circle(c, RADIO, color)
			draw_polyline(PackedVector2Array([c + Vector2(-6, 0), c + Vector2(-2, 5), c + Vector2(7, -5)]), Tema.TINTA, 3.0, true)
		"libre":
			draw_circle(c, RADIO, FilasUI.HONDO)
			draw_arc(c, RADIO - 1.5, 0.0, TAU, 32, color, 3.0, true)
			_numero(c, str(nivel), color)
		"oculta":
			draw_circle(c, RADIO, FilasUI.HONDO)
			for i in range(8):  # anillo punteado: algo hay, pero no se ve
				draw_arc(c, RADIO - 1.5, i * TAU / 8.0, i * TAU / 8.0 + TAU / 16.0, 4, Tema.ORO, 3.0, true)
			_numero(c, "?", Tema.ORO)
		_:
			draw_circle(c, RADIO, FilasUI.HONDO.darkened(0.2))
			draw_arc(c, RADIO - 1.0, 0.0, TAU, 32, GRIS, 2.0, true)
			draw_rect(Rect2(c + Vector2(-5, -1), Vector2(10, 8)), Tema.TEXTO_SUAVE)  # candado: cuerpo
			draw_arc(c + Vector2(0, -1), 3.5, PI, TAU, 8, Tema.TEXTO_SUAVE, 2.0, true)  # y asa


func _numero(c: Vector2, t: String, col: Color) -> void:
	var tam := 15
	var w := _fuente.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	draw_string(_fuente, c + Vector2(-w * 0.5, tam * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, col)
