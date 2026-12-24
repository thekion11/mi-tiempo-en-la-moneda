class_name PublicoDebate
extends Control
## Barra del público en el debate televisado (dueño, 23-dic-2026: «Las cinco, en orden»): qué parte de la sala está contigo y cuál con el
## rival, con los puntos que llevas de verdad (DebateMemoria.publico). Va arriba de la charla, bajo los puntos de ronda; al terminar una
## ronda se mueve desde donde estaba. Los porcentajes van escritos: el color no es la única señal. No recibe toques y muere con la charla.

const ANCHO := 268.0
const ALTO := 40.0
const RADIO := 5

var valor: float = 50.0:
	set(v):
		valor = v
		queue_redraw()

var _fondo: StyleBoxFlat = Tema.caja(Color(Tema.OCEANO, 0.9), 12)
var _tu: StyleBoxFlat = Tema.caja(Tema.ORO, RADIO)
var _rival: StyleBoxFlat = Tema.caja(Tema.ROJO, RADIO)


static func poner(charla: Control, antes: float, ahora: float) -> PublicoDebate:
	## Agrega la barra a la charla; null si el debate no trae público (partidas de datos viejos).
	if ahora < 0.0:
		return null
	var b := PublicoDebate.new()
	b.name = "Publico"
	b.valor = ahora
	b.set_meta("antes", antes if antes >= 0.0 else ahora)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.set_anchors_preset(Control.PRESET_CENTER_TOP)
	b.offset_left = -ANCHO * 0.5
	b.offset_right = ANCHO * 0.5
	b.offset_top = Tema.margen_superior() + 48.0
	b.offset_bottom = b.offset_top + ALTO
	charla.add_child(b)
	return b


func _ready() -> void:
	var antes := float(get_meta("antes", valor))
	if not Movimiento.activo() or is_equal_approx(antes, valor):
		return
	var meta := valor
	valor = antes
	create_tween().tween_property(self, "valor", meta, 0.8).set_delay(0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _draw() -> void:
	draw_style_box(_fondo, Rect2(Vector2(-8.0, -4.0), Vector2(ANCHO + 16.0, ALTO + 8.0)))
	var f := Tema.fuente_texto(600)
	var tu := roundi(valor)
	var izq := tr("Contigo %d %%") % tu
	var der := tr("Con el rival %d %%") % (100 - tu)
	draw_string(f, Vector2(0.0, 14.0), izq, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Tema.ORO)
	draw_string(f, Vector2(ANCHO - f.get_string_size(der, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x, 14.0), der, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Tema.CREMA)
	var x := ANCHO * clampf(valor / 100.0, 0.0, 1.0)
	draw_style_box(_rival, Rect2(0.0, 22.0, ANCHO, 12.0))
	draw_style_box(_tu, Rect2(0.0, 22.0, x, 12.0))
	draw_line(Vector2(ANCHO * 0.5, 19.0), Vector2(ANCHO * 0.5, 37.0), Color(Tema.CREMA, 0.7), 1.5)
