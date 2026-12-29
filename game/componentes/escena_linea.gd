class_name EscenaLinea
extends Control
## Tu línea en corte, viva (dueño, 28-dic-2026: «que sea estilo cartas y que no se vea como un formulario»): la ciudad arriba, un andén por
## estación con la gente que espera, y los vehículos pasando tan seguido como decidiste. El Metro va bajo tierra; tranvía, buses y tren, por
## la calle. Se toca una estación para mirarla. Cambia al probar una carta, antes de aplicarla. Solo presentación: recibe todo en `poner`.

signal tocada(i: int)

const ALTO := 268.0
const ALTO_BAJA := 216.0  # en teléfonos bajos: menos cielo, para que quepan las cartas
const CABEN := 7  # hasta estas estaciones se ven juntas en un teléfono; con más, cada una mide ANCHO_LARGA y la línea se desliza
const ANCHO_LARGA := 66.0
const ROPA := ["#D9534F", "#3C78A8", "#E3B341", "#5C8A5C", "#7A4E57", "#D9D4C5"]
const PIEL := ["#8D5A3B", "#C68E64", "#E8B98F"]
const MUROS := ["#C9B79C", "#B5C4C1", "#D6AE96", "#BFC9D6"]
const GENTE_TOPE := 14
const VELOCIDAD := 46.0  # puntos de pantalla por segundo

var color := Color.WHITE
var vehiculo := "tren"
var subterranea := true
var estaciones: Array = []  # [{n, oc, clave, abierta}]
var elegida := 0
var noche := false
var separa := 0.5  # distancia entre vehículos: 0 lo más seguido, 1 lo más espaciado (separacion())
static var _cajas := {}  # estilos de los coches, para no crearlos en cada cuadro
var _t := 0.0
var _vivo: Control


static func crear(p_vehiculo: String, p_subterranea: bool, p_color: Color) -> EscenaLinea:
	var e := EscenaLinea.new()
	e.name = "EscenaLinea"
	e.vehiculo = p_vehiculo
	e.subterranea = p_subterranea
	e.color = p_color
	e.custom_minimum_size = Vector2(0, ALTO_BAJA if Tema.pantalla_baja() else ALTO)
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e.clip_contents = true
	e._vivo = Control.new()  # lo que se mueve va aparte: la ciudad se dibuja una sola vez
	e._vivo.set_anchors_preset(Control.PRESET_FULL_RECT)
	e._vivo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	e._vivo.draw.connect(e._dibujar_vivo)
	e.add_child(e._vivo)
	e.resized.connect(e._ubicar)
	return e


func en_franja() -> ScrollContainer:
	## La escena dentro de una franja que se desliza de lado cuando la línea es larga.
	var f := ScrollContainer.new()
	f.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	f.follow_focus = true  # con teclado, la franja sigue a la estación
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f.add_child(self)
	return f


func poner(p_estaciones: Array, p_separa: float, p_noche: bool) -> void:
	## Lo que se ve: estaciones con su carga, qué tan seguido pasa (0 a 1) y si es de noche.
	estaciones = p_estaciones
	custom_minimum_size.x = ANCHO_LARGA * float(estaciones.size()) if estaciones.size() > CABEN else 0.0
	separa = p_separa
	noche = p_noche
	_botones()
	queue_redraw()
	_vivo.queue_redraw()


static func separacion(minutos: float, p_vehiculo: String) -> float:
	## Minutos entre vehículos llevados a 0..1, con la misma escala para todas las líneas: un tren cada 10 min se ve más espaciado que uno cada 3.
	return clampf(log(minutos / (0.75 if p_vehiculo == "bus" else 2.5)) / log(24.0), 0.0, 1.0)


func elegir(i: int) -> void:
	elegida = i
	queue_redraw()


func _ready() -> void:
	set_process(Movimiento.activo())


func _process(delta: float) -> void:
	_t += delta
	if Movimiento.toca_redibujar(self, delta):
		_vivo.queue_redraw()


func _botones() -> void:
	## Una zona táctil por estación, con su nombre para el teclado y el lector de pantalla.
	for i in range(estaciones.size()):
		var b: Button = get_node_or_null("Estacion%d" % i)
		if b == null:
			b = Button.new()
			b.name = "Estacion%d" % i
			b.flat = true
			b.mouse_filter = Control.MOUSE_FILTER_PASS  # deslizar el dedo sobre una estación mueve la franja
			for x in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(x, StyleBoxEmpty.new())
			b.add_theme_stylebox_override("focus", Tema.foco())
			b.pressed.connect(func() -> void: tocada.emit(i))
			add_child(b)
		b.accessibility_name = String(estaciones[i]["n"])
	_ubicar()


func _ubicar() -> void:
	for i in range(estaciones.size()):
		var b: Button = get_node_or_null("Estacion%d" % i)
		if b != null:
			b.position = Vector2(_paso() * float(i), _suelo() - 20.0)
			b.size = Vector2(_paso(), size.y - _suelo() + 20.0)
	queue_redraw()


func _paso() -> float:
	return size.x / float(maxi(1, estaciones.size()))


func _x(i: int) -> float:
	return _paso() * (float(i) + 0.5)


func _suelo() -> float:
	## Altura de la calle.
	return size.y - (184.0 if subterranea else 122.0)


func _anden() -> float:
	return _suelo() + 76.0 if subterranea else _suelo()


# ---------------------------------------------------------------- lo quieto
func _draw() -> void:
	if estaciones.is_empty():
		return
	_cielo()
	_ciudad()
	if subterranea:
		_bajo_tierra()
	else:
		_calle()
	for i in range(estaciones.size()):
		_estacion(i)
	_nombres()


func _cielo() -> void:
	var s := _suelo()
	var alto := Tema.OCEANO if noche else Color("#7FB4D0")
	var bajo := Tema.PANEL if noche else Color("#E4EFF0")
	for k in range(10):
		draw_rect(Rect2(0, s * float(k) / 10.0, size.x, s / 10.0 + 1.0), alto.lerp(bajo, float(k) / 9.0))
	if noche:
		for k in range(26):
			var a := Huella.fnv32("astro%d" % k)
			draw_circle(Vector2(float(a % 997) / 997.0 * size.x, float((a / 997) % 97) / 97.0 * s * 0.55), 0.8 + 0.3 * float(k % 3), Tema.CREMA)
		draw_circle(Vector2(size.x - 34.0, 26), 11.0, Tema.CREMA)
		draw_circle(Vector2(size.x - 29.0, 23), 9.5, alto)
	else:
		draw_circle(Vector2(size.x - 34.0, 28), 12.0, Tema.ORO)
	var cordillera := PackedVector2Array([Vector2(0, s)])
	var nieve := Color("#93A9BC") if not noche else Tema.PANEL.lerp(Tema.CREMA, 0.2)
	for k in range(9):
		cordillera.append(Vector2(size.x * float(k) / 8.0, s - 34.0 - float(Huella.fnv32("cerro%d" % k) % 26)))
	cordillera.append(Vector2(size.x, s))
	draw_colored_polygon(cordillera, nieve)


func _ciudad() -> void:
	var s := _suelo()
	var x := -6.0
	var k := 0
	while x < size.x:
		var a := Huella.fnv32("casa%d" % k)
		var ancho := 22.0 + float(a % 12)
		var alto := 14.0 + float((a / 12) % (34 if subterranea else 58))
		var muro := Color(String(MUROS[k % 4]))
		draw_rect(Rect2(x, s - alto, ancho - 2.0, alto), muro if not noche else muro.lerp(Tema.OCEANO, 0.68))
		for f in range(int((alto - 4.0) / 9.0)):
			for c in range(int((ancho - 6.0) / 8.0)):
				var luz := Huella.fnv32("luz%d_%d_%d" % [k, f, c]) % 10 < 5
				draw_rect(Rect2(x + 4.0 + 8.0 * float(c), s - alto + 4.0 + 9.0 * float(f), 4, 5), (Tema.ORO if luz else Tema.OCEANO) if noche else Color("#5E7A90"))
		x += ancho
		k += 1


func _bajo_tierra() -> void:
	var s := _suelo()
	draw_rect(Rect2(0, s, size.x, 8), Color("#4A5058"))
	draw_rect(Rect2(0, s + 8.0, size.x, size.y - s - 8.0), Color("#6B4F3A"))
	for k in range(70):  # piedras y vetas
		var a := Huella.fnv32("tierra%d" % k)
		draw_circle(Vector2(float(a % 1009) / 1009.0 * size.x, s + 14.0 + float((a / 1009) % 101) / 101.0 * (size.y - s - 20.0)), 1.5 + float(k % 3), Color("#7E6048"))
	draw_rect(Rect2(0, _anden() - 6.0, size.x, 62), Color("#2A3138"))  # el túnel, con sus dos vías
	for y in [_anden() + 26.0, _anden() + 52.0]:
		draw_rect(Rect2(0, y, size.x, 2), Color("#8C949B"))


func _calle() -> void:
	var s := _suelo()
	draw_rect(Rect2(0, s, size.x, 60), Color("#4A5058") if vehiculo != "tren" else Color("#8B7F6C"))
	draw_rect(Rect2(0, s, size.x, 5), Color("#B9B4A8"))
	draw_rect(Rect2(0, s + 60.0, size.x, size.y - s - 60.0), Tema.FONDO_CLARO if not noche else Tema.PANEL)
	for y in [s + 28.0, s + 55.0]:
		if vehiculo == "bus":
			for k in range(int(size.x / 22.0) + 1):
				draw_rect(Rect2(22.0 * float(k), y + 1.0, 12, 1.5), Color("#E3B341"))
		else:
			draw_rect(Rect2(0, y, size.x, 2), Color("#C9CED2"))


func _estacion(i: int) -> void:
	var x := _x(i)
	var ancho := minf(_paso() - 8.0, 92.0)
	var a := _anden()
	var abierta := bool(estaciones[i]["abierta"])
	if subterranea:
		var sala := Rect2(x - ancho * 0.5, a - 44.0, ancho, 44)
		draw_rect(sala, Color("#EFE8D8") if abierta else Color("#4F4238"))
		if abierta:
			for k in range(1, int(ancho / 9.0)):
				draw_line(Vector2(sala.position.x + 9.0 * float(k), sala.position.y), Vector2(sala.position.x + 9.0 * float(k), a), Color(0, 0, 0, 0.05), 1.0)
			draw_rect(Rect2(sala.position, Vector2(ancho, 5)), color)
			draw_rect(Rect2(x - 8.0, sala.position.y + 9.0, 16, 3), Color("#FFF4CF"))
		var e := Vector2(sala.position.x + 9.0, _suelo())  # la escalera a la calle y su entrada
		draw_colored_polygon(PackedVector2Array([e + Vector2(-5, 2), e + Vector2(7, 2), Vector2(sala.position.x + 14.0, sala.position.y + 1.0), Vector2(sala.position.x + 2.0, sala.position.y + 1.0)]), Color("#2A3138"))
		for k in range(4):
			draw_line(e + Vector2(-4, 9.0 + 7.0 * float(k)), e + Vector2(7, 9.0 + 7.0 * float(k)), Color("#8C949B"), 1.5)
		draw_rect(Rect2(e + Vector2(-7, -15), Vector2(3, 17)), Color("#4A5058"))
		draw_circle(e + Vector2(-5.5, -17), 6.0, color if abierta else Color("#8C949B"))
		draw_circle(e + Vector2(-5.5, -17), 2.6, Color.WHITE)
	elif abierta:
		var techo := Rect2(x - ancho * 0.42, a - 46.0, ancho * 0.84, 6)
		draw_rect(Rect2(techo.position + Vector2(4, 6), Vector2(techo.size.x - 8.0, 40)), Color(0.86, 0.94, 0.97, 0.7) if not noche else Color(1.0, 0.92, 0.72, 0.6))
		for px in [techo.position.x + 2.0, techo.end.x - 5.0]:
			draw_rect(Rect2(px, techo.position.y, 3, 46), Color("#4A5058"))
		draw_rect(techo, color)
	draw_rect(Rect2(x - ancho * 0.5, a, ancho, 5), Color("#E3B341") if abierta else Color("#8C949B"))
	if not abierta:  # todavía en obras
		for k in range(2):
			var c := Vector2(x - 8.0 + 16.0 * float(k), a)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-6, 0), c + Vector2(6, 0), c + Vector2(0, -15)]), Color("#E8705A"))
			draw_rect(Rect2(c + Vector2(-3, -8), Vector2(6, 3)), Color.WHITE)
	if i == elegida:
		var r := Rect2(x - ancho * 0.5 - 2.0, a - (46.0 if subterranea else 52.0), ancho + 4.0, 52.0 if subterranea else 58.0)
		draw_rect(r, Tema.ORO, false, 3.0)


func _nombres() -> void:
	## Bajo cada estación, su nombre en una a tres líneas y una barra corta con lo llena que va.
	var y := (_anden() + 62.0) if subterranea else (_suelo() + 68.0)
	var clara := subterranea or noche
	for i in range(estaciones.size()):
		var e: Dictionary = estaciones[i]
		var x := _x(i)
		var ancho := _paso() - 5.0
		if bool(e["abierta"]):
			var largo := minf(ancho - 8.0, 52.0)
			draw_style_box(Tema.caja(Color("#D9D2C2"), 3), Rect2(x - largo * 0.5, y, largo, 6))
			draw_style_box(Tema.caja(PanelLinea.color(String(e["clave"])), 3), Rect2(x - largo * 0.5, y, maxf(5.0, largo * minf(1.0, float(e["oc"]) / 1.3)), 6))
		var f := Tema.fuente_texto(700 if i == elegida else 600)
		var tam := Tema.tam_corta(10, 1.1)
		var renglones := partir(String(e["n"]), f, tam, ancho, 2 if size.y < ALTO else 3)
		var tono := (Tema.ORO if i == elegida else Tema.CREMA) if clara else Tema.TINTA
		if not bool(e["abierta"]):  # la que está en obras lleva sus conos y el nombre apagado
			tono = tono.lerp(Color("#6B4F3A") if clara else Tema.FONDO_CLARO, 0.35)
		for k in range(renglones.size()):
			draw_string(f, Vector2(x - ancho * 0.5, y + 18.0 + 1.15 * float(tam) * float(k)), renglones[k], HORIZONTAL_ALIGNMENT_CENTER, ancho, tam, tono)


static func partir(texto: String, f: Font, tam: int, ancho: float, tope: int = 3) -> PackedStringArray:
	## El texto en hasta `tope` renglones que caben en `ancho`; la palabra que no cabe, y el último renglón si sobra texto, terminan en «…».
	var res := PackedStringArray()
	var mide := func(t: String) -> float: return f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	for p in texto.split(" ", false):
		var junto := p if res.is_empty() else res[-1] + " " + p
		if not res.is_empty() and mide.call(junto) <= ancho:
			res[-1] = junto
		else:
			res.append(p)
	var sobra := res.size() > tope
	res.resize(mini(res.size(), tope))
	for k in range(res.size()):
		var falta: bool = sobra and k == tope - 1
		if mide.call(res[k]) <= ancho and not falta:
			continue
		var t := res[k]
		while t.length() > 1 and mide.call(t + "…") > ancho:
			t = t.left(-1)
		res[k] = t.strip_edges() + "…"
	return res


# ---------------------------------------------------------------- lo que se mueve
func _dibujar_vivo() -> void:
	if estaciones.is_empty():
		return
	for i in range(estaciones.size()):
		if bool(estaciones[i]["abierta"]):
			_gente(i)
	var fin := size.x
	for i in range(estaciones.size()):
		if not bool(estaciones[i]["abierta"]):  # los vehículos llegan hasta la última estación abierta
			fin = _paso() * float(i)
			break
	var cada := lerpf(56.0, 300.0, separa) if vehiculo == "bus" else lerpf(88.0, 420.0, separa)
	var base := _anden() + (5.0 if subterranea else 7.0)
	for via in [0, 1]:
		var n := int(ceil((fin + 120.0) / cada)) + 1
		for k in range(n):
			var largo := cada * float(n)
			var x := fposmod(float(k) * cada + _t * VELOCIDAD + float(via) * cada * 0.45, largo) - 90.0
			_vehiculo(x if via == 0 else fin - x, base + 26.0 * float(via), via == 0, fin)


static func cuanta_gente(oc: float) -> int:
	return clampi(roundi(oc * 11.0), 1, GENTE_TOPE)


func _gente(i: int) -> void:
	## Cuanto más llena, más gente en el andén: con la estación repleta ocupan dos filas. De noche va mucha menos.
	var oc := float(estaciones[i]["oc"]) * (0.35 if noche else 1.0)
	var n := cuanta_gente(oc)
	var ancho := minf(_paso() - 8.0, 92.0) - 14.0
	for k in range(n):
		var a := Huella.fnv32("%s:%d" % [estaciones[i]["n"], k])
		var fila := 1 if k < 7 else 0
		var en_fila := mini(n, 7) if fila == 1 else n - 7
		var lugar := float(k % 7) + 0.5
		var x := _x(i) - ancho * 0.5 + ancho * lugar / float(maxi(en_fila, 3)) + float(a % 5) - 2.0
		if en_fila < 3:
			x = _x(i) - 8.0 + 16.0 * float(k % 7)
		var salto := absf(sin(_t * 1.7 + float(a % 13))) * 1.2 if Movimiento.activo() else 0.0
		persona(_vivo, Vector2(x, _anden() - 6.0 * float(1 - fila) - salto), a, 1.0 if fila == 1 else 0.9)


static func persona(c: CanvasItem, p: Vector2, a: int, escala: float = 1.0) -> void:
	## Una persona chica parada en `p`; `a` elige su ropa y su piel.
	c.draw_rect(Rect2(p + Vector2(-3.4, -13) * escala, Vector2(6.8, 13) * escala), Color(String(ROPA[a % 6])))
	c.draw_circle(p + Vector2(0, -16.5) * escala, 3.5 * escala, Color(String(PIEL[(a / 7) % 3])))
	if escala > 1.5:  # de cerca se le ve la cara
		c.draw_arc(p + Vector2(0, -17.0) * escala, 3.2 * escala, PI, TAU, 12, [Color("#2A1D16"), Color("#6B4F3A"), Color("#566171")][(a / 3) % 3], 1.8 * escala)
		for x in [-1.3, 1.3]:
			c.draw_circle(p + Vector2(float(x), -16.0) * escala, 0.55 * escala, Tema.TINTA)
		c.draw_arc(p + Vector2(0, -15.4) * escala, 1.3 * escala, 0.4, PI - 0.4, 8, Tema.TINTA, 0.5 * escala)


func _vehiculo(x: float, y: float, derecha: bool, fin: float) -> void:
	## Tren de tres coches, tranvía de dos o un bus, con la gente en las ventanas. Fuera de la parte abierta no se dibuja.
	var coches: int = {"tren": 3, "tranvia": 2, "bus": 1}[vehiculo]
	var largo: float = {"tren": 25.0, "tranvia": 27.0, "bus": 40.0}[vehiculo]
	var lleno := 0.0
	for e in estaciones:
		lleno = maxf(lleno, float(e["oc"]) * (0.35 if noche else 1.0))
	for k in range(coches):
		var cx := x + (largo + 1.5) * float(k)
		if cx + largo > fin or cx + largo < 0.0:
			continue
		coche(_vivo, Rect2(cx, y, largo, 19), color, lleno, (k == coches - 1 and derecha) or (k == 0 and not derecha), derecha, vehiculo == "bus")


static func coche(c: CanvasItem, r: Rect2, tono: Color, lleno: float, punta: bool, derecha: bool, ruedas: bool) -> void:
	## Un coche con ventanas, puertas, franja del color de la línea y frente con faro si es la punta.
	var u := r.size.y / 19.0
	var radio := roundi(4.0 * u)
	if not _cajas.has(radio):
		_cajas[radio] = Tema.caja(Color("#F2F2EE"), radio)
	c.draw_style_box(_cajas[radio], r)
	c.draw_rect(Rect2(r.position + Vector2(0, 12.5 * u), Vector2(r.size.x, 3.5 * u)), tono)
	var ventanas := maxi(2, int(r.size.x / (8.0 * u)))
	var ancho := r.size.x / float(ventanas)
	for v in range(ventanas):
		var q := Rect2(r.position + Vector2(ancho * float(v) + 1.4 * u, 3.0 * u), Vector2(ancho - 2.8 * u, 7.0 * u))
		c.draw_rect(q, Color("#33506A"))
		if float(v) + 0.5 < lleno * float(ventanas):  # se asoman tantas cabezas como llena va
			c.draw_circle(Vector2(q.get_center().x, q.end.y - 1.6 * u), 2.1 * u, Color(String(PIEL[(v + int(r.size.x)) % 3])))
	if ruedas:
		for x in [0.2, 0.8]:
			c.draw_circle(r.position + Vector2(r.size.x * float(x), r.size.y), 3.0 * u, Color("#2A3138"))
	else:
		c.draw_rect(Rect2(r.position + Vector2(3.0 * u, r.size.y - 1.0 * u), Vector2(r.size.x - 6.0 * u, 2.0 * u)), Color("#2A3138"))
	if punta:
		var fx := r.end.x - 4.0 * u if derecha else r.position.x + 1.0 * u
		c.draw_rect(Rect2(fx, r.position.y + 2.5 * u, 3.0 * u, 7.5 * u), Color("#1B2A38"))
		c.draw_circle(Vector2(r.end.x - 1.8 * u if derecha else r.position.x + 1.8 * u, r.position.y + 14.0 * u), 1.6 * u, Tema.ORO)
