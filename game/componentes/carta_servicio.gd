class_name CartaServicio
extends PanelContainer
## Una carta con la que decides sobre tu línea: dibujo, gema con lo que pide, nombre y una frase corta. Se toca para probarla; la escena de
## arriba cambia y nada se cobra hasta jugarla. Puede llevar flechas para subir o bajar un paso. Solo presentación.

signal tocada
signal paso(d: int)

const ALTO := 184.0
const ALTO_DIBUJO := 62.0

var dibujo: Callable  # (lienzo: Control, tiempo: float)
var _t := 0.0
var _arte: Control
var _nombre: Label
var _frase: Label
var _gema: Label
var _caja_gema: PanelContainer
var _boton: Button
var _flechas: Array[Button] = []


static func crear(id: String, nombre: String, p_dibujo: Callable, con_pasos: bool = false) -> CartaServicio:
	var c := CartaServicio.new()
	c.name = "Carta" + id
	c.dibujo = p_dibujo
	c.custom_minimum_size = Vector2(98, ALTO)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c._boton = Button.new()
	c._boton.name = id
	c._boton.flat = true
	c._boton.accessibility_name = nombre
	for e in ["normal", "hover", "pressed", "disabled"]:
		c._boton.add_theme_stylebox_override(e, StyleBoxEmpty.new())
	c._boton.add_theme_stylebox_override("focus", Tema.foco())
	c._boton.pressed.connect(func() -> void: c.tocada.emit())
	c.mouse_filter = Control.MOUSE_FILTER_PASS  # deslizar el dedo sobre la carta mueve la hoja
	c._boton.mouse_filter = Control.MOUSE_FILTER_PASS
	c.add_child(c._boton)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 3)
	c._arte = Control.new()
	c._arte.custom_minimum_size = Vector2(0, ALTO_DIBUJO)
	c._arte.clip_contents = true
	c._arte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c._arte.draw.connect(func() -> void:
		if c.dibujo.is_valid():
			c.dibujo.call(c._arte, c._t))
	if not con_pasos:  # sin flechas, el dibujo ocupa ese lugar
		c._arte.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(c._arte)
	c._nombre = _rotulo(nombre, 13, Tema.TINTA, true)
	v.add_child(c._nombre)
	c._frase = _rotulo("", 11, Tema.GRIS_CLARO, false)
	c._frase.custom_minimum_size = Vector2(0, 32)
	v.add_child(c._frase)
	if con_pasos:
		var f := HBoxContainer.new()
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		f.add_theme_constant_override("separation", 2)
		for d in [-1, 1]:
			var b := Tema.boton("−" if d < 0 else "+", Tema.PANEL, Tema.TEXTO, 18, 44)
			b.name = "Menos" if d < 0 else "Mas"
			b.accessibility_name = Idioma.t("Que pase menos seguido") if d < 0 else Idioma.t("Que pase más seguido")
			b.custom_minimum_size = Vector2(Tema.TACTIL, Tema.TACTIL)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.pressed.connect(func() -> void: c.paso.emit(d))
			f.add_child(b)
			c._flechas.append(b)
		v.add_child(f)
	c.add_child(v)
	c._caja_gema = PanelContainer.new()
	c._caja_gema.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c._caja_gema.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	c._caja_gema.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	c._gema = Tema.etiqueta_corta("", Tema.tam_corta(11, 1.15), Tema.TINTA, true)
	c._gema.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	c._caja_gema.add_child(c._gema)
	c.add_child(c._caja_gema)
	return c


static func _rotulo(texto: String, tam: int, tono: Color, titulo: bool) -> Label:
	var l := Tema.etiqueta(texto, tam, tono, titulo)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func poner(nombre: String, frase: String, gema: String, elegida: bool, falta: bool = false) -> void:
	## Lo que dice hoy. `gema`: lo que pide («13 trenes», «0,4 de caja»); `falta`: no alcanza, la gema va en rojo.
	_nombre.text = nombre
	_frase.text = frase
	_gema.text = gema
	_caja_gema.visible = gema != ""
	var dice := [Idioma.t(nombre), Idioma.t(frase), gema, Idioma.t("Elegida") if elegida else ""].filter(func(t: String) -> bool: return t != "")
	_boton.accessibility_name = ". ".join(PackedStringArray(dice))
	var sb := Tema.caja(Tema.ROJO if falta else Tema.ORO, 9)
	for lado in [SIDE_LEFT, SIDE_RIGHT]:
		sb.set_content_margin(lado, 6.0)
	for lado in [SIDE_TOP, SIDE_BOTTOM]:
		sb.set_content_margin(lado, 1.0)
	_caja_gema.add_theme_stylebox_override("panel", sb)
	_gema.add_theme_color_override("font_color", Tema.TEXTO if falta else Tema.TINTA)
	var marco := Tema.caja(Tema.CREMA if not elegida else Tema.CREMA.lerp(Tema.ORO, 0.16), 14, Tema.ORO if elegida else Tema.ORO.lerp(Tema.CREMA, 0.45), 4 if elegida else 2)
	for lado in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		marco.set_content_margin(lado, 4.0)
	add_theme_stylebox_override("panel", marco)
	_arte.queue_redraw()


func topes(menos: bool, mas: bool) -> void:
	## Qué flechas se pueden tocar.
	if _flechas.size() == 2:
		_flechas[0].disabled = not menos
		_flechas[1].disabled = not mas
		for b in _flechas:
			b.modulate.a = 0.35 if b.disabled else 1.0


func _ready() -> void:
	set_process(Movimiento.activo())


func _process(delta: float) -> void:
	_t += delta
	if Movimiento.toca_redibujar(self, delta):
		_arte.queue_redraw()


# ---------------------------------------------------------------- dibujos
static func fondo(c: Control, noche: bool, tierra: Color) -> void:
	## Cielo y suelo de una carta.
	var s := c.size
	for k in range(6):
		c.draw_rect(Rect2(0, s.y * float(k) / 6.0, s.x, s.y / 6.0 + 1.0), (Tema.OCEANO.lerp(Tema.PANEL, float(k) / 5.0)) if noche else Color("#7FB4D0").lerp(Color("#E4EFF0"), float(k) / 5.0))
	c.draw_rect(Rect2(0, s.y - 12.0, s.x, 12), tierra)


static func dibujar_frecuencia(c: Control, t: float, tono: Color, vehiculo: String, separa: float) -> void:
	## La vía con los vehículos más juntos o más separados.
	fondo(c, false, Color("#8B7F6C"))
	var cada := lerpf(34.0, 96.0, separa)
	var n := int(ceil((c.size.x + 40.0) / cada)) + 1
	for k in range(n):
		var x := fposmod(float(k) * cada + t * 16.0 + 10.0, cada * float(n)) - 32.0
		EscenaLinea.coche(c, Rect2(x, c.size.y - 32.0, 28, 21), tono, 0.6, true, true, vehiculo == "bus")


static func dibujar_noche(c: Control, t: float, abre: bool, tono: Color) -> void:
	## Una entrada de la línea bajo la luna: encendida si abre de noche, con la cortina abajo si no.
	fondo(c, true, Color("#2A3138"))
	var s := c.size
	for k in range(12):
		var a := Huella.fnv32("lucero%d" % k)
		c.draw_circle(Vector2(float(a % 97) / 97.0 * s.x, float((a / 97) % 31) / 31.0 * s.y * 0.6), 0.9 + (0.5 * absf(sin(t + float(k))) if Movimiento.activo() else 0.2), Tema.CREMA)
	c.draw_circle(Vector2(s.x - 16.0, 16), 9.0, Tema.CREMA)
	c.draw_circle(Vector2(s.x - 12.0, 13), 8.0, Tema.OCEANO)
	var r := Rect2(s.x * 0.5 - 21.0, s.y - 50.0, 42, 38)
	c.draw_rect(r.grow(3.0), tono)
	c.draw_rect(r, Color("#FFE39A") if abre else Color("#566171"))
	if abre:
		for k in range(3):
			EscenaLinea.persona(c, Vector2(r.position.x + 9.0 + 10.0 * float(k), r.end.y), k * 5 + 1)
	else:
		for k in range(7):
			c.draw_line(Vector2(r.position.x, r.position.y + 5.0 * float(k + 1)), Vector2(r.end.x, r.position.y + 5.0 * float(k + 1)), Color("#2A3138"), 1.2)


static func dibujar_compra(c: Control, t: float, tono: Color, vehiculo: String, en_camino: bool) -> void:
	## El vehículo nuevo, de frente al taller; si ya viene, asoma por el borde.
	fondo(c, false, Color("#8B7F6C"))
	var s := c.size
	if not en_camino:  # el galpón
		c.draw_rect(Rect2(6, s.y - 48.0, s.x - 12.0, 36), Color("#566171"))
		c.draw_colored_polygon(PackedVector2Array([Vector2(2, s.y - 47.0), Vector2(s.x * 0.5, s.y - 61.0), Vector2(s.x - 2.0, s.y - 47.0)]), Color("#C2553D"))
		c.draw_rect(Rect2(14, s.y - 42.0, s.x - 28.0, 30), Color("#2A3138"))
	var largo := minf(56.0, s.x * 0.66)
	var x := (s.x - largo) * 0.5 if not en_camino else -largo * 0.35 + (sin(t * 0.8) * 3.0 if Movimiento.activo() else 0.0)
	EscenaLinea.coche(c, Rect2(x, s.y - 38.0, largo, 27), tono, 0.0, true, true, vehiculo == "bus")
