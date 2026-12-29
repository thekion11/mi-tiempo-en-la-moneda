class_name LetreroLinea
extends VBoxContainer
## Bautizar una línea propia y sus estaciones: se toca una estación en el mapa y se escribe en su letrero. Lo que queda en blanco usa el nombre
## que se ve en gris.

signal listo

var p: PantallaLinea
var sel := 0  # estación elegida; -1: la línea
var _mapa: CartaProyecto.MapaDeCarta
var _cual: Label
var _campo: LineEdit
var _banda: Panel


static func crear(pantalla: PantallaLinea) -> LetreroLinea:
	var n := LetreroLinea.new()
	n.p = pantalla
	n.name = "LetreroLinea"
	n.sel = -1 if pantalla.linea == "" else 0
	n.size_flags_vertical = Control.SIZE_EXPAND_FILL
	n.add_theme_constant_override("separation", 10)
	return n


func _ready() -> void:
	var marco := CartaProyecto.marco_carta()
	marco.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_mapa = CartaProyecto.MapaDeCarta.de(p)
	_mapa.custom_minimum_size = Vector2(0, 150)
	_mapa.mouse_filter = Control.MOUSE_FILTER_STOP
	_mapa.tocada.connect(func(i: int) -> void: _ir(i - _primera()))
	marco.add_child(_mapa)
	add_child(marco)
	add_child(_letrero())
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	var antes := BotonMapa.crear("volver", Idioma.t("La anterior"), func() -> void: _ir(sel - 1))
	var sigue := BotonMapa.crear("seguir", Idioma.t("La que sigue"), func() -> void: _ir(sel + 1))
	var ok := Barras.boton_jugar()
	ok.name = "NombresListos"
	ok.text = Idioma.t("Listo")
	ok.custom_minimum_size = Vector2(0, 50)
	ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ok.pressed.connect(listo.emit)
	for x in [antes, ok, sigue]:
		fila.add_child(x)
	add_child(fila)
	_ir(sel)


func _primera() -> int:
	## En la ampliación, la primera estación dibujada es la punta que ya existía.
	return p.estudio["est"].size() - p.mapa.est.size()


func _letrero() -> Control:
	## Un letrero de andén: la banda con el color de la línea y el nombre en grande.
	var caja := PanelContainer.new()
	var sb := Tema.caja(Color.WHITE, 14, Tema.CREMA, 2)
	sb.shadow_color = Color(0, 0, 0, 0.4)
	sb.shadow_size = 10
	for m in ["left", "right", "top", "bottom"]:
		sb.set("content_margin_" + m, 0.0)
	caja.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	caja.add_child(v)
	_banda = Panel.new()
	_banda.custom_minimum_size = Vector2(0, 28.0 * Ajustes.escala_texto())
	var col := p.color_actual()
	var fondo := Tema.caja(col, 12)
	fondo.corner_radius_bottom_left = 0
	fondo.corner_radius_bottom_right = 0
	_banda.add_theme_stylebox_override("panel", fondo)
	_cual = Tema.etiqueta_corta("", 12, ColoresLinea.tinta(col), false, 800)
	_cual.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cual.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cual.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banda.add_child(_cual)
	v.add_child(_banda)
	_campo = Tema.campo("", 26)
	_campo.name = "NombreEnLetrero"
	_campo.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_campo.custom_minimum_size = Vector2(0, 62)
	_campo.add_theme_font_override("font", Tema.fuente_titulo())
	_campo.add_theme_font_size_override("font_size", 21)
	_campo.add_theme_color_override("font_color", Tema.TINTA)
	_campo.add_theme_color_override("font_placeholder_color", Tema.GRIS_CLARO)
	_campo.add_theme_color_override("caret_color", Tema.TINTA)
	for e in ["normal", "focus"]:
		_campo.add_theme_stylebox_override(e, Tema.caja(Color(1, 1, 1, 0), 10))
	_campo.text_changed.connect(_escribir)
	_campo.text_submitted.connect(func(_t: String) -> void: _ir(sel + 1))
	v.add_child(_campo)
	return caja


func _escribir(t: String) -> void:
	if sel < 0:
		p.nombre = t
	else:
		p.nombrar(sel, t)


func _ir(i: int) -> void:
	## Muestra el letrero de esa estación; antes de la primera está el nombre de la línea, y después de la última se vuelve a empezar.
	var n := p.mapa.est.size()
	var desde := -1 if p.linea == "" else 0
	sel = n - 1 if i < desde else (desde if i >= n else i)
	_mapa.elegida = sel + _primera() if sel >= 0 else -1
	_mapa.queue_redraw()
	if sel < 0:
		_cual.text = Idioma.t("LA LÍNEA")
		_campo.max_length = 30
		_campo.placeholder_text = Idioma.t("Línea P%d") % (p.motor.estado.lineas_jugador.size() + 1)
		_campo.text = p.nombre
	else:
		_cual.text = Idioma.t("ESTACIÓN %d DE %d") % [sel + 1, n]
		_campo.max_length = 26
		_campo.placeholder_text = NombrarLinea.sugeridos(p)[sel]
		_campo.text = String(p.nombres.get(p.mapa.id_de(sel), ""))
	_campo.caret_column = _campo.text.length()
