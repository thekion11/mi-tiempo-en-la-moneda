class_name FichasExteriores
extends HBoxContainer
## §EE (dueño, 8-dic-2026: «3 a»): fichas de las cartas de relaciones exteriores que tienes en la mano, sobre el mapa del
## continente. Se arrastran y se sueltan sobre un país para jugarlas ahí (MapaContinente._drop_data). Solo esas cartas: las
## demás no aparecen. Sin cartas exteriores en la mano no se ve.


static func crear(motor: MotorTurno) -> FichasExteriores:
	var f := FichasExteriores.new()
	f.name = "FichasExteriores"
	f.add_theme_constant_override("separation", 6)
	f.pintar(motor)
	return f


func pintar(motor: MotorTurno) -> void:
	for h in get_children():
		h.queue_free()
	var n := 0
	for i in range(motor.estado.mano.size()):
		var c: Dictionary = motor.estado.mano[i]
		if c.has("exterior"):
			add_child(Ficha.nueva(i, Idioma.t(String(c["titulo"])), int(c.get("costo_pa", 1))))
			n += 1
	visible = n > 0


class Ficha:
	extends PanelContainer
	var idx: int = -1
	var titulo: String = ""

	static func nueva(i: int, t: String, costo: int) -> Ficha:
		var f := Ficha.new()
		f.idx = i
		f.titulo = t
		f.custom_minimum_size = Vector2(0, 44)  # zona táctil mínima
		f.add_theme_stylebox_override("panel", Tema.caja(Tema.PANEL, 10, Tema.ORO, 1))
		f.tooltip_text = "Arrástrala sobre un país del mapa para jugarla ahí"
		var l := Tema.etiqueta_corta("%s · %d" % [t, costo], 11, Tema.CREMA, false, 600)
		l.custom_minimum_size = Vector2(0, 0)
		l.max_lines_visible = 1
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		f.add_child(l)
		f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		return f

	func _get_drag_data(_pos: Vector2) -> Variant:
		var p := Tema.etiqueta_corta(titulo, 12, Tema.TINTA, false, 600)
		var caja := PanelContainer.new()
		caja.add_theme_stylebox_override("panel", Tema.caja(Tema.ORO, 10))
		caja.add_child(p)
		set_drag_preview(caja)
		return {"carta_exterior": true, "idx": idx}
