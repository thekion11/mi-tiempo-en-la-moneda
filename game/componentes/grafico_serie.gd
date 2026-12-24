class_name GraficoSerie
extends Control
## Línea chica con la evolución de un índice durante el gobierno (informe del legado): la serie escalada a su propio mínimo y máximo,
## el punto de partida y el de llegada marcados. Solo se mira; es estática (no depende de «Reducir movimiento»).

const ALTO := 34.0

var serie: Array = []
var color: Color = Tema.CREMA


static func crear(p_serie: Array, p_color: Color) -> GraficoSerie:
	var g := GraficoSerie.new()
	g.serie = p_serie
	g.color = p_color
	g.custom_minimum_size = Vector2(0, ALTO)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return g


func _draw() -> void:
	if serie.size() < 2:
		return
	var lo := INF
	var hi := -INF
	for x in serie:
		lo = minf(lo, float(x))
		hi = maxf(hi, float(x))
	var r := Rect2(Vector2(6.0, 4.0), size - Vector2(12.0, 8.0))
	draw_line(Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.end.y), Color(Tema.TEXTO_SUAVE, 0.25), 1.0)
	var pts := PackedVector2Array()
	for i in range(serie.size()):
		var f := (float(serie[i]) - lo) / (hi - lo) if hi > lo else 0.5
		pts.append(Vector2(r.position.x + r.size.x * float(i) / float(serie.size() - 1), r.end.y - r.size.y * f))
	draw_polyline(pts, color, 2.0, true)
	draw_circle(pts[0], 3.0, Tema.TEXTO_SUAVE)
	draw_circle(pts[pts.size() - 1], 4.0, color)
