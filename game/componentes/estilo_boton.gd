class_name EstiloBoton
extends RefCounted
## Aspecto compartido de los botones (24-dic-2026, dueño: «dejar de ser tan simplistas» y «darle mas dinanismo a los botones»):
## en reposo un canto inferior más oscuro le da grosor; con el ratón se aclara; al tocarlo el canto pasa arriba y el texto baja
## (se hunde); deshabilitado queda apagado y legible. Ningún estado cambia el tamaño mínimo ni la zona táctil. `Tema` conserva
## su API y delega aquí. Las cajas se comparten entre todos los botones iguales: NO se modifican.

const CANTO := 3  # px del borde inferior en reposo
const HUNDE := 2.0  # px que baja el texto al presionar (el margen de abajo cede lo mismo)
const ESTADOS := ["normal", "hover", "pressed", "disabled"]
const TINTAS := ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]
const APAGADO := Color("#1C3347")  # hacia dónde se apaga el fondo de un botón deshabilitado (mezcla de océano y blanco)
const APAGA := 0.86
const RADIO_PILDORA := 20  # desde este radio el degradado es continuo aunque el botón mida justo dos radios de alto

static var _cajas: Dictionary = {}  # clave -> {estado: StyleBox}
static var _texturas: Dictionary = {}


# ------------------------------------------------------------------ botones planos
static func pintar(b: Button, fondo: Color, color_texto: Color, radio: int = 18, borde: Color = Color(0, 0, 0, 0), grosor: int = 0) -> void:
	## Los cuatro estados y las tintas de un botón de color liso.
	var c := cajas(fondo, radio, borde, grosor)
	for e: String in ESTADOS:
		b.add_theme_stylebox_override(e, c[e])
	b.add_theme_stylebox_override("hover_pressed", c["pressed"])
	tintar(b, color_texto)


static func secundario(b: Button, color_texto: Color) -> void:
	## Panel translúcido con filo azul; al tocarlo el filo pasa a dorado.
	pintar(b, Color(Tema.PANEL, 0.78), color_texto, 14, Color("#2A6290"), 1)
	if not _cajas.has("secundario"):
		_cajas["secundario"] = _caja(Color(Tema.PANEL.darkened(0.2), 0.95), 14, Tema.ORO, 1, true)
	b.add_theme_stylebox_override("pressed", _cajas["secundario"])


static func tintar(b: Button, color_texto: Color) -> void:
	for est: String in TINTAS:
		b.add_theme_color_override(est, color_texto)
	b.add_theme_color_override("font_disabled_color", Tema.TEXTO_SUAVE)


static func cajas(fondo: Color, radio: int, borde: Color = Color(0, 0, 0, 0), grosor: int = 0) -> Dictionary:
	var clave := "%s|%d|%s|%d" % [fondo.to_html(), radio, borde.to_html(), grosor]
	if not _cajas.has(clave):
		var encima := fondo.lightened(0.08)
		var hundido := fondo.darkened(0.15)
		_cajas[clave] = {
			"normal": _caja(fondo, radio, borde, grosor),
			"hover": _caja(encima, radio, borde.lightened(0.18) if grosor > 0 else borde, grosor),
			"pressed": _caja(hundido, radio, borde, grosor, true),
			"disabled": _caja(apagar(fondo), radio, apagar(borde), grosor)}
	return _cajas[clave]


static func _caja(fondo: Color, radio: int, borde: Color, grosor: int, hundida: bool = false) -> StyleBoxFlat:
	var s := Tema.caja(fondo, radio, borde, grosor)
	if fondo.a <= 0.0:  # botón sin fondo: no tiene canto que mostrar
		return _bajar(s) as StyleBoxFlat if hundida else s
	if grosor > 0:  # con filo propio el canto es el mismo filo, más grueso abajo
		s.border_width_bottom = grosor if hundida else grosor + 1
		s.border_width_top = grosor + 1 if hundida else grosor
	else:
		s.border_color = Color(fondo.darkened(0.3), fondo.a)
		s.border_width_bottom = 0 if hundida else CANTO
		s.border_width_top = CANTO - 1 if hundida else 0
	return _bajar(s) as StyleBoxFlat if hundida else s


static func _bajar(s: StyleBox) -> StyleBox:
	## El texto baja HUNDE px; la suma de los márgenes (el tamaño mínimo) no cambia.
	s.content_margin_top += HUNDE
	s.content_margin_bottom -= HUNDE
	return s


static func apagar(c: Color) -> Color:
	## Color de un botón deshabilitado: casi sin tono, sobre el que TEXTO_SUAVE se lee (≥ 4,5:1 con cualquier fondo de la paleta).
	return Color(c.lerp(APAGADO, APAGA), c.a)


# ------------------------------------------------------------------ botones con degradado
static func degradado(b: Button, arriba: Color, abajo: Color, radio: int, borde: Color, grosor: int) -> void:
	## Los cuatro estados de un botón con degradado: más claro con el ratón, invertido y con el texto más abajo al presionar.
	var clave := "g|%s|%s|%d|%s|%d" % [arriba.to_html(), abajo.to_html(), radio, borde.to_html(), grosor]
	if not _cajas.has(clave):
		_cajas[clave] = {
			"normal": caja_degradada(arriba, abajo, radio, borde, grosor),
			"hover": caja_degradada(arriba.lightened(0.07), abajo.lightened(0.07), radio, borde.lightened(0.15), grosor),
			"pressed": _bajar(caja_degradada(abajo.darkened(0.12), arriba.darkened(0.12), radio, borde.darkened(0.12), grosor)),
			"disabled": caja_degradada(apagar(arriba), apagar(abajo), radio, apagar(borde), grosor)}
	for e: String in ESTADOS:
		b.add_theme_stylebox_override(e, _cajas[clave][e])
	b.add_theme_stylebox_override("hover_pressed", _cajas[clave]["pressed"])
	b.add_theme_color_override("font_disabled_color", Tema.TEXTO_SUAVE)


static func tarjeta(b: Button) -> void:
	## Botón-tarjeta: degradado de panel con filo azul, dorado al tocar.
	degradado(b, Color("#1A4C73"), Color("#133C5C"), 16, Color("#2E6490"), 1)
	if not _cajas.has("tarjeta"):
		_cajas["tarjeta"] = _bajar(caja_degradada(Color("#133C5C"), Color("#0F3150"), 16, Tema.ORO, 2))
	b.add_theme_stylebox_override("pressed", _cajas["tarjeta"])


static func caja_degradada(arriba: Color, abajo: Color, radio: int, borde: Color, grosor: int) -> StyleBoxTexture:
	## Caja redondeada con degradado vertical suave y borde opcional (9-slice generado una sola vez por combinación).
	var clave := "%s|%s|%d|%s|%d" % [arriba.to_html(), abajo.to_html(), radio, borde.to_html(), grosor]
	if not _texturas.has(clave):
		_texturas[clave] = ImageTexture.create_from_image(_imagen(arriba, abajo, radio, borde, grosor))
	var sb := StyleBoxTexture.new()
	sb.texture = _texturas[clave]
	sb.set_texture_margin_all(radio)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


static func _imagen(arriba: Color, abajo: Color, radio: int, borde: Color, grosor: int) -> Image:
	var n := 96
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in range(n):
		var c := arriba.lerp(abajo, _avance(y, n, radio))
		for x in range(n):
			var dx := maxf(maxf(float(radio) - float(x) - 0.5, float(x) + 0.5 - float(n - radio)), 0.0)
			var dy := maxf(maxf(float(radio) - float(y) - 0.5, float(y) + 0.5 - float(n - radio)), 0.0)
			var d := sqrt(dx * dx + dy * dy)
			var a := clampf(float(radio) - d + 0.5, 0.0, 1.0)  # antialias en el borde
			var col := c
			if grosor > 0:
				var entrada := float(mini(mini(x, n - 1 - x), mini(y, n - 1 - y)))
				if d > float(radio - grosor) or entrada < float(grosor):
					col = borde
			col.a *= a
			img.set_pixel(x, y, col)
	return img


static func _avance(y: int, n: int, radio: int) -> float:
	## Cuánto del degradado lleva la fila `y`. En una píldora (alto ≈ dos radios) la franja central del 9-slice casi desaparece:
	## si llevara parte del degradado, el color saltaría a media altura (se veía una raya en «Terminar semana»). Ahí el centro
	## es liso y todo el degradado va en los bordes.
	if radio < RADIO_PILDORA:
		return float(y) / float(n - 1)
	if y < radio:
		return 0.5 * float(y) / float(radio)
	if y >= n - radio:
		return 1.0 - 0.5 * float(n - 1 - y) / float(radio)
	return 0.5


# ------------------------------------------------------------------ piezas
static func sin_marco(b: Button, radio: int = 14) -> void:
	## Pestaña de la barra o fila que se despliega: sin caja en reposo; un velo claro con el ratón y otro más marcado al tocar.
	if not _cajas.has("sin_marco"):
		_cajas["sin_marco"] = StyleBoxEmpty.new()
	for e: String in ["normal", "disabled", "focus"]:
		b.add_theme_stylebox_override(e, _cajas["sin_marco"])
	for par: Array in [["hover", 0.05], ["pressed", 0.1]]:
		b.add_theme_stylebox_override(par[0], CajasCompartidas.caja(Color(Tema.CREMA, par[1]), radio))


static func con_icono(b: Button, tipo: String, color: Color, lado: float = 20.0) -> Button:
	## Ícono a la izquierda de un botón ancho. No mueve ni ensancha nada: si con esta letra o este ancho rozaría el texto, no se ve.
	var ic := Icono.crear(tipo, color, lado)
	ic.name = "IconoBoton"
	ic.visible = false
	b.add_child(ic)
	b.resized.connect(func() -> void:
		var tam := b.get_theme_font_size("font_size")
		var ancho := b.get_theme_font("font").get_string_size(Idioma.t(b.text), HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
		ic.position = Vector2(18.0, roundf((b.size.y - lado) * 0.5))
		ic.visible = (b.size.x - ancho) * 0.5 >= 18.0 + lado + 8.0)
	return b


static func barras_desplazamiento() -> void:
	## Las barras de desplazamiento de todo el juego, en la paleta y del mismo ancho que antes (el contenido no se corre): riel casi
	## invisible y perilla azul redondeada, en vez del gris del motor. Una sola vez, en el tema por defecto.
	var t := ThemeDB.get_default_theme()
	for clase: String in ["VScrollBar", "HScrollBar"]:
		var riel := _barra(Color(Tema.PANEL, 0.28), clase == "VScrollBar")
		t.set_stylebox("scroll", clase, riel)
		t.set_stylebox("scroll_focus", clase, riel)
		t.set_stylebox("grabber", clase, _barra(Color("#34638A"), clase == "VScrollBar"))
		t.set_stylebox("grabber_highlight", clase, _barra(Color("#5E92B9"), clase == "VScrollBar"))
		t.set_stylebox("grabber_pressed", clase, _barra(Tema.ORO, clase == "VScrollBar"))


static func _barra(c: Color, vertical: bool) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(4)
	# 8 px de grosor, y sin margen a lo largo: la perilla llega a los dos extremos del riel
	s.content_margin_left = 4.0 if vertical else 0.0
	s.content_margin_right = s.content_margin_left
	s.content_margin_top = 0.0 if vertical else 4.0
	s.content_margin_bottom = s.content_margin_top
	return s
