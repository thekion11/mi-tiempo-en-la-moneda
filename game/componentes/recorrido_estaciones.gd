class_name RecorridoEstaciones
extends ScrollContainer
## La línea con sus estaciones para elegir una (panel «Estaciones»). En una línea larga cada estación conserva su ancho para el dedo y el
## recorrido se desliza; la elegida queda siempre a la vista.

signal tocada(i: int)

const ANCHO := 44.0  # lo mínimo por estación

var _motor: MotorTurno
var _ln := {}
var _orden: Array[int] = []  # número de cada estación, de una punta a la otra (EstacionesIdentidad.indices)
var _elegida := 0
var _tira: Control


static func crear(p_motor: MotorTurno, p_ln: Dictionary) -> RecorridoEstaciones:
	var r := RecorridoEstaciones.new()
	r.name = "Recorrido"
	r._motor = p_motor
	r._ln = p_ln
	r._orden = p_motor.mod.estaciones.indices(String(p_ln["id"]))
	r.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	r.follow_focus = true  # con teclado, el recorrido sigue a la estación
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r._armar()
	return r


func _armar() -> void:
	_tira = Control.new()
	_tira.custom_minimum_size = Vector2(ANCHO * float(_orden.size()), 48)
	_tira.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tira.draw.connect(_dibujar)
	add_child(_tira)
	for k in range(_orden.size()):
		var b := Button.new()
		b.name = "Estacion%d" % _orden[k]
		b.flat = true
		b.mouse_filter = Control.MOUSE_FILTER_PASS  # deslizar el dedo sobre una estación mueve el recorrido
		b.tooltip_text = RedCrecimiento.estacion(ImprevistosObra.nombre_estacion(_ln, _orden[k]))
		b.accessibility_name = b.tooltip_text
		b.add_theme_stylebox_override("focus", Tema.foco())
		b.anchor_left = float(k) / float(_orden.size())
		b.anchor_right = float(k + 1) / float(_orden.size())
		b.anchor_bottom = 1.0
		b.pressed.connect(func() -> void: tocada.emit(_orden[k]))
		_tira.add_child(b)


func ir(i: int) -> void:
	## La estación elegida pasa a ser la número `i`.
	_elegida = i
	refrescar()
	if is_inside_tree():
		_mostrar.call_deferred()


func _ready() -> void:
	resized.connect(_mostrar.call_deferred)


func _mostrar() -> void:
	if is_inside_tree():
		ensure_control_visible(_tira.get_child(maxi(0, _orden.find(_elegida))))


func refrescar() -> void:
	_tira.queue_redraw()


func decir(dice: Callable) -> void:
	## Nombre de cada estación para el lector de pantalla: `dice`(número) -> texto.
	for k in range(_orden.size()):
		(_tira.get_child(k) as Button).accessibility_name = dice.call(_orden[k])


func _dibujar() -> void:
	## Llena la que miras y gris la que está en obras; debajo, cuántas de las tres cosas tiene.
	var c := RedVista.color_de(_ln)
	var w := _tira.size.x / float(_orden.size())
	var y := 17.0
	_tira.draw_line(Vector2(w * 0.5, y), Vector2(_tira.size.x - w * 0.5, y), c, 6.0, true)
	var es := _motor.mod.estaciones
	for k in range(_orden.size()):
		var i := _orden[k]
		var p := Vector2(w * (float(k) + 0.5), y)
		_tira.draw_circle(p, 13.0 if i == _elegida else 9.0, c)
		_tira.draw_circle(p, 9.0 if i == _elegida else 5.0, Tema.ORO if i == _elegida else (Color.WHITE if es.abierta(String(_ln["id"]), i) else Tema.GRIS_CLARO))
		var x := es.elegido(String(_ln["id"]), i)
		_tira.draw_string(Tema.fuente_texto(700), p + Vector2(-20, 28), "%d/3" % x.size(), HORIZONTAL_ALIGNMENT_CENTER, 40, 11, Tema.TINTA if x.size() > 0 else Tema.GRIS_CLARO)
