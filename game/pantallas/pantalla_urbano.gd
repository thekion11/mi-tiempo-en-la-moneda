class_name PantallaUrbano
extends RefCounted
## Mapa urbano de Gran Santiago (tema claro): filtros por tipo, líneas, propuesta punteada y hoja inferior "Obras en curso".

const FILTROS := [["Metro", ["transportes", "comite"], Color("#1F7A5C"), Color("#DDEFE6"), "train"], ["Vivienda", ["vivienda"], Color("#B7791F"), Color("#F7E7C4"), "home"],
		["Cárceles", ["seguridad", "justicia"], Color("#216EA9"), Color("#DEE5F5"), "grid"], ["Energía", ["energia"], Color("#C9A100"), Color("#FBF0B8"), "bolt"]]


static func _categoria_de(motor: MotorTurno, obra: Dictionary) -> String:
	if String(obra.get("propuesta", "")) != "":
		return "transportes"
	var id := String(obra["carta_id"])
	return String(motor._cartas_por_id[id]["categoria"]) if motor._cartas_por_id.has(id) else ""


static func _trazado_de(motor: MotorTurno, obra: Dictionary) -> Array:
	## Recorrido de la línea (o de la ampliación) que construye la obra; [] si no es una línea del jugador.
	for ln in motor.estado.lineas_jugador:
		if String(obra.get("linea", "")) != "" and String(ln["id"]) == String(obra["linea"]):
			var amplia: Array = ln.get("ampliaciones", [])
			return amplia[0]["trazado"] if obra.has("ampliacion") and not amplia.is_empty() else ln["trazado"]
	return []


static func _trazado_propuesta(motor: MotorTurno) -> Array:
	## Vista previa de una propuesta abierta (aún sin aprobar). Las líneas ya aprobadas se dibujan como líneas del jugador.
	for pid in motor.estado.propuestas_abiertas:
		return motor.catalogo_propuestas[pid]["variantes"][0]["trazado"]
	return []


static func crear(motor: MotorTurno, urbano: Dictionary, al_volver: Callable, al_abrir_obra: Callable, al_trazar: Callable = Callable()) -> Control:
	var capa := ColorRect.new()
	capa.color = Tema.FONDO_CLARO
	capa.set_anchors_preset(Control.PRESET_FULL_RECT)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 16
	col.offset_right = -16
	col.offset_top = Tema.margen_superior() + 8.0  # zona segura del teléfono (antes 40 fijos)
	col.offset_bottom = -12.0 if Disposicion.activa() else 0.0
	col.add_theme_constant_override("separation", 10)
	capa.add_child(col)
	var cab := HBoxContainer.new()
	var tit := VBoxContainer.new()
	tit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tit.add_theme_constant_override("separation", -2)
	tit.add_child(Tema.etiqueta_corta("MAPA NACIONAL › REGIÓN METROPOLITANA", 10, Tema.GRIS_CLARO, false, 700))
	tit.add_child(Tema.etiqueta_corta("Gran Santiago", 26, Tema.TINTA, true))
	cab.add_child(tit)
	var atras := Tema.boton("Salir", Color.WHITE, Tema.TINTA, 13, 44)
	for e in ["normal", "hover", "pressed"]:
		atras.add_theme_stylebox_override(e, Tema.caja(Color.WHITE, 12, Tema.TINTA, 2))
	atras.custom_minimum_size = Vector2(54, 44)
	atras.pressed.connect(func() -> void:
		capa.queue_free()
		al_volver.call())
	var vista := Tema.boton("Esquema", Color.WHITE, Tema.TINTA, 12, 44)
	for e in ["normal", "hover", "pressed"]:
		vista.add_theme_stylebox_override(e, Tema.caja(Color.WHITE, 12, Tema.TINTA, 2))
	vista.custom_minimum_size = Vector2(88, 44)
	cab.add_child(vista)
	cab.add_child(atras)
	col.add_child(cab)
	var mapa := UrbanoMapa.new()
	mapa.custom_minimum_size = Vector2(0, 250)
	mapa.size_flags_vertical = Control.SIZE_EXPAND_FILL  # el mapa se agranda en vez de dejar un hueco bajo las obras
	var hoja := VBoxContainer.new()
	hoja.add_theme_constant_override("separation", 8)
	var estado := {"filtro": 0}
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 6)
	var botones: Array[Button] = []
	var refrescar := Callable()
	var refs := {"f": refrescar}
	for i in range(FILTROS.size()):
		var b := Tema.boton(String(FILTROS[i][0]), Color.WHITE, Tema.TINTA, 13, 44)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			estado["filtro"] = i
			refs["f"].call())
		botones.append(b)
		chips.add_child(b)
	col.add_child(chips)
	var trenes := Tema.boton("Trenes de EFE: Santiago · Valparaíso · Concepción  ›", Color.WHITE, Tema.TINTA, 12, 44)  # issue #113
	trenes.name = "BotonTrenesEFE"
	for e in ["normal", "hover", "pressed"]:
		trenes.add_theme_stylebox_override(e, Tema.caja(Color.WHITE, 12, Color("#C9C2B0"), 1))
	trenes.pressed.connect(func() -> void: capa.add_child(PantallaTrenes.crear()))
	var accesos := HFlowContainer.new()  # si no caben en una fila (letra grande, celular angosto), pasan a otra: el mapa no se sale
	accesos.add_theme_constant_override("h_separation", 8)
	accesos.add_theme_constant_override("v_separation", 6)
	var atajos: Array[Button] = []
	if al_trazar.is_valid() and motor.estado.etapa == "gobierno" and motor.mod.lineas.activo():
		var trazar := Tema.boton("Traza una línea  ›", Tema.ORO, Tema.TINTA, 13, 44)
		trazar.name = "TrazarLinea"
		trazar.pressed.connect(func() -> void:
			capa.queue_free()
			al_trazar.call())
		atajos.append(trazar)
	if PantallaRed.hay(motor):  # «Tus líneas» solo aparece cuando ya creaste una línea (idea 3 de «Prepara las cinco», 26-dic-2026)
		var red := Tema.boton("Tus líneas  ›", Tema.ORO, Tema.TINTA, 13, 44)
		red.name = "BotonTuRed"
		red.pressed.connect(func() -> void: capa.add_child(PantallaRed.crear(motor)))
		atajos.append(red)
	if not atajos.is_empty():
		trenes.text = Idioma.t("Trenes  ›") if atajos.size() == 2 else Idioma.t("Trenes de EFE  ›")
	atajos.append(trenes)
	for b in atajos:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		accesos.add_child(b)
	if not Disposicion.activa():  # teléfono: bajo los filtros; escritorio: arriba de la columna de obras (el mapa conserva su alto)
		col.add_child(accesos)
	var izq: BoxContainer = col  # el mapa con su leyenda y notas
	var der: BoxContainer = col  # el panel de obras
	var horizontal := Disposicion.activa()
	if horizontal:  # escritorio ancho: el mapa grande a la izquierda y las obras a la derecha
		var cuerpo := HBoxContainer.new()
		cuerpo.add_theme_constant_override("separation", 14)
		cuerpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
		izq = VBoxContainer.new()
		izq.add_theme_constant_override("separation", 6)
		izq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		der = VBoxContainer.new()
		der.custom_minimum_size = Vector2(400.0, 0)
		cuerpo.add_child(izq)
		cuerpo.add_child(der)
		col.add_child(cuerpo)
	UrbanoBase.propias = motor.estado.lineas_jugador
	UrbanoBase.por_tramo = RedCrecimiento.con_tramo(motor)
	UrbanoBase.fecha_iso = Barras.fecha_iso(motor.catalogo_leyes, motor.estado.etapa, motor.estado.turno_actual, motor.estado.dia_actual, motor.estado.ciclo, motor.estado.dias_carrera, bool(motor.estado.partido.get("semana_partido", false)))
	UrbanoBase.aperturas = LineasReales.aperturas(motor)
	var leyenda := LeyendaMetro.new()
	leyenda.compacta = true  # una fila deslizable y las notas bajo el mapa: el mapa gana alto, como en la maqueta
	var notas := VBoxContainer.new()
	notas.add_theme_constant_override("separation", 0)
	leyenda.notas_aparte = notas
	leyenda.cambiado.connect(mapa.queue_redraw)
	izq.add_child(leyenda)
	izq.add_child(mapa)
	izq.add_child(notas)
	var panel := PanelContainer.new()
	var sb := Tema.caja(Color.WHITE, 22, Tema.BORDE_CLARO, 1)
	sb.content_margin_bottom = 20
	panel.add_theme_stylebox_override("panel", sb)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL if horizontal else Control.SIZE_SHRINK_END
	var sc_hoja := ScrollContainer.new()  # con letra grande o pantalla baja la lista se desplaza: el mapa conserva su alto y nada se sale
	sc_hoja.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	hoja.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc_hoja.add_child(hoja)
	sc_hoja.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(sc_hoja)
	der.add_child(panel)
	if horizontal:
		der.add_child(accesos)
		der.move_child(accesos, 0)
	var ajustar_alto := func() -> void:
		sc_hoja.custom_minimum_size.y = 0.0 if horizontal else minf(hoja.get_combined_minimum_size().y, Tema.alto_util() * 0.34)
	hoja.minimum_size_changed.connect(ajustar_alto)
	vista.pressed.connect(func() -> void:  # alterna entre el mapa de calles y el plano esquemático del Metro
		mapa.modo_esquema = not mapa.modo_esquema
		panel.visible = not mapa.modo_esquema  # el esquema usa todo el alto disponible
		vista.text = Idioma.t("Mapa") if mapa.modo_esquema else Idioma.t("Esquema"))
	mapa.cargar(urbano)
	refs["f"] = func() -> void:
		var f: Array = FILTROS[int(estado["filtro"])]
		for i in range(botones.size()):
			var sel := i == int(estado["filtro"])
			for e in ["normal", "hover", "pressed"]:
				botones[i].add_theme_stylebox_override(e, Tema.caja(Tema.TINTA if sel else Color.WHITE, 22, Tema.TINTA, 2))
			for e in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
				botones[i].add_theme_color_override(e, Tema.TEXTO if sel else Tema.TINTA)
		mapa.mostrar_metro = int(estado["filtro"]) == 0
		leyenda.visible = mapa.mostrar_metro
		notas.visible = mapa.mostrar_metro
		vista.visible = mapa.mostrar_metro
		if not mapa.mostrar_metro and mapa.modo_esquema:  # el esquema es solo del Metro: al cambiar de filtro se vuelve al mapa y a las obras
			mapa.modo_esquema = false
			panel.visible = true
			vista.text = "Esquema"
		mapa.propuesta = _trazado_propuesta(motor) if int(estado["filtro"]) == 0 else []
		mapa.queue_redraw()
		for h in hoja.get_children():
			h.queue_free()
		var lista: Array[Dictionary] = []
		for o in motor.estado.obras_en_curso:
			if _categoria_de(motor, o) in f[1]:
				lista.append(o)
		var mk: Array = []
		for o in lista:
			var marca := {"pct": roundi(100.0 * float(o["dias_avanzados"]) / float(o["dias_totales"])), "color": Tema.ROJO if int(estado["filtro"]) == 0 else f[2]}
			var tr_linea := _trazado_de(motor, o)
			if not tr_linea.is_empty():
				marca["p"] = tr_linea[tr_linea.size() / 2]
			mk.append(marca)
		mapa.marcadores = mk
		var cab2 := HBoxContainer.new()
		cab2.add_child(Tema.etiqueta_corta("Obras en curso", 16, Tema.TINTA, true))
		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cab2.add_child(sp)
		cab2.add_child(Tema.etiqueta_corta(Idioma.t("%d de %d") % [mini(lista.size(), 3), lista.size()], 11, Tema.GRIS_CLARO))
		hoja.add_child(cab2)
		if lista.is_empty():
			hoja.add_child(Tema.etiqueta("No hay obras de este tipo en curso. Juega cartas de esta categoría o aprueba una propuesta del Comité.", 12, Tema.GRIS_CLARO))
		for o in lista.slice(0, 3):
			var fila := Button.new()
			fila.flat = true
			fila.custom_minimum_size = Vector2(0, 60)
			for e in ["normal", "hover", "pressed", "focus"]:
				fila.add_theme_stylebox_override(e, StyleBoxEmpty.new())
			var h := HBoxContainer.new()
			h.set_anchors_preset(Control.PRESET_FULL_RECT)
			h.add_theme_constant_override("separation", 10)
			h.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var ic := PanelContainer.new()
			ic.add_theme_stylebox_override("panel", Tema.caja(f[3], 10))
			ic.custom_minimum_size = Vector2(36, 36)
			ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ic.add_child(Icono.crear(String(f[4]), f[2], 18.0))
			h.add_child(ic)
			var v := VBoxContainer.new()
			v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			v.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var nom := Tema.etiqueta_corta(Idioma.obra(String(o["nombre"])), 13, Tema.TINTA, false, 700)
			nom.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS  # el nombre largo termina en «…» según el ancho disponible
			nom.custom_minimum_size = Vector2(10, 0)
			nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			v.add_child(nom)
			var barra := ProgressBar.new()
			barra.show_percentage = false
			barra.custom_minimum_size = Vector2(0, 6)
			barra.value = 100.0 * float(o["dias_avanzados"]) / float(o["dias_totales"])
			barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
			barra.add_theme_stylebox_override("background", Tema.caja(Color("#E7E1D3"), 3))
			barra.add_theme_stylebox_override("fill", Tema.caja(f[2], 3))
			v.add_child(barra)
			h.add_child(v)
			h.add_child(Tema.etiqueta_corta(PantallaHito.CORTAS[MotorObras.fase_de(o) - 1], 11, Tema.GRIS_CLARO))
			fila.add_child(h)
			fila.pressed.connect(func() -> void: al_abrir_obra.call(o))
			hoja.add_child(fila)
	refs["f"].call()
	return Tapa.cubrir(capa)
