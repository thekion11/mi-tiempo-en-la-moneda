class_name DibujoCarta
extends Control
## Adornos de las cartas ciudadanas (§VC): el borde de correo aéreo del sobre y una estampilla con el matasellos de la comuna. En las contingencias no hay estampilla: es la placa del medio, con su luz de «al aire». Solo presentación.

const AZUL := Color("#1F5C8B")
const ROJO := Color("#B8423B")
const TINTA := Color(0.09, 0.16, 0.24, 0.62)
const PASO := 13.0  # largo de cada franja del borde

var comuna := ""
var semilla := 0
var color := ROJO  # el del medio que pregunta (contingencia)
var que := "sobre"  # «sobre» (el borde), «placa» (la contingencia) o «estampilla»


static func crear(p_que: String, p_color: Color = ROJO) -> DibujoCarta:
	## El fondo de la hoja: «sobre» o «placa».
	var d := DibujoCarta.new()
	d.color = p_color
	d.name = "Adorno"
	d.que = p_que
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return d


static func estampilla(p_comuna: String, p_semilla: int) -> DibujoCarta:
	## La estampilla con el matasellos de la comuna, para poner en una fila.
	var d := crear("estampilla")
	d.name = "Estampilla"
	d.comuna = p_comuna
	d.semilla = p_semilla
	d.custom_minimum_size = Vector2(84, 60)
	d.size_flags_horizontal = Control.SIZE_SHRINK_END
	d.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	return d


func _draw() -> void:
	if que == "estampilla":
		_estampilla(Vector2(36, 2))
		return
	if que == "placa":
		draw_rect(Rect2(0, 0, 6, size.y), color)
		draw_circle(Vector2(size.x - 18, 18), 5.0, ROJO, true, -1.0, true)
		draw_arc(Vector2(size.x - 18, 18), 9.0, 0.0, TAU, 24, Color(ROJO, 0.35), 2.0, true)
		_microfono(Vector2(size.x - 44, 12))
		return
	_borde(0.0)
	_borde(size.y - 6.0)


func _microfono(o: Vector2) -> void:
	## El micrófono de quien pregunta: rejilla oscura y el cubo con el color del medio.
	draw_circle(o + Vector2(6, 6), 7.0, Tema.TINTA, true, -1.0, true)
	for k in range(3):
		draw_line(o + Vector2(1, 3 + k * 3), o + Vector2(11, 3 + k * 3), Color(Tema.CREMA, 0.45), 1.0)
	draw_rect(Rect2(o + Vector2(-2, 13), Vector2(16, 11)), color)
	draw_rect(Rect2(o + Vector2(3, 24), Vector2(6, 16)), Tema.TINTA)


func _borde(y: float) -> void:
	## Franjas inclinadas rojas y azules, como en los sobres de correo aéreo.
	var n := int(ceilf(size.x / PASO)) + 1
	for i in range(0, n, 2):
		var x := float(i) * PASO
		var fin := minf(x + PASO, size.x)
		if x < size.x:
			draw_colored_polygon(PackedVector2Array([Vector2(minf(x + 4.0, fin), y), Vector2(fin, y), Vector2(maxf(x, fin - 4.0), y + 6.0), Vector2(x, y + 6.0)]),
					ROJO if i % 4 == 0 else AZUL)


func _estampilla(o: Vector2) -> void:
	var r := Rect2(o, Vector2(38, 46))
	draw_rect(r, Color.WHITE)
	for k in range(7):  # el borde dentado
		var y := r.position.y + 4.0 + float(k) * 6.4
		draw_circle(Vector2(r.position.x, y), 1.6, Tema.CREMA)
		draw_circle(Vector2(r.end.x, y), 1.6, Tema.CREMA)
	var d := r.grow(-4.0)
	draw_rect(d, AZUL.lerp(ROJO, float(semilla % 5) / 4.0).lerp(Tema.CREMA, 0.35))
	match semilla % 4:  # cordillera, sol sobre el mar, araucaria o La Moneda
		0:
			_poli(d, [[0, 1], [0.3, 0.45], [0.5, 0.7], [0.72, 0.35], [1, 1]], Color.WHITE)
		1:
			draw_circle(d.position + d.size * Vector2(0.5, 0.52), 7.0, Tema.ORO, true, -1.0, true)
			_poli(d, [[0, 0.62], [1, 0.62], [1, 1], [0, 1]], AZUL)
		2:
			_poli(d, [[0.46, 0.4], [0.54, 0.4], [0.54, 0.95], [0.46, 0.95]], Tema.TINTA)
			for f in [0.22, 0.36, 0.5]:
				_poli(d, [[0.5, f - 0.12], [0.5 + f, f + 0.12], [0.5 - f, f + 0.12]], Color("#2F6B4F"))
		_:
			_poli(d, [[0.1, 0.5], [0.9, 0.5], [0.9, 0.9], [0.1, 0.9]], Color.WHITE)
			_poli(d, [[0.35, 0.36], [0.65, 0.36], [0.65, 0.5], [0.35, 0.5]], Color.WHITE)
			_poli(d, [[0.44, 0.66], [0.56, 0.66], [0.56, 0.9], [0.44, 0.9]], Tema.TINTA)
	_matasellos(o + Vector2(-6, 34))


func _matasellos(c: Vector2) -> void:
	draw_set_transform(c, -0.22)
	draw_arc(Vector2.ZERO, 21.0, 0.0, TAU, 40, TINTA, 1.6, true)
	draw_arc(Vector2.ZERO, 15.5, 0.0, TAU, 32, TINTA, 1.0, true)
	for k in range(3):  # las ondas que anulan la estampilla
		var a := PackedVector2Array()
		for i in range(13):
			a.append(Vector2(23.0 + float(i) * 2.6, -7.0 + float(k) * 7.0 + sin(float(i) * 0.9) * 2.0))
		draw_polyline(a, TINTA, 1.2, true)
	var f := Tema.fuente_texto(700)
	var corte := comuna.find(" ") if comuna.length() > 9 else -1  # «Puerto Natales» en dos líneas
	var filas := [comuna.left(corte), comuna.substr(corte + 1)] if corte > 0 else [comuna]
	for k in filas.size():
		var t := String(filas[k]).to_upper()
		var tam := 8
		while tam > 5 and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x > 29.0:
			tam -= 1
		draw_string(f, Vector2(-15.0, 3.0 + (float(k) - float(filas.size() - 1) * 0.5) * 8.0), t, HORIZONTAL_ALIGNMENT_CENTER, 30.0, tam, TINTA)
	draw_set_transform(Vector2.ZERO)


func _poli(d: Rect2, puntos: Array, color: Color) -> void:
	var a := PackedVector2Array()
	for p in puntos:
		a.append(d.position + d.size * Vector2(clampf(float(p[0]), 0.0, 1.0), clampf(float(p[1]), 0.0, 1.0)))
	draw_colored_polygon(a, color)
