class_name PanelPrensa
extends RefCounted
## Prensa y encuestas (dueño, 14-dic-2026: «Encuestas y prensa: titulares semanales que reaccionan a tus decisiones, con medios de distinta
## línea editorial»). Vive en Nación › Redes, con tres pestañas: «Muro» (las redes de siempre, PanelRedes), «Prensa» (la portada de El
## Vocero Nacional, los titulares de los otros medios con su línea y su tono, la columna de opinión y las ediciones anteriores) y
## «Encuestas» (PanelEncuestas). Solo presentación: todo lo decide MotorPrensa. Fuera del gobierno no hay prensa y queda solo el muro.

const PESTANAS := ["Muro", "Prensa", "Encuestas"]
static var pestana_inicial := 0  # la elige quien abre la vista (el Despacho abre «Prensa»); se usa una vez


static func crear_vista(motor: MotorTurno, al_cambiar: Callable) -> Control:
	## Vista «Redes» de Nación: el muro solo, o las tres pestañas si hay prensa (gobierno).
	var ini := pestana_inicial
	pestana_inicial = 0
	if not motor.mod.prensa.activa():
		return PanelRedes.crear(motor, al_cambiar)
	var caja := FilasUI.col(8)
	caja.name = "VistaRedesPrensa"
	caja.size_flags_vertical = Control.SIZE_EXPAND_FILL
	caja.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 6)
	caja.add_child(fila)
	var vistas: Array = [PanelRedes.crear(motor, al_cambiar), null, null]
	var botones: Array[Button] = []
	var mostrar := func(k: int) -> void:
		if vistas[k] == null:
			vistas[k] = crear(motor) if k == 1 else PanelEncuestas.crear(motor)
			caja.add_child(vistas[k])
		for j in range(vistas.size()):
			if vistas[j] != null:
				(vistas[j] as Control).visible = j == k
		for j in range(botones.size()):
			Tema.colorear(botones[j], Tema.ORO if j == k else Tema.PANEL, Tema.TINTA if j == k else Tema.TEXTO)
	for k in range(PESTANAS.size()):
		var b := Tema.boton(Idioma.t(String(PESTANAS[k])), Tema.PANEL, Tema.TEXTO, 13, 44)
		b.name = "Pestana" + PESTANAS[k]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(mostrar.bind(k))
		botones.append(b)
		fila.add_child(b)
	caja.add_child(vistas[0])
	mostrar.call(clampi(ini, 0, 2))
	return caja


static func color_tono(t: String) -> Color:
	## Verde a favor, rojo en contra, gris neutral (la escala de aprobación de la paleta).
	return Tema.bien() if t == "favorable" else (Tema.mal() if t == "hostil" else Tema.TEXTO_SUAVE)


static func estilo(motor: MotorTurno, medio: String) -> String:
	return String(motor.mod.prensa.medio(medio).get("estilo", "sobrio"))


static func texto_titular(motor: MotorTurno, t: Dictionary) -> String:
	## Titular ya armado de un medio (TextosPrensa con el estilo del medio). La «ref» del estado va en español (no cambia con el
	## idioma): se traduce aquí, antes de ponerla en la plantilla.
	var r := String(t.get("ref", ""))
	if r != "" and not r.begins_with("@") and Idioma.ref(r) != r:
		t = t.duplicate()
		t["ref"] = Idioma.ref(r)
	return TextosPrensa.titular(t, estilo(motor, String(t["medio"])))


static func crear(motor: MotorTurno) -> Control:
	## Pestaña «Prensa»: portada, titulares de los demás medios, columna, influencia y ediciones anteriores.
	var col := FilasUI.col(10)
	col.name = "PanelPrensa"
	if motor.mod.nemesis.visible():  # rival con nombre (r13): su fuerza y su declaración, arriba de la portada
		col.add_child(TarjetaRival.crear(motor))
	var ed := motor.mod.prensa.ultima()
	if ed.is_empty():
		col.add_child(FilasUI.vacio(Idioma.t("La prensa publica su primera edición al empezar la semana de gobierno."), "people"))
	else:
		var tits: Array = motor.mod.prensa.titulares(ed)
		col.add_child(_portada(motor, ed, tits[0]))
		var ancho := Disposicion.activa()
		var rejilla := GridContainer.new()
		rejilla.columns = 2 if ancho else 1
		rejilla.add_theme_constant_override("h_separation", 10)
		rejilla.add_theme_constant_override("v_separation", 10)
		rejilla.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for i in range(1, tits.size()):
			var tj := _tarjeta_medio(motor, tits[i])
			tj.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rejilla.add_child(tj)
		col.add_child(rejilla)
		if not (ed["columna"] as Dictionary).is_empty():
			col.add_child(_columna(motor, ed["columna"]))
		if float(ed["efecto"]) < 0.0:
			var inf := Tema.etiqueta(Idioma.t("Los medios críticos amplificaron las malas noticias: aprobación %s esta semana.") % Tema.dec_signo(float(ed["efecto"]), 2), 12, FilasUI.ROJO_TEXTO, false, 600)
			inf.name = "InfluenciaPrensa"
			col.add_child(inf)
		col.add_child(Tema.etiqueta("La relación con cada periodista (sus charlas y las decisiones de su agenda) cambia cómo te trata su medio.", 11, Tema.TEXTO_SUAVE))
		var previas := motor.mod.prensa.ediciones()
		if previas.size() > 1:
			col.add_child(FilasUI.titulo("Ediciones anteriores"))
			for k in range(previas.size() - 2, maxi(-1, previas.size() - 6), -1):
				var pe: Dictionary = previas[k]
				var t0: Dictionary = motor.mod.prensa.titulares(pe)[0]
				var fila := FilasUI.col(2)
				fila.add_child(Tema.etiqueta_corta(Idioma.t("Semana %d · %s") % [int(pe["turno"]), TextosPrensa.nombre_medio(String(t0["medio"]))], 11, Tema.TEXTO_SUAVE, false, 600))
				fila.add_child(Tema.etiqueta(texto_titular(motor, t0), 13, Tema.TEXTO))
				col.add_child(FilasUI.tarjeta(fila, Color(Tema.PANEL, 0.55)))
	col.add_child(FilasUI.nota("Medios, periodistas y titulares ficticios."))
	return FilasUI.scroll(col)


static func _portada(motor: MotorTurno, ed: Dictionary, t: Dictionary) -> Control:
	## Portada del diario principal: mancheta, edición, titular grande y el tono, en papel crema.
	var hoja := PanelContainer.new()
	hoja.name = "Portada"
	var sb := Tema.caja(Tema.CREMA, 6, Tema.TINTA, 2)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 12
	hoja.add_theme_stylebox_override("panel", sb)
	var v := FilasUI.col(5)
	var cab := _etq(TextosPrensa.nombre_medio(String(t["medio"])).to_upper(), TitularDiario.fuente_cabecera(), 17, Tema.TINTA)
	cab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(cab)
	v.add_child(_regla(2.0))
	var info := HBoxContainer.new()
	var ed_l := _etq(Idioma.t("SEMANA %d · EDICIÓN DEL LUNES") % int(ed["turno"]), TitularDiario.fuente_cabecera(), 10, Tema.ROJO)
	ed_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(ed_l)
	info.add_child(_chip(TextosPrensa.tono(String(t["tono"])), color_tono(String(t["tono"])), true))
	v.add_child(info)
	v.add_child(_regla(1.0))
	var tit := _etq(texto_titular(motor, t), TitularDiario.fuente_titular(), 24, Tema.TINTA)
	tit.name = "TitularPortada"
	tit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(tit)
	var md := TextosPrensa.medio(String(t["medio"]))
	var baj := _etq("%s · %s. %s" % [Idioma.t(String(md.get("tipo", ""))), Idioma.t(String(md.get("linea", ""))), _periodista(motor, String(t["medio"]))], TitularDiario.fuente_bajada(), 12, Tema.GRIS_CLARO)
	baj.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(baj)
	hoja.add_child(v)
	return hoja


static func _periodista(motor: MotorTurno, medio: String) -> String:
	var per := String(motor.mod.prensa.medio(medio).get("personaje", ""))
	if per == "":
		return ""
	var nombre := String(motor.mod.profundidad.ficha(per).get("nombre", ""))
	return "" if nombre == "" else Idioma.t("%s, relación %d/100.") % [nombre, roundi(motor.mod.prensa.relacion(per))]


static func _tarjeta_medio(motor: MotorTurno, t: Dictionary) -> Control:
	## Titular de un medio: nombre en mancheta, línea editorial, tono y el titular en grande.
	var md := TextosPrensa.medio(String(t["medio"]))
	var v := FilasUI.col(4)
	var cab := HBoxContainer.new()
	cab.add_theme_constant_override("separation", 6)
	var nom := _etq(String(md.get("nombre", t["medio"])).to_upper(), TitularDiario.fuente_cabecera(), 12, Tema.ORO)
	nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nom.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cab.add_child(nom)
	cab.add_child(_chip(TextosPrensa.tono(String(t["tono"])), color_tono(String(t["tono"])), false))
	v.add_child(cab)
	var tit := Tema.etiqueta(texto_titular(motor, t), 15, Tema.TEXTO, false, 600)
	tit.name = "Titular_" + String(t["medio"])
	v.add_child(tit)
	var pie := "%s · %s" % [Idioma.t(String(md.get("linea", ""))), Idioma.t(String(md.get("tipo", "")))]
	var per := _periodista(motor, String(t["medio"]))
	v.add_child(Tema.etiqueta(pie + ("" if per == "" else " · " + per), 11, Tema.TEXTO_SUAVE))
	var p := FilasUI.tarjeta(v, Tema.PANEL, Color(color_tono(String(t["tono"])), 0.55))
	return p


static func _columna(motor: MotorTurno, c: Dictionary) -> Control:
	var tx := TextosPrensa.columna(c)
	var v := FilasUI.col(4)
	v.add_child(Tema.etiqueta_corta("COLUMNA DE OPINIÓN", 11, Tema.ORO, true))
	var tit := Tema.etiqueta(Idioma.t(String(tx["titulo"])), 17, Tema.TEXTO, true)
	tit.name = "TituloColumna"
	v.add_child(tit)
	var autor := String(motor.mod.profundidad.ficha(String(c["autor"])).get("nombre", ""))
	v.add_child(Tema.etiqueta(Idioma.t("Por %s, en %s") % [autor, TextosPrensa.nombre_medio(String(c["medio"]))], 11, Tema.TEXTO_SUAVE, false, 600))
	v.add_child(Tema.etiqueta(String(tx["cuerpo"]), 13, Tema.TEXTO))
	return FilasUI.tarjeta(v, FilasUI.HONDO, Color(Tema.ORO, 0.5))


static func _chip(texto: String, color: Color, sobre_claro: bool) -> Control:
	var chip := PanelContainer.new()
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var est := Tema.caja(Color(color, 0.22) if not sobre_claro else color, 9)
	est.content_margin_left = 8.0
	est.content_margin_right = 8.0
	est.content_margin_top = 2.0
	est.content_margin_bottom = 2.0
	chip.add_theme_stylebox_override("panel", est)
	chip.add_child(Tema.etiqueta_corta(texto, 11, Tema.TINTA if sobre_claro else color, false, 600))
	return chip


static func _etq(texto: String, fuente: Font, tam: int, color: Color) -> Label:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_override("font", fuente)
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func _regla(grosor: float) -> ColorRect:
	var r := ColorRect.new()
	r.color = Tema.TINTA
	r.custom_minimum_size = Vector2(0, grosor)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r
