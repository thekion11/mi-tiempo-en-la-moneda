class_name CartaProyecto
extends PanelContainer
## La línea propia como una sola carta grande: su dibujo en el mapa, la nota, el nombre, lo que cuesta, cuándo abre, a cuánta gente sirve, con qué
## combina y qué decidiste. El detalle y las fuentes quedan detrás de un toque (AnalisisLineaUI).


static func crear(p: PantallaLinea, con_mapa: bool) -> CartaProyecto:
	## `con_mapa`: dibuja el recorrido en su mapa (la carta final); si no, la ilustración del tipo (la que acompaña al trazar en el computador).
	var a := p.estudio
	var col := p.color_actual()
	var c := marco_carta()
	c.name = "CartaProyecto"
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	c.add_child(v)
	v.add_child(c._ventana(p, a, col, con_mapa))
	var nom := HBoxContainer.new()
	nom.add_theme_constant_override("separation", 8)
	nom.add_child(_insignia(p.linea if p.linea != "" else "P%d" % (p.motor.estado.lineas_jugador.size() + 1), col, 15))
	var t := Tema.etiqueta(p.nombre_linea(), 20, Tema.TEXTO, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nom.add_child(t)
	v.add_child(_margen(nom))
	v.add_child(_margen(Tema.etiqueta(Idioma.t("%s km · %s · %d min de punta a punta") % [Tema.dec(float(a["km"]), 1), Tema.cuantos(p.mapa.est.size(), "estación", "estaciones"), maxi(1, roundi(float(a["minutos"])))], 12, Tema.TEXTO_SUAVE)))
	v.add_child(_tres(p, a))
	if con_mapa or p.fase == "traza":
		v.add_child(_margen(_lineas(a)))
	if con_mapa and not p.presenta.decididas().is_empty():
		var f := HFlowContainer.new()
		f.add_theme_constant_override("h_separation", 6)
		f.add_theme_constant_override("v_separation", 5)
		for x in p.presenta.decididas():
			f.add_child(_pastilla(String(x)))
		v.add_child(_margen(f))
	if con_mapa:
		v.add_child(_margen(Tema.etiqueta(TextosLinea.observacion(a["obs"][mini(1, a["obs"].size() - 1)], a), 13, Tema.TEXTO, false, 600)))
	return c


static func marco_carta() -> CartaProyecto:
	## El marco dorado de la carta, vacío.
	var c := CartaProyecto.new()
	var marco := Tema.caja(Color("#0E2F4C"), 20, Tema.ORO, 3)
	for m in ["left", "right", "top", "bottom"]:
		marco.set("content_margin_" + m, 8.0)
	marco.shadow_color = Color(0, 0, 0, 0.45)
	marco.shadow_size = 14
	marco.shadow_offset = Vector2(0, 6)
	c.add_theme_stylebox_override("panel", marco)
	return c


static func _margen(x: Control) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 6)
	m.add_theme_constant_override("margin_right", 6)
	m.add_child(x)
	return m


func _ventana(p: PantallaLinea, a: Dictionary, col: Color, con_mapa: bool) -> Control:
	## La ventana de la carta, con la cinta del tipo y la gema de la nota encima.
	var alto := 210.0
	if not con_mapa:
		alto = 84.0 if p.fase == "traza" else 58.0
	elif Tema.pantalla_baja() or Disposicion.activa():
		alto = 145.0
	var caja := Control.new()
	caja.custom_minimum_size = Vector2(0, alto)
	caja.clip_contents = true
	if con_mapa:
		var m := MapaDeCarta.de(p)
		m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		caja.add_child(m)
	else:
		var im := Tema.imagen(CartasDeLinea.ARTE % ("modo_" + String(a["modo"])), alto, 13.0)
		im.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		caja.add_child(im)
	var sup := Control.new()
	sup.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sup.draw.connect(func() -> void:
		var txt := Idioma.t(String(p.l.cfg()["modos"][a["modo"]]["nombre"])).to_upper()
		var t := roundi(11.0 * Ajustes.escala_boton())
		var w := Tema.fuente_texto(800).get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, t).x + 18.0
		var r := Rect2(sup.size.x - w - 8.0, 10.0, w, t + 11.0)
		sup.draw_style_box(CajasCompartidas.caja(col, 7), r)
		sup.draw_string(Tema.fuente_texto(800), r.position + Vector2(0, t + 4.0), txt, HORIZONTAL_ALIGNMENT_CENTER, w, t, ColoresLinea.tinta(col))
		var g := minf(27.0, sup.size.y * 0.5 - 5.0)
		CartaLinea.medalla(sup, Vector2(g + 9.0, g + 9.0), g, Tema.dec(float(a["nota"]), 1), CartasDeLinea.tono(float(a["nota"]))))
	caja.add_child(sup)
	return caja


static func _insignia(id: String, col: Color, tam: int) -> Control:
	var l := Tema.etiqueta_corta(id, tam, ColoresLinea.tinta(col), true)
	var p := PanelContainer.new()
	var sb := Tema.caja(col, 14)
	sb.content_margin_top = 3.0
	sb.content_margin_bottom = 3.0
	sb.content_margin_left = 9.0
	sb.content_margin_right = 9.0
	p.add_theme_stylebox_override("panel", sb)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_child(l)
	return p


static func _tres(p: PantallaLinea, a: Dictionary) -> Control:
	## Las tres cifras que deciden: cuánto cuesta, cuándo abre y a cuánta gente le cambia el día.
	var o := TextosLinea.obra(p.motor, a)
	var a_tiempo := bool(o["en_mandato"]) or bool(o["tramo_en_mandato"])
	var cuando := Idioma.t("en tu mandato") if bool(o["en_mandato"]) else Idioma.t("ya sin ti")
	if String(o["tramo_fecha"]) != "":  # siempre las dos fechas: con una sola, apurar la obra parecía atrasarla
		cuando = Idioma.t("primer tramo %s") % String(o["tramo_fecha"])
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	for x in [[Idioma.t("CUESTA"), Idioma.t("US$ %s M") % Tema.miles(roundi(float(a["costo"]))), Idioma.t("baja %s la caja") % Tema.dec(float(a["fiscal"]), 1), true],
			[Idioma.t("ABRE"), String(o["fecha"]), cuando, a_tiempo],
			[Idioma.t("SIRVE A"), TextosLinea.miles_de(float(a["hab_nuevos"])), Idioma.t("sin Metro cerca hoy"), true]]:
		h.add_child(ficha_cifra(x[0], x[1], x[2], x[3]))
	return h


static func ficha_cifra(titulo: String, valor: String, nota: String, bien: bool = true) -> Control:
	## Una cifra de la carta: qué es, cuánto y un dato que la explica.
	var pc := PanelContainer.new()
	var sb := Tema.caja(Color("#16405F"), 12)
	for m in ["left", "right"]:
		sb.set("content_margin_" + m, 8.0)
	pc.add_theme_stylebox_override("panel", sb)
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.add_child(Tema.etiqueta_corta(titulo, 10, Tema.ORO, false, 800))
	v.add_child(Tema.etiqueta(valor, floori((17 if valor.length() < 10 else 14) / Ajustes.escala_texto()), Tema.TEXTO, true))  # la cifra entera en una línea, también con letra grande
	v.add_child(Tema.etiqueta(nota, 11, Tema.TEXTO_SUAVE if bien else Tema.BAJA_TEXTO))
	pc.add_child(v)
	return pc


static func _lineas(a: Dictionary) -> Control:
	## Con qué líneas combina, en sus colores.
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 6)
	f.add_theme_constant_override("v_separation", 4)
	var ids: Array = a["lineas"]
	f.add_child(Tema.etiqueta_corta(Idioma.t("Combina con") if not ids.is_empty() else Idioma.t("No combina con ninguna línea"), 12, Tema.TEXTO_SUAVE if not ids.is_empty() else Tema.BAJA_TEXTO, false, 600))
	for id in ids:
		f.add_child(_insignia(String(id), UrbanoBase.color_linea(String(id)), 12))
	return f


static func _pastilla(texto: String) -> Control:
	var p := PanelContainer.new()
	var sb := Tema.caja(Color(Tema.ORO, 0.16), 10, Color(Tema.ORO, 0.55), 1)
	sb.content_margin_top = 3.0
	sb.content_margin_bottom = 3.0
	sb.content_margin_left = 8.0
	sb.content_margin_right = 8.0
	p.add_theme_stylebox_override("panel", sb)
	p.add_child(Tema.etiqueta_corta(texto, 11, Tema.CREMA, false, 600))
	return p


class MapaDeCarta extends UrbanoVista:
	## El recorrido en su mapa, quieto y encuadrado. Si recibe toques, avisa qué estación se tocó.
	signal tocada(i: int)
	var elegida := -1  # la estación marcada
	var pts := PackedVector2Array()
	var est := PackedVector2Array()
	var desde := 1  # número de la primera
	var color := Tema.ORO

	static func de(p: PantallaLinea) -> MapaDeCarta:
		## El mapa de la línea que está en pantalla.
		var m := MapaDeCarta.new()
		m.pts = p.estudio["pts"]
		m.est = p.estudio["est"]
		m.color = p.color_actual()
		m.desde = 1 if p.linea == "" else 0
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return m

	func _ready() -> void:
		clip_contents = true
		_asentar()
		resized.connect(_encuadrar)
		_encuadrar()

	func _encuadrar() -> void:
		if size.x < 1.0 or pts.is_empty():
			return
		zoom = 1.0
		pan = Vector2.ZERO
		var r := Rect2(UrbanoBase.a_px([pts[0].x, pts[0].y], size, MARGEN), Vector2.ZERO)
		for q in pts:
			r = r.expand(UrbanoBase.a_px([q.x, q.y], size, MARGEN))
		var libre := Vector2(size.x - 60.0, size.y - 76.0)  # aire para la gema y la cinta
		zoom = clampf(minf(libre.x / maxf(1.0, r.size.x), libre.y / maxf(1.0, r.size.y)), 1.0, 7.0)
		pan = Vector2(size.x * 0.5, size.y * 0.5 + 16.0) - r.get_center() * zoom
		queue_redraw()

	func _al_plano() -> Transform2D:
		var a := UrbanoBase.area(size, MARGEN)
		return Transform2D(Vector2(a.size.x * zoom, 0.0), Vector2(0.0, a.size.y * zoom), a.position * zoom + pan)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var mejor := 40.0
			var cual := -1
			for i in range(est.size()):
				var d := (_al_plano() * est[i]).distance_to(event.position)
				if d < mejor:
					mejor = d
					cual = i
			if cual >= 0:
				tocada.emit(cual)
			accept_event()

	func _draw() -> void:
		var esc := (1.0 + 0.35 * (zoom - 1.0)) / zoom
		_dibujar_base(true, esc, 0.8, 0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var t := _al_plano()
		var camino := t * pts
		UrbanoTrazo.trazo(self, camino, Color.WHITE, 12.0)
		UrbanoTrazo.trazo(self, camino, color, 8.0)
		var px := t * est
		for i in range(px.size()):  # numeradas, como en el mapa: la frase de la carta las nombra así
			if i == elegida:
				draw_circle(px[i], 17.0, Color(Tema.ORO, 0.55))
				draw_circle(px[i], 12.5, Tema.TINTA)
			draw_circle(px[i], 9.5, color)
			draw_circle(px[i], 7.5, Tema.ORO if i == elegida else Color.WHITE)
			draw_string(Tema.fuente_titulo(), px[i] + Vector2(-10, 3.8), str(i + desde), HORIZONTAL_ALIGNMENT_CENTER, 20, 10, Tema.TINTA)
