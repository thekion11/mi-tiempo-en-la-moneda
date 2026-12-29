class_name BotonesLinea
extends Control
## Lo que flota sobre el mapa donde se traza una línea: el tipo elegido (tocarlo lo cambia), salir o volver, y las herramientas.

var p: PantallaLinea
var _tipo: Button
var _salir: BotonMapa
var _quitar: Button
var _bot: Dictionary = {}
var _mazo: MazoLinea
var _lado := VBoxContainer.new()  # la columna de las herramientas…
var _otra := VBoxContainer.new()  # …y una segunda a su izquierda cuando no caben
var _desde := Vector2.INF


static func crear(pantalla: PantallaLinea) -> BotonesLinea:
	var b := BotonesLinea.new()
	b.p = pantalla
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if Disposicion.activa():
		b.offset_right = -MesaObra.ANCHO
	b._armar(pantalla.mapa)
	return b


func _armar(mapa: EditorLinea) -> void:
	var alto := Tema.margen_superior() + 6.0
	_tipo = Button.new()
	_tipo.name = "TipoElegido"
	_tipo.focus_mode = Control.FOCUS_NONE
	_tipo.add_theme_font_override("font", Tema.fuente_titulo())
	_tipo.add_theme_font_size_override("font_size", 14)
	_tipo.custom_minimum_size = Vector2(0, 46)
	_tipo.position = Vector2(10, alto)
	_tipo.pressed.connect(func() -> void: p._ir_a("tipo"))
	_tipo.draw.connect(func() -> void:  # la punta hacia abajo dibujada: la letra del juego no la trae
		var c := Vector2(_tipo.size.x - 20.0, _tipo.size.y * 0.5 + 1.0)
		_tipo.draw_colored_polygon(PackedVector2Array([c + Vector2(-5, -3), c + Vector2(5, -3), c + Vector2(0, 4)]), _tipo.get_theme_color("font_color")))
	add_child(_tipo)
	_mazo = MazoLinea.new()
	_mazo.position = Vector2(14, alto - 2.0)
	add_child(_mazo)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 7)
	fila.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	fila.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	fila.offset_top = alto
	fila.offset_right = -10.0
	fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for v in [_otra, _lado]:
		v.add_theme_constant_override("separation", 7)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fila.add_child(v)
	_salir = BotonMapa.crear("salir", tr("Salir"), p._atras)
	_lado.add_child(_salir)
	var zonas := func() -> void:
		mapa.ver_zonas = not mapa.ver_zonas
		mapa.queue_redraw()
		pintar()
	for x in [["deshacer", tr("Deshacer"), mapa.deshacer], ["rehacer", tr("Rehacer"), mapa.rehacer], ["zonas", tr("Ver dónde falta Metro"), zonas], ["borrar", tr("Borrar todo"), mapa.borrar], ["ayuda", tr("Cómo se traza una línea"), GuiaLinea.alternar.bind(p)]]:
		var b := BotonMapa.crear(x[0], x[1], x[2])
		_bot[x[0]] = b
		_lado.add_child(b)
	add_child(fila)
	_quitar = Tema.boton("", Tema.ROJO, Tema.TEXTO, 13, 44)
	_quitar.name = "QuitarEstacion"
	_quitar.focus_mode = Control.FOCUS_NONE
	_quitar.pressed.connect(mapa.quitar)
	_quitar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_quitar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_quitar.offset_top = alto + 54.0
	add_child(_quitar)


func acomodar(libre: float) -> void:
	## `libre`: hasta dónde llega el mapa destapado. Si las herramientas no caben en una columna (teléfono chico, letra grande), van en dos.
	var caben := (_lado.get_parent() as Control).offset_top + 53.0 * float(_bot.size() + 1) <= libre
	for k in ["zonas", "borrar", "ayuda"]:
		var va := _lado if caben else _otra
		if _bot[k].get_parent() != va:
			_bot[k].reparent(va, false)


func vuela(desde: Vector2) -> void:
	## La próxima carta del mazo parte desde ahí.
	_desde = desde


func pintar() -> void:
	## Deja cada botón según la fase: al decidir solo queda volver.
	var traza := p.fase == "traza"
	_salir.que = "volver" if p.volver() else "salir"
	_salir.accessibility_name = tr("Volver") if p.volver() else tr("Salir")
	_salir.tooltip_text = _salir.accessibility_name
	_salir.queue_redraw()
	_mazo.pintar(p.presenta.mazo, _desde)
	_desde = Vector2.INF
	_tipo.visible = traza
	_tipo.text = "  %s       " % (CartasDeLinea.corto(p.modo) if p.linea == "" else tr("Ampliar %s") % p.linea)
	var col := p.color_actual()
	for e in ["normal", "hover", "pressed"]:
		_tipo.add_theme_stylebox_override(e, Tema.caja(col if e == "normal" else col.lightened(0.12), 23, Color.WHITE, 2))
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		_tipo.add_theme_color_override(c, ColoresLinea.tinta(col))
	for k in _bot:
		(_bot[k] as Button).visible = (traza or (k == "ayuda" and p.fase == "tipo")) and not (k == "ayuda" and p.has_meta("reto"))
	var m := p.mapa
	(_bot["deshacer"] as Button).disabled = not m.puede_deshacer()
	(_bot["rehacer"] as Button).disabled = not m.puede_rehacer()
	(_bot["borrar"] as Button).disabled = m.est.is_empty()
	(_bot["zonas"] as BotonMapa).marcado = m.ver_zonas
	(_bot["ayuda"] as BotonMapa).marcado = p.guia != null
	_quitar.visible = traza and m.seleccion >= 0
	_quitar.text = tr("Quitar la estación %d") % (m.seleccion + 1)
