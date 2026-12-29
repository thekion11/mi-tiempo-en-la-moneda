class_name EscenaObra
extends Control
## Viñeta de un imprevisto en la obra (PanelImprevisto): un corte del terreno con la excavación, o la calle con las rejas y el barrio. Dibujo
## plano y chico, con el color y el número de tu línea; con animaciones activas la grúa se mueve y suben burbujas. Solo presentación.

const ALTO := 104.0
const BAJO_TIERRA := ["vasijas", "muro", "napa"]
const ROPA := ["#D9534F", "#3C78A8", "#E3B341", "#5C8A5C", "#7A4E57", "#D9D4C5"]
const PIEL := ["#8D5A3B", "#C68E64", "#E8B98F"]

var id := ""
var color := Color.WHITE
var numero := ""
var final := ""  # cómo terminó: "" (sin responder), «mal», «marca» (lo conserva la estación) o «bien» y el número de la salida
var _t := 0.0


static func crear(p_id: String, p_color: Color, p_numero: String, p_final: String = "") -> EscenaObra:
	var e := EscenaObra.new()
	e.name = "Escena"
	e.id = p_id
	e.color = p_color
	e.numero = p_numero
	e.final = p_final
	e.custom_minimum_size = Vector2(0, ALTO)
	e.clip_contents = true
	e.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return e


func _ready() -> void:
	custom_minimum_size.y = ALTO if get_viewport_rect().size.y >= 700.0 else ALTO * 0.75
	set_process(Movimiento.activo())


func _process(delta: float) -> void:
	_t += delta
	if Movimiento.toca_redibujar(self, delta):
		queue_redraw()
	if _t > 6.0:  # no queda gastando después
		set_process(false)


func _draw() -> void:
	var noche := id == "ruido"
	var arriba := Color("#16213E") if noche else Color("#8FC1D9")
	var abajo := Color("#33476B") if noche else Color("#DCEBEF")
	for k in range(8):
		draw_rect(Rect2(0, size.y * float(k) / 8.0, size.x, size.y / 8.0 + 1.0), arriba.lerp(abajo, float(k) / 7.0))
	if BAJO_TIERRA.has(id):
		_corte(size.x, size.y)
	else:
		_calle(size.x, size.y - 14.0, noche)
	if final == "mal":
		_cinta(size.x, size.y)
	_letrero()


func _cinta(w: float, h: float) -> void:
	## La obra quedó detenida: cinta de peligro de lado a lado.
	var a := Vector2(0, h * 0.62)
	var b := Vector2(w, h * 0.5)
	draw_line(a, b, Color("#F2F2EE"), 9.0)
	var n := int(w / 22.0)
	for k in range(n):
		draw_line(a.lerp(b, (float(k) + 0.1) / float(n)), a.lerp(b, (float(k) + 0.6) / float(n)), Tema.ROJO, 9.0)


func _letrero() -> void:
	var r := Rect2(8, size.y - 38.0 if id == "viaducto" else 8.0, 30, 18)
	draw_style_box(Tema.caja(color, 5), r)
	draw_string(Tema.fuente_titulo(), r.position + Vector2(0, 13), numero, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 11, UrbanoBase.tinta_de(color))


func _casas(w: float, suelo: float, alto: float, noche: bool) -> void:
	for k in range(int(w / 30.0) + 1):
		var a := alto * (0.55 + 0.45 * float(Huella.fnv32("%s%d" % [id, k]) % 10) / 10.0)
		var r := Rect2(float(k) * 30.0, suelo - a, 27.0, a)
		draw_rect(r, Color("#24304A") if noche else [Color("#C9B79C"), Color("#B5C4C1"), Color("#D6AE96"), Color("#BFC9D6")][k % 4])
		for v in range(int(a / 11.0)):
			for c in range(2):
				draw_rect(Rect2(r.position + Vector2(5.0 + 11.0 * c, 4.0 + 11.0 * v), Vector2(6, 5)), Color("#FFE39A") if noche and (k + v + c) % 3 != 0 else Color(0.2, 0.28, 0.36, 0.7))


func _persona(p: Vector2, k: int, casco: bool = false) -> void:
	draw_rect(Rect2(p + Vector2(-3, -11), Vector2(6, 11)), Color("#F2994A") if casco else Color(String(ROPA[k % 6])))
	draw_circle(p + Vector2(0, -14), 3.0, Color(String(PIEL[k % 3])))
	if casco:
		draw_rect(Rect2(p + Vector2(-4, -18), Vector2(8, 3)), Color("#F2C94C"))


func _corte(w: float, h: float) -> void:
	var suelo := h * 0.36
	_casas(w, suelo, suelo * 0.62, false)
	for k in range(4):  # capas de tierra
		draw_rect(Rect2(0, suelo + (h - suelo) * float(k) / 4.0, w, (h - suelo) / 4.0 + 1.0), [Color("#7A5B3E"), Color("#6B4E35"), Color("#5C422D"), Color("#4C3726")][k])
	for k in range(34):
		var a := Huella.fnv32("p%s%d" % [id, k])
		draw_circle(Vector2(float(a % 997) / 997.0 * w, suelo + 6.0 + float(a / 997 % 97) / 97.0 * (h - suelo)), 1.0 + float(a % 3) * 0.6, Color(1, 1, 1, 0.13))
	draw_rect(Rect2(0, suelo - 2.0, w, 4.0), Color("#5A6066"))
	var foso := Rect2(w * 0.34, suelo - 2.0, w * 0.4, h - suelo - 8.0)  # la excavación, con sus muros
	draw_rect(foso, Color("#2E2A28"))
	for x in [foso.position.x - 4.0, foso.end.x]:
		draw_rect(Rect2(x, foso.position.y, 4, foso.size.y), Color("#9AA3A8"))
	var tunel := Vector2(foso.position.x - 4.0, foso.end.y - 17.0)  # el túnel que ya llegó, con el color de la línea
	draw_rect(Rect2(0, tunel.y - 17.0, tunel.x, 32.0), Color("#8B949A"))
	draw_rect(Rect2(0, tunel.y - 13.0, tunel.x, 25.0), Color("#23272B"))
	draw_rect(Rect2(0, tunel.y + 9.0, tunel.x, 3.0), color)
	for k in range(int(tunel.x / 24.0)):
		draw_circle(Vector2(12.0 + 24.0 * float(k), tunel.y - 9.0), 1.6, Color("#FFE9A8"))
	var fondo := foso.end.y
	var gx := foso.end.x + 16.0  # grúa
	draw_line(Vector2(gx, suelo), Vector2(gx, 6), Color("#E3B341"), 4.0)
	var punta := Vector2(foso.get_center().x + sin(_t * 0.9) * 14.0, 10)
	draw_line(Vector2(gx + 16.0, 10), Vector2(foso.position.x + 6.0, 10), Color("#E3B341"), 3.0)
	draw_line(punta, punta + Vector2(0, suelo * 0.8), Color("#3A3F44"), 1.2)
	var luz := Rect2(foso.position.x + foso.size.x * 0.21, fondo - 34.0, foso.size.x * 0.69, 33.0)
	if final == "marca":  # ya es parte de la estación: luz y vidrio
		draw_colored_polygon(PackedVector2Array([Vector2(luz.get_center().x - 8.0, foso.position.y + 4.0), Vector2(luz.get_center().x + 8.0, foso.position.y + 4.0), luz.end, Vector2(luz.position.x, luz.end.y)]), Color(1, 0.93, 0.7, 0.28))
	match id:
		"vasijas":
			for k in range(4 if final in ["", "marca"] else 0):
				var p := Vector2(foso.position.x + foso.size.x * (0.3 + 0.17 * float(k)), fondo - 1.0)
				var c := Color(["#C4683F", "#B5573A", "#D08A4E", "#A84E36"][k])
				draw_circle(p + Vector2(0, -7), 6.5, c)
				draw_rect(Rect2(p + Vector2(-3, -17), Vector2(6, 5)), c)
				draw_rect(Rect2(p + Vector2(-5, -18), Vector2(10, 2.5)), c.lightened(0.2))
				draw_line(p + Vector2(-6, -8), p + Vector2(6, -8), Color("#F4E7D0"), 1.5)
			_persona(Vector2(foso.position.x + 12.0, fondo), 1, true)
			_persona(Vector2(foso.end.x - 10.0, fondo), 2, true)
		"muro":
			var ancho := foso.size.x * 0.42
			var x0 := foso.position.x + foso.size.x * 0.38
			for f in range(6 if final != "bien2" else 0):
				for c in range(int(ancho / 12.0) + 1):
					var r := Rect2(x0 + float(c) * 12.0 - (6.0 if f % 2 == 1 else 0.0), fondo - 6.0 * float(f + 1), 11, 5).intersection(Rect2(x0, 0, ancho, h))
					if r.size.x > 1.0 and not (f == 5 and c % 3 == 0):
						draw_rect(r, Color("#B4553B").lerp(Color("#D9A77F"), float((f * 7 + c * 5) % 6) / 9.0))
			_persona(Vector2(foso.position.x + 14.0, fondo), 0, true)
		"napa":
			var nivel := fondo - (3.0 if final.begins_with("bien") else 15.0) + sin(_t * 2.0) * 1.2
			for lado in [foso.position.x, foso.end.x - 3.0]:
				draw_rect(Rect2(lado, foso.position.y + foso.size.y * 0.35, 3, foso.size.y * 0.5), Color("#8CC7E8"))
			_persona(Vector2(foso.position.x + 16.0, fondo - 6.0), 1, true)
			_persona(Vector2(foso.end.x - 22.0, fondo - 6.0), 0, true)
			draw_rect(Rect2(foso.position.x, nivel, foso.size.x, fondo - nivel), Color(0.35, 0.62, 0.8, 0.75))
			for k in range(7 if final != "bien1" else 0):
				draw_circle(Vector2(foso.position.x + foso.size.x * (0.1 + 0.13 * float(k)), fondo - 3.0 - fmod(_t * 6.0 + float(k) * 3.0, 10.0)), 1.4, Color(1, 1, 1, 0.6))
	if final == "marca":
		_vidrio(luz)


func _vidrio(r: Rect2) -> void:
	draw_rect(r, Color(0.75, 0.92, 1.0, 0.16))
	draw_rect(r, Color("#D7EEF5"), false, 1.5)
	draw_line(r.position + Vector2(6, 12), r.position + Vector2(16, 3), Color(1, 1, 1, 0.55), 1.5)


func _reja(x0: float, x1: float, suelo: float) -> void:
	var x := x0
	while x < x1:
		draw_rect(Rect2(x, suelo - 20.0, 20, 18), Color("#F2F2EE"))
		draw_rect(Rect2(x, suelo - 13.0, 20, 5), color)
		x += 22.0


func _calle(w: float, suelo: float, noche: bool) -> void:
	_casas(w, suelo, suelo * 0.62, noche)
	draw_rect(Rect2(0, suelo, w, 14), Color("#4A5058"))
	match id:
		"ruido":
			draw_circle(Vector2(w * 0.9, 16), 8.0, Color("#F4F1DE"))
			_excavadora(Vector2(w * 0.36, suelo))
			if final != "bien0":  # de día las máquinas descansan de noche
				draw_line(Vector2(w * 0.16, suelo), Vector2(w * 0.16, suelo - 52.0), Color("#9AA3A8"), 3.0)
				draw_rect(Rect2(w * 0.16 - 3.0, suelo - 58.0, 14, 9), Color("#FFF7D6"))
				draw_colored_polygon(PackedVector2Array([Vector2(w * 0.16 + 11.0, suelo - 54.0), Vector2(w * 0.26, suelo), Vector2(w * 0.52, suelo)]), Color(1, 0.95, 0.7, 0.24))
			for k in range(3 if final != "bien0" else 0):
				draw_arc(Vector2(w * 0.5, suelo - 28.0), 10.0 + 9.0 * float(k) + fmod(_t * 9.0, 9.0), -0.9, 0.7, 12, Color(1, 1, 1, 0.5 - 0.13 * float(k)), 2.0, true)
			_carteles(w, suelo, 3 if final in ["", "mal", "bien2"] else 0)
		"casa":
			for k in range(8):  # alrededor ya demolieron: cielo abierto y escombros
				draw_rect(Rect2(0, suelo * float(k) / 8.0, w, suelo / 8.0 + 1.0), Color("#8FC1D9").lerp(Color("#DCEBEF"), float(k) * suelo / size.y / 7.0))
			for k in range(16):
				var a := Huella.fnv32("e%d" % k)
				draw_rect(Rect2(w * (0.31 + 0.58 * float(a % 97) / 97.0), suelo - 3.0 - float(a % 4), 5.0 + float(a % 5), 3.0 + float(a % 4)), Color("#A9998A").darkened(0.1 * float(a % 3)))
			var c := Rect2(w * 0.45, suelo - 34.0, 62, 34)
			if final in ["bien0", "bien2"]:
				_excavadora(Vector2(w * 0.55, suelo))
				_reja(4.0, w * 0.3, suelo)
				return
			draw_rect(c, Color("#E9C46A"))
			draw_colored_polygon(PackedVector2Array([c.position + Vector2(-6, 0), c.position + Vector2(31, -18), c.position + Vector2(68, 0)]), Color("#A84E36"))
			draw_rect(Rect2(c.position + Vector2(25, 13), Vector2(12, 21)), Color("#6B4F3A"))
			for x in [8.0, 44.0]:
				draw_rect(Rect2(c.position + Vector2(x, 9), Vector2(11, 10)), Color("#FFE9A8"))
			draw_circle(c.position + Vector2(-14, 14), 11.0, Color("#5C8A5C"))
			draw_line(c.position + Vector2(-14, 22), c.position + Vector2(-14, 34), Color("#6B4F3A"), 3.0)
			for q in [Vector2(-18, 11), Vector2(-10, 16), Vector2(-14, 7)]:
				draw_circle(c.position + q, 1.8, Color("#F2E05C"))
			_reja(4.0, w * 0.32, suelo)
			_excavadora(Vector2(w * 0.8, suelo))
			_persona(c.position + Vector2(74, 34), 0)
		"arboles":
			for k in range(6):
				var p := Vector2(w * (0.22 + 0.13 * float(k)), suelo)
				if final == "bien2" or (final == "bien0" and k % 2 == 0):  # tocones y árboles nuevos de un metro
					draw_rect(Rect2(p + Vector2(-5, -5), Vector2(10, 5)), Color("#8D6B4C"))
					draw_line(p + Vector2(14, 0), p + Vector2(14, -11), Color("#6B4F3A"), 1.5)
					draw_circle(p + Vector2(14, -12), 3.5, Color("#6BA04F"))
					continue
				draw_rect(Rect2(p + Vector2(-3, -28), Vector2(6, 28)), Color("#6B4F3A"))
				for q in [Vector2(0, -44), Vector2(-9, -36), Vector2(9, -36)]:
					draw_circle(p + q + Vector2(sin(_t * 1.5 + float(k)) * 0.8, 0), 12.0, Color("#4F8A58") if k % 2 == 0 else Color("#5E9C5B"))
				draw_rect(Rect2(p + Vector2(-4, -17), Vector2(8, 4)), Color("#F2F2EE"))
			_excavadora(Vector2(w * 0.08, suelo))
		"comercio":
			for k in range(3):
				var r := Rect2(w * (0.2 + 0.26 * float(k)), suelo - 40.0, w * 0.22, 40)
				draw_rect(r, Color("#EFE6D2"))
				for t in range(int(r.size.x / 9.0)):
					draw_rect(Rect2(r.position.x + 9.0 * float(t), r.position.y, 9, 9), [Color("#C2553D"), Color("#2E8B5E"), Color("#3C78A8")][k] if t % 2 == 0 else Color.WHITE)
				draw_rect(Rect2(r.position + Vector2(6, 13), Vector2(r.size.x - 12.0, 16)), Color("#FFE9A8"))
			_reja(w * 0.16, w * (0.94 if final in ["", "bien2"] else 0.5), suelo + 6.0)
			_persona(Vector2(w * 0.95, suelo + 6.0), 2)
		"viaducto":
			var y := suelo - 46.0
			for x in [w * 0.18, w * 0.46]:
				draw_rect(Rect2(x, y + 8.0, 12, suelo - y - 8.0), Color("#7C878E"))
				draw_rect(Rect2(x - 9.0, y + 6.0, 30, 6), Color("#5A6066"))
			draw_rect(Rect2(0, y - 4.0, w * 0.56, 11), Color("#6E7A82"))
			draw_rect(Rect2(0, y - 4.0, w * 0.56, 4), color)
			for k in range(3):
				draw_line(Vector2(w * 0.56, y - 2.0 + 4.0 * float(k)), Vector2(w * 0.56 + 9.0, y - 2.0 + 4.0 * float(k)), Color("#8D5A3B"), 1.5)
			if final == "marca":  # la plaza de abajo
				draw_rect(Rect2(w * 0.22, suelo + 1.0, w * 0.24, 9), Color("#4F9A6B"))
				draw_rect(Rect2(w * 0.22, suelo + 1.0, w * 0.24, 9), Color.WHITE, false, 1.2)
				for k in range(4):
					_persona(Vector2(w * (0.25 + 0.06 * float(k)), suelo + 9.0), k)
			else:
				_carteles(w, suelo, 4 if final != "bien0" else 0)
		"matriz":
			_excavadora(Vector2(w * 0.3, suelo))
			if not final.begins_with("bien"):
				var bx := w * 0.3 + 74.0
				for q in [-1.0, -0.45, 0.45, 1.0]:  # chorros en arco desde la cañería
					var arco := PackedVector2Array()
					for k in range(13):
						var f := float(k) / 12.0
						arco.append(Vector2(bx + float(q) * 38.0 * f, suelo - (70.0 - 18.0 * absf(float(q))) * 4.0 * f * (1.0 - f) * (0.92 + 0.08 * sin(_t * 9.0 + float(q)))))
					draw_polyline(arco, Color("#BFE3F2"), 3.5, true)
					draw_polyline(arco, Color(1, 1, 1, 0.7), 1.2, true)
				draw_rect(Rect2(bx - 52.0, suelo + 1.0, 104, 8), Color("#8CC7E8"))
			_persona(Vector2(w * 0.8, suelo + 4.0), 1)
			_persona(Vector2(w * 0.88, suelo + 6.0), 3)
		"desvio":
			for k in range(6):
				var p := Vector2(w * (0.12 + 0.15 * float(k)) + (sin(_t * 2.0 + float(k)) * 1.0), suelo + 9.0)
				var c: Color = Color("#F2F2EE") if k == 3 else [Color("#3C78A8"), Color("#D9534F"), Color("#E3B341"), Color("#5C8A5C")][k % 4]
				draw_rect(Rect2(p + Vector2(-19, -13), Vector2(38, 10)), c)
				draw_rect(Rect2(p + Vector2(-11, -21), Vector2(23, 9)), c.darkened(0.12))
				draw_rect(Rect2(p + Vector2(-8, -19), Vector2(17, 6)), Color("#BFE0EA"))
				if k == 3:  # la ambulancia
					draw_rect(Rect2(p + Vector2(-19, -9), Vector2(38, 2)), Tema.ROJO)
					draw_rect(Rect2(p + Vector2(-3, -24), Vector2(7, 3)), Tema.ROJO if int(_t * 4.0) % 2 == 0 else Color("#3C78A8"))
				for q in [-11.0, 11.0]:
					draw_circle(p + Vector2(float(q), -2), 3.5, Color("#22282E"))
			_reja(w * 0.3, w * 0.62, suelo - 8.0)
			if final == "bien0":
				_persona(Vector2(w * 0.9, suelo + 6.0), 1, true)
		"colegio":
			var r := Rect2(w * 0.5, suelo - 46.0, w * 0.4, 46)
			draw_rect(r, Color("#F0D9A8"))
			draw_rect(Rect2(r.position + Vector2(-4, -6), Vector2(r.size.x + 8.0, 7)), Color("#A84E36"))
			for k in range(int(r.size.x / 22.0)):
				for f in range(2):
					draw_rect(Rect2(r.position + Vector2(6.0 + 22.0 * float(k), 7.0 + 19.0 * float(f)), Vector2(14, 11)), Color("#BFE0EA"))
			var asta := clampf(r.position.y - 3.0, 12.0, 26.0)  # en un recuadro bajo, la bandera también cabe
			draw_line(r.position + Vector2(r.size.x * 0.5, -6), r.position + Vector2(r.size.x * 0.5, -asta), Color("#5A6066"), 2.0)
			draw_rect(Rect2(r.position + Vector2(r.size.x * 0.5, -asta), Vector2(16, 5)), Color.WHITE)
			draw_rect(Rect2(r.position + Vector2(r.size.x * 0.5, 5.0 - asta), Vector2(16, 5)), Tema.ROJO)
			draw_rect(Rect2(r.position + Vector2(r.size.x * 0.5, -asta), Vector2(5, 5)), Color("#2B5F8C"))
			_excavadora(Vector2(w * 0.24, suelo))
			for k in range(9 if not final.begins_with("bien") else 0):  # polvo
				draw_circle(Vector2(w * (0.36 + 0.03 * float(k)), suelo - 8.0 - fmod(_t * 7.0 + float(k) * 5.0, 26.0)), 5.0 + float(k % 3), Color(0.72, 0.62, 0.48, 0.35))
			for k in range(5):
				_persona(Vector2(w * (0.55 + 0.07 * float(k)), suelo + 6.0), k)
		"mural":
			var r := Rect2(w * 0.12, suelo - 34.0, w * 0.8, 34)
			var partido := final == "bien2"
			for k in range(8):
				var pn := Rect2(r.position.x + r.size.x * float(k) / 8.0, r.position.y + (float(k % 3) * 5.0 if partido else 0.0), r.size.x / 8.0 - (4.0 if partido else 0.0), 34)
				draw_rect(pn, [Color("#F2994A"), Color("#E3B341"), Color("#5FA8A0"), Color("#C4706A")][k % 4])
				draw_circle(pn.position + Vector2(pn.size.x * 0.5, 13), 6.0, Color(String(PIEL[k % 3])))
				draw_rect(Rect2(pn.position + Vector2(pn.size.x * 0.5 - 7.0, 19), Vector2(14, 9)), Color(String(ROPA[(k + 2) % 6])))
			if not partido:
				draw_rect(Rect2(r.position + Vector2(0, 28), Vector2(r.size.x, 6)), color)
			if final == "marca":
				_vidrio(r)
			for k in range(3):
				_persona(Vector2(w * (0.3 + 0.22 * float(k)), suelo + 10.0), k + 1)
		"cables":
			for x in [w * 0.16, w * 0.52, w * 0.88]:
				draw_line(Vector2(x, suelo), Vector2(x, 14), Color("#7A5B3E"), 4.0)
				draw_line(Vector2(x - 9.0, 20), Vector2(x + 9.0, 20), Color("#7A5B3E"), 3.0)
			for k in range(4 if final.begins_with("bien") else 13):
				for q in range(2):
					var a := Vector2(w * (0.16 + 0.36 * float(q)), 18.0 + float(k % 6) * 2.0)
					var b := a + Vector2(w * 0.36, 0)
					var cuelga := 8.0 + float(Huella.fnv32("c%d%d" % [k, q]) % 26)
					var hilo := PackedVector2Array()
					for t in range(11):
						var f := float(t) / 10.0
						hilo.append(a.lerp(b, f) + Vector2(0, cuelga * 4.0 * f * (1.0 - f)))
					if final != "bien0":
						draw_polyline(hilo, Color("#22282E"), 1.4, true)
			_excavadora(Vector2(w * 0.32, suelo))
		"feria":
			for k in range(5):
				var p := Vector2(w * (0.16 + 0.17 * float(k)), suelo + 4.0)
				for x in [-15.0, 15.0]:
					draw_line(p + Vector2(x, 0), p + Vector2(x, -26), Color("#6B4F3A"), 2.0)
				var c: Color = [Color("#D9534F"), Color("#E3B341"), Color("#2E8B5E"), Color("#3C78A8"), Color("#D9534F")][k]
				draw_colored_polygon(PackedVector2Array([p + Vector2(-20, -24), p + Vector2(-13, -34), p + Vector2(13, -34), p + Vector2(20, -24)]), c)
				draw_rect(Rect2(p + Vector2(-16, -12), Vector2(32, 6)), Color("#A9805B"))
				for q in range(5):
					draw_circle(p + Vector2(-12.0 + 6.0 * float(q), -13), 3.0, [Color("#D9432F"), Color("#F2994A"), Color("#6BA04F")][(q + k) % 3])
			for k in range(6):
				_persona(Vector2(w * (0.1 + 0.16 * float(k)), suelo + 10.0), k)


func _excavadora(p: Vector2) -> void:
	draw_rect(Rect2(p + Vector2(-20, -8), Vector2(40, 8)), Color("#2A2F34"))
	draw_rect(Rect2(p + Vector2(-16, -26), Vector2(28, 18)), Color("#F2B632"))
	draw_rect(Rect2(p + Vector2(-4, -36), Vector2(16, 14)), Color("#F2B632"))
	draw_rect(Rect2(p + Vector2(-1, -33), Vector2(10, 9)), Color("#BFE0EA"))
	var codo := p + Vector2(30, -44 + sin(_t * 1.3) * 2.0)
	draw_polyline(PackedVector2Array([p + Vector2(10, -22), codo, p + Vector2(42, -18)]), Color("#D99B1E"), 5.0, true)
	draw_colored_polygon(PackedVector2Array([p + Vector2(36, -18), p + Vector2(49, -18), p + Vector2(46, -8), p + Vector2(37, -10)]), Color("#5A6066"))


func _carteles(w: float, suelo: float, n: int) -> void:
	for k in range(n):
		var p := Vector2(w - 24.0 - 27.0 * float(k), suelo + 4.0)
		_persona(p, k)
		draw_line(p + Vector2(4, -8), p + Vector2(4, -30), Color("#6B4F3A"), 2.0)
		draw_rect(Rect2(p + Vector2(-7, -42), Vector2(22, 14)), Color("#FAF7ED"))
		draw_line(p + Vector2(-3, -37), p + Vector2(11, -37), Tema.ROJO, 2.0)
		draw_line(p + Vector2(-3, -32), p + Vector2(7, -32), Color("#4A5058"), 2.0)
