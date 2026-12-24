class_name DibujoIndulto
extends Control
## Viñeta a tinta de una carpeta de indulto (§IN): un solo objeto del caso, dibujado con líneas, que cambia un poco en cada página (la puerta
## se abre, el reloj avanza, la llama se apaga). Acompaña la lectura sin contar nada que no esté en el texto. Solo presentación.

const TINTA := Color(0.09, 0.16, 0.24, 0.82)
const SUAVE := Color(0.09, 0.16, 0.24, 0.16)
const LUZ := Color(0.95, 0.76, 0.3, 0.55)
const GROSOR := 2.5

var cual := ""
var avance := 0.0  # 0 en la portada, 1 en la ficha

var _c := Vector2.ZERO  # centro
var _u := 1.0  # unidad: la viñeta mide 100 × 70 unidades


static func crear(id: String, p_avance: float) -> DibujoIndulto:
	var d := DibujoIndulto.new()
	d.name = "Dibujo"
	d.cual = id
	d.avance = clampf(p_avance, 0.0, 1.0)
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d.size_flags_vertical = Control.SIZE_EXPAND_FILL
	d.custom_minimum_size = Vector2(0, 96)
	return d


func _draw() -> void:
	_u = minf(size.x / 104.0, size.y / 74.0)
	_u = minf(_u, 3.2)
	_c = Vector2(size.x * 0.5, size.y * 0.5)
	_linea([Vector2(-48, 32), Vector2(48, 32)])  # el suelo
	match cual:
		"puerta_del_patio":
			_puerta()
		"preguntaba_la_hora":
			_reloj()
		"un_porton_en_llamas":
			_porton()
		"cuatro_segundos":
			_telefono()
		"cuaderno_verde":
			_cuaderno()
		"llave_modulo_cuatro", "llave_sargento":
			_llave()
		"agua_de_arriba", "agua_se_entrego":
			_compuerta()
		_:
			_cajas()


func _p(v: Vector2) -> Vector2:
	return _c + v * _u


func _linea(puntos: Array, color: Color = TINTA, grosor: float = GROSOR) -> void:
	var a := PackedVector2Array()
	for v in puntos:
		a.append(_p(v))
	draw_polyline(a, color, grosor, true)


func _forma(puntos: Array, color: Color) -> void:
	var a := PackedVector2Array()
	for v in puntos:
		a.append(_p(v))
	draw_colored_polygon(a, color)


func _caja(x: float, y: float, w: float, h: float, relleno: Color = SUAVE) -> void:
	draw_rect(Rect2(_p(Vector2(x, y)), Vector2(w, h) * _u), relleno)
	draw_rect(Rect2(_p(Vector2(x, y)), Vector2(w, h) * _u), TINTA, false, GROSOR)


func _puerta() -> void:
	## La puerta del patio: cada página, un poco más abierta; la luz cae al suelo.
	var a := 0.25 + 0.6 * avance
	_forma([Vector2(-14, 32), Vector2(-14 + 28 * a, 32), Vector2(6 + 46 * a, 40), Vector2(-20, 40)], LUZ)
	_caja(-14, -32, 28, 64, Color(0.09, 0.16, 0.24, 0.75))
	_forma([Vector2(-14, -32), Vector2(-14 + 28 * a, -32), Vector2(-14 + 28 * a, 32), Vector2(-14, 32)], LUZ)
	var x := -14.0 + 28.0 * a
	_forma([Vector2(x, -32), Vector2(x + 10 * a, -28), Vector2(x + 10 * a, 37), Vector2(x, 32)], Color("#8a6a45"))
	_linea([Vector2(x, -32), Vector2(x + 10 * a, -28), Vector2(x + 10 * a, 37), Vector2(x, 32)])
	_caja(24, 20, 14, 12)  # la radio
	_linea([Vector2(34, 20), Vector2(40, 8)])
	draw_circle(_p(Vector2(29, 26)), 3.0 * _u, TINTA, false, GROSOR, true)


func _reloj() -> void:
	## El reloj del coronel: de las tres y media a las cuatro y diez. Abajo, un sauce.
	draw_circle(_p(Vector2(-14, -4)), 24.0 * _u, SUAVE)
	draw_circle(_p(Vector2(-14, -4)), 24.0 * _u, TINTA, false, GROSOR, true)
	for h in range(12):
		var d := Vector2.UP.rotated(TAU * float(h) / 12.0)
		_linea([Vector2(-14, -4) + d * 20.0, Vector2(-14, -4) + d * (17.0 if h % 3 == 0 else 18.5)])
	var min_ := lerpf(210.0, 250.0, avance)  # minutos desde las 12
	_linea([Vector2(-14, -4), Vector2(-14, -4) + Vector2.UP.rotated(TAU * min_ / 60.0) * 15.0])
	_linea([Vector2(-14, -4), Vector2(-14, -4) + Vector2.UP.rotated(TAU * min_ / 720.0) * 10.0], TINTA, GROSOR * 1.6)
	_linea([Vector2(32, 32), Vector2(33, 10), Vector2(31, 0)])
	for k in range(7):
		var x := 20.0 + 4.0 * float(k)
		_linea([Vector2(31, 0), Vector2(x, 4), Vector2(x + (1.0 if k > 3 else -1.0), 14.0 + 3.0 * float(k % 3))], TINTA, 1.5)


func _porton() -> void:
	## El portón: la llama baja página a página.
	_caja(-34, -22, 68, 54)
	for x in [-20, -7, 7, 20]:
		_linea([Vector2(x, -22), Vector2(x, 32)], TINTA, 1.5)
	_linea([Vector2(0, -22), Vector2(0, 32)])
	var h := lerpf(34.0, 8.0, avance)
	for x in [-24.0, -8.0, 9.0, 25.0]:
		var a := h * (0.8 + 0.25 * float(int(absf(x)) % 3))
		_forma([Vector2(x - 6, 32), Vector2(x - 4, 32 - a * 0.5), Vector2(x, 32 - a), Vector2(x + 3, 32 - a * 0.55), Vector2(x + 6, 32)], Color(0.86, 0.38, 0.16, 0.75))
		_forma([Vector2(x - 3, 32), Vector2(x, 32 - a * 0.55), Vector2(x + 3, 32)], LUZ)


func _telefono() -> void:
	## El teléfono en el suelo, con la llamada abierta. Sobrio: no hay nada más.
	_forma([Vector2(-30, 18), Vector2(18, 10), Vector2(30, 24), Vector2(-20, 32)], Color(0.09, 0.16, 0.24, 0.85))
	_forma([Vector2(-23, 19), Vector2(14, 13), Vector2(22, 23), Vector2(-16, 29)], Color(0.62, 0.78, 0.88, lerpf(0.9, 0.3, avance)))
	for k in range(3):
		draw_arc(_p(Vector2(-1, 6)), (8.0 + 8.0 * float(k)) * _u, -PI * 0.75, -PI * 0.25, 16, Color(TINTA, 0.5 - 0.14 * float(k)), GROSOR, true)


func _cuaderno() -> void:
	## El cuaderno de tapas verdes: en la última página le faltan dos hojas.
	_forma([Vector2(-28, -26), Vector2(20, -26), Vector2(20, 28), Vector2(-28, 28)], Color("#3f7a5a"))
	_linea([Vector2(-28, -26), Vector2(20, -26), Vector2(20, 28), Vector2(-28, 28), Vector2(-28, -26)])
	_linea([Vector2(-20, -26), Vector2(-20, 28)])
	_caja(-12, -16, 24, 10, Color(0.98, 0.96, 0.9, 1))
	for k in range(6):
		_linea([Vector2(-31, -21 + 9 * k), Vector2(-25, -21 + 9 * k)])
	if avance > 0.7:
		for k in range(2):
			var o := Vector2(26 + 5 * k, 8 + 6 * k)
			_forma([o, o + Vector2(16, 3), o + Vector2(13, 20), o + Vector2(-2, 17)], Color(1, 1, 1, 0.9))
			_linea([o, o + Vector2(16, 3), o + Vector2(13, 20), o + Vector2(-2, 17), o], TINTA, 1.5)


func _llave() -> void:
	## La llave, y la reja que abrió.
	for k in range(6):
		_linea([Vector2(8 + 7 * k, -32), Vector2(8 + 7 * k, 32)], Color(TINTA, lerpf(0.75, 0.3, avance)))
	_linea([Vector2(6, -18), Vector2(46, -18)])
	_linea([Vector2(6, 16), Vector2(46, 16)])
	var c := Vector2(-32, 6)
	draw_circle(_p(c), 9.0 * _u, Color("#c79a35"), false, GROSOR * 2.2, true)
	_linea([c + Vector2(9, 0), c + Vector2(34, 0)], Color("#c79a35"), GROSOR * 2.2)
	for x in [24, 30]:
		_linea([c + Vector2(x, 0), c + Vector2(x, 8)], Color("#c79a35"), GROSOR * 2.2)


func _compuerta() -> void:
	## La compuerta del canal: el agua de abajo sube a medida que lees.
	var agua := Color(0.27, 0.55, 0.72, 0.55)
	_forma([Vector2(-48, -8), Vector2(-6, -8), Vector2(-6, 32), Vector2(-48, 32)], agua)
	var y := lerpf(30.0, 6.0, avance)
	_forma([Vector2(6, y), Vector2(48, y + 2), Vector2(48, 32), Vector2(6, 32)], agua)
	var s := lerpf(0.0, 16.0, avance)
	_caja(-6, -30, 12, 62, Color(0.6, 0.58, 0.54, 1))
	_caja(-4, -10 - s, 8, 42, Color("#8a6a45"))
	_linea([Vector2(-14, -30), Vector2(14, -30)])
	draw_circle(_p(Vector2(0, -34)), 6.0 * _u, TINTA, false, GROSOR, true)
	for k in range(3):
		_linea([Vector2(-44 + 13 * k, -4 + 9 * k), Vector2(-36 + 13 * k, -4 + 9 * k)], Color(1, 1, 1, 0.7), 1.5)


func _cajas() -> void:
	## Las doce cajas de firmas; en la última página asoma una hoja.
	for f in range(3):
		for k in range(4):
			_caja(-40 + 20 * k + (3 if f == 1 else 0), 18 - 16 * f, 18, 14, Color("#c9a77a") if (f + k) % 2 == 0 else Color("#bb9666"))
			_linea([Vector2(-34 + 20 * k + (3 if f == 1 else 0), 23 - 16 * f), Vector2(-28 + 20 * k + (3 if f == 1 else 0), 23 - 16 * f)], TINTA, 1.5)
	if avance > 0.6:
		_forma([Vector2(24, -14), Vector2(27, -28), Vector2(39, -26), Vector2(36, -14)], Color(1, 1, 1, 1))
		_linea([Vector2(24, -14), Vector2(27, -28), Vector2(39, -26), Vector2(36, -14)], TINTA, 1.5)
