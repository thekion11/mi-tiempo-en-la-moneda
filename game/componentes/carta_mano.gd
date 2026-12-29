class_name CartaMano
extends PanelContainer
## Carta para responder o decidir algo de tus líneas, con el aspecto de las cartas de la mano: marco oscuro con filo de acero (dorado la
## elegida), dibujo, título y fichas con lo que mueve. Un toque la elige; quien la crea decide qué hacer. Solo presentación.

signal tocada

const ALTO_DIBUJO := 72.0

var elegida := false
var dibujo: Callable  # (lienzo: Control, tiempo: float)
var _t := 0.0
var _arte: Control
var _titulo: Label
var _fichas: GridContainer
var _boton: Button


static func crear(id: String, titulo: String, p_dibujo: Callable, alto_dibujo: float = ALTO_DIBUJO, columnas: int = 1) -> CartaMano:
	## `id` nombra el botón que cubre la carta (zona táctil, foco de teclado y lector de pantalla). Con `columnas`, una carta ancha pone sus fichas de a varias por fila.
	var c := CartaMano.new()
	c.name = "Carta" + id
	c.dibujo = p_dibujo
	c.custom_minimum_size = Vector2(96, 0)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var aire := StyleBoxEmpty.new()
	aire.set_content_margin_all(5.0)
	c.add_theme_stylebox_override("panel", aire)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 4)
	c._arte = Control.new()
	c._arte.custom_minimum_size = Vector2(0, alto_dibujo)
	c._arte.clip_contents = true
	c._arte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c._arte.draw.connect(func() -> void:
		if c.dibujo.is_valid():
			c.dibujo.call(c._arte, c._t))
	v.add_child(c._arte)
	c._titulo = Tema.etiqueta_corta(titulo, Tema.tam_corta(12, 1.15), Tema.TEXTO, true)
	c._titulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c._titulo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c._titulo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lado := MarginContainer.new()
	lado.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lado.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lado.add_theme_constant_override("margin_left", 3)
	lado.add_theme_constant_override("margin_right", 2)
	lado.add_child(c._titulo)
	v.add_child(lado)
	c._fichas = GridContainer.new()
	c._fichas.columns = columnas
	c._fichas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for eje in ["h_separation", "v_separation"]:
		c._fichas.add_theme_constant_override(eje, 2)
	v.add_child(c._fichas)
	c.add_child(v)
	c._boton = Button.new()
	c._boton.name = id
	c._boton.flat = true
	c._boton.custom_minimum_size = Vector2(Tema.TACTIL, Tema.TACTIL)
	for e in ["normal", "hover", "pressed", "disabled"]:
		c._boton.add_theme_stylebox_override(e, StyleBoxEmpty.new())
	c._boton.add_theme_stylebox_override("focus", Tema.foco())
	c._boton.pressed.connect(func() -> void: c.tocada.emit())
	c.mouse_filter = Control.MOUSE_FILTER_PASS  # deslizar el dedo sobre la carta mueve la hoja
	c._boton.mouse_filter = Control.MOUSE_FILTER_PASS
	c.resized.connect(c._caber)
	c.add_child(c._boton)
	return c


func poner(fichas: Array, p_elegida: bool, apagada: bool = false) -> void:
	## `fichas`: [[texto, 1 bueno · -1 malo · 0 neutro]]. `apagada`: no se puede jugar hoy, pero se toca para saber por qué.
	elegida = p_elegida
	for h in _fichas.get_children():
		_fichas.remove_child(h)
		h.queue_free()
	var dice: Array[String] = [_titulo.text]
	for f in fichas:
		var p := PanelContainer.new()
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sb := Tema.caja(Color("#2C5675") if int(f[1]) == 0 else (Tema.bien_tinta() if int(f[1]) > 0 else Tema.mal_tinta()), 8)
		for lado in [SIDE_LEFT, SIDE_RIGHT]:
			sb.set_content_margin(lado, 5.0)
		for lado in [SIDE_TOP, SIDE_BOTTOM]:
			sb.set_content_margin(lado, 1.0)
		p.add_theme_stylebox_override("panel", sb)
		var l := Tema.etiqueta_corta(String(f[0]), Tema.tam_corta(11, 1.1), Tema.TEXTO, false, 700)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(l)
		_fichas.add_child(p)
		dice.append(String(f[0]))
	if elegida:
		dice.append(Idioma.t("Elegida"))
	if apagada:
		dice.append(Idioma.t("Hoy no se puede"))
	_boton.accessibility_name = ". ".join(PackedStringArray(dice))
	_arte.modulate = Color(0.6, 0.6, 0.6) if apagada else Color.WHITE
	_titulo.modulate.a = 0.75 if apagada else 1.0
	_caber()
	queue_redraw()


func _caber() -> void:
	## En una carta angosta la letra baja un poco antes que partir una palabra o una ficha en dos; si ni así cabe, la ficha usa dos líneas.
	if size.x < 1.0:
		return
	_achicar(_titulo, Tema.tam_corta(12, 1.15), size.x - 15.0, Array(_titulo.text.split(" ")))
	for f in _fichas.get_children():
		var l: Label = f.get_child(0)
		_achicar(l, Tema.tam_corta(11, 1.1), (size.x - 10.0 - 2.0 * float(_fichas.columns - 1)) / float(_fichas.columns) - 10.5, [l.text])


static func _achicar(l: Label, tam: int, ancho: float, piezas: Array) -> void:
	var fuente := l.get_theme_font("font")
	var sobra := func(t: int) -> bool: return piezas.any(func(x: String) -> bool: return fuente.get_string_size(x, HORIZONTAL_ALIGNMENT_LEFT, -1, t).x > ancho)
	for t in range(tam, 8, -1):
		if not sobra.call(t):
			tam = t
			break
	if l.get_theme_font_size("font_size") != tam:
		l.add_theme_font_size_override("font_size", tam)


func levantar() -> void:
	## Un salto corto al elegirla.
	if not Movimiento.intenso():
		return
	pivot_offset = size * 0.5
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "scale", Vector2.ONE * 1.05, 0.1)
	tw.tween_property(self, "scale", Vector2.ONE, 0.2)


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if elegida:
		for k in range(3):
			draw_style_box(CajasCompartidas.caja(Color(Tema.ORO, 0.09), 15 + k * 2), r.grow(2.0 + 2.0 * float(k)))
	draw_style_box(CajasCompartidas.degradada(Color("#FFE08A"), Color("#B8851A"), 13) if elegida else CajasCompartidas.degradada(Color("#AEBCCB"), Color("#5D6E80"), 13), r)
	draw_style_box(CajasCompartidas.degradada(Color("#12395C"), Color("#0A2037"), 11), r.grow(-2.5))


func _ready() -> void:
	set_process(Movimiento.activo())


func _process(delta: float) -> void:
	_t += delta
	if Movimiento.toca_redibujar(self, delta):
		_arte.queue_redraw()
