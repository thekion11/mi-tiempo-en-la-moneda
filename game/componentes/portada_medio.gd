class_name PortadaMedio
extends RefCounted
## Portada con estilo propio por medio (medios interactivos, 24-dic-2026; dueño: «dejar de ser tan simplistas, fijarse en los pequeños
## fotogramas»). Cada medio ficticio se reconoce de un vistazo, siempre con la paleta del juego: el diario de papel en crema con doble
## regla, el medio digital oscuro con su franja roja de investigación, el tabloide en oro con la mancheta en un bloque rojo, el diario
## económico en papel crema dorado con su línea de mercados, el noticiero de televisión con la franja «EN VIVO» y la radio regional con
## su dial y unas barras de sonido. Solo presentación: el titular, el tono y el medio salen de MotorPrensa.

const VIVO := "EN VIVO"


static func fondo(estilo: String) -> Color:
	## Color de fondo de la pieza de cada estilo.
	match estilo:
		"sobrio":
			return Tema.CREMA
		"tabloide":
			return Tema.ORO
		"economico":
			return Tema.CREMA.lerp(Tema.ORO, 0.22)
		"militante":
			return Tema.OCEANO
		"institucional":
			return FilasUI.HONDO
	return Tema.PANEL


static func tinta(estilo: String) -> Color:
	## Color del texto sobre ese fondo (contraste alto).
	return Tema.TINTA if estilo in ["sobrio", "tabloide", "economico"] else Tema.TEXTO


static func acento(estilo: String) -> Color:
	## Color propio del medio (sello, monograma, filo).
	match estilo:
		"militante", "tabloide", "institucional":
			return Tema.ROJO
		"economico", "regional":
			return Tema.ORO
	return Tema.TINTA


static func monograma(medio: String, estilo: String, lado: float = 44.0) -> Control:
	## Sello cuadrado con la inicial del medio, en sus colores (franja de relaciones y notas).
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(lado, lado)
	var sb := Tema.caja(fondo(estilo), 10, acento(estilo), 2)
	sb.content_margin_left = 0
	sb.content_margin_right = 0
	p.add_theme_stylebox_override("panel", sb)
	var nombre := TextosPrensa.nombre_medio(medio)
	var ini := nombre.replace("El ", "").replace("La ", "").replace("Radio ", "").replace("Canal ", "").left(1).to_upper()
	var l := _etq(ini, TitularDiario.fuente_cabecera(), roundi(lado * 0.5), tinta(estilo) if estilo != "sobrio" else Tema.ROJO)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


static func crear(motor: MotorTurno, t: Dictionary, texto: String, grande: bool, semana: int) -> PanelContainer:
	## Pieza de un medio: mancheta con su estilo, tono, titular y bajada. `grande` = la portada principal.
	var medio := String(t["medio"])
	var est := String(motor.mod.prensa.medio(medio).get("estilo", "sobrio"))
	var hoja := PanelContainer.new()
	hoja.name = "Portada" if grande else "Pieza_" + medio
	var sb := Tema.caja(fondo(est), 6 if est in ["sobrio", "economico"] else 12, acento(est) if est != "sobrio" else Tema.TINTA, 2 if est in ["sobrio", "tabloide", "militante"] else 1)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 12
	hoja.add_theme_stylebox_override("panel", sb)
	var v := FilasUI.col(5)
	v.add_child(_mancheta(medio, est, grande, semana))
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 6)
	var tipo := _etq(_rotulo(est), TitularDiario.fuente_cabecera(), 10, Tema.TINTA if est == "tabloide" else (Tema.ORO.darkened(0.5) if est == "economico" else acento(est)))  # oro oscuro: contraste sobre el papel
	tipo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tipo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fila.add_child(tipo)
	fila.add_child(chip(TextosPrensa.tono(String(t["tono"])), PanelPrensa.color_tono(String(t["tono"])), est in ["sobrio", "tabloide", "economico"]))
	v.add_child(fila)
	var tam := 24 if grande else 16
	var tit := _etq(texto.to_upper() if est == "tabloide" else texto, TitularDiario.fuente_titular(), tam + (2 if est == "tabloide" else 0), tinta(est))
	tit.name = "TitularPortada" if grande else "Titular_" + medio
	tit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if est == "militante":  # medio digital: el titular va junto a una franja roja vertical
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		var franja := ColorRect.new()
		franja.color = Tema.ROJO
		franja.custom_minimum_size = Vector2(4, 0)
		h.add_child(franja)
		tit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(tit)
		v.add_child(h)
	elif est == "institucional":  # noticiero: el titular en la franja inferior de la pantalla
		var banda := PanelContainer.new()
		var bs := Tema.caja(Tema.OCEANO, 6, Tema.CREMA.darkened(0.6), 1)
		banda.add_theme_stylebox_override("panel", bs)
		banda.add_child(tit)
		v.add_child(banda)
	else:
		v.add_child(tit)
	if est == "economico":
		v.add_child(_mercados(motor))
	elif est == "regional":
		v.add_child(_dial(motor, medio))
	hoja.add_child(v)
	return hoja


static func _rotulo(est: String) -> String:
	match est:
		"sobrio":
			return Idioma.t("EDICIÓN IMPRESA")
		"militante":
			return Idioma.t("INVESTIGACIÓN")
		"tabloide":
			return Idioma.t("¡EXCLUSIVO!")
		"economico":
			return Idioma.t("MERCADOS Y POLÍTICA")
		"institucional":
			return Idioma.t("NOTICIERO CENTRAL")
	return Idioma.t("AL AIRE DESDE EL SUR")


static func _mancheta(medio: String, est: String, grande: bool, semana: int) -> Control:
	## Cabecera del medio en su estilo.
	var nombre := TextosPrensa.nombre_medio(medio).to_upper()
	var tam := 18 if grande else 13
	match est:
		"tabloide":  # nombre en blanco sobre un bloque rojo
			var bloque := PanelContainer.new()
			var bs := Tema.caja(Tema.ROJO, 4)
			bs.content_margin_top = 2
			bs.content_margin_bottom = 2
			bloque.add_theme_stylebox_override("panel", bs)
			var l := _etq(nombre, TitularDiario.fuente_cabecera(), tam + 2, Tema.TEXTO)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # con letra grande baja de línea en vez de ensanchar la pantalla
			bloque.add_child(l)
			return bloque
		"institucional":  # sello del canal y «EN VIVO»
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 8)
			var l2 := _etq(nombre, TitularDiario.fuente_cabecera(), tam, Tema.TEXTO)
			l2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			h.add_child(l2)
			var vivo := chip(Idioma.t(VIVO), Tema.ROJO, true)
			vivo.name = "EnVivo"
			h.add_child(vivo)
			return h
	var v := FilasUI.col(2)
	var cab := _etq(nombre, TitularDiario.fuente_cabecera(), tam, tinta(est) if est != "sobrio" else Tema.TINTA)
	cab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if est in ["sobrio", "economico"] else HORIZONTAL_ALIGNMENT_LEFT
	cab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(cab)
	if est in ["sobrio", "economico"]:  # doble regla y la fecha de la edición
		v.add_child(_regla(2.0, tinta(est)))
		var ed := _etq(Idioma.t("SEMANA %d · EDICIÓN DEL LUNES") % semana, TitularDiario.fuente_cabecera(), 10, Tema.ROJO if est == "sobrio" else Tema.TINTA)
		ed.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ed.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(ed)
		v.add_child(_regla(1.0, tinta(est)))
	return v


static func _mercados(motor: MotorTurno) -> Control:
	## Línea de mercados del diario económico: crecimiento, inflación y desempleo de hoy (cifras del juego).
	var h := HFlowContainer.new()  # en 390 px las tres cifras no caben en una línea: bajan a la siguiente
	h.add_theme_constant_override("h_separation", 10)
	h.add_theme_constant_override("v_separation", 2)
	var nombres := {"crecimiento": Idioma.t("CRECIMIENTO"), "inflacion": Idioma.t("INFLACIÓN"), "desempleo": Idioma.t("DESEMPLEO")}
	for id: String in nombres:
		if not motor.economia.tiene(id):
			continue
		var l := _etq("%s %s %%" % [nombres[id], Tema.dec(motor.economia.valor(id))], TitularDiario.fuente_cabecera(), 10, Tema.TINTA)
		l.name = "Mercado_" + id
		h.add_child(l)
	return h


static func _dial(motor: MotorTurno, medio: String) -> Control:
	## Dial de la radio regional: frecuencia y barras de sonido que se mecen (quietas con «Reducir movimiento»).
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 3)
	var frec := 88.0 + float(Huella.fnv32(medio) % 200) / 10.0
	h.add_child(chip("%s FM" % Tema.dec(frec), Tema.ORO, true))
	var sep := Control.new()
	sep.custom_minimum_size = Vector2(6, 0)
	h.add_child(sep)
	for k in range(9):
		var b := ColorRect.new()
		b.color = Color(Tema.ORO, 0.85)
		b.custom_minimum_size = Vector2(4, 6 + (Huella.fnv32("%s:%d:%d" % [medio, k, motor.estado.turno_actual]) % 14))
		b.size_flags_vertical = Control.SIZE_SHRINK_END
		h.add_child(b)
		if Movimiento.intenso():
			Movimiento.mecer(b, 0.0, 2.0, 0.08 * k)
	return h


static func chip(texto: String, color: Color, sobre_claro: bool) -> Control:
	## Etiqueta corta en una píldora (tono, solidez, plazo, «EN VIVO»).
	var c := PanelContainer.new()
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var est := Tema.caja(Color(color, 0.22) if not sobre_claro else color, 9)
	est.content_margin_left = 8.0
	est.content_margin_right = 8.0
	est.content_margin_top = 2.0
	est.content_margin_bottom = 2.0
	c.add_theme_stylebox_override("panel", est)
	c.add_child(Tema.etiqueta_corta(texto, 11, (Tema.TINTA if color != Tema.ROJO else Tema.TEXTO) if sobre_claro else color, false, 600))
	return c


static func _etq(texto: String, fuente: Font, tam: int, color: Color) -> Label:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_override("font", fuente)
	l.add_theme_font_size_override("font_size", roundi(float(tam) * Ajustes.escala_texto()))
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func _regla(grosor: float, color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.custom_minimum_size = Vector2(0, grosor)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r
