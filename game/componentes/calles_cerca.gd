class_name CallesCerca
extends RefCounted
## Punto de la calle dibujada más cercana a un toque del mapa de Gran Santiago: las estaciones de una línea van siempre sobre una calle.
## Las ~23.000 calles se reparten una vez en cuadros de unos 260 m para mirar solo las de alrededor.

const LADO := 100  # cuadros por lado del plano
static var _cuadros: Dictionary = {}


static func _armar() -> void:
	for c in UrbanoBase.datos().get("calles", []):
		var p: Array = c["p"]
		for i in range(p.size() - 1):
			var a := Vector2(float(p[i][0]), float(p[i][1]))
			var b := Vector2(float(p[i + 1][0]), float(p[i + 1][1]))
			var n := maxi(1, ceili((b - a).length() * LADO))
			var antes := Vector2i(-1, -1)
			for k in range(n + 1):
				var q := Vector2i((a.lerp(b, float(k) / n) * LADO).floor())
				if q == antes:
					continue
				antes = q
				if not _cuadros.has(q):
					_cuadros[q] = PackedVector2Array()
				_cuadros[q].append_array([a, b])


static func punto(p: Vector2) -> Vector2:
	## La calle más cercana a menos de unos 500 m; si no hay (un cerro, el borde), el mismo punto.
	if _cuadros.is_empty():
		_armar()
	var esc := Vector2(UrbanoBase.aspecto(), 1.0)
	var c := Vector2i((p * LADO).floor())
	var mejor := INF
	var res := p
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var segs: PackedVector2Array = _cuadros.get(c + Vector2i(dx, dy), PackedVector2Array())
			for i in range(0, segs.size(), 2):
				var q := Geometry2D.get_closest_point_to_segment(p * esc, segs[i] * esc, segs[i + 1] * esc)
				var d := q.distance_squared_to(p * esc)
				if d < mejor:
					mejor = d
					res = q / esc
	return res
