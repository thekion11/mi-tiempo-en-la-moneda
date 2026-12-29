class_name HojaProyecto
extends Control
## La carta final de una línea propia sobre la mesa: se mira, se da vuelta para ver por qué tiene esa nota, se bautiza y se aprueba.

const ESPERA := 0.7  # s antes de poder aprobar
const TIMBRE := 0.9  # s que se ve la carta timbrada antes de volver al juego

var p: PantallaLinea
var cara := "carta"  # carta · reverso · nombres
var _detalle: Control  # el análisis completo
var _carta: Control
var timbrada := false  # ya está aprobada: falta que caiga el timbre, y «Atrás» no la interrumpe
var _timbre := 0.0  # 0 a 1: qué tan puesto está el timbre


static func crear(pantalla: PantallaLinea) -> HojaProyecto:
	var h := HojaProyecto.new()
	h.p = pantalla
	h.name = "HojaProyecto"
	return h


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_armar()


func _armar() -> void:
	for x in get_children():
		remove_child(x)
		x.queue_free()
	var fondo := TextureRect.new()
	fondo.texture = Tema.textura_arte(CartasDeLinea.ARTE % ("modo_" + String(p.estudio["modo"])))
	fondo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fondo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.modulate = Color(0.32, 0.36, 0.42)
	add_child(fondo)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.offset_top = Tema.margen_superior() + 6.0
	col.offset_bottom = -maxf(12.0, Tema.margen_inferior())
	col.offset_left = 16.0
	col.offset_right = -16.0
	if Disposicion.activa():
		col.anchor_left = 0.5
		col.anchor_right = 0.5
		col.offset_left = -240.0
		col.offset_right = 240.0
	add_child(col)
	var cab := HBoxContainer.new()
	cab.add_theme_constant_override("separation", 10)
	cab.add_child(BotonMapa.crear("volver", tr("Volver"), p._atras))
	var t := Tema.etiqueta(tr("Ponle nombre") if cara == "nombres" else tr("Tu proyecto"), 22, Tema.TEXTO, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cab.add_child(t)
	col.add_child(cab)
	if cara == "nombres":
		var letrero := LetreroLinea.crear(p)
		letrero.listo.connect(_girar.bind("carta"))
		col.add_child(letrero)
		return
	var sc := ScrollContainer.new()
	sc.name = "RolloProyecto"
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_carta = CartaProyecto.crear(p, true) if cara == "carta" else ReversoLinea.crear(p, _abrir_todo)
	_carta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_carta.size_flags_vertical = Control.SIZE_SHRINK_CENTER | Control.SIZE_EXPAND
	sc.add_child(_carta)
	col.add_child(sc)
	var falta := p.por_que_no()
	if falta != "":
		col.add_child(Tema.etiqueta(falta, 13, Tema.BAJA_TEXTO, false, 700))
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	for x in [["DarVuelta", tr("Por qué esa nota") if cara == "carta" else tr("Volver a la carta"), _girar.bind("reverso" if cara == "carta" else "carta")], ["PonerNombres", tr("Ponerle nombre"), _girar.bind("nombres")]]:
		var b := Tema.boton_secundario(x[1])
		b.name = x[0]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(x[2])
		fila.add_child(b)
	col.add_child(fila)
	var ok := Barras.boton_jugar()
	ok.name = "AprobarLinea"
	var capital := roundi(float(p.estudio["capital"]))
	ok.text = tr("Aprobar · %s") % AvisoTextos.movs(int(p.l.cfg()["costo_mov"])) + (tr(" y %d de capital") % capital if capital > 0 else "")
	ok.add_theme_font_size_override("font_size", 16)
	ok.disabled = true  # queda donde estaba «Elegir esta»: un doble toque no puede aprobar una obra sin leerla
	if bool(p.veredicto["ok"]):
		var tw_ok := ok.create_tween()
		tw_ok.tween_interval(ESPERA)
		tw_ok.tween_property(ok, "disabled", false, 0.0)
	ok.pressed.connect(p._aprobar)
	col.add_child(ok)
	if Movimiento.intenso():  # la carta llega a la mesa y se da vuelta
		var c := _carta
		c.resized.connect(func() -> void: c.pivot_offset = c.size * 0.5)
		c.scale = Vector2(0.06, 0.96)
		var tw := c.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, "scale", Vector2.ONE, 0.42)


func _girar(a: String) -> void:
	## Muestra la otra cara de la carta, o el mapa para bautizarla.
	cara = a
	_armar()


func timbrar(al_terminar: Callable) -> void:
	## La obra quedó aprobada: el timbre cae sobre la carta y, un momento después, se vuelve al juego.
	timbrada = true
	for b in find_children("*", "Button", true, false):
		(b as Button).disabled = true
	if not Movimiento.intenso() or _carta == null:
		al_terminar.call()
		return
	var sello := Control.new()
	sello.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sello.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sello.draw.connect(_dibujar_timbre.bind(sello))
	add_child(sello)
	var tw := create_tween()
	tw.tween_method(func(x: float) -> void:
		_timbre = x
		sello.queue_redraw(), 0.0, 1.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(Feedback.vibrar.bind(45))
	tw.tween_interval(TIMBRE)
	tw.tween_callback(al_terminar)


func _dibujar_timbre(ci: Control) -> void:
	var r := _carta.get_global_rect()
	var esc := lerpf(2.4, 1.0, _timbre)
	var txt := tr("APROBADA")
	var f := Tema.fuente_titulo()
	var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x
	var col := Color(Tema.BAJA_TEXTO, _timbre)
	ci.draw_set_transform(ci.get_global_transform().affine_inverse() * r.get_center(), -0.2, Vector2(esc, esc))
	ci.draw_style_box(CajasCompartidas.caja(Color(Tema.OCEANO, 0.85 * _timbre), 10), Rect2(-w * 0.5 - 18.0, -34.0, w + 36.0, 68.0))
	ci.draw_rect(Rect2(-w * 0.5 - 13.0, -29.0, w + 26.0, 58.0), col, false, 4.0)
	ci.draw_string(f, Vector2(-w * 0.5, 14.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 38, col)


func _abrir_todo() -> void:
	_abrir(tr("El análisis"), AnalisisLineaUI.crear(p.motor, p.estudio, p.color_actual()))


func _abrir(titulo: String, dentro: Control) -> void:
	## Hoja clara con el análisis completo: quien quiera, revisa cada cifra y su fuente.
	var h := ColorRect.new()
	h.color = Tema.FONDO_CLARO
	h.name = "HojaDetalle"
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 16.0
	col.offset_right = -16.0
	col.offset_top = Tema.margen_superior() + 6.0
	col.offset_bottom = -maxf(12.0, Tema.margen_inferior())
	if Disposicion.activa():
		col.anchor_left = 0.5
		col.anchor_right = 0.5
		col.offset_left = -300.0
		col.offset_right = 300.0
	col.add_theme_constant_override("separation", 10)
	var cab := HBoxContainer.new()
	cab.add_theme_constant_override("separation", 10)
	var t := Tema.etiqueta(titulo, 22, Tema.TINTA, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cab.add_child(t)
	var listo := Tema.boton(tr("Volver a la carta"), Tema.OCEANO, Tema.TEXTO, 13, 46)
	listo.name = "CerrarDetalle"
	listo.pressed.connect(func() -> void: cerrar_detalle())
	cab.add_child(listo)
	col.add_child(cab)
	var sc := FilasUI.scroll(dentro)
	sc.name = "ScrollAnalisis"
	col.add_child(sc)
	h.add_child(col)
	_detalle = h
	add_child(h)


func cerrar_detalle() -> bool:
	## Cierra lo que esté encima de la carta (el análisis, el reverso o los nombres); false si ya se veía la carta.
	if _detalle != null:
		remove_child(_detalle)
		_detalle.queue_free()
		_detalle = null
		return true
	if cara == "carta":
		return false
	_girar("carta")
	return true
