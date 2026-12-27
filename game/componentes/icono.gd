class_name Icono
extends Control
## Íconos de línea vectoriales (sin emojis). Se dibujan en un cuadrado de `size`.

const TIPOS := ["star", "bolt", "play", "person", "people", "map", "bars", "building", "up", "down", "train", "home", "grid", "dot", "card", "baul", "capital", "salud", "escuela", "luna", "obra"]
## Capital político (decisión del usuario del 30-nov-2026): una columna con su capitel, relleno, para no confundirlo con el
## rayo de los movimientos. Rectángulos [x, y, ancho, alto] y círculos [x, y, radio] en la cuadrícula de 24.
const CAPITAL_RECTS := [[4.0, 3.5, 16.0, 2.6], [7.5, 7.6, 9.0, 1.6], [8.4, 9.2, 7.2, 9.0], [6.0, 18.2, 12.0, 1.6], [4.5, 19.8, 15.0, 2.2]]
const CAPITAL_CIRC := [[6.6, 7.4, 1.9], [17.4, 7.4, 1.9]]
static var _texturas := {}
const TAMANOS := [12.0, 16.0, 18.0, 20.0, 24.0]  # punto de leyenda, junto a texto, en cápsula, navegación, botón redondo
const TRAZO_POR_LADO := 2.0 / 24.0  # trazo de los íconos de línea: 2 px a 24 px, como la maqueta (antes 1,5 con piso 1,3)

var tipo: String = "star"
var color: Color = Tema.TEXTO
var relleno: bool = false


static func crear(p_tipo: String, p_color: Color, lado: float = 22.0, p_relleno: bool = false) -> Icono:
	var i := Icono.new()
	i.tipo = p_tipo
	i.color = p_color
	i.relleno = p_relleno
	i.custom_minimum_size = Vector2(lado, lado)
	i.size = Vector2(lado, lado)
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return i


static var _cache_tex: Dictionary = {}  # clave (tipo, color, relleno, tamaño, escala) -> ImageTexture del ícono ya pintado
static var _encargos: Dictionary = {}  # clave -> {vp, esperan: [WeakRef de íconos]} mientras se pinta la textura


func _draw() -> void:
	## Los trazos con suavizado (arcos, polilíneas) son llamadas de dibujo sueltas en el renderizador: un ícono de líneas
	## costaba 6 a 14 llamadas por cuadro (la barra de navegación ~35). Cada ícono distinto se pinta una vez en una textura
	## (un SubViewport que se lee y se libera) y después es un solo rectángulo. Mientras tanto se dibuja en vectores.
	if size.x < 1.0 or size.y < 1.0:
		return
	var k := clampf(get_viewport().get_final_transform().get_scale().x, 1.0, 4.0) if is_inside_tree() else 1.0
	var clave := "%s|%s|%s|%d|%d|%.2f" % [tipo, color.to_html(), relleno, roundi(size.x), roundi(size.y), k]
	var tex: Texture2D = _cache_tex.get(clave, null)
	if tex != null:
		draw_texture_rect(tex, Rect2(Vector2.ZERO, size), false)
		return
	_trazar(self, size)
	if is_inside_tree() and DisplayServer.get_name() != "headless":
		_encargar(clave, k)


static func dibujar_en(ci: CanvasItem, p_tipo: String, p_color: Color, r: Rect2) -> void:
	## El ícono dentro de otro lienzo (p. ej. la capa viva del mapa, §FB #128): desde la textura en caché si ya existe
	## (un solo rectángulo por cuadro); si no, en vectores, y la encarga para los cuadros siguientes.
	var k := clampf(ci.get_viewport().get_final_transform().get_scale().x, 1.0, 4.0) if ci.is_inside_tree() else 1.0
	var clave := "%s|%s|%s|%d|%d|%.2f" % [p_tipo, p_color.to_html(), false, roundi(r.size.x), roundi(r.size.y), k]
	var tex: Texture2D = _cache_tex.get(clave, null)
	if tex != null:
		ci.draw_texture_rect(tex, r, false)
		return
	var i := Icono.new()  # sin árbol: solo presta sus datos
	i.tipo = p_tipo
	i.color = p_color
	i.size = r.size
	i._trazar(ci, r.size, r.position)
	if ci.is_inside_tree() and DisplayServer.get_name() != "headless":
		i._encargar(clave, k, ci)
	i.free()


func _encargar(clave: String, k: float, quien: CanvasItem = null) -> void:
	## Pinta el ícono una vez en una textura; al terminar repinta a `quien` (el propio ícono si no se indica).
	var arbol := (quien if quien != null else self).get_tree()
	if _encargos.has(clave):
		(_encargos[clave]["esperan"] as Array).append(weakref(quien if quien != null else self))
		return
	var vp := SubViewport.new()
	vp.disable_3d = true
	vp.transparent_bg = true
	vp.size_2d_override_stretch = true
	vp.size_2d_override = Vector2i(roundi(size.x), roundi(size.y))
	vp.size = Vector2i(ceili(size.x * k), ceili(size.y * k))
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var lienzo := Control.new()
	lienzo.size = size
	var t := tipo
	var c := color
	var r := relleno
	var tam := size
	lienzo.draw.connect(func() -> void:
		var i := Icono.new()  # sin árbol: solo presta sus datos al trazado
		i.tipo = t
		i.color = c
		i.relleno = r
		i._trazar(lienzo, tam)
		i.free())
	vp.add_child(lienzo)
	_encargos[clave] = {"vp": vp, "esperan": [weakref(quien if quien != null else self)]}
	arbol.root.add_child.call_deferred(vp)
	RenderingServer.frame_post_draw.connect(func() -> void: Icono._recoger(clave), CONNECT_ONE_SHOT | CONNECT_DEFERRED)


static func _recoger(clave: String) -> void:
	## Después del cuadro: si el SubViewport ya se pintó, copia la textura, lo libera y repinta los íconos que esperaban.
	var e: Dictionary = _encargos.get(clave, {})
	if e.is_empty():
		return
	var obj: Variant = e["vp"]
	if not is_instance_valid(obj):  # liberado desde fuera (p. ej. al cerrar el juego): se vuelve a encargar en el próximo dibujo
		_encargos.erase(clave)
		return
	var vp := obj as SubViewport
	e["cuadros"] = int(e.get("cuadros", 0)) + (1 if vp.is_inside_tree() else 0)
	if int(e["cuadros"]) < 2:  # entra al árbol al final de un cuadro y se pinta en el siguiente
		RenderingServer.frame_post_draw.connect(func() -> void: Icono._recoger(clave), CONNECT_ONE_SHOT | CONNECT_DEFERRED)  # aún no se pintó
		return
	var img := vp.get_texture().get_image()
	_encargos.erase(clave)
	vp.queue_free()
	if img == null or img.is_empty():
		return
	img.convert(Image.FORMAT_RGBA8)
	for y in range(img.get_height()):  # el SubViewport transparente entrega alfa premultiplicado: se pasa a alfa normal
		for x in range(img.get_width()):
			var px := img.get_pixel(x, y)
			if px.a > 0.0 and px.a < 1.0:
				img.set_pixel(x, y, Color(px.r / px.a, px.g / px.a, px.b / px.a, px.a))
	_cache_tex[clave] = ImageTexture.create_from_image(img)
	for w in e["esperan"]:
		var i: Variant = (w as WeakRef).get_ref()
		if i != null and is_instance_valid(i):
			(i as CanvasItem).queue_redraw()


func _trazar(ci: CanvasItem, tam: Vector2, desde: Vector2 = Vector2.ZERO) -> void:
	var s := minf(tam.x, tam.y)
	var o := desde + (tam - Vector2(s, s)) * 0.5
	var u := s / 24.0
	var w := maxf(1.3, s * TRAZO_POR_LADO)  # mismo peso visual en todos los tamaños
	var P := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * u
	match tipo:
		"star":
			var pts := PackedVector2Array()
			for k in range(10):
				var r := 10.0 if k % 2 == 0 else 4.2
				var a := -PI / 2.0 + float(k) * PI / 5.0
				pts.append(P.call(12.0 + cos(a) * r, 12.5 + sin(a) * r))
			ci.draw_colored_polygon(pts, color)
		"bolt":
			ci.draw_colored_polygon(PackedVector2Array([P.call(13, 2), P.call(5, 13.5), P.call(11, 13.5), P.call(9.5, 22), P.call(19, 9.5), P.call(13, 9.5)]), color)
		"play":
			ci.draw_colored_polygon(PackedVector2Array([P.call(7, 4), P.call(20, 12), P.call(7, 20)]), color)
		"person":
			ci.draw_arc(P.call(12, 8), 4.2 * u, 0, TAU, 20, color, w, true)
			ci.draw_arc(P.call(12, 22), 8.0 * u, PI * 1.08, PI * 1.92, 16, color, w, true)
		"people":
			ci.draw_arc(P.call(9.5, 8), 3.8 * u, 0, TAU, 18, color, w, true)  # como la maqueta: una persona entera y otra asomada detrás
			ci.draw_arc(P.call(9.5, 21.5), 7.0 * u, PI * 1.08, PI * 1.92, 14, color, w, true)
			ci.draw_arc(P.call(15.5, 8), 3.4 * u, -PI * 0.45, PI * 0.45, 10, color, w, true)
			ci.draw_arc(P.call(16.5, 21.5), 6.0 * u, PI * 1.6, PI * 1.92, 8, color, w, true)
		"map":
			var pl := PackedVector2Array([P.call(3, 6), P.call(9, 4), P.call(15, 6), P.call(21, 4), P.call(21, 18), P.call(15, 20), P.call(9, 18), P.call(3, 20), P.call(3, 6)])
			ci.draw_polyline(pl, color, w, true)
			ci.draw_line(P.call(9, 4), P.call(9, 18), color, w, true)
			ci.draw_line(P.call(15, 6), P.call(15, 20), color, w, true)
		"bars":
			ci.draw_line(P.call(4, 20), P.call(20, 20), color, w, true)
			for x in [6.0, 10.0, 14.0, 18.0]:
				ci.draw_line(P.call(x, 20), P.call(x, 20.0 - (9.0 + fmod(x * 3.0, 8.0))), color, w * 1.2, true)
		"building":
			ci.draw_polyline(PackedVector2Array([P.call(3, 9), P.call(12, 3), P.call(21, 9)]), color, w, true)  # el frontón en dos trazos: un triángulo cerrado deja puntas de inglete en las esquinas agudas
			ci.draw_line(P.call(3, 9), P.call(21, 9), color, w, true)
			for x in [6.0, 10.0, 14.0, 18.0]:
				ci.draw_line(P.call(x, 11), P.call(x, 19), color, w, true)
			ci.draw_line(P.call(3, 21), P.call(21, 21), color, w, true)
		"up":
			ci.draw_colored_polygon(PackedVector2Array([P.call(12, 4), P.call(20, 14), P.call(14, 14), P.call(14, 20), P.call(10, 20), P.call(10, 14), P.call(4, 14)]), color)
		"down":
			ci.draw_colored_polygon(PackedVector2Array([P.call(12, 20), P.call(20, 10), P.call(14, 10), P.call(14, 4), P.call(10, 4), P.call(10, 10), P.call(4, 10)]), color)
		"train":
			ci.draw_polyline(PackedVector2Array([P.call(6, 4), P.call(18, 4), P.call(18, 16), P.call(6, 16), P.call(6, 4)]), color, w, true)
			ci.draw_line(P.call(6, 10), P.call(18, 10), color, w, true)
			ci.draw_line(P.call(8, 20), P.call(10, 16), color, w, true)
			ci.draw_line(P.call(16, 20), P.call(14, 16), color, w, true)
			ci.draw_circle(P.call(9, 13), 1.1 * u, color)
			ci.draw_circle(P.call(15, 13), 1.1 * u, color)
		"home":
			ci.draw_polyline(PackedVector2Array([P.call(3, 12), P.call(12, 4), P.call(21, 12)]), color, w, true)
			ci.draw_polyline(PackedVector2Array([P.call(6, 11), P.call(6, 20), P.call(18, 20), P.call(18, 11)]), color, w, true)
			ci.draw_line(P.call(10, 20), P.call(10, 14), color, w, true)
			ci.draw_line(P.call(14, 20), P.call(14, 14), color, w, true)
			ci.draw_line(P.call(10, 14), P.call(14, 14), color, w, true)
		"grid":
			ci.draw_rect(Rect2(P.call(4, 4), Vector2(16, 16) * u), color, false, w, true)
			ci.draw_line(P.call(12, 4), P.call(12, 20), color, w, true)
			ci.draw_line(P.call(4, 12), P.call(20, 12), color, w, true)
		"obra":  # cono de faena (un imprevisto en la obra de tu línea)
			ci.draw_polyline(PackedVector2Array([P.call(6, 19), P.call(11, 4), P.call(13, 4), P.call(18, 19)]), color, w, true)
			ci.draw_line(P.call(3, 20), P.call(21, 20), color, w, true)
			ci.draw_line(P.call(9.2, 10), P.call(14.8, 10), color, w, true)
			ci.draw_line(P.call(7.6, 15), P.call(16.4, 15), color, w, true)
		"dot":
			ci.draw_circle(P.call(12, 12), 6.0 * u, color)
		"luna":  # La Moneda de noche (r18): media luna = el borde de un círculo menos otro corrido arriba a la derecha
			var c1 := Vector2(12, 12)
			var c2 := Vector2(16, 9)
			var r1 := 9.0
			var r2 := 7.5
			var dd := c1.distance_to(c2)
			var dir := (c2 - c1) / dd
			var aa := (r1 * r1 - r2 * r2 + dd * dd) / (2.0 * dd)
			var hh := sqrt(r1 * r1 - aa * aa)
			var p1 := c1 + dir * aa + Vector2(-dir.y, dir.x) * hh  # puntas de la luna (cruces de los dos círculos)
			var p2 := c1 + dir * aa - Vector2(-dir.y, dir.x) * hh
			var a1 := (p1 - c1).angle()
			var a2 := (p2 - c1).angle()
			if a2 < a1:
				a2 += TAU
			var b1 := (p2 - c2).angle()
			var b2 := (p1 - c2).angle()
			if b1 < b2:
				b1 += TAU
			var pts := PackedVector2Array()
			for k in range(17):  # borde de afuera, por el lado lejos del segundo círculo
				var a := lerpf(a1, a2, float(k) / 16.0)
				pts.append(P.call(c1.x + cos(a) * r1, c1.y + sin(a) * r1))
			for k in range(1, 16):  # borde de adentro, de vuelta por dentro del primer círculo
				var b := lerpf(b1, b2, float(k) / 16.0)
				pts.append(P.call(c2.x + cos(b) * r2, c2.y + sin(b) * r2))
			ci.draw_colored_polygon(pts, color)
		"baul":  # baúl de las balas de plata: tapa curva, cuerpo y cerradura
			ci.draw_arc(P.call(12, 11), 8.0 * u, PI, TAU, 18, color, w, true)
			ci.draw_rect(Rect2(P.call(4, 11), Vector2(16, 9) * u), color, false, w, true)
			ci.draw_line(P.call(4, 11), P.call(20, 11), color, w, true)
			ci.draw_rect(Rect2(P.call(10.5, 9.5), Vector2(3, 4) * u), color, true)
		"capital":
			for r: Array in CAPITAL_RECTS:
				ci.draw_rect(Rect2(P.call(r[0], r[1]), Vector2(r[2], r[3]) * u), color)
			for c: Array in CAPITAL_CIRC:
				ci.draw_circle(P.call(c[0], c[1]), float(c[2]) * u, color)
			for x in [10.6, 13.4]:  # estrías del fuste
				ci.draw_line(P.call(x, 10.0), P.call(x, 17.4), Color(color, 0.0) if relleno else Color(Tema.OCEANO, 0.55), maxf(1.0, u * 0.9))
		"globe":  # Mundo: círculo, ecuador y un meridiano (acceso directo del mapa, issue #100)
			ci.draw_arc(P.call(12, 12), 9.0 * u, 0, TAU, 28, color, w, true)
			ci.draw_line(P.call(3, 12), P.call(21, 12), color, w, true)
			ci.draw_line(P.call(12, 3), P.call(12, 21), color, w, true)
			ci.draw_line(P.call(5.5, 7.5), P.call(18.5, 7.5), color, w * 0.8, true)
			ci.draw_line(P.call(5.5, 16.5), P.call(18.5, 16.5), color, w * 0.8, true)
		"card":
			ci.draw_rect(Rect2(P.call(6, 3), Vector2(12, 18) * u), color, false, w, true)
			ci.draw_line(P.call(9, 8), P.call(15, 8), color, w, true)
			ci.draw_line(P.call(9, 12), P.call(15, 12), color, w, true)
		"salud":  # obra de salud (hospital, CESFAM): cruz llena (§FB #128)
			ci.draw_rect(Rect2(P.call(9.5, 4), Vector2(5, 16) * u), color)
			ci.draw_rect(Rect2(P.call(4, 9.5), Vector2(16, 5) * u), color)
		"escuela":  # obra de educación (escuela, liceo): libro abierto (§FB #128)
			ci.draw_polyline(PackedVector2Array([P.call(12, 7), P.call(7, 5), P.call(3, 6), P.call(3, 19), P.call(7, 18), P.call(12, 20)]), color, w, true)
			ci.draw_polyline(PackedVector2Array([P.call(12, 7), P.call(17, 5), P.call(21, 6), P.call(21, 19), P.call(17, 18), P.call(12, 20)]), color, w, true)
			ci.draw_line(P.call(12, 7), P.call(12, 20), color, w, true)


static func textura_capital(p_color: Color, lado: int = 18) -> ImageTexture:
	## La columna del capital como textura, para el `icon` de un botón (los botones no dibujan Controles adentro).
	## Rasterizada con 4×4 muestras por píxel; se guarda por color y tamaño.
	var clave := "%s|%d" % [p_color.to_html(), lado]
	if _texturas.has(clave):
		return _texturas[clave]
	var img := Image.create(lado, lado, false, Image.FORMAT_RGBA8)
	var u := float(lado) / 24.0
	for py in range(lado):
		for px in range(lado):
			var dentro := 0
			for sy in range(4):
				for sx in range(4):
					var x := (float(px) + (float(sx) + 0.5) / 4.0) / u
					var y := (float(py) + (float(sy) + 0.5) / 4.0) / u
					var hay := false
					for r: Array in CAPITAL_RECTS:
						if x >= r[0] and x <= r[0] + r[2] and y >= r[1] and y <= r[1] + r[3]:
							hay = true
					for c: Array in CAPITAL_CIRC:
						if Vector2(x - c[0], y - c[1]).length() <= c[2]:
							hay = true
					dentro += 1 if hay else 0
			img.set_pixel(px, py, Color(p_color, p_color.a * float(dentro) / 16.0))
	var t := ImageTexture.create_from_image(img)
	_texturas[clave] = t
	return t


static func cifra_capital(valor: String, color: Color, tam: int = 11) -> HBoxContainer:
	## «[columna] 6»: el costo en capital político con su ícono, igual que en el chip de la barra superior.
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 3)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic := crear("capital", color, float(tam) + 3.0)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	h.add_child(Tema.etiqueta_corta(valor, tam, color, false, 700))
	h.tooltip_text = "Capital político"
	return h
