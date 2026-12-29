class_name MazoAnalisis
extends VBoxContainer
## El análisis completo de una línea como un mazo: una carta grande a la vez y, abajo, todas en abanico. Se cambia tocando otra, deslizando
## hacia el lado, con las flechas del teclado o con las de la pantalla (en las bajas, donde el abanico no cabe).

const ESCALA := 0.6  # de las cartas del abanico
const DESLIZA := 60.0  # px hacia el lado para pasar de carta

var cual := 0
var _cartas: Array = []
var _rollo: ScrollContainer
var _mano: ManoLinea
var _cuenta: Label
var _toque := Vector2.INF


static func crear(cartas: Array, primera: int = 0) -> MazoAnalisis:
	## `cartas`: AnalisisLineaUI.cartas.
	var m := MazoAnalisis.new()
	m._cartas = cartas
	m.cual = primera
	m.name = "MazoAnalisis"
	m.size_flags_vertical = Control.SIZE_EXPAND_FILL
	m.add_theme_constant_override("separation", 8)
	return m


func _ready() -> void:
	_rollo = ScrollContainer.new()
	_rollo.name = "ScrollAnalisis"
	_rollo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_rollo.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_rollo)
	if Tema.pantalla_baja() or Disposicion.activa():
		add_child(_flechas())
	else:
		_cuenta = Tema.etiqueta_corta("", 14, Tema.TEXTO, false, 700)
		_cuenta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(_cuenta)
		_mano = ManoLinea.new()
		_mano.escala = ESCALA
		_mano.custom_minimum_size = Vector2(0, _mano.alto())
		_mano.elegida.connect(func(id: String) -> void: ir(_indice(id)))
		add_child(_mano)
	_mostrar(0)


func _flechas() -> Control:
	var h := HBoxContainer.new()
	h.add_child(BotonMapa.crear("volver", Idioma.t("La anterior"), func() -> void: ir(cual - 1)))
	_cuenta = Tema.etiqueta_corta("", 14, Tema.TEXTO, false, 700)
	_cuenta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cuenta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cuenta.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(_cuenta)
	h.add_child(BotonMapa.crear("seguir", Idioma.t("La que sigue"), func() -> void: ir(cual + 1)))
	return h


func _indice(id: String) -> int:
	for i in range(_cartas.size()):
		if String(_cartas[i]["id"]) == id:
			return i
	return 0


func ir(i: int) -> void:
	## Pone esa carta al frente; después de la última vuelve la primera.
	var nueva := posmod(i, _cartas.size())
	if nueva == cual:
		return
	var lado := signi(i - cual)
	cual = nueva
	_mostrar(lado)


func _mostrar(lado: int) -> void:
	## `lado`: desde dónde entra (1 derecha, -1 izquierda, 0 no se mueve).
	var d: Dictionary = _cartas[cual]
	for x in _rollo.get_children():
		_rollo.remove_child(x)
		x.queue_free()
	var c := _grande(d)
	_rollo.add_child(c)
	_rollo.scroll_vertical = 0
	if _mano != null:
		_mano.pintar(_cartas.map(func(x: Dictionary) -> Dictionary: return _chica(x)), String(d["id"]))
	_cuenta.text = "%s · %s" % [d["titulo"], Idioma.t("%d de %d") % [cual + 1, _cartas.size()]]
	if lado != 0 and Movimiento.activo():
		c.modulate.a = 0.0
		c.pivot_offset = Vector2(_rollo.size.x * 0.5, _rollo.size.y)
		c.rotation_degrees = 5.0 * lado
		var tw := c.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, "rotation_degrees", 0.0, 0.24)
		tw.tween_property(c, "modulate:a", 1.0, 0.16)


static func _chica(x: Dictionary) -> Dictionary:
	var c := x.duplicate()
	c.erase("cuerpo")
	c["muda"] = true  # tan chica no se leería: el nombre de la que está al frente va arriba del abanico
	return c


func _grande(d: Dictionary) -> Control:
	var c := CartaProyecto.marco_carta()
	c.name = "CartaAnalisis"
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER | Control.SIZE_EXPAND
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	c.add_child(v)
	v.add_child(Tema.imagen(String(d["dibujo"]), 72.0 if _mano == null else 118.0, 13.0))
	v.add_child(CartaProyecto._margen(Tema.etiqueta(String(d["largo"]), 19, Tema.TEXTO, true)))
	v.add_child(CartaProyecto._margen((d["cuerpo"] as Callable).call()))
	v.add_child(Control.new())  # un respiro antes del borde
	return c


func _unhandled_key_input(ev: InputEvent) -> void:
	if ev.is_action_pressed("ui_left") or ev.is_action_pressed("ui_right"):
		get_viewport().set_input_as_handled()
		ir(cual + (1 if ev.is_action_pressed("ui_right") else -1))


func _input(ev: InputEvent) -> void:
	## Deslizar hacia el lado la carta grande pasa a la que sigue.
	if not (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT) or not is_visible_in_tree():
		return
	if ev.pressed:
		var sobre := get_viewport().gui_get_hovered_control()  # si hay un aviso encima, el gesto es de él
		_toque = ev.position if _rollo.get_global_rect().has_point(ev.position) and (sobre == null or _rollo == sobre or _rollo.is_ancestor_of(sobre)) else Vector2.INF
	elif _toque != Vector2.INF:
		var d: Vector2 = ev.position - _toque
		_toque = Vector2.INF
		if not ev.canceled and absf(d.x) > DESLIZA and absf(d.x) > absf(d.y) * 1.5:
			ir(cual - signi(roundi(d.x)))
