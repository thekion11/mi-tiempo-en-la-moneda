class_name CartaUI
extends Control
## Carta de la mano: ilustración arriba, gema de PA, cinta de categoría, título y chips de efectos.

signal tocada(carta: CartaUI)

const COLORES_CATEGORIA := {  # mezclas de la paleta congelada (tests/test_paleta.gd), distinguibles entre sí (ΔE ≥ 12)
	"vivienda": Color("#3D7EA6"), "comite": Color("#2476B6"), "energia": Color("#D9A441"), "hacienda": Color("#4F8F6B"),
	"salud": Color("#B5544F"), "educacion": Color("#5873A4"), "seguridad": Color("#556B7F"), "transportes": Color("#3F8E91"),
	"economia": Color("#A67C3D"), "social": Color("#945360"), "medioambiente": Color("#5E9A4C"), "politica": Color("#6E678A"),
	"descentralizacion": Color("#4C7FA0"), "obras": Color("#9A7A4C"), "oposicion": Color("#793131"), "estado": Color("#3C4E5E"),
}
const NOMBRES_CAT := {"comite": "COMITÉ", "medioambiente": "AMBIENTE", "descentralizacion": "REGIONES", "transportes": "TRANSP.",
	"energia": "ENERGÍA", "educacion": "EDUCACIÓN", "economia": "ECONOMÍA", "politica": "POLÍTICA", "oposicion": "OPOSICIÓN"}  # con tilde: no basta to_upper()

var carta: Dictionary = {}
var costo: int = 0
var elegida: bool = false
var atenuada: bool = false
var promesa: bool = false  # §FB: la carta cumple una promesa de campaña pendiente (estrella negra y plateada en el borde)
var etapa: String = "gobierno"  # F2: en previa y campaña la carta no muestra los efectos de gobierno
var valor_campana: float = 0.0  # aprobación que suma como promesa en campaña
var aviso: String = ""  # F3: «Sin capital» o «Sin caja» si no se puede pagar
var nueva: bool = false  # mejora #70: primera vez que la ves en tu mano (cinta roja «¡Nueva!» sobre la ilustración; PrimeraVez.cartas_nuevas)
static var _shader: Shader
var _arte: TextureRect
var _sup: Control  # capa superior: gema y cinta por encima de la ilustración
var _vp: SubViewport  # caché: la carta pintada en una textura (ver _draw)
var _lienzo: Control  # dentro de _vp: dibuja la carta y lleva la ilustración y la capa superior
const ANCHO_BASE := 104.0  # ancho de diseño de la carta (ManoUI.ANCHO en vertical)
const MARGEN_CACHE := 14.0  # el brillo de la elegida sale ~12 px del borde
const ESCALA_CACHE := 1.25  # la elegida se ve a 1,15×: la textura se pinta algo más grande para que no se vea borrosa
static var _texturas: Dictionary = {}
static var escala_mano: float = 1.0  # R2-interfaz: escala de la mano (horizontal: cartas más grandes); la caché se pinta a esa resolución
static var _premult: CanvasItemMaterial

const SHADER_REDONDEADO := """
shader_type canvas_item;
uniform vec2 tam = vec2(100.0, 80.0);
uniform float radio = 9.0;
uniform float atenuar = 0.0;
void fragment() {
	vec2 p = UV * tam;
	vec2 q = abs(p - tam * 0.5) - (tam * 0.5 - vec2(radio));
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radio;
	vec4 c = texture(TEXTURE, UV);
	c.rgb *= (1.0 - atenuar);
	float v = distance(UV, vec2(0.5)) * 0.55;  // viñeta suave
	c.rgb *= 1.0 - v * v;
	COLOR = vec4(c.rgb, c.a * clamp(0.5 - d, 0.0, 1.0));
}
"""


func configurar(p_carta: Dictionary, p_costo: int) -> void:
	carta = p_carta
	costo = p_costo
	mouse_filter = Control.MOUSE_FILTER_STOP
	accessibility_name = nombre_accesible(carta, costo)  # lector de pantalla: la carta es un dibujo sin texto propio
	if Disposicion.escritorio:  # Windows: cursor de mano y una pista al pasar el ratón; el clic derecho abre la ficha completa (ManoUI)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tooltip_text = tr("%s · cuesta %s\nClic derecho (mantenido): ver la ficha completa") % [Idioma.t(String(carta.get("titulo", ""))), AvisoTextos.movs(costo)]
	_preparar_arte()
	queue_redraw()


static func _textura(categoria: String) -> Texture2D:
	if not _texturas.has(categoria):
		var ruta := "res://game/arte/cartas/%s.jpg" % categoria
		_texturas[categoria] = Tema.textura_arte(ruta)
	return _texturas[categoria]


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_ajustar_arte()


func _ajustar_arte() -> void:
	if _arte == null:
		return
	if size.x < 1.0:
		return
	var r := Rect2(5, 5, size.x - 10, _alto_arte())
	_arte.position = r.position
	_arte.size = r.size
	var m := _arte.material as ShaderMaterial
	m.set_shader_parameter("tam", r.size)
	m.set_shader_parameter("atenuar", 0.28 if atenuada else 0.0)


func _preparar_arte() -> void:
	var tex := Tema.textura_arte(String(carta["dibujo"])) if carta.has("dibujo") else ArtePropio.textura(ArtePropio.carta(carta))  # CartaLinea trae su dibujo; §DX: ilustración propia de esta carta, si existe
	if tex == null:
		tex = _textura(String(carta.get("arte", carta["categoria"])))
	if tex == null:
		tex = _textura(String(carta["categoria"]))
	if tex == null or _arte != null:
		return
	_arte = TextureRect.new()
	_arte.texture = tex
	_arte.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_arte.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_arte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arte.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS  # arte de 1024 px reducido a ~100: sin mipmaps se ve dentado
	if _shader == null:  # un solo shader para todas las cartas: uno nuevo por carta obliga a compilar variantes en la GPU del teléfono
		_shader = Shader.new()
		_shader.code = SHADER_REDONDEADO
	var mat := ShaderMaterial.new()
	mat.shader = _shader
	_arte.material = mat
	_lienzo_nodo().add_child(_arte)
	_sup = Control.new()
	_sup.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sup.draw.connect(_dibujar_sup)
	_lienzo.add_child(_sup)
	_ajustar_arte()


func _dibujar_sup() -> void:
	## Cinta de categoría y gema de PA, sobre la ilustración.
	var base: Color = COLORES_CATEGORIA.get(String(carta["categoria"]), Tema.PANEL)
	var cat: String = tr(String(NOMBRES_CAT.get(String(carta["categoria"]), String(carta["categoria"]).to_upper())))
	_cinta_cat(_sup, cat, Tema.ROJO if elegida else base.darkened(0.25), Tema.ROJO.darkened(0.25) if elegida else base.darkened(0.5))
	_gema_en(_sup, Vector2(21, 21) * _k(), 14.0 * _k())
	if nueva:
		cinta_nueva(_sup, size, _alto_arte())


var _t0: int = -1  # pulsación sobre la carta elegida: su «segundo toque» cuenta al soltar (P10: mantener abre la ficha)
var _p0: Vector2 = Vector2.ZERO


func _gui_input(event: InputEvent) -> void:
	## Solo el clic: en Android cada toque llega también como clic (emulate_mouse_from_touch, activo por defecto). Si se
	## atendían los dos, un único toque elegía la carta y en seguida la jugaba (tests/test_toque_real.gd).
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if event.pressed:
		if not elegida:  # elegir otra carta: al presionar (el gesto de deslizar juega la que se presionó)
			tocada.emit(self)
			return
		_t0 = Time.get_ticks_msec()
		_p0 = event.position
	elif elegida and _t0 >= 0:
		if not event.canceled and Time.get_ticks_msec() - _t0 < ManoUI.PULSACION_LARGA_MS and event.position.distance_to(_p0) < 14.0:  # un toque cancelado por el sistema no juega
			tocada.emit(self)  # toque breve sobre la elegida: la juega
		_t0 = -1


func _fondo_sin_arte(ci: CanvasItem, arte: Rect2, base: Color) -> void:
	## Respaldo si faltara la ilustración: panel con el color de la categoría y su nombre al centro, para que la carta nunca
	## se vea vacía o rota (todas las categorías tienen arte: tests/test_claridad.gd lo comprueba).
	ci.draw_style_box(CajasCompartidas.degradada(base.darkened(0.15), base.darkened(0.5), 9), arte)
	var nom: String = NOMBRES_CAT.get(String(carta.get("categoria", "")), String(carta.get("categoria", "")).to_upper())
	ci.draw_string(Tema.fuente_titulo(), Vector2(arte.position.x, arte.get_center().y + 5.0), tr(nom), HORIZONTAL_ALIGNMENT_CENTER, arte.size.x, 13, Color(Tema.CREMA, 0.75))


func _cinta_cat(ci: CanvasItem, cat: String, c1: Color, c2: Color) -> void:
	## Cinta de la categoría arriba a la derecha (crece con la carta y con la letra grande, sin salirse de la ilustración).
	var t := _letra(10.0)
	var ancho := minf(size.x - 40.0 * _k(), maxf(62.0 * _k(), Tema.fuente_texto(800).get_string_size(cat, HORIZONTAL_ALIGNMENT_LEFT, -1, t).x + 10.0))
	var cinta := Rect2(size.x - ancho - 6.0 * _k(), 9.0 * _k(), ancho, float(t) + 6.0)
	ci.draw_style_box(CajasCompartidas.degradada(c1, c2, 5), cinta)
	ci.draw_string(Tema.fuente_texto(800), cinta.position + Vector2(0, float(t) + 1.5), cat, HORIZONTAL_ALIGNMENT_CENTER, ancho, t, Tema.CREMA)


func _gema_en(ci: CanvasItem, c: Vector2, r: float) -> void:
	ci.draw_circle(c + Vector2(0, 1.5), r + 2.0, Color(0, 0, 0, 0.35))
	ci.draw_circle(c, r + 2.0, Tema.OCEANO)
	ci.draw_circle(c, r, Color("#C9921F"))
	ci.draw_circle(c + Vector2(0, -0.8), r - 2.0, Tema.ORO)
	ci.draw_arc(c, r - 3.5, PI * 1.1, PI * 1.7, 10, Color(1, 1, 1, 0.55), 2.0)
	ci.draw_string(Tema.fuente_titulo(), c + Vector2(-r, r * 0.42), str(costo), HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, int(r * 1.25), Tema.TINTA)


func _chip_efecto(ci: CanvasItem, r: Rect2, delta: float, texto: String) -> void:
	var bueno := delta >= 0.0
	ci.draw_style_box(CajasCompartidas.caja(Color("#23825A") if bueno else Tema.ROJO, 9), r)
	var t := _letra(10.0)
	var cx := r.position.x + 8.0
	var cy := r.position.y + r.size.y * 0.5
	if bueno:
		ci.draw_colored_polygon(PackedVector2Array([Vector2(cx, cy - 4.5), Vector2(cx + 4.5, cy + 1), Vector2(cx + 1.5, cy + 1), Vector2(cx + 1.5, cy + 4.5), Vector2(cx - 1.5, cy + 4.5), Vector2(cx - 1.5, cy + 1), Vector2(cx - 4.5, cy + 1)]), Tema.TEXTO)
	else:
		ci.draw_colored_polygon(PackedVector2Array([Vector2(cx, cy + 4.5), Vector2(cx + 4.5, cy - 1), Vector2(cx + 1.5, cy - 1), Vector2(cx + 1.5, cy - 4.5), Vector2(cx - 1.5, cy - 4.5), Vector2(cx - 1.5, cy - 1), Vector2(cx - 4.5, cy - 1)]), Tema.TEXTO)
	ci.draw_string(Tema.fuente_texto(700), Vector2(r.position.x + 16.0, r.position.y + (r.size.y + float(t)) * 0.5 - 1.5), tr(texto), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 18.0, t, Tema.TEXTO)


func _draw() -> void:
	## La carta se pinta una vez en una textura (SubViewport) y en pantalla es un solo rectángulo: antes eran ~20 llamadas de
	## dibujo por carta en cada cuadro (marco, degradados, ilustración con shader, cinta, gema, título y chips), ~5 ms de los
	## ~14 ms del día en la prueba de aguante con ventana. Se repinta solo cuando la carta pide redibujarse (estado o tamaño).
	if carta.is_empty():
		return
	if _arte != null and _arte.size.x < 1.0:
		_ajustar_arte.call_deferred()  # el tamaño de la carta se fija después de configurar()
	_asegurar_cache()
	var total := size + Vector2(MARGEN_CACHE, MARGEN_CACHE) * 2.0
	var k := clampf(get_viewport().get_final_transform().get_scale().x, 1.0, 4.0) * maxf(ESCALA_CACHE, escala_mano * 1.15)
	_vp.size_2d_override = Vector2i(ceili(total.x), ceili(total.y))
	_vp.size = Vector2i(ceili(total.x * k), ceili(total.y * k))
	_vp.oversampling_override = k
	_lienzo.size = size
	_lienzo.queue_redraw()
	if _sup != null:
		_sup.queue_redraw()
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	draw_texture_rect(_vp.get_texture(), Rect2(-Vector2(MARGEN_CACHE, MARGEN_CACHE), Vector2(_vp.size_2d_override)), false)


func _asegurar_cache() -> void:
	## Crea la caché (SubViewport con su lienzo) colgada de la carta desde el principio: un lienzo suelto quedaría huérfano
	## si la carta se libera antes de su primer dibujo.
	if _vp != null:
		return
	_vp = SubViewport.new()
	_vp.disable_3d = true
	_vp.transparent_bg = true
	_vp.size_2d_override_stretch = true
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_lienzo = Control.new()
	_lienzo.position = Vector2(MARGEN_CACHE, MARGEN_CACHE)
	_lienzo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lienzo.draw.connect(func() -> void: _pintar(_lienzo))
	_vp.add_child(_lienzo)
	add_child(_vp)
	if _premult == null:  # el SubViewport transparente entrega alfa premultiplicado (brillo y esquinas suavizadas)
		_premult = CanvasItemMaterial.new()
		_premult.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	material = _premult


func _lienzo_nodo() -> Control:
	_asegurar_cache()
	return _lienzo


func _k() -> float:
	## R2-interfaz: tamaño de la carta respecto del de diseño (104 px de ancho); en horizontal la mano la pinta más grande.
	return clampf(size.x / ANCHO_BASE, 0.6, 2.0) if size.x > 1.0 else 1.0


func _letra(tam: float) -> int:
	## R2-interfaz: la letra de la carta crece con el tamaño de la carta y con «Tamaño de letra» (a la mitad del aumento, como los botones).
	return maxi(10, roundi(tam * _k() * Ajustes.escala_boton()))


func _alto_arte() -> float:
	## Con letra grande la ilustración cede alto al título y a los chips (de 50 % a 42 % de la carta con ×1,5). Si el título no cabe en
	## dos líneas, la ilustración cede además una o dos líneas y el título usa tres o cuatro (limpieza 24-dic: antes se cortaba con «…»).
	var alto := size.y * (0.50 - (Ajustes.escala_boton() - 1.0) * 0.32)
	return alto - (Tema.fuente_titulo().get_height(_letra(10.0)) + 2.0) * float(_lineas_titulo() - 2)


func _lineas_titulo() -> int:
	## Líneas que pide el título a la letra mínima de la carta, entre 2 y 4 (más largo que eso, se corta con «…»).
	if carta.is_empty() or size.x < 1.0:
		return 2
	return clampi(_lineas(Tema.fuente_titulo(), Idioma.t(String(carta["titulo"])), size.x - 14.0, maxi(10, _letra(11.0) - 2)), 2, 4)


func _pintar(ci: CanvasItem) -> void:
	## La carta completa, dibujada en el lienzo de la caché (coordenadas de la carta).
	var w := size.x
	var h := size.y
	var base: Color = COLORES_CATEGORIA.get(String(carta["categoria"]), Tema.PANEL)
	if elegida:
		for k in range(4):
			var g := 3.0 + float(k) * 3.0
			ci.draw_style_box(CajasCompartidas.caja(Color(Tema.ORO, 0.07), 16 + k * 2), Rect2(-g, -g, w + g * 2.0, h + g * 2.0))
	var borde := Tema.ORO if elegida else Color("#7C8EA0")
	var marco := CajasCompartidas.degradada(Color("#FFE08A"), Color("#B8851A"), 13) if elegida else CajasCompartidas.degradada(Color("#AEBCCB"), Color("#5D6E80"), 13)
	ci.draw_style_box(marco, Rect2(Vector2.ZERO, size))
	ci.draw_style_box(CajasCompartidas.degradada(Color("#12395C"), Color("#0A2037"), 11), Rect2(Vector2(2.5, 2.5), size - Vector2(5, 5)))
	var arte := Rect2(5, 5, w - 10, _alto_arte())
	if _arte == null:
		_fondo_sin_arte(ci, arte, base)
	var cat: String = tr(String(NOMBRES_CAT.get(String(carta["categoria"]), String(carta["categoria"]).to_upper())))
	if _arte == null:
		_cinta_cat(ci, cat, Tema.ROJO if elegida else base.darkened(0.35), Tema.ROJO if elegida else base.darkened(0.35))
		_gema_en(ci, Vector2(21, 21) * _k(), 14.0 * _k())
		if nueva:
			cinta_nueva(ci, size, _alto_arte())
	var tam_tit := _letra(12.0 if elegida else 11.0)
	var max_lin := _lineas_titulo()
	var tit := _titulo_ajustado(Idioma.t(String(carta["titulo"])), w - 14.0, tam_tit, max_lin)
	ci.draw_multiline_string(Tema.fuente_titulo(), Vector2(8, arte.end.y + 5.0 + float(tit[1])), tr(tit[0]),
			HORIZONTAL_ALIGNMENT_LEFT, w - 14, int(tit[1]), max_lin, Tema.TEXTO)
	var ch := float(_letra(10.0)) + 7.0  # alto del chip: crece con la letra
	var paso := ch + 2.0
	var y := h - paso * 2.0 - 2.0
	if etapa == "previa":  # en la etapa previa la carta solo prepara la lista de una región (F2, revisión 16-dic)
		_chip_efecto(ci, Rect2(6, y, w - 12, ch), 1.0, Idioma.t("Prepara tu lista"))
		_chip_efecto(ci, Rect2(6, y + paso, w - 12, ch), 1.0, Idioma.t("+ voto regional"))
	elif etapa == "campana":  # en campaña cuenta como promesa: solo su aprobación de campaña
		_chip_efecto(ci, Rect2(6, y, w - 12, ch), valor_campana, "%s %s" % [Tema.dec_signo(valor_campana), _nombre_ind("aprobacion")])
		_chip_efecto(ci, Rect2(6, y + paso, w - 12, ch), 1.0, Idioma.t("Promesa"))
	else:
		var efs := chips_ordenados(carta["efectos"])
		for n in range(mini(2, efs.size())):
			var ef: Dictionary = efs[n]
			var delta := float(ef["delta"])
			var cifra := ("+%dk" % roundi(delta / 1000.0)) if absf(delta) >= 1000.0 else Tema.signo(delta)
			var txt := "%s %s" % [cifra, _nombre_ind(String(ef["ind"]))]
			# R2-interfaz: sin «· +N» al final del segundo chip (se leía como una cifra suelta); los demás efectos van en la franja y la ficha
			_chip_efecto(ci, Rect2(6, y + float(n) * paso, w - 12, ch), -delta if String(ef["ind"]) in ["riesgo_ejecucion", "rival"] else delta, txt)
	if aviso != "":  # sin capital o sin caja: la carta lo dice antes de jugarla (F3)
		var ra := Rect2(6, arte.end.y - 18.0, w - 12, 15)
		ci.draw_style_box(CajasCompartidas.caja(Tema.ROJO, 6), ra)
		ci.draw_string(Tema.fuente_texto(800), ra.position + Vector2(0, 11.0), aviso, HORIZONTAL_ALIGNMENT_CENTER, ra.size.x, 10, Tema.CREMA)
	if promesa:
		estrella_promesa(ci, Vector2(w - 11.0, h * 0.5 + 6.0), 10.0)
	if atenuada:
		ci.draw_style_box(CajasCompartidas.caja(Color(0.03, 0.09, 0.15, 0.22), 13), Rect2(Vector2.ZERO, size))


static func cinta_nueva(ci: CanvasItem, tam: Vector2, alto_arte: float = -1.0) -> void:
	## Mejora #70: cinta roja «¡Nueva!» al pie izquierdo de la ilustración (no tapa la gema, la categoría ni la estrella de promesa).
	## Con un título largo la ilustración es más baja (`alto_arte`) y la cinta sube con ella para no tapar el título.
	var r := Rect2(5.0, 5.0 + (alto_arte if alto_arte > 0.0 else tam.y * 0.5) - 19.0, 52.0, 16.0)
	ci.draw_rect(Rect2(r.position + Vector2(0, 2), r.size), Color(Color.BLACK, 0.3))
	ci.draw_style_box(CajasCompartidas.caja(Tema.ROJO, 4), r)
	ci.draw_rect(Rect2(r.position.x, r.position.y, 3.0, r.size.y), Tema.ORO)
	ci.draw_string(Tema.fuente_texto(800), r.position + Vector2(3, 12.0), Idioma.t("¡Nueva!"), HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 3.0, 10, Tema.CREMA)


static func estrella_promesa(ci: CanvasItem, c: Vector2, r: float) -> void:
	## §FB (dueño, 12-dic-2026: «las cartas que salgan en el mazo y sirvan para cumplir una promesa de campaña tenga una estrellita negra y plateada
	## en el borde de la carta»): estrella de cinco puntas negra con contorno plateado, montada sobre el borde derecho.
	var plata := Color.WHITE.lerp(Tema.TEXTO_SUAVE, 0.55)
	var pts := PackedVector2Array()
	for k in range(10):
		var ang := -PI * 0.5 + float(k) * PI / 5.0
		pts.append(c + Vector2(cos(ang), sin(ang)) * (r if k % 2 == 0 else r * 0.45))
	var aro := PackedVector2Array()
	for k in range(10):
		aro.append(c + (pts[k] - c) * 1.28)
	ci.draw_colored_polygon(aro, plata)
	ci.draw_colored_polygon(pts, Color.BLACK)
	pts.append(pts[0])
	ci.draw_polyline(pts, plata.lerp(Color.WHITE, 0.4), 1.0, true)


static func _titulo_ajustado(texto: String, ancho: float, tam: int, max_lin: int = 2) -> Array:
	## Devuelve [texto, tamaño] para que el título quepa en `max_lin` líneas: baja a 10 pt y, si aún no cabe, corta en una palabra y añade "…".
	var f := Tema.fuente_titulo()
	var minimo := maxi(10, tam - 2)  # con letra grande no se vuelve a 10 pt: se corta antes (el título entero está en la franja)
	for t in [tam, maxi(minimo, tam - 1), minimo]:
		if _lineas(f, texto, ancho, t) <= max_lin:
			return [texto, t]
	var palabras := texto.split(" ")
	while palabras.size() > 1:
		palabras.remove_at(palabras.size() - 1)
		var cand := " ".join(palabras) + "…"
		if _lineas(f, cand, ancho, minimo) <= max_lin:
			return [cand, minimo]
	return [texto, minimo]


static func _lineas(f: Font, texto: String, ancho: float, tam: int) -> int:
	var h := f.get_multiline_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, ancho, tam).y
	return roundi(h / maxf(1.0, f.get_height(tam)))


static func chips_ordenados(efectos: Array) -> Array:
	## Efectos en el orden en que se muestran en la carta: aprobación, luego lo que cuesta capital o caja, luego el resto por tamaño (F3).
	var l := efectos.duplicate()
	l.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _prioridad_chip(a) > _prioridad_chip(b))
	return l


static func _prioridad_chip(ef: Dictionary) -> float:
	var ind := String(ef["ind"])
	var d := float(ef["delta"])
	if ind == "aprobacion":
		return 1000.0 + absf(d)
	if (ind == "capital" or ind == "fiscal") and d < 0.0:
		return 500.0 + absf(d)
	return minf(absf(d), 99.0) if ind != "viviendas_anio" else 1.0


static func _nombre_ind(ind: String) -> String:
	return {"aprobacion": Idioma.t("Aprob."), "capital": Idioma.t("Capital"), "cohesion": Idioma.t("Cohes."), "fiscal": Idioma.t("Fiscal"),
			"riesgo_ejecucion": Idioma.t("Riesgo"), "viviendas_anio": Idioma.t("viv./año"), "rival": Idioma.t("Rival")}.get(ind, ind)


static func nombre_accesible(c: Dictionary, n: int) -> String:
	## Texto que lee un lector de pantalla para la carta: título, costo en movimientos y categoría (no solo el color).
	var cat := String(NOMBRES_CAT.get(String(c.get("categoria", "")), String(c.get("categoria", "")))).capitalize()
	return Idioma.t("Carta %s. Cuesta %s.%s") % [String(c.get("titulo", "")), Tema.cuantos(n, "movimiento", "movimientos"), (Idioma.t(" Categoría: %s.") % cat) if cat != "" else ""]
