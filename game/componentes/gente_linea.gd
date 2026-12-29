class_name GenteLinea
extends RefCounted
## A quién le sirve la línea mientras se dibuja: cada punto son mil habitantes que quedan a distancia de caminar de alguna estación, del color
## de la línea si no tenían otra cerca y gris si ya tenían. Mover una estación los enciende y los apaga. Solo presentación.

const HABITANTES := 1000.0  # por punto
const RADIO := 2.1  # px
const PASO := Vector2(0.7548776662, 0.5698402910)  # serie que reparte los puntos dentro de su celda sin montones ni filas
static var _punto: ImageTexture


static func puntos(l: LineasLibres, est: PackedVector2Array, modo: String) -> Array[PackedVector2Array]:
	## Dónde va cada punto en el plano 0..1: [los que ganan una estación cerca, los que ya tenían].
	var res: Array[PackedVector2Array] = [PackedVector2Array(), PackedVector2Array()]
	if est.is_empty():
		return res
	var a := l.mapa()
	var col := int(a.geo["columnas"])
	var celda := Vector2(1.0 / col, 1.0 / float(a.geo["filas"]))
	var quien := a.a_quien(est, modo, a.red(l.propias())["cubre"])
	for k in quien:
		var n: Vector2 = quien[k]
		var origen := Vector2(int(k) % col, int(k) / col) * celda
		var sorteo := fposmod(sin(float(k) * 12.9898) * 43758.5453, 1.0)  # redondea sin perder a los barrios con menos de mil
		var ganan := int(n.x / HABITANTES + sorteo)
		var todos := maxi(ganan, int((n.x + n.y) / HABITANTES + sorteo))
		for i in range(todos):
			var q := Vector2(sorteo, fposmod(sorteo * 7.0, 1.0)) + PASO * float(i + 1)
			res[0 if i < ganan else 1].append(origen + Vector2(fposmod(q.x, 1.0), fposmod(q.y, 1.0)) * celda)
	return res


static func en(l: LineasLibres, p: Vector2, modo: String) -> float:
	## Habitantes a distancia de caminar de una estación ahí.
	var a := l.mapa()
	var res := 0.0
	for n: Vector2 in a.a_quien(PackedVector2Array([p]), modo, a.red(l.propias())["cubre"]).values():
		res += n.x + n.y
	return res


static func _textura() -> ImageTexture:
	if _punto == null:
		var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		for y in range(16):
			for x in range(16):
				img.set_pixel(x, y, Color(1, 1, 1, clampf(8.0 - Vector2(x - 7.5, y - 7.5).length(), 0.0, 1.0)))
		_punto = ImageTexture.create_from_image(img)
	return _punto


static func pintar(m: EditorLinea) -> void:
	## Los puntos, bajo las líneas y con el mapa ya corrido y acercado. Se cuentan de nuevo solo si cambió algo.
	var de := [m._completo(), m.modo, int(m.lineas.mapa().red(m.lineas.propias())["clave"])]
	if m.gente.get("de") != de:
		m.gente = {"de": de, "pts": puntos(m.lineas, de[0], m.modo)}
	var area := UrbanoBase.area(m.size, m.MARGEN)
	var crece := minf(1.6, 0.75 + 0.25 * m.zoom)
	for grupo in [1, 0]:
		var pts := Transform2D(Vector2(area.size.x, 0.0), Vector2(0.0, area.size.y), area.position) * (m.gente["pts"][grupo] as PackedVector2Array)
		for capa in [[RADIO + 1.0, Color(1, 1, 1, 0.9)], [RADIO, m.color if grupo == 0 else Tema.GRIS_CLARO]]:
			var r := Vector2.ONE * float(capa[0]) * crece / m.zoom
			for p in pts:
				m.draw_texture_rect(_textura(), Rect2(p - r, r * 2.0), false, capa[1])


static func leyenda(m: EditorLinea) -> void:
	## Qué es cada punto, sobre el crédito del mapa.
	var hay: Array = m.gente["pts"]
	if (hay[0] as PackedVector2Array).is_empty() and (hay[1] as PackedVector2Array).is_empty():
		return
	var f := Tema.fuente_texto(600)
	var textos: Array[String] = [Idioma.t("mil personas sin estación cerca"), Idioma.t("ya tenían")]
	var x := 10.0
	var y := m.size.y - m.abajo - 38.0
	var ancho := 18.0
	for t in textos:
		ancho += 16.0 + f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 8.0
	m.draw_style_box(CajasCompartidas.caja(Color(1, 1, 1, 0.88), 9), Rect2(6.0, y - 11.0, ancho - 10.0, 22.0))
	for k in range(2):
		m.draw_circle(Vector2(x + 6.0, y), 4.0, m.color if k == 0 else Tema.GRIS_CLARO)
		m.draw_string(f, Vector2(x + 14.0, y + 4.0), textos[k], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Tema.TINTA)
		x += 22.0 + f.get_string_size(textos[k], HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
