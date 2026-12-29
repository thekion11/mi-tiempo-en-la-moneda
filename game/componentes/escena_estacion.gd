class_name EscenaEstacion
extends Control
## Una estación de tus líneas, dibujada con lo que elegiste (EstacionesIdentidad): el mural en la pared, el comercio, el ascensor en cada
## acceso y la marca que dejó la obra. En Metro y tren se ve el andén; en tranvía y buses, la parada en la calle. Dibujo plano, con el
## color de la línea. Solo presentación; los demás dibujos de la estación pueden usar `mural()` y `local()`.

const ALTO := 150.0
const ROPA := ["#D9534F", "#3C78A8", "#E3B341", "#5C8A5C", "#7A4E57", "#D9D4C5"]
const PIEL := ["#8D5A3B", "#C68E64", "#E8B98F"]
const TOLDO := {"quiosco": "#C2553D", "cafe": "#7A4B2F", "artesania": "#C4706A", "biblioteca": "#2F6F8F"}

var estacion := {}  # como EstacionesIdentidad.de_estacion
var vehiculo := "tren"
var color := Color.WHITE
var _t := 0.0


static func crear(p_estacion: Dictionary, p_vehiculo: String, p_color: Color) -> EscenaEstacion:
	var e := EscenaEstacion.new()
	e.name = "EscenaEstacion"
	e.estacion = p_estacion
	e.vehiculo = p_vehiculo
	e.color = p_color
	e.custom_minimum_size = Vector2(0, ALTO)
	e.clip_contents = true
	e.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return e


func poner(p_estacion: Dictionary) -> void:
	## Cambia lo que se ve (otra estación u otra elección).
	estacion = p_estacion
	_t = 0.0
	set_process(Movimiento.activo())
	queue_redraw()


func _ready() -> void:
	set_process(Movimiento.activo())


func _process(delta: float) -> void:
	_t += delta
	if Movimiento.toca_redibujar(self, delta):
		queue_redraw()
	if _t > 6.0:
		set_process(false)


func _draw() -> void:
	var escala := maxf(0.6, size.y / ALTO)  # todo el dibujo crece o se achica con el alto
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(escala, escala))
	var w := size.x / escala
	var h := ALTO
	var anden := h - 34.0
	if vehiculo == "tren":
		_interior(w, anden)
	else:
		_calle(w, anden)
	var fila := clampf(w * 0.34, 96.0, 190.0)
	var centro := Rect2(w * 0.5 - fila * 0.5, anden - 66.0, fila, 44)
	if String(estacion.get("mural", "")) != "":
		mural(self, centro, String(estacion["mural"]))
		draw_rect(centro, Color("#5A4630"), false, 2.0)
	elif vehiculo == "tren":
		for k in range(3):  # la pared sin mural: avisos
			draw_rect(Rect2(centro.position + Vector2(fila * (0.1 + 0.3 * float(k)), 10), Vector2(fila * 0.2, 26)), Color(1, 1, 1, 0.35))
	if String(estacion.get("comercio", "")) != "":
		local(self, Vector2(w * 0.84, anden), String(estacion["comercio"]))
	_accesos(w, anden)
	_cartel(w, anden)
	_gente(w, anden)
	if String(estacion.get("marca", "")) != "":  # delante de la gente; en la vereda, fuera del poste de la parada
		_marca(Vector2(w * 0.5 + fila * 0.5 + 8.0, anden) if vehiculo == "tren" else Vector2(w * 0.23, anden), String(estacion["marca"]))
	_via(w, anden, h)


func _interior(w: float, anden: float) -> void:
	draw_rect(Rect2(0, 0, w, anden), Color("#E7E2D6"))
	for x in range(int(w / 16.0) + 1):  # azulejos
		draw_line(Vector2(float(x) * 16.0, 18), Vector2(float(x) * 16.0, anden), Color(0, 0, 0, 0.045), 1.0)
	for y in range(int((anden - 18.0) / 12.0) + 1):
		draw_line(Vector2(0, 18.0 + 12.0 * float(y)), Vector2(w, 18.0 + 12.0 * float(y)), Color(0, 0, 0, 0.045), 1.0)
	draw_rect(Rect2(0, 0, w, 16), Color("#5A6066"))
	for k in range(int(w / 60.0) + 1):
		draw_rect(Rect2(12.0 + 60.0 * float(k), 12, 34, 4), Color("#FFF4CF"))
	draw_rect(Rect2(0, anden - 14.0, w, 5), color)
	draw_rect(Rect2(0, anden, w, 7), Color("#B9B4A8"))
	draw_rect(Rect2(0, anden + 1.0, w, 2.5), Color("#E3B341"))


func _calle(w: float, anden: float) -> void:
	for k in range(8):
		draw_rect(Rect2(0, anden * float(k) / 8.0, w, anden / 8.0 + 1.0), Color("#8FC1D9").lerp(Color("#E4EFF0"), float(k) / 7.0))
	for k in range(int(w / 34.0) + 1):
		var a := 34.0 + float(Huella.fnv32("ec%d" % k) % 34)
		var r := Rect2(float(k) * 34.0, anden - a, 31, a)
		draw_rect(r, [Color("#C9B79C"), Color("#B5C4C1"), Color("#D6AE96"), Color("#BFC9D6")][k % 4])
		for v in range(int(a / 12.0)):
			for c in range(2):
				draw_rect(Rect2(r.position + Vector2(6.0 + 12.0 * float(c), 4.0 + 12.0 * float(v)), Vector2(7, 6)), Color(0.2, 0.28, 0.36, 0.6))
	var techo := Rect2(w * 0.22, anden - 78.0, w * 0.5, 7)  # la parada, con su techo
	for x in [techo.position.x + 5.0, techo.end.x - 8.0]:
		draw_rect(Rect2(x, techo.position.y, 4, 78), Color("#5A6066"))
	draw_rect(Rect2(techo.position + Vector2(8, 7), Vector2(techo.size.x - 16.0, 71)), Color(0.86, 0.94, 0.97, 0.75))
	draw_rect(techo, color)
	draw_rect(Rect2(0, anden, w, 7), Color("#B9B4A8"))


func _cartel(w: float, anden: float) -> void:
	var t := String(estacion.get("nombre", ""))
	var f := Tema.fuente_titulo()
	t = EscenaLinea.partir(t, f, 11, w * 0.6 - 18.0, 1)[0] if f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x > w * 0.6 - 18.0 else t
	var ancho := minf(w * 0.6, f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 18.0)
	var r := Rect2(w * 0.5 - ancho * 0.5, anden - 88.0, ancho, 17)
	draw_style_box(Tema.caja(color, 4), r)
	draw_string(f, r.position + Vector2(6, 12.5), t, HORIZONTAL_ALIGNMENT_CENTER, ancho - 12.0, 11, UrbanoBase.tinta_de(color))


func _accesos(w: float, anden: float) -> void:
	## La escalera de siempre y un ascensor; con acceso completo, dos ascensores y las guías del piso.
	var x := w * 0.045
	if vehiculo != "tren":
		_rampa(w, anden)
		return
	for k in range(7):
		draw_rect(Rect2(x + 7.0 * float(k), anden - 8.0 * float(k + 1), 8, 8.0 * float(k + 1)), Color("#9AA3A8").darkened(0.03 * float(k)))
	draw_line(Vector2(x, anden - 22.0), Vector2(x + 49.0, anden - 76.0), Color("#5A6066"), 2.0)
	var completo := String(estacion.get("acceso", "")) == "completo"
	for k in range(2 if completo else 1):
		var r := Rect2(x + 52.0 + 24.0 * float(k), anden - 58.0, 22, 58)
		draw_rect(r, Color("#CFE6EE"))
		draw_rect(r, Color("#5A6066"), false, 1.8)
		var y := anden - 28.0 - (absf(sin(_t * 0.7 + float(k) * 1.6)) * 26.0)
		draw_rect(Rect2(r.position.x + 2.0, y, 18, 27), Color("#7FB4C9"))
		_silla(Vector2(r.get_center().x, y + 14.0))
	if completo:
		for k in range(int(w / 9.0)):
			draw_rect(Rect2(9.0 * float(k), anden + 4.0, 6, 2), Color("#E3B341"))


func _rampa(w: float, anden: float) -> void:
	## En la vereda se llega por una rampa; con acceso completo, a los dos lados, con baranda, y el andén queda a la altura del piso.
	var completo := String(estacion.get("acceso", "")) == "completo"
	for lado in ([0, 1] if completo else [0]):
		var a := Vector2(w * (0.05 if lado == 0 else 0.99), anden)
		var b := Vector2(w * (0.2 if lado == 0 else 0.93), anden - (7.0 if completo else 4.0))
		draw_colored_polygon(PackedVector2Array([a, b, Vector2(b.x, anden)]), Color("#9AA3A8"))
		if completo:
			draw_line(a + Vector2(0, -14), b + Vector2(0, -14), Color("#5A6066"), 2.0)
			draw_line(a, a + Vector2(0, -14), Color("#5A6066"), 2.0)
	if completo:
		draw_rect(Rect2(w * 0.2, anden - 7.0, w * 0.73, 7), Color("#C9C4B8"))
		for k in range(int(w * 0.73 / 9.0)):
			draw_rect(Rect2(w * 0.2 + 9.0 * float(k), anden - 5.0, 6, 2), Color("#E3B341"))
	var r := Rect2(w * 0.115, anden - 44.0, 20, 20)  # la señal
	draw_rect(Rect2(r.get_center().x - 1.0, r.end.y, 2, 24), Color("#5A6066"))
	draw_rect(r, Color("#2F6F8F"))
	_silla(r.get_center() + Vector2(-0.5, 2))


func _silla(p: Vector2) -> void:
	draw_circle(p + Vector2(-0.5, -8), 2.0, Color.WHITE)
	draw_polyline(PackedVector2Array([p + Vector2(-0.5, -5), p + Vector2(-0.5, 0), p + Vector2(4, 0), p + Vector2(5.5, 5)]), Color.WHITE, 1.6, true)
	draw_arc(p + Vector2(0, 2), 4.2, 0.6, 4.6, 10, Color.WHITE, 1.4, true)


func _gente(w: float, anden: float) -> void:
	for k in range(7):
		var a := Huella.fnv32("%s%d" % [estacion.get("nombre", ""), k])
		var p := Vector2(w * (0.34 + 0.4 * float(a % 97) / 97.0), anden + 2.0)
		draw_rect(Rect2(p + Vector2(-4, -15), Vector2(8, 15)), Color(String(ROPA[a % 6])))
		draw_circle(p + Vector2(0, -19), 4.0, Color(String(PIEL[(a / 7) % 3])))


func _via(w: float, anden: float, h: float) -> void:
	## El vehículo entra por delante del andén, bajo: se ve el techo y las ventanas.
	draw_rect(Rect2(0, anden + 7.0, w, h - anden - 7.0), Color("#3A3F44"))
	var largo: float = {"tren": 92.0, "tranvia": 74.0, "bus": 84.0}[vehiculo]
	var coches: int = {"tren": 3, "tranvia": 2, "bus": 1}[vehiculo]
	var frente := w * 0.86 if not Movimiento.activo() else lerpf(-20.0, w * 0.86, 1.0 - pow(1.0 - minf(1.0, _t / 1.1), 3.0))
	for k in range(coches):
		var r := Rect2(frente - (largo + 3.0) * float(k + 1), anden + 5.0, largo, h - anden - 8.0)
		draw_style_box(Tema.caja(Color("#F2F2EE"), 5), r)
		draw_rect(Rect2(r.position + Vector2(0, r.size.y - 8.0), Vector2(largo, 5)), color)
		for v in range(int(largo / 17.0)):
			draw_rect(Rect2(r.position + Vector2(6.0 + 17.0 * float(v), 4), Vector2(12, 9)), Color("#33506A"))


func _marca(p: Vector2, id: String) -> void:
	## Lo que la obra dejó en esta estación, en una vitrina chica.
	var r := Rect2(p + Vector2(0, -34), Vector2(26, 34))
	draw_rect(Rect2(r.position + Vector2(0, 26), Vector2(26, 8)), Color("#6B4F3A"))
	var c := r.position + Vector2(13, 15)
	match id:
		"vasijas":
			draw_circle(c + Vector2(0, 4), 6.0, Color("#C4683F"))
			draw_rect(Rect2(c + Vector2(-3, -6), Vector2(6, 5)), Color("#C4683F"))
			draw_line(c + Vector2(-5, 4), c + Vector2(5, 4), Color("#F4E7D0"), 1.5)
		"muro":
			for f in range(4):
				for k in range(3):
					draw_rect(Rect2(r.position + Vector2(3.0 + 7.0 * float(k) - (2.0 if f % 2 == 1 else 0.0), 21.0 - 5.0 * float(f)), Vector2(6, 4)), Color("#B4553B"))
		"casa":
			draw_rect(Rect2(c + Vector2(-7, -1), Vector2(14, 11)), Color("#E9C46A"))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-9, -1), c + Vector2(0, -9), c + Vector2(9, -1)]), Color("#A84E36"))
		"arboles":
			draw_line(c + Vector2(0, 10), c + Vector2(0, 0), Color("#6B4F3A"), 3.0)
			draw_circle(c + Vector2(0, -3), 7.0, Color("#4F8A58"))
		"viaducto":
			draw_rect(Rect2(c + Vector2(-9, -4), Vector2(18, 13)), Color("#4F9A6B"))
			draw_rect(Rect2(c + Vector2(-9, -4), Vector2(18, 13)), Color.WHITE, false, 1.2)
			draw_circle(c + Vector2(0, 2.5), 2.5, Color.WHITE)
		"feria":
			for k in range(3):
				draw_circle(c + Vector2(-6.0 + 6.0 * float(k), 5), 3.6, [Color("#D9432F"), Color("#F2994A"), Color("#6BA04F")][k])
			draw_rect(Rect2(c + Vector2(-10, -9), Vector2(20, 5)), Color("#D9534F"))
		_:
			mural(self, Rect2(r.position + Vector2(3, 5), Vector2(20, 19)), "barrio")
	draw_rect(r, Color(0.8, 0.94, 1.0, 0.2))
	draw_rect(r, Color("#8FA7B0"), false, 1.5)


static func mural(ci: CanvasItem, r: Rect2, id: String) -> void:
	## El mural `id` pintado dentro de `r` (cualquier tamaño): lo usan esta escena, las fichas para elegirlo y la inauguración.
	var u := r.size.y / 44.0
	match id:
		"barrio":
			ci.draw_rect(r, Color("#F6D9A2"))
			var n := maxi(2, int(r.size.x / (17.0 * u)))
			var paso := r.size.x / float(n)
			for k in range(n):
				var a := (22.0 + float(k * 7 % 12)) * u
				var c := Rect2(r.position.x + paso * float(k) + 1.0, r.end.y - a, paso - 2.0, a)
				ci.draw_rect(c, [Color("#D9534F"), Color("#3C78A8"), Color("#5C8A5C"), Color("#7A4E57"), Color("#E3803A")][k % 5])
				ci.draw_colored_polygon(PackedVector2Array([c.position + Vector2(-1, 0), c.position + Vector2(c.size.x * 0.5, -7.0 * u), c.position + Vector2(c.size.x + 1.0, 0)]), Color("#5A3A2A"))
				ci.draw_rect(Rect2(c.get_center().x - 4.0 * u, c.position.y + 4.0 * u, 8.0 * u, 9.0 * u), Color("#FFF1C9"))
				ci.draw_circle(Vector2(c.get_center().x, c.position.y + 9.0 * u), 2.8 * u, Color(String(PIEL[k % 3])))
		"oficios":
			ci.draw_rect(r, Color("#F2B45A"))
			var n := maxi(2, int(r.size.x / (20.0 * u)))
			for k in range(n):
				var p := Vector2(r.position.x + r.size.x * (float(k) + 0.5) / float(n), r.end.y)
				ci.draw_rect(Rect2(p + Vector2(-7, -21) * u, Vector2(14, 21) * u), Color(String(ROPA[(k * 5 + 1) % 6])))
				ci.draw_circle(p + Vector2(0, -26) * u, 5.5 * u, Color(String(PIEL[(k + 1) % 3])))
				match k % 4:
					0:  # quien amasa
						ci.draw_rect(Rect2(p + Vector2(-5, -39) * u, Vector2(10, 9) * u), Color.WHITE)
					1:  # quien construye
						ci.draw_rect(Rect2(p + Vector2(-7, -32) * u, Vector2(14, 4) * u), Color("#F2E05C"))
					2:  # quien cura
						ci.draw_rect(Rect2(p + Vector2(-1.5, -16) * u, Vector2(3, 9) * u), Color.WHITE)
						ci.draw_rect(Rect2(p + Vector2(-4.5, -13) * u, Vector2(9, 3) * u), Color.WHITE)
					3:  # quien maneja
						ci.draw_arc(p + Vector2(0, -8) * u, 5.0 * u, 0.0, TAU, 14, Color("#22282E"), 1.8 * u, true)
		"cordillera":
			ci.draw_rect(r, Color("#8CC7E0"))
			ci.draw_circle(r.position + Vector2(r.size.x * 0.8, 11.0 * u), 6.0 * u, Color("#FFE08A"))
			var n := maxi(2, int(r.size.x / (34.0 * u)))
			for k in range(n):
				var cx := r.position.x + r.size.x * (float(k) + 0.5) / float(n)
				var a := (26.0 + float(k * 5 % 9)) * u
				var m := r.size.x / float(n) * 0.5
				ci.draw_colored_polygon(PackedVector2Array([Vector2(cx - m, r.end.y - 7.0 * u), Vector2(cx, r.end.y - 7.0 * u - a), Vector2(cx + m, r.end.y - 7.0 * u)]), Color("#5B6E8C") if k % 2 == 0 else Color("#70849F"))
				ci.draw_colored_polygon(PackedVector2Array([Vector2(cx - m * 0.36, r.end.y - 7.0 * u - a * 0.64), Vector2(cx, r.end.y - 7.0 * u - a), Vector2(cx + m * 0.36, r.end.y - 7.0 * u - a * 0.64)]), Color.WHITE)
			ci.draw_rect(Rect2(r.position.x, r.end.y - 7.0 * u, r.size.x, 7.0 * u), Color("#5C8A5C"))
		"trenes":
			ci.draw_rect(r, Color("#E9D2B0"))
			var y := r.end.y - 9.0 * u
			ci.draw_line(Vector2(r.position.x, r.end.y - 3.0 * u), Vector2(r.end.x, r.end.y - 3.0 * u), Color("#5A4630"), 2.0 * u)
			var x := r.position.x + r.size.x * 0.5
			ci.draw_rect(Rect2(x - 4.0 * u, y - 13.0 * u, 26.0 * u, 13.0 * u), Color("#2B2F36"))
			ci.draw_rect(Rect2(x - 16.0 * u, y - 21.0 * u, 13.0 * u, 21.0 * u), Color("#B23A2E"))
			ci.draw_rect(Rect2(x + 14.0 * u, y - 22.0 * u, 5.0 * u, 10.0 * u), Color("#2B2F36"))
			ci.draw_rect(Rect2(x - 13.0 * u, y - 18.0 * u, 7.0 * u, 7.0 * u), Color("#FFE9A8"))
			for q in [-11.0, 1.0, 10.0, 19.0]:
				ci.draw_circle(Vector2(x + float(q) * u, y + 2.0 * u), 4.0 * u, Color("#B23A2E"))
			var vagon := x - 20.0 * u
			while vagon - 20.0 * u > r.position.x:
				ci.draw_rect(Rect2(vagon - 20.0 * u, y - 13.0 * u, 18.0 * u, 13.0 * u), Color("#4F7A5B"))
				ci.draw_circle(Vector2(vagon - 15.0 * u, y + 2.0 * u), 3.0 * u, Color("#2B2F36"))
				ci.draw_circle(Vector2(vagon - 6.0 * u, y + 2.0 * u), 3.0 * u, Color("#2B2F36"))
				vagon -= 21.0 * u
			for k in range(4):
				var q := Vector2(x + 16.0 * u - float(k) * 9.0 * u, y - 26.0 * u - float(k % 2) * 2.0 * u)
				if r.has_point(q):
					ci.draw_circle(q, (3.0 + float(k)) * u * 0.8, Color(1, 1, 1, 0.85))
		"mar":
			ci.draw_rect(r, Color("#F7C98B"))
			ci.draw_rect(Rect2(r.position.x, r.position.y + 20.0 * u, r.size.x, 24.0 * u), Color("#2F7FA8"))
			var n := maxi(1, int(r.size.x / (38.0 * u)))
			for k in range(n):
				var p := Vector2(r.position.x + r.size.x * (float(k) + 0.5) / float(n), r.position.y + (26.0 + float(k % 2) * 5.0) * u)
				ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-11, 0) * u, p + Vector2(11, 0) * u, p + Vector2(7, 7) * u, p + Vector2(-7, 7) * u]), [Color("#D9534F"), Color("#E3B341"), Color("#F2F2EE")][k % 3])
				ci.draw_line(p, p + Vector2(0, -17) * u, Color("#5A4630"), 1.6 * u)
				ci.draw_colored_polygon(PackedVector2Array([p + Vector2(1, -17) * u, p + Vector2(10, -3) * u, p + Vector2(1, -3) * u]), Color("#FFF6E0"))
			for k in range(int(r.size.x / (12.0 * u))):
				ci.draw_arc(Vector2(r.position.x + (6.0 + 12.0 * float(k)) * u, r.end.y - 4.0 * u), 4.5 * u, PI, TAU, 8, Color("#BFE3F2"), 1.5 * u, true)
		"volantines":
			ci.draw_rect(r, Color("#5FA8D3"))
			ci.draw_rect(Rect2(r.position.x, r.end.y - 6.0 * u, r.size.x, 6.0 * u), Color("#6BA04F"))
			var n := maxi(2, int(r.size.x / (24.0 * u)))
			for k in range(n):
				var p := Vector2(r.position.x + r.size.x * (float(k) + 0.5) / float(n), r.position.y + (13.0 + float(k * 7 % 11)) * u)
				var c: Color = [Color("#D9534F"), Color("#F2E05C"), Color("#F2F2EE"), Color("#7A4E57")][k % 4]
				ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -8) * u, p + Vector2(8, 0) * u, p + Vector2(0, 8) * u, p + Vector2(-8, 0) * u]), c)
				ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -8) * u, p + Vector2(8, 0) * u, p]), c.darkened(0.25))
				ci.draw_line(p + Vector2(0, 8) * u, Vector2(p.x - 5.0 * u, r.end.y - 6.0 * u), Color(1, 1, 1, 0.7), 1.0)


static func local(ci: CanvasItem, p: Vector2, id: String) -> void:
	## El comercio `id`, con la base centrada en `p` (unos 62 × 52 px).
	var r := Rect2(p + Vector2(-30, -46), Vector2(60, 46))
	var c := Color(String(TOLDO.get(id, "#C2553D")))
	ci.draw_rect(r, Color("#F6EEDC"))
	ci.draw_rect(Rect2(r.position + Vector2(5, 14), Vector2(50, 18)), Color("#4B3A2A") if id != "biblioteca" else Color("#DCEBEF"))
	ci.draw_rect(Rect2(r.position + Vector2(0, 32), Vector2(60, 14)), c)
	for k in range(6):
		ci.draw_rect(Rect2(r.position + Vector2(-2.0 + 10.7 * float(k), -5), Vector2(10.7, 11)), c if k % 2 == 0 else Color.WHITE)
	match id:
		"quiosco":
			for k in range(6):
				ci.draw_rect(Rect2(r.position + Vector2(7.0 + 8.0 * float(k), 17), Vector2(6, 9)), Color(String(ROPA[k])))
		"cafe":
			for k in range(3):
				var q := r.position + Vector2(13.0 + 16.0 * float(k), 25)
				ci.draw_rect(Rect2(q + Vector2(-4, -3), Vector2(8, 7)), Color.WHITE)
				ci.draw_arc(q + Vector2(5, 0), 2.4, -PI * 0.5, PI * 0.5, 6, Color.WHITE, 1.4)
				ci.draw_line(q + Vector2(0, -5), q + Vector2(1.5, -9), Color(1, 1, 1, 0.7), 1.2)
		"artesania":
			for k in range(4):
				ci.draw_circle(r.position + Vector2(12.0 + 12.0 * float(k), 24), 4.5, Color(["#E3B341", "#5FA8A0", "#D9534F", "#7A4E57"][k]))
				ci.draw_line(r.position + Vector2(8.0 + 12.0 * float(k), 24), r.position + Vector2(16.0 + 12.0 * float(k), 24), Color.WHITE, 1.2)
		"biblioteca":
			for k in range(12):
				var alto := 10.0 + float(k * 5 % 6)
				ci.draw_rect(Rect2(r.position + Vector2(7.0 + 3.9 * float(k), 31.0 - alto), Vector2(3.2, alto)), Color(String(ROPA[k % 5])))


static func acceso(ci: CanvasItem, p: Vector2, calle: bool, t: float) -> void:
	## Lo que suma el acceso completo, con la base centrada en `p`: un ascensor en cada acceso o, en la vereda, el andén a nivel con sus rampas.
	if calle:
		ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-58, 0), p + Vector2(-34, -11), p + Vector2(34, -11), p + Vector2(58, 0)]), Color("#9AA3A8"))
		for lado in [-1.0, 1.0]:
			ci.draw_line(p + Vector2(58.0 * float(lado), -15), p + Vector2(34.0 * float(lado), -26), Color("#5A6066"), 2.4)
	for k in range(9):
		ci.draw_rect(Rect2(p + Vector2(-34.0 + 7.6 * float(k), -9.0 if calle else 2.0), Vector2(5, 2.4)), Color("#E3B341"))
	for lado in [-1.0, 1.0]:
		if calle:
			ci.draw_rect(Rect2(p + Vector2(20.0 * float(lado) - 8.0, -40), Vector2(16, 16)), Color("#2F6F8F"))
		else:
			var r := Rect2(p + Vector2(18.0 * float(lado) - 13.0, -50), Vector2(26, 50))
			ci.draw_rect(r, Color("#CFE6EE"))
			ci.draw_rect(r, Color("#5A6066"), false, 1.8)
			ci.draw_rect(Rect2(r.position + Vector2(2, 20.0 - absf(sin(t * 0.7 + float(lado))) * 16.0), Vector2(22, 28)), Color("#7FB4C9"))
