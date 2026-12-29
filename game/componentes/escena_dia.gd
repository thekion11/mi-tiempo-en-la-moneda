class_name EscenaDia
extends Control
## Viñeta de un día difícil (PanelDiaRed): tu vehículo, con el color y el número de tu línea, y lo que está pasando (sin luz, lluvia, sol,
## hinchada…). Dibujo plano y chico; con animaciones activas el vehículo entra y la lluvia cae. Solo presentación.

const ALTO := 92.0
const CIELO := {"falla_electrica": ["#1B2A3A", "#2C3E50"], "clasico": ["#5A4152", "#8C4F6B"], "temporal": ["#3E5060", "#6C8190"], "robo_cables": ["#1B2438", "#34415E"],
		"paro_personal": ["#7FA7BF", "#C9DCE4"], "concierto": ["#0E1A2B", "#4A3B55"], "concierto_noche": ["#121A33", "#243F63"], "ola_calor": ["#E08A3C", "#F4C56A"],
		"vuelta_clases": ["#6FA8C7", "#D5E8EE"], "camion_via": ["#8DB0C0", "#D9E6E6"]}
const GENTE := {"clasico": 22, "concierto": 18, "concierto_noche": 18, "vuelta_clases": 20, "falla_electrica": 12, "ola_calor": 10, "paro_personal": 9}

var id := ""
var vehiculo := "tren"
var color := Color.WHITE
var numero := ""
var avance := 1.0  # 0 a 1: cuánto entró el vehículo
var _t := 0.0


static func crear(p_id: String, p_vehiculo: String, p_color: Color, p_numero: String) -> EscenaDia:
	var e := EscenaDia.new()
	e.name = "Escena"
	e.id = p_id
	e.vehiculo = p_vehiculo
	e.color = p_color
	e.numero = p_numero
	e.custom_minimum_size = Vector2(0, ALTO)
	e.clip_contents = true
	e.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return e


func _ready() -> void:
	custom_minimum_size.y = ALTO if get_viewport_rect().size.y >= 700.0 else ALTO * 0.75  # en pantallas bajas deja lugar a las opciones
	set_process(Movimiento.activo())
	if Movimiento.activo():
		avance = 0.0


func _process(delta: float) -> void:
	_t += delta
	avance = minf(1.0, avance + delta * 1.4)
	if Movimiento.toca_redibujar(self, delta):
		queue_redraw()
	if _t > 6.0:  # no queda gastando después
		set_process(false)


func _draw() -> void:
	var w := size.x
	var h := size.y
	var c: Array = CIELO.get(id, ["#7FA7BF", "#C9DCE4"])
	for k in range(8):
		draw_rect(Rect2(0, h * float(k) / 8.0, w, h / 8.0 + 1.0), Color(String(c[0])).lerp(Color(String(c[1])), float(k) / 7.0))
	var suelo := h - 16.0
	_ciudad(w, suelo)
	draw_rect(Rect2(0, suelo, w, 16.0), Color("#4A5058"))
	if vehiculo != "bus":
		draw_line(Vector2(0, suelo + 4.0), Vector2(w, suelo + 4.0), Color("#A9B0B6"), 2.0)
	var frena := 0.42 if id in ["camion_via", "robo_cables"] else 0.56
	var x := lerpf(-w * 0.5, w * frena, 1.0 - pow(1.0 - avance, 3.0))
	_vehiculo(x, suelo)
	_que_pasa(w, suelo)
	_gente(w, suelo)


func _ciudad(w: float, suelo: float) -> void:
	for k in range(int(w / 26.0) + 1):
		var a := 14.0 + float(Huella.fnv32("%s%d" % [id, k]) % 26)
		draw_rect(Rect2(float(k) * 26.0, suelo - a, 22.0, a), Color(0.05, 0.08, 0.12, 0.28))


func _vehiculo(derecha: float, suelo: float) -> void:
	## Coches de derecha a izquierda, con ventanas encendidas salvo que se haya cortado la luz.
	var largo: float = {"tren": 62.0, "tranvia": 46.0, "bus": 58.0}[vehiculo]
	var coches: int = {"tren": 4, "tranvia": 3, "bus": 2}[vehiculo]
	var luz := Color("#33404D") if id == "falla_electrica" else Color("#FFE9A8")
	for k in range(coches):
		var r := Rect2(derecha - float(k + 1) * (largo + 2.0), suelo - 32.0, largo, 28.0)
		draw_rect(r, Color("#F2F2EE"))
		draw_rect(Rect2(r.position + Vector2(0, 19), Vector2(largo, 6)), color)
		for v in range(int(largo / 13.0)):
			draw_rect(Rect2(r.position + Vector2(4.0 + float(v) * 13.0, 5), Vector2(9, 9)), luz)
		for q in [10.0, largo - 10.0]:
			draw_circle(Vector2(r.position.x + float(q), suelo - 2.0), 4.0, Color("#22282E"))
	var f := Vector2(derecha - 12.0, suelo - 24.0)
	draw_circle(f, 9.0, color)
	draw_string(Tema.fuente_titulo(), f + Vector2(-9, 3.6), numero, HORIZONTAL_ALIGNMENT_CENTER, 18.0, 10, UrbanoBase.tinta_de(color))


func _que_pasa(w: float, suelo: float) -> void:
	match id:
		"falla_electrica", "robo_cables":
			var p := Vector2(w * 0.8, 14.0)
			draw_colored_polygon(PackedVector2Array([p, p + Vector2(-13, 22), p + Vector2(-3, 22), p + Vector2(-9, 42), p + Vector2(11, 15), p + Vector2(1, 15), p + Vector2(8, 0)]), Color("#F2C94C"))
			draw_line(p + Vector2(-22, 44), p + Vector2(22, -4), Tema.ROJO, 4.0, true)
			if id == "robo_cables":
				draw_polyline(PackedVector2Array([Vector2(w * 0.5, 12), Vector2(w * 0.6, 18), Vector2(w * 0.63, 40), Vector2(w * 0.61, 52)]), Color("#C97B3B"), 3.0, true)
		"temporal":
			for k in range(46):
				var x := fmod(float(Huella.fnv32("ll%d" % k) % 997) / 997.0 * w + _t * 40.0, w)
				var y := fmod(float(Huella.fnv32("lt%d" % k) % 991) / 991.0 * suelo + _t * 160.0, suelo)
				draw_line(Vector2(x, y), Vector2(x - 3.0, y + 9.0), Color(0.85, 0.93, 1.0, 0.6), 1.5)
			draw_rect(Rect2(0, suelo + 2.0, w, 8.0), Color(0.45, 0.62, 0.75, 0.8))
		"ola_calor":
			draw_circle(Vector2(w * 0.84, 24), 15.0, Color("#FFF3C4"))
			for k in range(12):
				var u := Vector2.from_angle(float(k) * TAU / 12.0 + _t * 0.1)
				draw_line(Vector2(w * 0.84, 24) + u * 19.0, Vector2(w * 0.84, 24) + u * 25.0, Color("#FFF3C4"), 2.5, true)
		"concierto", "concierto_noche":
			draw_circle(Vector2(w * 0.9, 18), 9.0, Color("#F4F1DE"))
			draw_circle(Vector2(w * 0.9 - 4.0, 15), 8.0, Color(String(CIELO[id][0])))
			for k in range(3):
				var b := Vector2(w * (0.66 + 0.08 * float(k)), suelo)
				draw_colored_polygon(PackedVector2Array([b, b + Vector2(-16 + 14 * k, -suelo), b + Vector2(2 + 14 * k, -suelo)]), Color([Color("#E8938C"), Color("#8ED1FC"), Color("#FFE9A8")][k], 0.28))
		"clasico":
			var r := Rect2(w * 0.7, suelo - 44.0, w * 0.26, 44.0)
			draw_rect(r, Color("#D8D3C4"))
			draw_rect(Rect2(r.position, Vector2(r.size.x, 8)), Color("#8A8F96"))
			for x in [r.position.x + 6.0, r.end.x - 6.0]:
				draw_line(Vector2(x, r.position.y), Vector2(x, 8), Color("#8A8F96"), 2.0)
				draw_rect(Rect2(x - 7.0, 4, 14, 7), Color("#FFF7D6"))
		"camion_via":
			var p := Vector2(w * 0.62, suelo)
			draw_rect(Rect2(p + Vector2(0, -38), Vector2(56, 32)), Color("#C2553D"))
			draw_rect(Rect2(p + Vector2(58, -28), Vector2(22, 22)), Color("#E8E2D0"))
			draw_rect(Rect2(p + Vector2(64, -24), Vector2(12, 9)), Color("#5B7A8C"))
			for q in [12.0, 44.0, 70.0]:
				draw_circle(p + Vector2(float(q), -3), 5.0, Color("#22282E"))
			draw_colored_polygon(PackedVector2Array([p + Vector2(-14, 0), p + Vector2(-9, -15), p + Vector2(-4, 0)]), Color("#F2994A"))
		"paro_personal":
			for k in range(3):
				var p := Vector2(w * (0.68 + 0.1 * float(k)), maxf(suelo - 14.0, 45.0))  # el cartel entero, también en una escena baja
				draw_line(p, p + Vector2(0, -26), Color("#6B4F3A"), 2.0)
				draw_rect(Rect2(p + Vector2(-13, -42), Vector2(26, 17)), Color("#FAF7ED"))
				draw_line(p + Vector2(-8, -36), p + Vector2(8, -36), Color("#4A5058"), 2.0)
				draw_line(p + Vector2(-8, -31), p + Vector2(4, -31), Color("#4A5058"), 2.0)


func _gente(w: float, suelo: float) -> void:
	for k in range(int(GENTE.get(id, 4))):
		var a := Huella.fnv32("g%s%d" % [id, k])
		var p := Vector2(w * (0.6 + 0.38 * float(a % 97) / 97.0), suelo + 4.0 + float(a % 7))
		var ropa: Color = [Color("#D9534F"), Color("#3C78A8"), Color("#E3B341"), Color("#5C8A5C"), Color("#7A4E57"), Color("#D9D4C5")][a % 6]
		draw_rect(Rect2(p + Vector2(-3, -11), Vector2(6, 11)), ropa)
		draw_circle(p + Vector2(0, -14), 3.0, [Color("#8D5A3B"), Color("#C68E64"), Color("#E8B98F")][(a / 7) % 3])
