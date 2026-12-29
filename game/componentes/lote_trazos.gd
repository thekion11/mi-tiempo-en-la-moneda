class_name LoteTrazos
extends RefCounted
## Junta figuras planas de colores (rectángulos, cuadriláteros, trazos, arcos y discos) en una sola lista de triángulos que se
## dibuja con una llamada (`soltar`), en vez de una por figura: los barcos de carga y el bus o tren que llega al mapa vivo
## (MapaDecor) son decenas de figuras que se repintan con el mapa. Se ven igual: mismas figuras, colores y orden; los discos
## llevan 16 lados. Solo presentación.

var _p := PackedVector2Array()
var _c := PackedColorArray()
var _i := PackedInt32Array()


func cuad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, col: Color) -> void:
	## Cuadrilátero convexo a-b-c-d (en orden alrededor).
	var n := _p.size()
	_p.append_array(PackedVector2Array([a, b, c, d]))
	for _k in range(4):
		_c.append(col)
	_i.append_array(PackedInt32Array([n, n + 1, n + 2, n, n + 2, n + 3]))


func rect(r: Rect2, col: Color) -> void:
	cuad(r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), col)


func linea(a: Vector2, b: Vector2, col: Color, ancho: float) -> void:
	## Como draw_line con ancho: un rectángulo de `ancho` centrado en el segmento.
	var n := (b - a).orthogonal().normalized() * ancho * 0.5
	cuad(a + n, b + n, b - n, a - n, col)


func arco(c: Vector2, r: float, a0: float, a1: float, puntos: int, col: Color, ancho: float) -> void:
	## Como draw_arc con ancho (sin suavizado): una franja continua, sin traslapes en las uniones (el color con alfa queda parejo).
	var base := _p.size()
	for k in range(puntos):
		var ang := lerpf(a0, a1, float(k) / float(puntos - 1))
		var u := Vector2(cos(ang), sin(ang))
		_p.append(c + u * (r + ancho * 0.5))
		_p.append(c + u * (r - ancho * 0.5))
		_c.append(col)
		_c.append(col)
	for k in range(puntos - 1):
		var n := base + 2 * k
		_i.append_array(PackedInt32Array([n, n + 2, n + 3, n, n + 3, n + 1]))


func disco(c: Vector2, r: float, col: Color, lados := 16) -> void:
	var n := _p.size()
	_p.append(c)
	_c.append(col)
	for k in range(lados):
		_p.append(c + Vector2.from_angle(TAU * float(k) / float(lados)) * r)
		_c.append(col)
	for k in range(lados):
		_i.append_array(PackedInt32Array([n, n + 1 + k, n + 1 + (k + 1) % lados]))


func soltar(ci: CanvasItem) -> void:
	## Dibuja lo juntado en el CanvasItem (dentro de su _draw) y vacía el lote.
	if not _i.is_empty():
		RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), _i, _p, _c)
	_p.clear()
	_c.clear()
	_i.clear()
