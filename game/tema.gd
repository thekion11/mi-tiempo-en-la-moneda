class_name Tema
extends RefCounted
## Sistema de diseño congelado de la maqueta (paleta, tipografía, medidas). No cambiar sin cambiar la maqueta.

const OCEANO := Color("#0B2236")
const PANEL := Color("#16405F")
const ORO := Color("#F2C14E")
const ROJO := Color("#C23B2E")
const CREMA := Color("#FBF7EC")
const CELESTE := Color("#5BC0EB")  # cartas permanentes de tecnología (dueño, 7-dic-2026: «borde celeste» y «si autorizo»)
const TEXTO := Color("#FFFFFF")
const TEXTO_SUAVE := Color("#B9C9D8")
const TINTA := Color("#0B2236")
const FONDO_CLARO := Color("#F1EDE4")  # pantallas claras de la maqueta (hito, mapa urbano)
const BORDE_CLARO := Color("#D9D2C2")
const GRIS_CLARO := Color("#566171")  # texto secundario sobre fondos claros (contraste ≥ 5 sobre #F1EDE4, #FBF7EC y blanco)
const SUBE := Color("#4CC38A")
const BAJA := Color("#E8705A")
const BAJA_TEXTO := Color("#EE9483")  # F21: BAJA mezclado 25 % con blanco para texto, 4,8:1 sobre panel (BAJA da 3,6:1); BAJA sigue en barras, rostros y fondos
const ESCALA_APROBACION: Array[Color] = [Color("#E8705A"), Color("#F0A857"), Color("#E8D067"), Color("#8CCB6B"), Color("#4CC38A")]
const ESCALA_DALTONICA: Array[Color] = [Color("#D55E00"), Color("#E69F00"), Color("#F0E442"), Color("#56B4E9"), Color("#2A8BD6")]  # opcional (Ajustes): distinguible con daltonismo

const ANCHO := 390.0
const ALTO := 844.0
const TACTIL := 44.0  # zona táctil mínima
const TAG_WGHT := 2003265652  # etiqueta OpenType "wght"
const FUENTE_DISLEXIA := "res://game/fuentes/AtkinsonHyperlegible.ttf"

static var _fuente_titulo: FontVariation
static var _fuentes_texto: Dictionary = {}
static var _shader_imagen: Shader
static var inset_prueba := Vector2(-1.0, -1.0)  # pruebas: zona segura simulada (arriba, abajo) en unidades lógicas; < 0 = la real


static func fuente_titulo() -> Font:
	if _fuente_titulo == null:
		var base := load("res://game/fuentes/SpaceGrotesk.ttf") as FontFile
		_fuente_titulo = FontVariation.new()
		_fuente_titulo.base_font = base
		_fuente_titulo.variation_opentype = {TAG_WGHT: 700}
	return _fuente_titulo


static func fuente_texto(peso: int = 400) -> Font:
	if not _fuentes_texto.has(peso):  # una sola fuente por peso: se pide dentro de _draw en cada cuadro
		var f := FontVariation.new()
		f.variation_opentype = {TAG_WGHT: peso}
		_fuentes_texto[peso] = f
		_base_texto(f, peso)
	return _fuentes_texto[peso]


static func _base_texto(f: FontVariation, peso: int) -> void:
	## Inter variable, o Atkinson Hyperlegible (OFL) con Ajustes › «Letra para dislexia»: esta no tiene eje de peso y el
	## semibold se simula engrosando el trazo.
	f.base_font = load(FUENTE_DISLEXIA if Ajustes.dislexia else "res://game/fuentes/Inter.ttf") as FontFile
	f.variation_embolden = clampf(float(peso - 400) / 400.0, 0.0, 0.6) if Ajustes.dislexia else 0.0


static func reiniciar_fuentes() -> void:
	## Cambió «Letra para dislexia»: las fuentes ya entregadas cambian de base en el acto (todas las etiquetas se
	## actualizan solas) y el tema raíz pasa a usar la misma letra en los controles sin fuente propia.
	for peso in _fuentes_texto:
		_base_texto(_fuentes_texto[peso], int(peso))
	var raiz := Engine.get_main_loop() as SceneTree
	if raiz != null and raiz.root != null:
		var t: Theme = null
		if Ajustes.dislexia:
			t = Theme.new()
			t.default_font = fuente_texto()
		raiz.root.theme = t


static func bien() -> Color:
	## «Subió / a favor / salió bien». Con Ajustes › daltonismo pasa a azul (Okabe-Ito): verde y coral se confunden con deuteranopía.
	return Color("#56B4E9") if Ajustes.daltonico else SUBE


static func mal() -> Color:
	## «Bajó / en contra / salió mal». Con daltonismo, naranja (contraste 7,2:1 sobre océano).
	return Color("#E69F00") if Ajustes.daltonico else BAJA_TEXTO


static func oposicion() -> Color:
	## Bancada contraria en los hemiciclos (§R9): con daltonismo, bermellón (Okabe-Ito) en vez del naranja de mal(), que junto al oro de
	## «Tu bancada» casi no se distinguía; sin daltonismo, igual que mal().
	return ESCALA_DALTONICA[0] if Ajustes.daltonico else mal()


static func bien_tinta() -> Color:
	## Igual que bien(), para texto sobre fondos claros (crema): contraste ≥ 4,8:1.
	return Color("#0072B2") if Ajustes.daltonico else Color("#1F7A50")


static func mal_tinta() -> Color:
	return Color("#9A5200") if Ajustes.daltonico else Color("#B23A2B")


static func color_aprobacion(v: float) -> Color:
	## Escala de aprobación de mayor a menor: verde -> naranja/rojo.
	var t := clampf((v - 30.0) / 30.0, 0.0, 1.0) * 4.0
	var i := int(floor(t))
	var escala: Array[Color] = ESCALA_DALTONICA if Ajustes.daltonico else ESCALA_APROBACION
	if i >= 4:
		return escala[4]
	return escala[i].lerp(escala[i + 1], t - float(i))


static var _cache_grad: Dictionary = {}


static func caja_degradada(arriba: Color, abajo: Color, radio: int = 27, borde: Color = Color(0, 0, 0, 0), grosor: int = 0) -> StyleBoxTexture:
	## Caja redondeada con degradado vertical suave y borde opcional (9-slice generado una sola vez por combinación).
	var clave := "%s|%s|%d|%s|%d" % [arriba.to_html(), abajo.to_html(), radio, borde.to_html(), grosor]
	if not _cache_grad.has(clave):
		var n := 96
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for y in range(n):
			var c := arriba.lerp(abajo, float(y) / float(n - 1))
			for x in range(n):
				var dx := maxf(maxf(float(radio) - float(x) - 0.5, float(x) + 0.5 - float(n - radio)), 0.0)
				var dy := maxf(maxf(float(radio) - float(y) - 0.5, float(y) + 0.5 - float(n - radio)), 0.0)
				var d := sqrt(dx * dx + dy * dy)
				var a := clampf(float(radio) - d + 0.5, 0.0, 1.0)  # antialias en el borde
				var col := c
				if grosor > 0:
					var entrada := float(mini(mini(x, n - 1 - x), mini(y, n - 1 - y)))
					var en_borde := d > float(radio - grosor) or entrada < float(grosor)
					if en_borde:
						col = borde
				col.a *= a
				img.set_pixel(x, y, col)
		_cache_grad[clave] = ImageTexture.create_from_image(img)
	var sb := StyleBoxTexture.new()
	sb.texture = _cache_grad[clave]
	sb.texture_margin_left = radio
	sb.texture_margin_right = radio
	sb.texture_margin_top = radio
	sb.texture_margin_bottom = radio
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


const SHADER_IMAGEN := """
shader_type canvas_item;
uniform vec2 tam = vec2(100.0, 80.0);
uniform float radio = 12.0;
uniform float oscurecer = 0.0;
void fragment() {
	vec2 p = UV * tam;
	vec2 q = abs(p - tam * 0.5) - (tam * 0.5 - vec2(radio));
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radio;
	vec4 c = texture(TEXTURE, UV);
	c.rgb *= (1.0 - oscurecer);
	float v = distance(UV, vec2(0.5)) * 0.55;
	c.rgb *= 1.0 - v * v;
	COLOR = vec4(c.rgb, c.a * clamp(0.5 - d, 0.0, 1.0));
}
"""


static var _tex_arte: Dictionary = {}
static var _cache_perilla: Dictionary = {}


static func textura_arte(ruta: String) -> Texture2D:
	## Carga una ilustración y le genera mipmaps en ejecución (los .import no van al repositorio, así que no se puede fijar allí).
	if not _tex_arte.has(ruta):
		var t: Texture2D = load(ruta) if ResourceLoader.exists(ruta) else null
		if t != null:
			var img := t.get_image()
			if img != null and not img.has_mipmaps():
				img.generate_mipmaps()
				t = ImageTexture.create_from_image(img)
		_tex_arte[ruta] = t
	return _tex_arte[ruta]


static func imagen(categoria: String, alto: float, radio: float = 14.0, oscurecer: float = 0.0) -> Control:
	## Ilustración de res://game/arte/cartas con esquinas redondeadas y viñeta. Devuelve un Control vacío si falta la imagen.
	var ruta := categoria if categoria.begins_with("res://") else "res://game/arte/cartas/%s.jpg" % categoria  # ruta completa: arte propio (§DX)
	var tr := TextureRect.new()
	tr.custom_minimum_size = Vector2(0, alto)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not ResourceLoader.exists(ruta):
		return tr
	tr.texture = textura_arte(ruta)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if _shader_imagen == null:
		_shader_imagen = Shader.new()
		_shader_imagen.code = SHADER_IMAGEN
	var mat := ShaderMaterial.new()
	mat.shader = _shader_imagen
	mat.set_shader_parameter("radio", radio)
	mat.set_shader_parameter("oscurecer", oscurecer)
	tr.material = mat
	tr.resized.connect(func() -> void: mat.set_shader_parameter("tam", tr.size))
	return tr


static func fondo_hero(categoria: String, fraccion: float = 0.62, oscurecer: float = 0.0, ruta_propia: String = "") -> Control:
	## Fondo de pantalla completa: ilustración arriba que se funde con el océano hacia abajo (en horizontal, FondoHero la extiende).
	return FondoHero.crear(categoria, fraccion, oscurecer, ruta_propia)


static func subir_al_enfocar(campo: Control) -> void:
	SubirTeclado.al_enfocar(campo)  # integración R1/R2 con main: vive en game/componentes/subir_teclado.gd (tope de 450 líneas)


static func campo(placeholder: String, maximo: int, texto: String = "") -> LineEdit:
	## Campo de texto para el jugador (tema oscuro, alto táctil de 44 px).
	var le := LineEdit.new()
	le.placeholder_text = placeholder
	le.max_length = maximo
	le.text = texto
	le.custom_minimum_size = Vector2(0, 44)
	le.add_theme_font_override("font", fuente_texto(500))
	le.add_theme_font_size_override("font_size", 14)
	le.add_theme_color_override("font_color", CREMA)
	le.add_theme_color_override("font_placeholder_color", Color("#8FA6BA"))
	le.add_theme_color_override("caret_color", ORO)
	le.add_theme_stylebox_override("normal", caja(Color("#0F2D46"), 10, Color("#5D7A94"), 1))
	le.add_theme_stylebox_override("focus", caja(Color("#0F2D46"), 10, ORO, 2))
	subir_al_enfocar(le)
	return le


static func perilla(radio: float, relleno: Color, borde: Color) -> ImageTexture:
	## Círculo con borde para la perilla de un deslizador (se genera una vez por combinación).
	var clave := "%s|%s|%s" % [str(radio), relleno.to_html(), borde.to_html()]
	if not _cache_perilla.has(clave):
		var n := int(ceil(radio * 2.0)) + 2
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		var c := Vector2(n, n) * 0.5
		for y in range(n):
			for x in range(n):
				var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
				var a := clampf(radio - d + 0.5, 0.0, 1.0)
				var col := relleno if d < radio - 2.5 else borde
				img.set_pixel(x, y, Color(col.r, col.g, col.b, a))
		_cache_perilla[clave] = ImageTexture.create_from_image(img)
	return _cache_perilla[clave]


static func miles(n: int) -> String:
	## Entero con punto de miles, como se escribe en Chile y en la maqueta: 1200 -> «1.200», -15400 -> «-15.400» (en inglés, coma).
	var s := str(absi(n))
	var out := ""
	var sep := "," if Idioma.ingles() else "."
	while s.length() > 3:
		out = sep + s.right(3) + out
		s = s.left(s.length() - 3)
	return ("-" if n < 0 else "") + s + out


static func margen_superior(minimo: float = 12.0) -> float:
	## Aire arriba de la pantalla: lo que pida la zona segura del teléfono (cámara, muesca) más 4 px, o `minimo` si no hay
	## nada que esquivar (modo inmersivo sin muesca, escritorio, pruebas). Antes era un margen fijo de 30 px.
	if inset_prueba.x >= 0.0:
		return maxf(minimo, inset_prueba.x + 4.0)
	var r := _insets_reales()
	return minimo if r.x < 0.0 else maxf(minimo, r.x + 4.0)


static func margen_inferior(minimo: float = 0.0) -> float:
	## Franja de abajo que tapa el sistema (barra de gestos o de navegación de Android, 24–48 px): Main sube el borde
	## inferior de cada pantalla en esa medida, así «Terminar semana», el botón de votación y los chips nunca quedan debajo.
	if inset_prueba.y >= 0.0:
		return maxf(minimo, inset_prueba.y)
	return maxf(minimo, _insets_reales().y)


static func _insets_reales() -> Vector2:
	## (arriba, abajo) de la zona segura del teléfono en unidades lógicas; (-1, -1) si no hay datos (escritorio, headless).
	var arbol := Engine.get_main_loop() as SceneTree
	var seguro := DisplayServer.get_display_safe_area()
	var ventana := DisplayServer.window_get_size()
	if arbol == null or seguro.size.y <= 0 or ventana.y <= 0:
		return Vector2(-1.0, -1.0)
	var por_px := arbol.root.get_visible_rect().size.y / float(ventana.y)  # píxeles del teléfono -> unidades lógicas
	var abajo := float(ventana.y - (seguro.position.y + seguro.size.y))
	return Vector2(float(seguro.position.y) * por_px, maxf(0.0, abajo * por_px))


static func pantalla_baja() -> bool:
	## Teléfono bajo: con ancho lógico 390 (keep_width), un 360×640 queda en 390×693. Las pantallas compactan alturas
	## fijas (mano, Corrector, hemiciclo, brújula) para que todo quepa y el botón principal quede en pantalla. Cuenta el
	## alto útil (sin muesca ni barra de gestos), no el de la pantalla.
	return alto_util() < 760.0


static func alto_util() -> float:
	## Alto lógico que de verdad queda para el juego: la pantalla menos la barra de gestos de abajo y lo que la muesca
	## agrega arriba sobre el margen mínimo. Un 390×844 con muesca y barra de 48 px se compacta como un teléfono bajo.
	var arbol := Engine.get_main_loop() as SceneTree
	if arbol == null:
		return ALTO
	return arbol.root.get_visible_rect().size.y - margen_inferior() - maxf(0.0, margen_superior() - 12.0)


static func caja(color: Color, radio: int = 14, borde: Color = Color(0, 0, 0, 0), grosor: int = 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radio)
	if grosor > 0:
		s.border_color = borde
		s.set_border_width_all(grosor)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s


static func etiqueta(texto: String, tam: int = 12, color: Color = TEXTO, titulo: bool = false, peso: int = 400) -> Label:
	var l := _etiqueta(texto, tam, color, titulo, peso)
	l.add_theme_font_size_override("font_size", roundi(float(tam) * Ajustes.escala_texto()))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	AnchoPrevio.poner(l)  # entra 3 veces más rápido (ancho_previo.gd)
	return l


static func _etiqueta(texto: String, tam: int, color: Color, titulo: bool, peso: int) -> Label:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_override("font", fuente_titulo() if titulo else fuente_texto(peso))
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func tam_corta(tam: int, tope: float = 1.2) -> int:
	## §R9: tamaño de un texto de una sola línea de la pantalla principal con la letra grande: crece, pero menos que el texto con ajuste de
	## línea (hasta `tope`), para que la cabecera y las cartas crezcan sin desbordar.
	return roundi(float(tam) * minf(Ajustes.escala_texto(), tope))


static func etiqueta_corta(texto: String, tam: int = 12, color: Color = TEXTO, titulo: bool = false, peso: int = 400) -> Label:
	return _etiqueta(texto, tam, color, titulo, peso)  # sin ajuste de línea: no se agranda para no desbordar


static func boton(texto: String, fondo: Color, color_texto: Color = TEXTO, tam: int = 15, alto: float = 52.0) -> Button:
	var b := Button.new()
	b.text = texto
	b.custom_minimum_size = Vector2(TACTIL, maxf(alto, TACTIL))
	b.add_theme_font_override("font", fuente_titulo())
	b.add_theme_font_size_override("font_size", roundi(float(tam) * Ajustes.escala_boton()))  # R1: la letra grande también llega a los botones
	for est in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(est, color_texto)
	b.add_theme_stylebox_override("normal", caja(fondo, 18))
	b.add_theme_stylebox_override("hover", caja(fondo.lightened(0.08), 18))
	b.add_theme_stylebox_override("pressed", caja(fondo.darkened(0.15), 18))
	b.add_theme_stylebox_override("disabled", caja(fondo.darkened(0.5), 18))
	b.add_theme_stylebox_override("focus", foco())
	if Ajustes.escala_boton() > 1.0:  # con letra grande el texto baja de línea (entre palabras) en vez de empujar la fila fuera de pantalla
		b.autowrap_mode = TextServer.AUTOWRAP_WORD
		ancho_palabras(b, texto, fuente_titulo(), roundi(float(tam) * Ajustes.escala_boton()))
	return b


static func ancho_palabras(b: Button, texto: String, f: Font, tam: int) -> void:
	## R1: con ajuste de línea el mínimo de un botón sería 44 px; nunca queda más angosto que su palabra más larga.
	var largo := 0.0
	for w in (texto + " " + Idioma.t(texto)).replace("\n", " ").split(" ", false):  # el botón se traduce solo al dibujarse
		largo = maxf(largo, f.get_string_size(w, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x)
	b.custom_minimum_size.x = maxf(TACTIL, ceilf(largo) + b.get_theme_stylebox("normal").get_minimum_size().x + 2.0)  # más el marco del botón


static func colorear(b: Button, fondo: Color, color_texto: Color, radio: int = 14, borde: Color = Color(0, 0, 0, 0), grosor: int = 0) -> void:
	## Pinta un botón de selección (pestaña o ficha elegida) en todos sus estados: antes solo cambiaba «normal» y, con el
	## puntero encima (escritorio), la ficha elegida volvía al color de las demás.
	b.add_theme_stylebox_override("normal", caja(fondo, radio, borde, grosor))
	b.add_theme_stylebox_override("hover", caja(fondo.lightened(0.08), radio, borde, grosor))
	b.add_theme_stylebox_override("pressed", caja(fondo.darkened(0.15), radio, borde, grosor))
	for est in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(est, color_texto)


static func foco() -> StyleBox:
	## Foco de teclado: en Windows (Tab / Mayús+Tab recorren los botones y Enter o Espacio los pulsan) un filo dorado
	## marca el botón con foco; en Android no hay foco visible (táctil), igual que antes.
	if not Disposicion.escritorio:
		return StyleBoxEmpty.new()
	var f := StyleBoxFlat.new()
	f.draw_center = false
	f.set_border_width_all(2)
	f.border_color = ORO
	f.set_corner_radius_all(18)
	f.set_expand_margin_all(2.0)
	return f


static func boton_secundario(texto: String, color_texto: Color = CREMA, alto: float = 46.0) -> Button:
	## Botón secundario de la dirección visual v4: panel translúcido con filo azul (mismo alto táctil en toda pantalla).
	var b := boton(texto, PANEL, color_texto, 13, alto)
	b.add_theme_font_override("font", fuente_texto(600))
	b.add_theme_stylebox_override("normal", caja(Color(PANEL, 0.78), 14, Color("#2A6290"), 1))
	if b.autowrap_mode != TextServer.AUTOWRAP_OFF:
		ancho_palabras(b, texto, fuente_texto(600), roundi(13.0 * Ajustes.escala_boton()))
	b.add_theme_stylebox_override("hover", caja(Color(PANEL.lightened(0.08), 0.9), 14, Color("#4C84AE"), 1))
	b.add_theme_stylebox_override("pressed", caja(Color(PANEL.darkened(0.2), 0.95), 14, ORO, 1))
	return b


static func estilo_tarjeta(b: Button) -> void:
	## Botón-tarjeta (opciones de afiliación, listas de elección): degradado de panel con filo azul y filo dorado al tocar.
	b.add_theme_stylebox_override("normal", caja_degradada(Color("#1A4C73"), Color("#133C5C"), 16, Color("#2E6490"), 1))
	b.add_theme_stylebox_override("hover", caja_degradada(Color("#1F5885"), Color("#164466"), 16, Color("#4C84AE"), 1))
	b.add_theme_stylebox_override("pressed", caja_degradada(Color("#133C5C"), Color("#0F3150"), 16, ORO, 2))


static func dec(x: float, decimales: int = 1) -> String:
	## Número con coma decimal, como se escribe en Chile: 3.5 -> «3,5» (tests/test_claridad.gd); en inglés, con punto.
	var t := ("%." + str(decimales) + "f") % x
	return t if Idioma.ingles() else t.replace(".", ",")


static func cuantos(n: int, singular: String, plural: String) -> String:
	## «1 carta», «3 cartas»: concuerda el número con el sustantivo (sin «carta(s)»). Las palabras se traducen (en.po).
	return "%d %s" % [n, Idioma.t(singular if n == 1 else plural)]


static func pct(v: float) -> String:
	return "%d %%" % roundi(v)


static func pct_frac(f: float) -> String:
	## Fracción 0–1 como porcentaje entero: 0.37 -> «37 %» (ítem 179: un solo formato en todo el juego).
	return pct(f * 100.0)


static func num(x: float) -> String:
	## §R9 (F39): cifra sin «,0» cuando es entera («3» y no «3,0»); con un decimal si no lo es.
	return dec(x, 0 if is_equal_approx(x, roundf(x)) else 1)


static func dec_signo(v: float, decimales: int = 1) -> String:
	## Decimal con signo, coma y menos tipográfico: -1.25 -> «−1,3», 0.4 -> «+0,4».
	return ("+" if v >= 0.0 else "−") + dec(absf(v), decimales)


static func signo(v: float) -> String:
	return ("+%d" % roundi(v)) if v >= 0.0 else ("−%d" % absi(roundi(v)))
