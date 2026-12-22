class_name PantallaHito
extends RefCounted
## Hito de obra en tema claro, como la maqueta: isométrica, 5 fases, chips de impacto y acceso al mapa urbano.

const CORTAS: Array[String] = ["Licitación", "Faena", "Estructura", "Terminación", "Inauguración"]


static func _chip(titulo: String, valor: String, fondo: Color, tinta: Color) -> PanelContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.add_child(Tema.etiqueta(titulo, 10, tinta, false, 700))
	v.add_child(Tema.etiqueta(valor, 16, Tema.TINTA, true))
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Tema.caja(fondo, 10))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_child(v)
	return p


static func _pildora(texto: String, fondo: Color, tinta: Color) -> Label:
	var l := Tema.etiqueta_corta(texto, 11, tinta, false, 700)
	l.add_theme_stylebox_override("normal", Tema.caja(fondo, 12))
	return l


static func _recorrido(linea: Dictionary) -> Control:
	## Recorrido de la línea del jugador: sus estaciones en orden, en una tira que se desliza con el dedo.
	var caja := PanelContainer.new()
	caja.add_theme_stylebox_override("panel", Tema.caja(Color.WHITE, 14, Tema.BORDE_CLARO, 1))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	var estado := Idioma.t("operativa") if String(linea["estado"]) == "operativa" else Idioma.t("en construcción")
	v.add_child(Tema.etiqueta_corta("%s · %s · %s" % [linea["id"], Idioma.t(String(linea["nombre"])), estado], 11, Tema.GRIS_CLARO, false, 700))
	var sc := ScrollContainer.new()
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER  # se desliza sin barra (la barra invisible quitaba alto a la tira)
	var fila := HBoxContainer.new()
	fila.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fila.add_theme_constant_override("separation", 0)
	var nombres: Array = linea.get("nombres_estaciones", [])
	for i in range(nombres.size()):
		if i > 0:
			var tramo := ColorRect.new()
			tramo.color = UrbanoBase.COLOR_PROPIA
			tramo.custom_minimum_size = Vector2(18, 4)
			tramo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			fila.add_child(tramo)
		var punto := PanelContainer.new()
		var sb := Tema.caja(Color.WHITE, 8, UrbanoBase.COLOR_PROPIA, 3)
		sb.content_margin_left = 0
		sb.content_margin_right = 0
		sb.content_margin_top = 0
		sb.content_margin_bottom = 0
		punto.add_theme_stylebox_override("panel", sb)
		punto.custom_minimum_size = Vector2(14, 14)
		punto.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fila.add_child(punto)
		var l := Tema.etiqueta_corta(" " + String(nombres[i]) + " ", 11, Tema.TINTA, false, 600)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER  # a la altura de los puntos y de la flecha del borde
		fila.add_child(l)
	sc.add_child(fila)
	var marco := Control.new()  # la tira y, encima, un desvanecido al borde derecho que avisa que sigue (se desliza con el dedo)
	marco.custom_minimum_size = Vector2(0, 40)
	marco.clip_contents = true
	sc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	marco.add_child(sc)
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 48
	gt.height = 4
	var borde := TextureRect.new()
	borde.name = "DesvanecidoRecorrido"
	borde.texture = gt
	borde.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	borde.stretch_mode = TextureRect.STRETCH_SCALE
	borde.mouse_filter = Control.MOUSE_FILTER_IGNORE
	borde.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	borde.offset_left = -48.0
	marco.add_child(borde)
	var flecha := Tema.etiqueta_corta("›", 18, UrbanoBase.COLOR_PROPIA, true)
	flecha.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	flecha.offset_left = -14.0
	flecha.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	borde.add_child(flecha)
	var al_mover := func(_x: Variant = null) -> void:  # visible solo mientras queda recorrido a la derecha
		var falta := fila.size.x - sc.size.x - float(sc.scroll_horizontal)
		borde.modulate.a = clampf(falta / 24.0, 0.0, 1.0)
	sc.get_h_scroll_bar().value_changed.connect(al_mover)
	sc.resized.connect(al_mover)
	fila.resized.connect(al_mover)
	v.add_child(marco)
	caja.add_child(v)
	return caja


static func texto_gobernador(ajuste: float) -> String:
	## V3: lo que el gobernador de la región cambia en esta obra (vacío sin ajuste: antes de la elección, sin región o con segunda votación pendiente).
	if is_zero_approx(ajuste):
		return ""
	var p := Tema.dec(absf(ajuste), 0) if is_equal_approx(ajuste, roundf(ajuste)) else Tema.dec(absf(ajuste))
	return Idioma.t("Gobernador regional %s: Riesgo de ejecución %s%s en esta obra.") % [Idioma.t("tuyo") if ajuste < 0.0 else Idioma.t("opositor"), "−" if ajuste < 0.0 else "+", p]


static func crear(obra: Dictionary, fases: Array, al_cerrar: Callable, al_ver_mapa: Callable, lineas_jugador: Array = [], ajuste_gobernador: float = 0.0) -> Control:
	var capa := ColorRect.new()
	capa.color = Tema.FONDO_CLARO
	capa.set_anchors_preset(Control.PRESET_FULL_RECT)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = Disposicion.lado(16.0, 1200.0)
	col.offset_right = -Disposicion.lado(16.0, 1200.0)
	col.offset_top = Tema.margen_superior() + 8.0  # zona segura del teléfono (antes 40 fijos; en la maqueta el título casi toca el borde)
	col.offset_bottom = -22
	col.add_theme_constant_override("separation", 10)
	capa.add_child(col)
	var variante := String(obra.get("variante", ""))
	col.add_child(Tema.etiqueta(Idioma.t("OBRA APROBADA%s") % ((Idioma.t(" · VARIANTE ") + variante) if variante != "" else ""), 10, Tema.GRIS_CLARO, false, 700))
	var caja_titulo := MarginContainer.new()  # el título no pasa por debajo del botón de cerrar (×) de la esquina
	caja_titulo.add_theme_constant_override("margin_right", 44)
	var titulo := Tema.etiqueta(Idioma.t(String(obra["nombre"])), 24, Tema.TINTA, true)
	titulo.name = "TituloHito"
	caja_titulo.add_child(titulo)
	col.add_child(caja_titulo)
	var horizontal := Disposicion.activa()
	var medio := FilasUI.col(10)
	var izq := FilasUI.col(10)  # en horizontal: la obra a la izquierda y el detalle a la derecha
	var tarjeta := PanelContainer.new()
	tarjeta.add_theme_stylebox_override("panel", Tema.caja(Color("#D6E6EF"), 18, Tema.BORDE_CLARO, 2))
	tarjeta.custom_minimum_size = Vector2(0, 250)
	tarjeta.size_flags_vertical = Control.SIZE_EXPAND_FILL if horizontal else Control.SIZE_FILL
	var iso := Obra3D.new()
	iso.fase = float(MotorObras.fase_de(obra))
	tarjeta.add_child(iso)
	var pila := Control.new()
	pila.custom_minimum_size = Vector2(0, 250)
	tarjeta.add_child(pila)
	pila.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dia := _pildora(Idioma.t("Semana %d de %d") % [ceili(float(obra["dias_avanzados"]) / 7.0), ceili(float(obra["dias_totales"]) / 7.0)], Color.WHITE, Tema.TINTA)  # F11
	dia.position = Vector2(12, 10)
	pila.add_child(dia)
	var fase_pill := _pildora("", Tema.TINTA, Tema.TEXTO)
	fase_pill.anchor_left = 1.0
	fase_pill.anchor_right = 1.0
	fase_pill.offset_left = -118.0
	fase_pill.offset_top = 10.0
	fase_pill.offset_right = -12.0
	fase_pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pila.add_child(fase_pill)
	izq.add_child(tarjeta)
	for ln in lineas_jugador:  # obra de una línea del jugador: muestra su recorrido
		if ln["id"] == String(obra.get("linea", "")):
			var rec := _recorrido(ln)
			rec.name = "RecorridoLinea"
			izq.add_child(rec)
	var info := Tema.etiqueta("", 12, Color("#3C4A5A"))
	var nom := Tema.etiqueta("", 16, Tema.TINTA, true)
	var botones: Array[Button] = []
	var actualizar := func(f: int) -> void:
		nom.text = Idioma.t(String(fases[f - 1]["titulo"]))
		info.text = Idioma.t(String(fases[f - 1]["descripcion"]))
		fase_pill.text = Idioma.t(String(CORTAS[f - 1]))
		for i in range(5):
			var sel := i == f - 1
			var fondo := Tema.TINTA if sel else Color.WHITE
			for e in ["normal", "hover", "pressed"]:
				botones[i].add_theme_stylebox_override(e, Tema.caja(fondo, 12, Tema.TINTA, 2))
			for e in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
				botones[i].add_theme_color_override(e, Tema.TEXTO if sel else Tema.TINTA)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 6)
	for i in range(5):
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 2)
		var b := Tema.boton(str(i + 1), Color.WHITE, Tema.TINTA, 16, 46)
		b.pressed.connect(func() -> void:
			iso.ir_a(i + 1)
			actualizar.call(i + 1))
		botones.append(b)
		v.add_child(b)
		var l := Tema.etiqueta_corta(Idioma.t(String(CORTAS[i])), 10, Tema.GRIS_CLARO)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
		fila.add_child(v)
	medio.add_child(fila)
	var barra := ProgressBar.new()
	barra.show_percentage = false
	barra.custom_minimum_size = Vector2(0, 7)
	Movimiento.barra(barra, 100.0 * float(obra["dias_avanzados"]) / float(obra["dias_totales"]), 0.0)  # mejora #57: la barra se llena al abrir la ficha
	barra.add_theme_stylebox_override("background", Tema.caja(Color("#E0DACB"), 4))
	barra.add_theme_stylebox_override("fill", Tema.caja(Tema.ROJO, 4))
	medio.add_child(barra)
	var ficha := PanelContainer.new()
	ficha.add_theme_stylebox_override("panel", Tema.caja(Color.WHITE, 16, Tema.BORDE_CLARO, 1))
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 6)
	tv.add_child(nom)
	tv.add_child(info)
	var ap := 0.0
	for ef in obra["efectos_final"]:
		if String(ef["ind"]) == "aprobacion":  # antes sumaba también fiscal y riesgo de ejecución
			ap += float(ef["delta"])
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 8)
	chips.add_child(_chip("Empleo estimado", "+" + Tema.miles(roundi(float(obra["dias_totales"]) * 1.6 / 10.0) * 10), Color("#DDEFE6"), Color("#1F6B4A")))
	chips.add_child(_chip("Aprobación local", Tema.signo(ap), Color("#F7E7C4"), Color("#6F500C")))
	chips.add_child(_chip("Riesgo de retraso", Idioma.t("Bajo") if int(obra["retrasos"]) == 0 else Idioma.t("Medio"), Color("#F7D9D5"), Color("#9A3026")))
	tv.add_child(chips)
	var gob := texto_gobernador(ajuste_gobernador)
	if gob != "":
		var lg := Tema.etiqueta(gob, 11, Tema.TINTA)
		lg.name = "AjusteGobernador"
		tv.add_child(lg)
	tv.add_child(FilasUI.nota("Cifras ilustrativas"))
	ficha.add_child(tv)
	medio.add_child(ficha)
	if horizontal:
		var rec_h := izq.get_node_or_null("RecorridoLinea")
		if rec_h != null:  # escritorio: el recorrido va con la ficha, a la derecha (la obra usa todo el alto y la columna no queda vacía)
			rec_h.reparent(medio)
		var dos := HBoxContainer.new()
		dos.add_theme_constant_override("separation", 16)
		izq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		izq.size_flags_stretch_ratio = 1.3
		medio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dos.add_child(izq)
		dos.add_child(FilasUI.scroll(medio))
		dos.size_flags_vertical = Control.SIZE_EXPAND_FILL
		col.add_child(dos)
	else:
		medio.add_child(izq)
		medio.move_child(izq, 0)
		col.add_child(FilasUI.scroll(medio))  # con letra grande o pantalla baja el centro se desplaza; los botones quedan siempre al pie
	var acciones := HBoxContainer.new()
	acciones.add_theme_constant_override("separation", 8)
	var rep := Tema.boton("Reproducir obra", Color.WHITE, Tema.TINTA, 14, 52)
	for e in ["normal", "hover", "pressed"]:
		rep.add_theme_stylebox_override(e, Tema.caja(Color.WHITE, 18, Tema.TINTA, 2))
	rep.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rep.pressed.connect(func() -> void:
		iso.reproducir()
		actualizar.call(5))
	var ver := Barras.boton_jugar()
	ver.text = "Ver en el mapa 2D"
	ver.add_theme_font_size_override("font_size", 14)
	ver.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ver.pressed.connect(func() -> void:
		capa.queue_free()
		al_ver_mapa.call())
	var volver := Button.new()
	volver.text = "×"
	volver.name = "CerrarHito"
	volver.flat = true
	volver.add_theme_font_size_override("font_size", 26)
	volver.add_theme_color_override("font_color", Tema.TINTA)
	volver.anchor_left = 1.0
	volver.anchor_right = 1.0
	volver.offset_left = -56.0
	volver.offset_right = -8.0
	volver.offset_top = 30.0
	volver.offset_bottom = 78.0
	volver.pressed.connect(func() -> void:
		capa.queue_free()
		al_cerrar.call())
	capa.add_child(volver)
	acciones.add_child(rep)
	acciones.add_child(ver)
	col.add_child(acciones)
	actualizar.call(MotorObras.fase_de(obra))
	return Tapa.cubrir(capa)
