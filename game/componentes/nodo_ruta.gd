class_name NodoRuta
extends Button
## Nodo de la hoja de ruta (§HR): un paso con su ícono de estado (dibujado: check, triángulo, pausa, candado, anillo), su nombre, sus
## semanas y la palabra del estado; con avance, una barra. Tocarlo abre su ficha (DetalleRuta). El estado se lee en ícono y palabra, no
## solo en color. El paso en curso late suave, salvo con «Reducir movimiento» o sin animaciones.

const ALTO := 66.0

var paso_id := ""
var estado := ""
var _glifo: Control
var _fase := 0.0


static func crear(motor: MotorTurno, id: String, al_tocar: Callable) -> NodoRuta:
	var hr := motor.mod.ruta
	var n := NodoRuta.new()
	n.paso_id = id
	n.estado = hr.estado_de(id)
	n.name = "Paso_" + id
	n.custom_minimum_size = Vector2(Tema.TACTIL, ALTO)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n.focus_mode = Control.FOCUS_ALL
	var borde := TextosRuta.color(n.estado)
	var fondo := Color("#1A4C73") if n.estado in ["disponible", "en_curso"] else (Color("#123A57") if n.estado != "cerrado" else Color("#0F2E46"))
	for st in ["normal", "hover", "pressed", "focus"]:
		var caja := Tema.caja(fondo.lightened(0.06 if st == "hover" else 0.0).darkened(0.12 if st == "pressed" else 0.0), 14, borde if st != "focus" else Tema.ORO, 2 if n.estado in ["en_curso", "disponible"] or st == "focus" else 1)
		caja.content_margin_left = 8
		caja.content_margin_right = 8
		caja.content_margin_top = 6
		caja.content_margin_bottom = 6
		n.add_theme_stylebox_override(st, caja if st != "focus" or Disposicion.escritorio else StyleBoxEmpty.new())
	var fila := HBoxContainer.new()
	fila.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fila.offset_left = 8
	fila.offset_right = -8
	fila.offset_top = 6
	fila.offset_bottom = -6
	fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fila.add_theme_constant_override("separation", 8)
	n._glifo = Control.new()
	n._glifo.custom_minimum_size = Vector2(26, 26)
	n._glifo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	n._glifo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	n._glifo.draw.connect(n._dibujar_glifo)
	fila.add_child(n._glifo)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 2)
	var nom := Tema.etiqueta(TextosRuta.nombre_paso(motor, id), 12, Tema.TEXTO if n.estado != "cerrado" else Tema.TEXTO_SUAVE, true)
	nom.custom_minimum_size.x = 0.0
	nom.name = "Nombre"
	col.add_child(nom)
	var linea := ""
	match n.estado:
		"en_curso", "sin_capital", "detenido":
			linea = Idioma.t("%s · faltan %s") % [TextosRuta.palabra(n.estado), Tema.cuantos(hr.semanas_restantes(id), "semana", "semanas")]
		"hecho", "perdido", "cerrado":
			linea = TextosRuta.palabra(n.estado)
		_:
			linea = "%s · %s" % [TextosRuta.palabra(n.estado), Tema.cuantos(hr.total_semanas(id), "semana", "semanas")]
	var est := Tema.etiqueta(linea, 10, borde.lightened(0.25) if n.estado != "cerrado" else Tema.TEXTO_SUAVE, false, 600)
	est.custom_minimum_size.x = 0.0
	est.name = "Estado"
	col.add_child(est)
	if n.estado in ["en_curso", "sin_capital", "detenido"]:
		var barra := FilasUI.chip_barra(0.0, borde)
		barra.name = "Avance"
		barra.custom_minimum_size = Vector2(0, 5)
		col.add_child(barra)
		Movimiento.barra(barra, 100.0 * float(hr.avance(id)) / float(maxi(1, hr.total_semanas(id))), 0.0)
	fila.add_child(col)
	n.add_child(fila)
	fila.minimum_size_changed.connect(func() -> void:  # el nodo crece con su texto (nombres largos, letra grande, inglés)
		if is_instance_valid(n):
			n.custom_minimum_size.y = maxf(ALTO, fila.get_combined_minimum_size().y + 12.0))
	n.accessibility_name = "%s. %s" % [TextosRuta.nombre_paso(motor, id), linea]
	n.tooltip_text = n.accessibility_name
	n.pressed.connect(func() -> void: al_tocar.call(id))
	n.set_process(n.estado == "en_curso" and Movimiento.intenso())
	return n


func _process(delta: float) -> void:
	_fase = fmod(_fase + delta, 2.4)
	if Movimiento.toca_redibujar(self, delta, 20.0):
		_glifo.queue_redraw()


func _dibujar_glifo() -> void:
	var g := _glifo
	var c := g.size * 0.5
	var r := minf(g.size.x, g.size.y) * 0.5 - 1.0
	var col := TextosRuta.color(estado)
	var t := 2.0
	match estado:
		"hecho":
			g.draw_circle(c, r, Color(col, 0.25))
			g.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.5, 0), c + Vector2(-r * 0.12, r * 0.42), c + Vector2(r * 0.55, -r * 0.4)]), col, t + 0.5, true)
		"en_curso":
			var pulso := 0.5 + 0.5 * sin(_fase / 2.4 * TAU)
			g.draw_circle(c, r, Color(col, 0.18 + 0.12 * pulso))
			g.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.3, -r * 0.45), c + Vector2(r * 0.5, 0), c + Vector2(-r * 0.3, r * 0.45)]), col)
		"sin_capital", "detenido":
			g.draw_arc(c, r, 0.0, TAU, 24, col, t, true)
			g.draw_line(c + Vector2(-r * 0.25, -r * 0.4), c + Vector2(-r * 0.25, r * 0.4), col, t + 0.5)
			g.draw_line(c + Vector2(r * 0.25, -r * 0.4), c + Vector2(r * 0.25, r * 0.4), col, t + 0.5)
		"bloqueado", "cerrado":
			g.draw_arc(c + Vector2(0, -r * 0.2), r * 0.36, PI, TAU, 12, col, t, true)
			g.draw_rect(Rect2(c + Vector2(-r * 0.55, -r * 0.2), Vector2(r * 1.1, r * 0.85)), col, estado == "cerrado", t)
		"perdido":
			g.draw_arc(c, r, 0.0, TAU, 24, col, t, true)
			g.draw_line(c + Vector2(-r * 0.4, -r * 0.4), c + Vector2(r * 0.4, r * 0.4), col, t)
		_:
			g.draw_arc(c, r, 0.0, TAU, 24, col, t, true)
			g.draw_circle(c, r * 0.3, col)
