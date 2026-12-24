class_name PiezasEnciclopedia
extends RefCounted
## Botones de la enciclopedia (PantallaEnciclopedia): el mosaico de cada categoría en la portada y la fila de la lista, que se arma una vez y se
## repinta con cada dato (ListaVirtual). Una carta por descubrir no lleva su título en ninguna parte, tampoco en el nombre para el lector.

const LETRA_GRANDE := 1.25


static func mosaico(id: String, nombre: String, icono: String, linea: String, avance: Vector2i) -> Button:
	## `avance`: (alcanzados, total); con total 0 o menos no lleva barra.
	var b := Button.new()
	b.name = "Cat_" + id
	b.accessibility_name = "%s. %s" % [Idioma.t(nombre), linea]
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	Tema.estilo_tarjeta(b)
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 14.0
	h.offset_right = -14.0
	h.add_theme_constant_override("separation", 14)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var ic := Icono.crear(icono, Tema.ORO, 24.0)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	var v := FilasUI.col(2)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	v.add_child(una_linea(nombre, 15, Tema.TEXTO, true))
	var sub := una_linea(linea, 12, Tema.TEXTO_SUAVE, false)
	var grande := Ajustes.escala_texto() >= LETRA_GRANDE
	if grande:  # con letra grande la línea no cabe a lo ancho: baja a una segunda en vez de cortarse con «…»
		sub.clip_text = false  # con recorte, una etiqueta de varias líneas pide alto 0 y desaparece
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sub.max_lines_visible = 2
	v.add_child(sub)
	if avance.y > 0:
		var barra := FilasUI.chip_barra(0.0, Tema.ORO)
		barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for parte in ["background", "fill"]:
			(barra.get_theme_stylebox(parte) as StyleBoxFlat).set_content_margin_all(0.0)  # barra fina de 8 px
		v.add_child(barra)
		Movimiento.barra(barra, 100.0 * float(avance.x) / float(avance.y))
	b.custom_minimum_size.y = maxf(68.0, roundf(28.0 + (57.0 if grande else 40.0) * Ajustes.escala_texto()))
	return b


static func una_linea(t: String, tam: int, color: Color, titulo: bool) -> Label:
	## Una sola línea que respeta el tamaño de letra elegido y termina en «…» si no cabe.
	var l := Tema.etiqueta(t, tam, color, titulo)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return l


static func fila() -> Button:
	var b := Button.new()
	b.add_theme_stylebox_override("focus", Tema.foco())
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 10.0
	h.offset_right = -10.0
	h.add_theme_constant_override("separation", 10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var ic := Icono.crear("card", Tema.ORO, 20.0)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	var v := FilasUI.col(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	v.add_child(una_linea("", 13, Tema.TEXTO, true))
	v.add_child(una_linea("", 11, Tema.TEXTO_SUAVE, false))
	var nueva := Tema.etiqueta_corta("NUEVA", 10, Tema.ORO, false, 800)
	nueva.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(nueva)
	b.set_meta("partes", [ic, v.get_child(0), v.get_child(1), nueva])
	return b


static func pintar_fila(b: Button, p: Dictionary, cat: EnciclopediaCatalogo, elegida: bool) -> void:
	## `elegida`: la página abierta al lado (horizontal).
	var tapada := EnciclopediaCatalogo.oculta(p)
	var partes: Array = b.get_meta("partes")
	var titulo := Idioma.t("Carta por descubrir") if tapada else String(p["titulo"])
	var sub := String(p["sub"])
	if String(p["grupo"]) == "epoca":
		var av := cat.avance(String(p["dato"]["id"]))
		sub += " · " + (Idioma.t("cartas: %d de %d") % [av.x, av.y] if av.y > 0 else Idioma.t("cartas propias: próximamente"))
	var ic := partes[0] as Icono
	ic.tipo = String(p["icono"])
	ic.color = Color(Tema.TEXTO_SUAVE, 0.45) if tapada else Tema.ORO
	ic.queue_redraw()
	(partes[1] as Label).text = titulo
	(partes[1] as Label).add_theme_color_override("font_color", Tema.TEXTO_SUAVE if tapada else Tema.TEXTO)
	(partes[2] as Label).text = sub
	var nueva := p.has("cid") and EnciclopediaColeccion.es_nueva(String(p["cid"]))
	(partes[3] as Label).visible = nueva
	var fondo := Color(Tema.PANEL, 0.35) if tapada else FilasUI.HONDO
	Tema.colorear(b, fondo, Tema.TEXTO, 12, Tema.ORO if elegida else (Color(p["color"]) if String(p["cat"]) == "cartas" and not tapada else Color("#2A6290")), 2 if elegida else 1)
	b.accessibility_name = "%s. %s%s" % [titulo, sub, (". " + Idioma.t("Nueva")) if nueva else ""]
