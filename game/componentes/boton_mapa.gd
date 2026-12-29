class_name BotonMapa
extends Button
## Botón redondo sobre el mapa donde se traza una línea: deshacer, rehacer, ver zonas, borrar o salir. El dibujo va por código.

var que := ""
var marcado := false:
	set(v):
		marcado = v
		_estilo()


static func crear(p_que: String, dice: String, al_tocar: Callable) -> BotonMapa:
	var b := BotonMapa.new()
	b.que = p_que
	b.name = "Mapa_" + p_que
	b.custom_minimum_size = Vector2(46, 46)
	b.focus_mode = Control.FOCUS_NONE
	b.accessibility_name = dice
	b.tooltip_text = dice
	b.pressed.connect(al_tocar)
	b._estilo()
	return b


func _estilo() -> void:
	for e in ["normal", "hover", "pressed", "disabled"]:
		var sb := Tema.caja(Tema.ORO if marcado else (Color("#1D4C6E") if e in ["hover", "pressed"] else Tema.OCEANO), 23, Color(Tema.CREMA, 0.35), 1)
		sb.shadow_color = Color(0, 0, 0, 0.25)
		sb.shadow_size = 4
		sb.shadow_offset = Vector2(0, 2)
		if e == "disabled":
			sb.bg_color = Tema.OCEANO.lerp(Tema.FONDO_CLARO, 0.5)  # sin transparencia: las mitades redondas se sumaban en el centro
			sb.shadow_size = 0
		add_theme_stylebox_override(e, sb)
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var col := Tema.TINTA if marcado else Color(Tema.TEXTO, 0.45 if disabled else 1.0)
	match que:
		"deshacer", "rehacer":
			var s := 1.0 if que == "deshacer" else -1.0
			var arco := PackedVector2Array()
			for k in range(17):  # casi una vuelta, con la flecha en la punta; rehacer es su reflejo
				var a := PI + PI * 1.35 * k / 16.0
				arco.append(c + Vector2(cos(a) * 8.0 * s, sin(a) * 8.0 + 2.0))
			draw_polyline(arco, col, 2.6, true)
			draw_colored_polygon(PackedVector2Array([arco[0] + Vector2(-5.5, -1), arco[0] + Vector2(5.5, -1), arco[0] + Vector2(0, 6.5)]), col)
		"zonas":
			for x in [[-6.5, 1.5, 3.2], [6.5, 1.5, 3.2], [0.0, -2.0, 4.2]]:
				draw_circle(c + Vector2(x[0], float(x[1]) - 4.0), x[2], col, true, -1.0, true)
				draw_arc(c + Vector2(x[0], float(x[1]) + 9.0), float(x[2]) * 1.75, PI * 1.05, PI * 1.95, 14, col, 3.4, true)
		"borrar":
			draw_line(c + Vector2(-8, -6), c + Vector2(8, -6), col, 2.6)
			draw_line(c + Vector2(-3, -9), c + Vector2(3, -9), col, 2.6)
			draw_polyline(PackedVector2Array([c + Vector2(-6, -5), c + Vector2(-5, 9), c + Vector2(5, 9), c + Vector2(6, -5)]), col, 2.4, true)
			for x in [-2.0, 2.0]:
				draw_line(c + Vector2(x, -1), c + Vector2(x, 6), col, 1.6)
		"salir":
			draw_line(c + Vector2(-7, -7), c + Vector2(7, 7), col, 3.0, true)
			draw_line(c + Vector2(7, -7), c + Vector2(-7, 7), col, 3.0, true)
		"volver":
			draw_polyline(PackedVector2Array([c + Vector2(4, -9), c + Vector2(-5, 0), c + Vector2(4, 9)]), col, 3.4, true)
		"seguir":
			draw_polyline(PackedVector2Array([c + Vector2(-4, -9), c + Vector2(5, 0), c + Vector2(-4, 9)]), col, 3.4, true)
		"ayuda":
			draw_string(Tema.fuente_titulo(), c + Vector2(-10, 8), "?", HORIZONTAL_ALIGNMENT_CENTER, 20, 22, col)
