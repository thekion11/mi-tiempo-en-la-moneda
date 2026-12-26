class_name CarreraHistoriaUI
extends RefCounted
## Un hecho de «Tu historia» en la línea de tiempo: etiqueta con su ícono a la izquierda, unida a la anterior y a la siguiente por un hilo. Los
## hitos llevan el medallón dorado. Solo presentación.

const SANGRIA := 40.0


static func hecho(texto: String, h: Dictionary, ultimo: bool, primero: bool) -> Label:
	var hito := CarreraLinea.es_hito(h)
	var l := Tema.etiqueta(texto, 13, Tema.ORO if hito else (Tema.TEXTO if ultimo else Tema.CREMA))
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var sb := StyleBoxEmpty.new()
	sb.content_margin_left = SANGRIA
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	l.add_theme_stylebox_override("normal", sb)
	l.custom_minimum_size.y = 32.0
	var icono := CarreraTarjetas.icono_hecho(h)
	l.draw.connect(func() -> void:
		var c := Vector2(15.0, l.size.y * 0.5)
		l.draw_line(Vector2(c.x, c.y if ultimo else -6.0), Vector2(c.x, c.y if primero else l.size.y + 6.0), Color(Tema.TEXTO_SUAVE, 0.35), 2.0)
		l.draw_circle(c, 13.0, Tema.OCEANO, true, -1.0, true)
		l.draw_circle(c, 12.0, Tema.ORO if hito else Tema.PANEL, true, -1.0, true)
		l.draw_texture_rect(CarreraIcono.textura(icono, Tema.TINTA if hito else Tema.CREMA, 15.0), Rect2(c - Vector2(7.5, 7.5), Vector2(15, 15)), false))
	return l
