class_name CarreraVotos
extends Control
## Votos dibujados del modo «Carrera desde cero»: barra con la marca de lo que se necesita, o los escaños en juego con los de tu lista
## encendidos y el tuyo con estrella. Sirve para la proyección de campaña y para el resultado: se llena desde lo que se vio la última
## vez. Solo presentación: las cifras son las que entrega la simulación.

var valor := 0.0  # porcentaje, o escaños de tu lista
var tope := 100.0  # fin de la barra, o escaños en juego
var marca := -1.0
var color := Tema.ORO
var escanos := false
var puesto := 0  # tu lugar en la lista (escaños)
var _vista := 0.0


static func barra(p_valor: float, p_tope: float, p_marca: float, p_color: Color) -> CarreraVotos:
	var c := CarreraVotos.new()
	c.valor = p_valor
	c.tope = maxf(p_tope, 1.0)
	c.marca = p_marca
	c.color = p_color
	c._vista = p_valor
	c.custom_minimum_size = Vector2(0, 18)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func sillas(de_lista: int, total: int, p_puesto: int) -> CarreraVotos:
	var c := barra(float(de_lista), float(total), -1.0, Tema.ORO)
	c.escanos = true
	c.puesto = p_puesto
	c.custom_minimum_size = Vector2(0, 26 if total <= 12 else 46)
	return c


func llenar(desde: float, dur: float = 0.7) -> void:
	create_tween().tween_method(pintar, desde, valor, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func pintar(x: float) -> void:
	_vista = x
	queue_redraw()


func _draw() -> void:
	if escanos:
		_sillas()
		return
	var h := 10.0
	var y := (size.y - h) * 0.5
	_tramo(size.x, y, h, Color(Tema.OCEANO, 0.8))
	_tramo(size.x * clampf(_vista / tope, 0.0, 1.0), y, h, color)
	if marca >= 0.0:
		var x := size.x * clampf(marca / tope, 0.0, 1.0)
		draw_line(Vector2(x, 0.0), Vector2(x, size.y), Tema.CREMA, 2.0)
		draw_colored_polygon(PackedVector2Array([Vector2(x - 4.0, 0.0), Vector2(x + 4.0, 0.0), Vector2(x, 5.0)]), Tema.CREMA)


func _tramo(w: float, y: float, h: float, c: Color) -> void:
	if w <= 0.5:
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(int(h * 0.5))
	draw_style_box(sb, Rect2(0.0, y, maxf(w, h), h))


func _sillas() -> void:
	var total := int(tope)
	var por_fila := total if total <= 12 else ceili(float(total) / 2.0)
	var paso := minf(28.0, size.x / float(maxi(por_fila, 1)))
	var r := minf(9.0, paso * 0.4)
	for i in range(total):
		var c := Vector2(paso * (float(i % por_fila) + 0.5), 13.0 + 22.0 * float(i / por_fila))
		var luz := clampf(_vista - float(i), 0.0, 1.0)
		draw_circle(c, r, Tema.OCEANO.lerp(Tema.PANEL, 0.35), true, -1.0, true)
		draw_arc(c, r, 0.0, TAU, 20, Color(Tema.TEXTO_SUAVE, 0.6), 1.2, true)
		if luz > 0.0:
			draw_circle(c, r * luz, Tema.ORO, true, -1.0, true)
			if i == puesto - 1 and luz >= 1.0:
				draw_texture_rect(CarreraIcono.textura("reputacion", Tema.TINTA, 13.0), Rect2(c - Vector2(6.5, 6.5), Vector2(13, 13)), false)


# ------------------------------------------------------------------ bloques
static func fila(v: CarreraVida, clave: String, rostro: Control, nombre: String, x: float, p_tope: float, p_marca: float, col: Color) -> Control:
	## Cara, nombre, porcentaje que cuenta y barra.
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	if rostro != null:
		h.add_child(rostro)
	var c := FilasUI.col(2)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	var cab := HBoxContainer.new()
	var n := Tema.etiqueta(nombre, 12, Tema.CREMA)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cab.add_child(n)
	var l := Tema.etiqueta_corta(CarreraTextos.votos(x), Tema.tam_corta(16), Tema.TEXTO, true)
	l.name = "Votos_" + clave
	cab.add_child(l)
	c.add_child(cab)
	var b := barra(x, p_tope, p_marca, col)
	c.add_child(b)
	h.add_child(c)
	desde_visto(v, clave, x, b, l)
	return h


static func desde_visto(v: CarreraVida, clave: String, x: float, b: CarreraVotos, l: Label = null) -> void:
	## Parte de lo que se vio la última vez (la primera vez, de cero: es una elección que se está contando).
	var visto := CifraViva.recordar(v, "votos_" + clave, x)
	if CifraViva.es_nuevo("votos_" + clave, v.get_instance_id()):
		visto = 0.0
	if not Movimiento.activo() or is_equal_approx(visto, x):
		return
	b._vista = visto
	if l != null and not Movimiento.lector():
		l.text = CarreraTextos.votos(visto)
	CarreraAnimar.al_ver(b, func() -> void:
		b.llenar(visto)
		if l != null:
			Movimiento.contar(l, x, CarreraTextos.votos, visto, 0.7))


static func rostros(v: CarreraVida) -> Array[Control]:
	## Tu cara y la de tu rival (si ya apareció), pequeñas.
	var yo := CarreraCabecera.marco(CarreraCabecera.rostro("jugador|" + String(v.inicio["nombre"]), v.edad(), 1, "cara", "contento"), true)
	var r: Dictionary = v.st["rival"]
	var otro: Control = CarreraCabecera.marco(CarreraCabecera.rostro(String(r.get("nombre", "rival")), v.edad(), 1, "cara", "molesto"), false)
	return [yo, otro]


static func semanas(actual: int, total: int) -> Control:
	## Semanas de campaña: las jugadas, la de ahora y las que faltan.
	var h := HBoxContainer.new()
	h.name = "Semanas"
	h.add_theme_constant_override("separation", 4)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in range(total):
		var t := Panel.new()
		t.custom_minimum_size = Vector2(0, 6)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.add_theme_stylebox_override("panel", Tema.caja(Tema.ORO if i < actual else (Tema.CREMA if i == actual else Color(Tema.OCEANO, 0.8)), 3))
		h.add_child(t)
	return h
