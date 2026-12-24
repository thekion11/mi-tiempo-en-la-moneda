class_name HitosCadena
extends Control
## Hitos de una charla por pasos: tema, tono y cierre de la cadena nacional, o las rondas del debate. Una línea con un punto por paso
## arriba de la pantalla: los cumplidos en dorado, el actual con borde y los que faltan tenues. Al llegar a un paso, la línea avanza
## hasta su punto y este se enciende; tras responder, el punto se llena con el color del veredicto. Adorno: el paso o el veredicto
## siempre va escrito en la charla. No recibe toques. Vive y muere con la charla que lo muestra.

const LARGO := 132.0
const ALTO := 24.0

var total: int = 3
var actual: int = 1  # paso en curso, desde 1
var cumplido: bool = false  # el paso actual ya se respondió
var color: Color = Tema.ORO  # con qué se llena el punto recién cumplido
var avance: float = 1.0:  # 0..1: llegada de la línea y encendido del punto
	set(v):
		avance = v
		queue_redraw()

var _fondo: StyleBoxFlat = Tema.caja(Color(Tema.OCEANO, 0.88), 15)  # pastilla: los puntos no se mezclan con la cabecera de abajo


static func poner(charla: Control, p_actual: int, p_total: int, p_cumplido: bool = false, p_color: Color = Tema.ORO) -> HitosCadena:
	var h := HitosCadena.new()
	h.name = "Hitos"
	h.actual = p_actual
	h.total = maxi(1, p_total)
	h.cumplido = p_cumplido
	h.color = p_color
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.set_anchors_preset(Control.PRESET_CENTER_TOP)
	h.offset_left = -LARGO * 0.5
	h.offset_right = LARGO * 0.5
	h.offset_top = Tema.margen_superior() + 13.0
	h.offset_bottom = h.offset_top + ALTO
	charla.add_child(h)
	return h


func _ready() -> void:
	if not Movimiento.activo():
		return
	avance = 0.0
	create_tween().tween_property(self, "avance", 1.0, 0.6).set_delay(0.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _punto(k: int) -> Vector2:
	return Vector2(12.0 + (LARGO - 24.0) * (float(k) / float(total - 1) if total > 1 else 0.5), ALTO * 0.5)


func _draw() -> void:
	draw_style_box(_fondo, Rect2(Vector2(-6.0, -3.0), Vector2(LARGO + 12.0, ALTO + 6.0)))
	draw_line(_punto(0), _punto(total - 1), Color(Tema.CREMA, 0.3), 2.0)
	var intenso := Movimiento.intenso()
	var llega := _punto(actual - 1)
	if actual > 1:
		var desde := _punto(actual - 2)
		draw_line(_punto(0), llega if cumplido or not intenso else desde.lerp(llega, avance), Tema.ORO, 2.0)
	for k in range(total):
		var p := _punto(k)
		if k < actual - 1:
			draw_circle(p, 5.0, Tema.ORO)
		elif k > actual - 1:
			draw_circle(p, 5.0, Tema.OCEANO)
			draw_arc(p, 5.0, 0.0, TAU, 20, Color(Tema.CREMA, 0.5), 1.5, true)
		else:
			var r := 6.0 + (3.0 * sin(PI * avance) if intenso else 0.0)
			draw_circle(p, r, Tema.OCEANO.lerp(color, avance) if cumplido else Tema.OCEANO)
			draw_arc(p, r, 0.0, TAU, 24, Color(color if cumplido else Tema.ORO, 0.3 + 0.7 * avance), 2.0, true)
			if cumplido and intenso and avance < 1.0:  # onda del veredicto
				draw_arc(p, 6.0 + 14.0 * avance, 0.0, TAU, 28, Color(color, 1.0 - avance), 2.0, true)
