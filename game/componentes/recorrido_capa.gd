class_name RecorridoCapa
extends Control
## Letreros de la inauguración de una línea, en 2D sobre RecorridoObra3D: nombre de cada estación cuando la línea llega (con sus
## combinaciones y el dibujo de sus baños), número de las líneas de Metro, nombre de las líneas del jugador ya abiertas, comunas,
## y arriba el título y abajo la ficha, sobre un fondo para que se lean encima de las líneas. Nunca se salen de la pantalla.

const MARGEN := 10.0
const TAM_ESTACION := 12
const TAM_COMBINA := 11
const TAM_COMUNA := 12
const TAM_CALLE := 10
const TAM_TITULO := 19
const TAM_SUBTITULO := 13
const TAM_FICHA := 12
const MARGEN_OBS := 7.0  # píxeles libres entre un nombre de calle y una línea o estación
const CELDA_OBS := 48.0
const ESCALA_HORIZONTAL := 1.35  # en horizontal la pantalla lógica es de 1280 de ancho: letreros más grandes para que se lean
const TITULO_MIN := 14  # el título largo se achica hasta este tamaño y, si aún no cabe, va en dos líneas

var mapa: RecorridoObra3D
var _ocupado: Array[Rect2] = []
var _obs := {}  # obstáculos en pantalla por celda de CELDA_OBS px: cada letrero mira solo las celdas que cubre
var _k := 1.0  # escala de los letreros
var _sz := Vector2.ZERO  # tamaño de la capa en las unidades de los letreros


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_d: float) -> void:
	queue_redraw()


func _local(p: Vector3) -> Vector2:
	var g := mapa.pantalla(p)
	return Vector2.INF if g == Vector2.INF else get_global_transform().affine_inverse() * g / _k


func _libre(r: Rect2) -> bool:
	for o in _ocupado:
		if o.intersects(r):
			return false
	return true


func _caja(r: Rect2, fondo: Color, borde: Color = Color.TRANSPARENT, radio := 5) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fondo
	sb.set_corner_radius_all(radio)
	if borde.a > 0.0:
		sb.border_color = borde
		sb.border_width_left = 4
	draw_style_box(sb, r)


func _persona(pie: Vector2, falda: bool, c: Color) -> void:
	## Pictograma de baño: cabeza y cuerpo (con falda o sin ella), de 12 px de alto.
	draw_circle(pie + Vector2(0, -10.5), 2.1, c)
	if falda:
		draw_colored_polygon(PackedVector2Array([pie + Vector2(0, -8.0), pie + Vector2(-3.4, -2.0), pie + Vector2(3.4, -2.0)]), c)
		draw_rect(Rect2(pie + Vector2(-1.8, -2.0), Vector2(3.6, 2.0)), c)
	else:
		draw_rect(Rect2(pie + Vector2(-2.0, -8.0), Vector2(4.0, 8.0)), c)


func _icono_banos(r: Rect2, tipo: int) -> float:
	## 0, universales: mujer y hombre en un mismo recuadro (un baño para todos). 1, tradicionales: un recuadro para cada uno.
	## 2, postergados: nada. Devuelve el ancho usado.
	if tipo == 0:
		var rc := Rect2(r.position, Vector2(22.0, 16.0))
		_caja(rc, Tema.TINTA, Color.TRANSPARENT, 3)
		_persona(rc.position + Vector2(7.0, 14.5), true, Tema.CREMA)
		_persona(rc.position + Vector2(15.0, 14.5), false, Tema.CREMA)
		return rc.size.x
	var a := Rect2(r.position, Vector2(13.0, 16.0))
	var b := Rect2(r.position + Vector2(15.0, 0), Vector2(13.0, 16.0))
	_caja(a, Tema.TINTA, Color.TRANSPARENT, 3)
	_caja(b, Tema.TINTA, Color.TRANSPARENT, 3)
	_persona(a.position + Vector2(6.5, 14.5), true, Tema.CREMA)
	_persona(b.position + Vector2(6.5, 14.5), false, Tema.CREMA)
	return 28.0


func _draw() -> void:
	if mapa == null:
		return
	_ocupado.clear()
	_k = ESCALA_HORIZONTAL if size.x > size.y else 1.0
	_sz = size / _k
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(_k, _k))
	var f := get_theme_default_font()
	var alto_titulo := _titulo(f)
	var alto_ficha := _ficha(f) if mapa.mostrar_ficha else 0.0
	var zona := Rect2(MARGEN, alto_titulo + 4.0, _sz.x - 2.0 * MARGEN, _sz.y - alto_titulo - alto_ficha - 8.0)
	_obs.clear()  # líneas y estaciones en pantalla: un nombre de calle no se pone encima
	for q in mapa.obstaculos:
		var o := _local(q)
		if o != Vector2.INF and zona.has_point(o):
			var c := Vector2i((o / CELDA_OBS).floor())
			if not _obs.has(c):
				_obs[c] = []  # Array y no PackedVector2Array: un arreglo empacado dentro de un diccionario se copiaría al agregar
			(_obs[c] as Array).append(o)
	for r in mapa.rotulos:
		if r["visible"] and r["tipo"] == "estacion":
			_estacion(f, r, zona)
	for r in mapa.rotulos:
		if r["visible"] and r["tipo"] in ["linea", "previa"]:
			_linea(f, r, zona)
	if mapa.detalle_cercano:
		var nuevas := {}
		for r in mapa.rotulos:
			if r["tipo"] == "estacion" and r["visible"]:
				nuevas[r["texto"]] = true  # una combinación ya lleva el nombre de la estación existente (cuando la línea llega)
		for r in mapa.rotulos:
			if r["visible"] and r["tipo"] in ["existente", "lugar"] and not nuevas.has(r["texto"]):
				_detalle(f, r, zona)
	for r in mapa.rotulos:
		if r["visible"] and r["tipo"] == "calle":
			_calle(f, r, zona)
	for r in mapa.rotulos:
		if r["visible"] and r["tipo"] == "comuna":
			var p := _local(r["p"])
			var w := f.get_string_size(r["texto"], HORIZONTAL_ALIGNMENT_LEFT, -1, TAM_COMUNA).x
			var rc := Rect2(p - Vector2(w * 0.5, TAM_COMUNA), Vector2(w, TAM_COMUNA + 3))
			if p != Vector2.INF and zona.encloses(rc) and _libre(rc) and not _tapa(p - Vector2(0, TAM_COMUNA * 0.35), Vector2.RIGHT, w):
				draw_string(f, rc.position + Vector2(0, TAM_COMUNA), r["texto"], HORIZONTAL_ALIGNMENT_LEFT, -1, TAM_COMUNA, Color(Tema.GRIS_CLARO, 0.85))
				_ocupado.append(rc)


func _insignia(f: Font, pos: Vector2, texto: String, color: Color) -> float:
	## Círculo (o píldora) del color de una línea con su número; devuelve el ancho usado.
	var w := maxf(f.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, TAM_COMBINA).x, 9.0)
	var rc := Rect2(pos, Vector2(w + 9.0, 17.0))
	_caja(rc, color, Color.TRANSPARENT, 9)
	var claro := color.get_luminance() > 0.55
	draw_string(f, pos + Vector2(4.5 + (w - f.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, TAM_COMBINA).x) * 0.5, 13.0), texto,
			HORIZONTAL_ALIGNMENT_LEFT, -1, TAM_COMBINA, Tema.TINTA if claro else Tema.TEXTO)
	return rc.size.x


func _estacion(f: Font, r: Dictionary, zona: Rect2) -> void:
	var p := _local(r["p"])
	if p == Vector2.INF or not zona.grow(40.0).has_point(p):
		return
	var texto: String = r["texto"]
	var combina: Array = r.get("combina", [])
	var con_banos := int(r.get("banos", -1)) in [0, 1]
	var w_comb := 0.0
	for c in combina:
		w_comb += maxf(f.get_string_size(String(c["texto"]), HORIZONTAL_ALIGNMENT_LEFT, -1, TAM_COMBINA).x, 9.0) + 12.0
	var w := maxf(f.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, TAM_ESTACION).x, w_comb)
	var h := TAM_ESTACION + 9.0 + (20.0 if not combina.is_empty() else 0.0)
	var caja_w := w + 16.0 + (34.0 if con_banos else 0.0)
	var rad := _radio_en_pantalla(r, p)
	var sep := rad + 4.0
	var rc := Rect2(p + Vector2(sep, -h * 0.5), Vector2(caja_w, h))
	rc.position = rc.position.clamp(zona.position, zona.end - rc.size)
	var mejor := INF
	for d in [Vector2(sep, -h * 0.5), Vector2(-sep - caja_w, -h * 0.5), Vector2(sep * 0.7, -h - sep * 0.7), Vector2(sep * 0.7, sep * 0.7),
			Vector2(-sep * 0.7 - caja_w, -h - sep * 0.7), Vector2(-sep * 0.7 - caja_w, sep * 0.7), Vector2(sep + 24.0, -h * 0.5), Vector2(-sep - 24.0 - caja_w, -h * 0.5)]:
		var c := Rect2(p + d, rc.size)
		c.position = c.position.clamp(zona.position, zona.end - c.size)
		if _toca_circulo(c, p, rad):  # al acercarse a un borde la caja se corre: nunca encima de su propia estación
			continue
		var puntos := float(_sobre_linea(c)) + (50.0 if not _libre(c) else 0.0)  # tapar otra etiqueta es lo peor; después, cuantos menos puntos de línea, mejor
		if puntos < mejor:
			mejor = puntos
			rc = c
		if puntos == 0.0:
			break
	if mejor == INF:  # el aro llena casi la pantalla (muy de cerca): al lado de él con más espacio, aunque quede en parte fuera
		rc.position = p + (Vector2(sep, -h * 0.5) if p.x < zona.get_center().x else Vector2(-sep - caja_w, -h * 0.5))
		rc.position.y = clampf(rc.position.y, zona.position.y, zona.end.y - h)
	var ancla := rc.position + Vector2(0 if rc.position.x > p.x else rc.size.x, h * 0.5)
	if p.distance_to(ancla) > rad + 6.0:  # el conector parte en el borde del círculo, no en su centro
		draw_line(p + (ancla - p).normalized() * rad, ancla, Color(Tema.TINTA, 0.5), 1.0)
	_ocupado.append(Rect2(p - Vector2(rad, rad), Vector2(rad, rad) * 2.0))  # ni una calle ni otra estación encima del aro nuevo
	_caja(rc, Color(Tema.CREMA, 0.95), r["color"])
	draw_string(f, rc.position + Vector2(9, TAM_ESTACION + 3), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, TAM_ESTACION, Tema.TINTA)
	var x := rc.position.x + 9.0
	for c in combina:
		x += _insignia(f, Vector2(x, rc.position.y + TAM_ESTACION + 7.0), String(c["texto"]), c["color"]) + 3.0
	if con_banos:
		_icono_banos(Rect2(rc.end.x - 32.0, rc.position.y + 3.0, 28.0, 16.0), int(r["banos"]))
	_ocupado.append(rc)


func _linea(f: Font, r: Dictionary, zona: Rect2) -> void:
	## Número de una línea de Metro en un círculo de su color, o el nombre de una línea del jugador ya abierta.
	var p := _local(r["p"])
	if p == Vector2.INF or not zona.has_point(p):
		return
	var texto: String = r["texto"]
	var w := maxf(f.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, TAM_COMBINA).x, 9.0) + 9.0
	var rc := Rect2(p - Vector2(w * 0.5, 8.5), Vector2(w, 17.0))
	if not _libre(rc):
		return
	_insignia(f, rc.position, texto, r["color"])
	_ocupado.append(rc)


func _calle(f: Font, r: Dictionary, zona: Rect2) -> void:
	## Nombre de una avenida escrito a lo largo de ella, siempre legible (nunca cabeza abajo), donde no tape otro letrero, una línea
	## ni una estación: prueba en su punto y corriéndolo a lo largo de la calle; si no cabe en ninguno, no se escribe.
	var p0 := _local(r["p"])
	var q := _local(r["q"])
	if p0 == Vector2.INF or q == Vector2.INF:
		return
	var ang := (q - p0).angle()
	if ang > PI * 0.5:
		ang -= PI
	elif ang < -PI * 0.5:
		ang += PI
	var texto: String = r["texto"]
	var w := f.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, TAM_CALLE).x
	var eje := Vector2.from_angle(ang)
	for corrido in [0.0, 0.7, -0.7, 1.4, -1.4]:
		var p: Vector2 = p0 + eje * w * corrido
		var caja := Rect2(p, Vector2.ZERO).expand(p + eje * w * 0.5 + Vector2(0, TAM_CALLE)).expand(p - eje * w * 0.5 - Vector2(0, TAM_CALLE))
		if not zona.encloses(caja) or not _libre(caja) or _tapa(p, eje, w):
			continue
		draw_set_transform(p * _k, ang, Vector2(_k, _k))
		draw_string_outline(f, Vector2(-w * 0.5, TAM_CALLE * 0.35), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, TAM_CALLE, 4, Color(Tema.CREMA, 0.9))
		draw_string(f, Vector2(-w * 0.5, TAM_CALLE * 0.35), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, TAM_CALLE, Tema.GRIS_CLARO)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(_k, _k))
		_ocupado.append(caja)
		return


func _detalle(f: Font, r: Dictionary, zona: Rect2) -> void:
	## Nombre de una estación existente (al lado de su punto) o de un lugar (centrado), chico y gris, si cabe sin tapar nada.
	var p := _local(r["p"])
	if p == Vector2.INF:
		return
	var texto := String(r["texto"])
	var es_lugar: bool = r["tipo"] == "lugar"
	var tam := TAM_CALLE if es_lugar else TAM_CALLE + 1
	var w := f.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	var rc := Rect2(p + (Vector2(-w * 0.5, -tam * 0.5) if es_lugar else Vector2(8, -tam * 0.5)), Vector2(w, tam + 2))
	if not zona.encloses(rc) or not _libre(rc) or (es_lugar and _tapa(rc.get_center(), Vector2.RIGHT, w)):
		return
	var color := Color(Tema.GRIS_CLARO, 0.9) if es_lugar else Tema.TINTA
	draw_string_outline(f, rc.position + Vector2(0, tam), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, 4, Color(Tema.CREMA, 0.9))
	draw_string(f, rc.position + Vector2(0, tam), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, color)
	_ocupado.append(rc)


func _sobre_linea(r: Rect2) -> int:
	## Cuántos puntos de líneas o estaciones en pantalla tapa la caja (la línea nueva va cada ~50 m: pesa más que las demás).
	var n := 0
	var c0 := Vector2i((r.position / CELDA_OBS).floor())
	var c1 := Vector2i((r.end / CELDA_OBS).floor())
	for cx in range(c0.x, c1.x + 1):
		for cy in range(c0.y, c1.y + 1):
			for o in _obs.get(Vector2i(cx, cy), []):
				if r.grow(2.0).has_point(o):
					n += 1
	return n


func _radio_en_pantalla(r: Dictionary, p: Vector2) -> float:
	## Radio en píxeles del aro de la estación: de cerca mide decenas de píxeles y la etiqueta debe quedar fuera de él.
	var rad := 6.0
	var m := float(r.get("radio", 0.0))
	for off in [Vector3(m, 0, 0), Vector3(-m, 0, 0), Vector3(0, 0, m), Vector3(0, 0, -m)]:
		var q := _local(Vector3(r["p"]) + off)
		if q != Vector2.INF:
			rad = maxf(rad, q.distance_to(p))
	return rad


static func _toca_circulo(c: Rect2, centro: Vector2, radio: float) -> bool:
	var cerca := centro.clamp(c.position, c.end)
	return cerca.distance_to(centro) < radio + 2.0


func _tapa(p: Vector2, eje: Vector2, w: float) -> bool:
	## ¿El letrero girado (centro p, largo w a lo largo de eje) cae sobre una línea o una estación?
	var normal := Vector2(-eje.y, eje.x)
	var medio := w * 0.5 + MARGEN_OBS
	var grueso := TAM_CALLE * 0.7 + MARGEN_OBS
	var r := medio + grueso  # radio que cubre el letrero girado
	var c0 := Vector2i(((p - Vector2(r, r)) / CELDA_OBS).floor())
	var c1 := Vector2i(((p + Vector2(r, r)) / CELDA_OBS).floor())
	for cx in range(c0.x, c1.x + 1):
		for cy in range(c0.y, c1.y + 1):
			for o in _obs.get(Vector2i(cx, cy), []):
				var d: Vector2 = o - p
				if absf(d.dot(eje)) < medio and absf(d.dot(normal)) < grueso:
					return true
	return false


func _titulo(f: Font) -> float:
	var ancho := _sz.x - 2.0 * MARGEN - 20.0
	var tam := TAM_TITULO
	while tam > TITULO_MIN and f.get_string_size(mapa.titulo, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x > ancho:
		tam -= 1
	var lineas := 1 if f.get_string_size(mapa.titulo, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x <= ancho else 2
	var alto_t := tam * lineas + 3.0 * (lineas - 1)
	var h := 16.0 + alto_t + (TAM_SUBTITULO + 6.0 if mapa.subtitulo != "" else 0.0)
	var rc := Rect2(MARGEN, MARGEN, _sz.x - 2.0 * MARGEN, h)
	_caja(rc, Color(Tema.CREMA, 0.94), mapa.color_linea)
	draw_multiline_string(f, rc.position + Vector2(12, 8 + tam), mapa.titulo, HORIZONTAL_ALIGNMENT_LEFT, ancho, tam, 2, Tema.TINTA)
	if mapa.subtitulo != "":
		draw_string(f, rc.position + Vector2(12, 12 + alto_t + TAM_SUBTITULO), mapa.subtitulo, HORIZONTAL_ALIGNMENT_LEFT, ancho, TAM_SUBTITULO, Tema.GRIS_CLARO)
	_ocupado.append(rc)
	return rc.end.y


func _ficha(f: Font) -> float:
	if mapa.ficha.is_empty():
		return 0.0
	var h := 14.0 + mapa.ficha.size() * (TAM_FICHA + 6.0)
	var rc := Rect2(MARGEN, _sz.y - MARGEN - h, _sz.x - 2.0 * MARGEN, h)
	_caja(rc, Color(Tema.CREMA, 0.94), mapa.color_linea)
	for i in range(mapa.ficha.size()):
		var y := rc.position.y + 8.0 + TAM_FICHA + i * (TAM_FICHA + 6.0)
		var x := rc.position.x + 12.0
		if i == mapa.ficha.size() - 1 and mapa.banos in [0, 1]:
			x += _icono_banos(Rect2(x, y - TAM_FICHA - 1.0, 28.0, 16.0), mapa.banos) + 6.0
		draw_string(f, Vector2(x, y), mapa.ficha[i], HORIZONTAL_ALIGNMENT_LEFT, rc.end.x - x - 8.0, TAM_FICHA, Tema.TINTA)
	_ocupado.append(rc)
	return _sz.y - rc.position.y + MARGEN
