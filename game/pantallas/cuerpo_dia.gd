class_name CuerpoDia
extends RefCounted
## Construcción del cuerpo de la pantalla del día (mapa con sus tarjetas, mano, Corrector, fila de botones y zona de
## paneles). Se separó de PantallaDia para mantenerla bajo el límite de 450 líneas (CLAUDE.md §3); asigna las
## referencias de la pantalla y conecta sus señales a los métodos de la pantalla.


const ANCHO_DERECHA := 178.0  # el riel de regiones y, en vertical, los accesos del equipo encima
const LIBRE_IZQ := 58.0  # hasta dónde llegan, al menos, los accesos de la izquierda en vertical
const ANCHO_PASTILLAS := 1100.0  # en horizontal, desde este ancho las pastillas con nombre caben sin pisar Chile
const COLUMNA_H := 520  # ancho de la columna derecha en el formato horizontal
const ALTO_COMPACTO := 700.0  # en horizontal, por debajo de este alto lógico la columna usa la disposición compacta (sin la fila «Tu mano», mano y Corrector más bajos)
const ALTO_MANO_BAJA := 168.0  # alto de la mano en pantalla baja (antes 198): el mapa gana ~30 px (§EF punto 6)
const ESCALA_MANO_BAJA := 0.82  # escala de las cartas en pantalla baja
const ESCALA_MANO_GRANDE := 1.25  # R2-interfaz: cartas en la columna derecha del escritorio horizontal
const ALTO_MANO_HOLGADA := 760.0  # alto lógico mínimo para las cartas grandes (en 1280×720 el botón principal quedaría bajo la barra)
const ALTO_MANO_GRANDE := 262.0  # alto de la mano con cartas al 125 % (214 × 1,25 ≈ 262 sin pisar la fila «Tu mano»)


static func construir(d: PantallaDia) -> Control:
	var horizontal := Disposicion.activa()  # escritorio ancho: el mapa ocupa todo el alto a la izquierda y la mano, el Corrector y los botones van en una columna a la derecha
	var corto := (Tema.pantalla_baja() and not horizontal) or (horizontal and d.get_viewport_rect().size.y < ALTO_COMPACTO)  # teléfono bajo (360×640 → 390×693 lógicos) o ventana de escritorio chica: todo cabe y el botón principal queda en pantalla
	var cuerpo := Control.new()
	cuerpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var vista: BoxContainer = HBoxContainer.new() if horizontal else VBoxContainer.new()
	vista.set_anchors_preset(Control.PRESET_FULL_RECT)
	vista.add_theme_constant_override("separation", 0)
	cuerpo.add_child(vista)
	d._mapa = MapaChile.new()
	d._mapa.custom_minimum_size = Vector2(420, 300) if horizontal else Vector2(0, 150 if corto else 290)
	d._mapa.size_flags_vertical = Control.SIZE_EXPAND_FILL
	d._mapa.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d._mapa.cargar_geo(d.geo)
	var fuera := TerritorioEpoca.aplicar(d._mapa, d.motor)  # R2: territorio de la época (regiones apagadas y sin rótulo de ciudad)
	for r in d.datos["regiones"]:  # al acercar el mapa se rotulan las regiones
		d._mapa.nombres[String(r["id"])] = NombreRegion.corto(String(r["nombre"]))  # rótulos del mapa: chips (#252)
	d._mapa.region_tocada.connect(d._on_region)
	vista.add_child(d._mapa)
	var col: BoxContainer = vista  # donde van la mano, el Corrector y los botones
	if horizontal:
		col = VBoxContainer.new()
		col.custom_minimum_size = Vector2(COLUMNA_H, 0)
		col.add_theme_constant_override("separation", 4)
		vista.add_child(col)
		var info := VBoxContainer.new()  # lo que en el teléfono queda oculto por falta de espacio: el evento del día y la región elegida
		info.size_flags_vertical = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 8)
		var mi := MarginContainer.new()
		mi.size_flags_vertical = Control.SIZE_EXPAND_FILL
		for lado in ["left", "right", "top"]:
			mi.add_theme_constant_override("margin_" + lado, 12)
		mi.add_child(info)
		info.add_child(Barras.tarjeta_evento(d._r))
		info.add_child(Barras.tarjeta_region(d._r))
		col.add_child(mi)
	d._mapa.x_centro_rel = 0.29
	d._mapa.estirar_x = 2.7  # más ancho que antes (2,3): las regiones se ven y se tocan mejor (pedido del usuario, 27-nov)
	if not horizontal:
		var col_tarjetas := VBoxContainer.new()  # las tarjetas de evento y región siguen armadas (textos para Nación y el telón), ocultas
		col_tarjetas.visible = false
		col_tarjetas.add_child(Barras.tarjeta_evento(d._r))
		col_tarjetas.add_child(Barras.tarjeta_region(d._r))
		d._mapa.add_child(col_tarjetas)
	d._mapa.leyenda = horizontal  # rápida #25: en vertical el riel ya dice el porcentaje; en horizontal sobra espacio y la escala de color ayuda
	d._mapa.margen_leyenda = 190.0  # a la izquierda del riel (178 px)
	d._riel = RielRegiones.new()  # riel de las 16 regiones (pedido del usuario del 27-nov, «Mapa A + riel»)
	d._riel.construir((d.datos["regiones"] as Array).filter(func(r: Dictionary) -> bool: return not fuera.has(String(r["id"]))))
	d._riel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var derecha := VBoxContainer.new()  # en vertical, los accesos del equipo van sobre el riel; Chile queda libre entre las dos columnas
	derecha.name = "ColumnaDerecha"
	derecha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	derecha.add_theme_constant_override("separation", 6)
	derecha.anchor_left = 1.0
	derecha.anchor_right = 1.0
	derecha.anchor_bottom = 1.0
	derecha.offset_left = -ANCHO_DERECHA - 8.0
	derecha.offset_right = -8.0
	derecha.offset_top = 8.0
	derecha.offset_bottom = -8.0
	d._riel.elegida.connect(func(id: String) -> void:
		d._on_region(id)
		d._mapa.acercar_a(id))
	d._riel.cambiar_capa.connect(func() -> void: SelectorCapas.abrir(d))
	d._riel.detalle.connect(func(id: String) -> void:
		if id == "metropolitana":
			d._abrir_urbano()
		else:  # issue #18: ficha propia de la región (aprobación, piso, obras y alcaldías); desde ella se puede ir a Nación
			d._on_region(id)
			d.add_child(FichaRegion.crear(d.motor, id, func() -> void: d._abrir_panel("nacion"), func(t: String) -> void: PanelGira.tras_gira(d, t))))
	var accesos := _accesos(d, corto)
	d._mapa.add_child(accesos)
	var ancho := horizontal and Disposicion.lienzo().x >= ANCHO_PASTILLAS  # una ventana de 1024 también usa las fichas: ahí las pastillas caen sobre el norte
	var equipo := _equipo(d, ancho)
	(d._mapa if ancho else derecha).add_child(equipo)
	derecha.add_child(d._riel)
	d._riel.get_v_scroll_bar().value_changed.connect(func(_v: float) -> void: d._mapa.queue_redraw())  # la línea punteada sigue a la fila elegida
	d._mapa.add_child(derecha)
	if not ancho:
		var encajar := func() -> void: _encajar(d._mapa, accesos)
		d._mapa.resized.connect(encajar)
		accesos.item_rect_changed.connect(encajar)  # en inglés «Neighbours» ensancha la columna
		encajar.call()
	var zonas := func() -> void:  # los nombres de ciudad no quedan bajo los botones redondos de las dos columnas
		var z: Array[Rect2] = []
		for c: Control in [accesos, derecha, equipo] if ancho else [accesos, derecha]:
			if c.size.y > 0.0:
				z.append(Rect2(c.position, c.size).grow(2.0))
		if z != d._mapa.zonas_rotulos:
			d._mapa.zonas_rotulos = z
			if d._mapa._mini != null:
				d._mapa._mini.acomodar()
			d._mapa.queue_redraw()
	accesos.item_rect_changed.connect(zonas)
	derecha.item_rect_changed.connect(zonas)
	equipo.item_rect_changed.connect(zonas)
	d.add_child(DeslizarPestanas.crear(d))  # #27: deslizar sobre la barra o la cabecera cambia de pestaña (nunca sobre el mapa ni la mano)
	var cab_mano := HBoxContainer.new()
	var mm := MarginContainer.new()
	mm.add_theme_constant_override("margin_left", 14)
	mm.add_theme_constant_override("margin_right", 14)
	mm.add_child(cab_mano)
	cab_mano.add_child(Tema.etiqueta_corta("Tu mano", 13, Tema.TEXTO, true))
	d._lbl_mov = Tema.etiqueta_corta("", 11, Tema.TEXTO_SUAVE)
	d._lbl_mov.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d._lbl_mov.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cab_mano.add_child(d._lbl_mov)
	mm.visible = not corto  # teléfono bajo: sin la fila «Tu mano» (los movimientos siguen en la pastilla) y el mapa supera el tercio (§5)
	col.add_child(mm)
	d._mano = ManoUI.new()
	var grande := horizontal and d.get_viewport_rect().size.y >= ALTO_MANO_HOLGADA  # R2-interfaz: con alto de sobra (escritorio), cartas un 25 % más grandes
	d._mano.custom_minimum_size = Vector2(0, ALTO_MANO_BAJA if corto else (ALTO_MANO_GRANDE if grande else 214))
	d._mano.escala = ESCALA_MANO_BAJA if corto else (ESCALA_MANO_GRANDE if grande else 1.0)  # 360×640: cartas al 82 % para que el mapa ocupe más de un tercio (§EF punto 6)
	d._mano.arriba = ALTO_MANO_BAJA - ManoUI.ALTO - 4.0 if corto else (ALTO_MANO_GRANDE - ManoUI.ALTO - 6.0 if grande else 46.0)  # en pantalla baja, la base de las cartas queda al pie de la mano
	d._mano.clip_contents = false
	d._mano.tocada.connect(d._on_carta)
	d._mano.arrastrada.connect(d._gesto_mano)  # deslizar hacia el mapa juega; soltar sobre el ícono izquierdo delega (PR-02)
	var fila_mano := HBoxContainer.new()  # ranura fija de cartas de tecnología a la izquierda de la mano (dueño, 7-dic-2026)
	fila_mano.add_theme_constant_override("separation", 0)
	fila_mano.add_child(RanuraTecnologia.crear(d.motor, func(msg: String) -> void: d._avisar(msg); d.accion_hecha.emit(); d._refrescar(), d._avisar))
	d._mano.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila_mano.add_child(d._mano)
	col.add_child(fila_mano)
	var corr := PanelContainer.new()
	corr.add_theme_stylebox_override("panel", Tema.caja(Tema.CREMA, 10, Color("#E8D9A8"), 1))
	d._lbl_corrector = RichTextLabel.new()
	d._lbl_corrector.bbcode_enabled = true
	d._lbl_corrector.fit_content = false  # alto fijo (66 px del panel): el texto largo se recorta, nunca empuja el botón principal
	d._lbl_corrector.scroll_active = false
	d._lbl_corrector.custom_minimum_size = Vector2(330, 0)
	d._lbl_corrector.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d._lbl_corrector.add_theme_color_override("default_color", Tema.TINTA)
	d._lbl_corrector.add_theme_font_override("normal_font", Tema.fuente_texto(400))
	d._lbl_corrector.add_theme_font_override("bold_font", Tema.fuente_texto(800))
	d._lbl_corrector.add_theme_font_size_override("normal_font_size", 10)
	d._lbl_corrector.add_theme_font_size_override("bold_font_size", 10)
	corr.custom_minimum_size = Vector2(0, 50 if corto else (72 if horizontal else 66))  # alto fijo: el botón principal no se mueve
	var fila_corr := HBoxContainer.new()  # Corrector y, a su derecha, «Cambiar» la carta elegida (§DF)
	d._lbl_corrector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d._lbl_corrector.custom_minimum_size = Vector2(250, 0)
	fila_corr.add_child(d._lbl_corrector)
	var b_cambio := Tema.boton("Cambiar", Tema.PANEL, Tema.CREMA, 11, 44)
	b_cambio.custom_minimum_size.x = maxf(76.0, b_cambio.custom_minimum_size.x)  # R1: con letra grande, lo que pida la palabra
	b_cambio.tooltip_text = "Cambiar la carta elegida por otra del mazo (1 movimiento)"
	b_cambio.pressed.connect(func() -> void: AccionesRapidas.cambiar_carta(d))
	fila_corr.add_child(b_cambio)
	corr.add_child(fila_corr)
	if corto:  # pantalla baja: el botón de 44 px cabe en los 50 px del Corrector sin quitarle alto al mapa
		var sb_corr := corr.get_theme_stylebox("panel").duplicate() as StyleBox
		sb_corr.content_margin_top = 3.0
		sb_corr.content_margin_bottom = 3.0
		corr.add_theme_stylebox_override("panel", sb_corr)
	var mc := MarginContainer.new()
	mc.add_theme_constant_override("margin_left", 12)
	mc.add_theme_constant_override("margin_right", 12)
	mc.add_child(corr)
	col.add_child(mc)
	var acciones := HBoxContainer.new()
	acciones.add_theme_constant_override("separation", 8)
	d._btn_deleg = Barras.boton_redondo("person")
	d._btn_deleg.pressed.connect(d._delegar)
	d._badge = Tema.etiqueta_corta("", 10, Tema.ORO, true)
	d._badge.position = Vector2(36, 34)
	d._btn_deleg.add_child(d._badge)
	d._btn_jugar = Barras.boton_jugar()  # botón del medio: avanzar la semana (PR-02); las cartas se juegan deslizándolas o tocándolas dos veces
	d._btn_jugar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d._btn_jugar.clip_text = true
	d._btn_jugar.pressed.connect(d._avanzar)
	Movimiento.halo(d._btn_jugar)  # el botón principal respira; su rectángulo no cambia
	var libre := Control.new()  # la esquina inferior derecha queda vacía a propósito
	libre.custom_minimum_size = Vector2(54, 54)
	acciones.add_child(d._btn_deleg)
	acciones.add_child(d._btn_jugar)
	acciones.add_child(libre)
	var ma := MarginContainer.new()
	ma.add_theme_constant_override("margin_left", 12)
	ma.add_theme_constant_override("margin_right", 12)
	ma.add_theme_constant_override("margin_top", 2 if corto else 6)
	ma.add_theme_constant_override("margin_bottom", 2 if corto else 6)
	ma.add_child(acciones)
	col.add_child(ma)
	d._zona_panel = PanelContainer.new()
	d._zona_panel.add_theme_stylebox_override("panel", Tema.caja(Tema.OCEANO, 0))
	d._zona_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	d._zona_panel.visible = false
	cuerpo.add_child(d._zona_panel)
	return cuerpo


static func _encajar(mapa: MapaChile, accesos: Control) -> void:
	## En vertical, Chile ocupa justo el espacio entre los accesos de la izquierda y la columna de la derecha.
	var izq := maxf(LIBRE_IZQ, accesos.position.x + accesos.size.x + 2.0)
	var libre := mapa.size.x - izq - ANCHO_DERECHA - 16.0
	if libre <= 0.0 or mapa.size.y <= 16.0:
		return
	mapa.x_centro_rel = (izq + 4.0 + libre * 0.5) / mapa.size.x
	mapa.estirar_x = clampf(libre / mapa.ancho_natural(), 2.0, 3.0)
	mapa.queue_redraw()


static func _accesos(d: PantallaDia, corto: bool) -> Control:
	## Accesos directos sobre la esquina superior izquierda del mapa (prueba del 03-dic-2026, críticas 1 y 6; issues #99 y #100):
	## «Transporte público» abre el mapa del Metro y «Mundo» abre Nación › Mundo, también en campaña.
	var caja := VBoxContainer.new()
	caja.name = "AccesosMapa"
	caja.add_theme_constant_override("separation", 0 if corto else 6)  # en pantalla baja, los cuatro caben en el alto del mapa; R2-interfaz: con rótulo bajo cada botón (antes 12 sin rótulo; «separa un poco los botones»)
	caja.position = Vector2(8, 8)
	var b_tr := Barras.boton_redondo("train")
	b_tr.name = "BotonTransporte"
	b_tr.tooltip_text = "Transporte público (Metro y trenes)"
	b_tr.pressed.connect(d._abrir_urbano)
	b_tr.visible = Desbloqueos.visible(d.motor, "comite")  # R2: sin Metro ni trenes de hoy antes de 1968 (cáscara de época)
	var b_mu := Barras.boton_redondo("globe")
	b_mu.name = "AccesoMundo"
	b_mu.visible = Desbloqueos.visible(d.motor, "mundo")  # §DW
	b_mu.tooltip_text = "Mundo: países, visitas y organismos"
	b_mu.pressed.connect(func() -> void:
		d.set_meta("vista_nacion", 4)
		d._abrir_panel("nacion")
		d.remove_meta("vista_nacion"))
	var b_co := Barras.boton_redondo("map")  # lista de bots #6 / #121: acceso directo al mapa del continente
	b_co.name = "AccesoContinente"
	b_co.visible = Desbloqueos.visible(d.motor, "continente")
	b_co.tooltip_text = "Continente: Sudamérica y relaciones con los vecinos"
	b_co.pressed.connect(func() -> void:
		d.set_meta("vista_nacion", 1)
		d._abrir_panel("nacion")
		d.remove_meta("vista_nacion"))
	var b_bu := Barras.boton_redondo("card")  # #32: buscador de cartas por texto (solo lectura)
	b_bu.name = "AccesoBuscar"
	b_bu.tooltip_text = "Buscar cartas por texto"
	b_bu.pressed.connect(func() -> void: d._capa.add_child(BuscadorCartas.crear(d.motor)))
	for par: Array in [[b_tr, "Metro"], [b_co, "Vecinos"], [b_mu, "Mundo"], [b_bu, "Buscar"]]:
		(par[0] as Button).custom_minimum_size = Vector2(48, 44 if corto else 48)  # zona táctil de 48 dp (ítem 222)
		caja.add_child(_rotulado(par[0], String(par[1])))
	return caja


static func _equipo(d: PantallaDia, horizontal: bool) -> Control:
	## §FB: el equipo, las redes y lo que espera tu respuesta, sin tapar Chile. En horizontal, pastillas con nombre entre el mapa y el riel; en
	## vertical, fichas chicas (ícono, nombre y globo) de a cuatro por fila sobre el riel.
	BotonPastilla.compacta = not horizontal
	var equipo: Container
	if horizontal:
		equipo = VBoxContainer.new()
		equipo.add_theme_constant_override("separation", 6)
		equipo.anchor_left = 1.0
		equipo.anchor_right = 1.0
		equipo.offset_left = -300.0  # el riel empieza a 186 px del borde derecho; la pastilla de Redes mide 112 px
		equipo.offset_right = -188.0
		equipo.offset_top = 8.0
		equipo.grow_horizontal = Control.GROW_DIRECTION_BEGIN  # si la pastilla crece (inglés), crece hacia la izquierda y no tapa el riel
	else:
		var grilla := GridContainer.new()
		grilla.columns = 4
		grilla.add_theme_constant_override("h_separation", 0)
		grilla.add_theme_constant_override("v_separation", 2)
		equipo = grilla
	equipo.name = "AccesosEquipo"
	var b_de := Despacho.boton(d)  # §FB: menús como charla con el equipo
	var b_re := BotonPastilla.crear("people", Idioma.t("Redes"))  # §FB y dueño, 16-dic-2026: con nombre y lo pendiente a la vista
	b_re.name = "AccesoRedes"
	b_re.visible = d.motor.redes.activa() and Desbloqueos.visible(d.motor, "redes")
	b_re.tooltip_text = "Redes sociales: el muro de la semana"
	b_re.pressed.connect(func() -> void: Despacho.ir_nacion(d, 2))
	var b_ob := ObjetivosHistoria.pastilla(d)  # modo historia (ronda 13): los objetivos del escenario, siempre a la vista
	if b_ob != null:
		b_ob.size_flags_horizontal = Control.SIZE_SHRINK_END
		equipo.add_child(b_ob)
	b_re.size_flags_horizontal = Control.SIZE_SHRINK_END
	equipo.add_child(b_re)  # Redes arriba: lo primero que se ve sobre Argentina
	var b_dr := PanelDiaRed.pastilla(d)  # un día difícil o un imprevisto en la obra de una de tus líneas, solo mientras espera tu respuesta
	b_dr.size_flags_horizontal = Control.SIZE_SHRINK_END
	equipo.add_child(b_dr)
	var b_fo := PanelFoco.pastilla(d)  # r17: foco de la semana, solo en las semanas sin decisiones en pantalla
	b_fo.size_flags_horizontal = Control.SIZE_SHRINK_END
	equipo.add_child(b_fo)
	var b_ru := SeccionRuta.pastilla(d)  # §HR: el paso de la hoja de ruta y sus semanas (desde la semana de apertura)
	b_ru.size_flags_horizontal = Control.SIZE_SHRINK_END
	equipo.add_child(b_ru)
	var b_in := PanelIndulto.pastilla(d)  # §IN: carpeta de indulto, solo mientras hay algo que leer
	b_in.size_flags_horizontal = Control.SIZE_SHRINK_END
	equipo.add_child(b_in)
	var b_ci := PanelCiudadanos.pastilla(d)  # §VC: cartas de los vecinos, solo mientras esperan
	b_ci.size_flags_horizontal = Control.SIZE_SHRINK_END
	equipo.add_child(b_ci)
	var b_no := PanelNoche.pastilla(d)  # r18: La Moneda de noche, solo la semana en que alguien te busca
	b_no.size_flags_horizontal = Control.SIZE_SHRINK_END
	equipo.add_child(b_no)
	b_de.custom_minimum_size = Vector2(48, 48)
	var r_de: Control = b_de
	if horizontal:
		r_de = _rotulado(b_de, "Equipo")  # R2-interfaz: el botón redondo con su nombre debajo
		r_de.size_flags_horizontal = Control.SIZE_SHRINK_END
	else:
		var cara: PersonajePixel = b_de.get_node("Cara")
		cara.escala = 1
		cara.position = Vector2(10.0, 5.0)
		BotonPastilla.rotular(b_de, Idioma.t("Equipo"))
	equipo.add_child(r_de)
	return equipo


static func _rotulado(b: Button, rotulo: String) -> Control:
	## R2-interfaz (evaluación: «los 4 íconos redondos sobre el mapa no tienen rótulo»): el botón con su nombre corto debajo, con
	## contorno oscuro para leerse sobre el mapa. Si el botón se oculta (entrada gradual, §DV), el rótulo se va con él.
	var v := VBoxContainer.new()
	v.name = "Rotulo_" + String(b.name)
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(b)
	var l := Tema.etiqueta_corta(rotulo, 10, Tema.CREMA, false, 700)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size.x = 48.0
	l.add_theme_constant_override("outline_size", 4)
	l.add_theme_color_override("font_outline_color", Tema.OCEANO)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(l)
	b.accessibility_name = Idioma.t(b.tooltip_text) if b.tooltip_text != "" else Idioma.t(rotulo)
	v.visible = b.visible
	b.visibility_changed.connect(func() -> void: v.visible = b.visible)
	return v

