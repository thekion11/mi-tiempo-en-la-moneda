class_name PantallaRed
extends RefCounted
## «Tu red»: el plano de tu Metro para guardar como imagen y la película de cómo creció (idea 3 de «Prepara las cinco», dueño,
## 26-dic-2026). Se abre desde el mapa urbano y desde la pantalla final. Solo presentación: lee la partida y no la cambia.

const PASO_S := 1.1  # segundos por hito de la película (cifra de interfaz)


static func hay(motor: MotorTurno) -> bool:
	return not motor.estado.lineas_jugador.is_empty()


static func cifras(lineas: Array) -> Array:
	## [[valor, rótulo]] de esas líneas (las de hoy o las de otra fecha): líneas, estaciones, kilómetros y cuántas están completas.
	var est := 0
	var largo := 0.0
	var abiertas := 0
	for ln in lineas:
		est += (ln["estaciones"] as Array).size()
		largo += RedCrecimiento.km(ln)
		abiertas += 1 if String(ln["estado"]) == "operativa" else 0
	var n := lineas.size()
	return [[str(n), Idioma.t("línea") if n == 1 else Idioma.t("líneas")], [str(est), Idioma.t("estaciones")], [Tema.num(snappedf(largo, 0.1)), Idioma.t("km en Santiago")],
			[Idioma.t("%d de %d") % [abiertas, n], Idioma.t("completas")]]


static func _fila_cifras(lineas: Array, tam: int) -> Control:
	var g := HFlowContainer.new()
	g.add_theme_constant_override("h_separation", 18)
	for par in cifras(lineas):
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", -3)
		v.add_child(_txt(String(par[0]), tam, Tema.TINTA, Tema.fuente_titulo()))
		v.add_child(_txt(String(par[1]), roundi(tam * 0.5), Tema.GRIS_CLARO, Tema.fuente_texto(600)))
		g.add_child(v)
	return g


static func _txt(t: String, tam: int, color: Color, fuente: Font) -> Label:
	var l := Label.new()  # tamaño fijo: la imagen no sigue «Texto grande»
	l.text = t
	l.add_theme_font_override("font", fuente)
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", color)
	return l


static func lienzo(motor: MotorTurno) -> Control:
	## La imagen para compartir, en 540 × 675 (ImagenFinal.pintar la agranda al doble): título, plano, cifras, hitos y pie.
	var marcas := RedCrecimiento.hitos(motor)
	var dia := RedCrecimiento.hoy(motor)
	var raiz := ColorRect.new()
	raiz.color = RedVista.PAPEL
	raiz.size = Vector2(ImagenFinal.TAM) * 0.5
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 24.0
	col.offset_right = -24.0
	col.offset_top = 18.0
	col.offset_bottom = -14.0
	col.add_theme_constant_override("separation", 6)
	raiz.add_child(col)
	col.add_child(_txt(Idioma.t("MI RED DE TRANSPORTE"), 25, Tema.TINTA, Tema.fuente_titulo()))
	col.add_child(_txt(Idioma.t("Santiago, %s") % Hitos.fecha_corta(RedCrecimiento.iso(motor, dia)), 12, Tema.GRIS_CLARO, Tema.fuente_texto(600)))
	var plano := RedVista.new()
	plano.size_flags_vertical = Control.SIZE_EXPAND_FILL
	plano.poner(RedCrecimiento.lineas(motor, dia, marcas), RedCrecimiento.iso(motor, dia))
	col.add_child(plano)
	col.add_child(_fila_cifras(plano.lineas, 24))
	var ultimos := marcas.filter(func(h: Dictionary) -> bool: return String(h["tipo"]) != "real")
	for h in ultimos.slice(maxi(0, ultimos.size() - 4)):  # los cuatro últimos: caben sin achicar el plano
		var l := _txt("%s · %s" % [Hitos.fecha_corta(String(h["iso"])), RedCrecimiento.texto(h)], 11, Tema.TINTA, Tema.fuente_texto(500))
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.clip_text = true
		col.add_child(l)
	var pie := _txt(Idioma.t("Mis Años en La Moneda · red ficticia de una partida, trazos esquemáticos") + "\n" + ReporteFallo.URL_ITCH.trim_prefix("https://")
			+ " · " + Idioma.t("mapa base © colaboradores de OpenStreetMap"), 9, Tema.GRIS_CLARO, Tema.fuente_texto(500))
	pie.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(pie)
	return raiz


static func boton_borde(texto: String) -> Button:
	## Botón blanco con borde de las pantallas claras.
	var b := Tema.boton(texto, Color.WHITE, Tema.TINTA, 13, 44)
	for e in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(e, Tema.caja(Color.WHITE, 12, Tema.TINTA, 2))
	return b


static func _lista(motor: MotorTurno, abrir: Callable) -> Control:
	## Tus líneas, una por fila: ficha con su número, nombre, estaciones y cómo va. Si ya lleva pasajeros, cuántos y el botón a su ficha.
	var v := VBoxContainer.new()
	v.name = "Lineas"
	v.add_theme_constant_override("separation", 6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var hay := false
	var tramos := {}
	for o in motor.estado.obras_en_curso:
		if o.has("tramo"):
			tramos[String(o.get("linea", ""))] = true
	for ln in motor.estado.lineas_jugador:
		var id := String(ln["id"])
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 10)
		var ficha := PanelContainer.new()
		ficha.custom_minimum_size = Vector2(34, 28)
		ficha.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ficha.add_theme_stylebox_override("panel", Tema.caja(RedVista.color_de(ln), 8))
		var num := Tema.etiqueta_corta(id, 12, UrbanoBase.tinta_sobre(id), true)
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ficha.add_child(num)
		fila.add_child(ficha)
		var t := VBoxContainer.new()
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.add_theme_constant_override("separation", 0)
		t.add_child(Tema.etiqueta(RedCrecimiento.nombre(ln), 13, Tema.TINTA, false, 700))
		var como := "abierta" if String(ln["estado"]) == "operativa" else ("abierto el primer tramo" if tramos.has(id) else "en construcción")
		t.add_child(Tema.etiqueta(Idioma.t("%d estaciones · %s") % [(ln["estaciones"] as Array).size(), Idioma.t(como)], 11, Tema.GRIS_CLARO))
		fila.add_child(t)
		v.add_child(fila)
		var pasajeros := PanelLinea.resumen(motor, ln)
		if pasajeros != "":
			t.add_child(Tema.etiqueta(pasajeros, 11, Tema.TINTA, false, 600))
			var ver := boton_borde("Ver")
			ver.name = "Ver" + id
			ver.accessibility_name = Idioma.t("Pasajeros de %s") % RedCrecimiento.nombre(ln)
			ver.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			ver.pressed.connect(func() -> void: abrir.call(ln))
			fila.add_child(ver)
			hay = true
	if hay:
		v.add_child(_leyenda())
		v.move_child(v.get_child(-1), 0)
	return v


static func _leyenda() -> Control:
	## Qué dice el color de cada estación y que las cifras son ilustrativas.
	var v := FilasUI.col(2)
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 10)
	for clave in PanelLinea.NIVELES:
		var x := HBoxContainer.new()
		x.add_theme_constant_override("separation", 4)
		var punto := Panel.new()
		punto.custom_minimum_size = Vector2(10, 10)
		punto.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		punto.add_theme_stylebox_override("panel", Tema.caja(PanelLinea.color(clave), 5))
		x.add_child(punto)
		x.add_child(Tema.etiqueta_corta(String(PanelLinea.NIVELES[clave]), 10, Tema.GRIS_CLARO))
		f.add_child(x)
	v.add_child(f)
	v.add_child(Tema.etiqueta("El color de cada estación dice qué tan llena va. Cifras ilustrativas.", 10, Tema.GRIS_CLARO))
	return v


static func _cargas(motor: MotorTurno) -> Dictionary:
	## Color de cada estación abierta según qué tan llena está hoy: {id de línea: [color]}.
	var res := {}
	for ln in motor.estado.lineas_jugador:
		var cs := PanelLinea.cargas(motor, ln)
		if not cs.is_empty():
			res[String(ln["id"])] = cs.map(func(c: Dictionary) -> Color: return PanelLinea.color(String(c["clave"])))
	return res


static func boton_guardar(padre: Node, motor: MotorTurno, avisar: Callable) -> Button:
	var b := Tema.boton("Guardar imagen", Tema.TINTA, Tema.TEXTO, 14, 48)
	b.name = "GuardarRed"
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func() -> void:
		b.disabled = true
		var img: Image = await ImagenFinal.pintar(padre, lienzo(motor), 2.0)
		if is_instance_valid(b):
			ImagenFinal.guardar(img, avisar, "mi_red_de_transporte")
			b.disabled = false)
	return b


static func crear(motor: MotorTurno) -> Control:
	var capa := ColorRect.new()
	capa.name = "PantallaRed"
	capa.color = Tema.FONDO_CLARO
	capa.set_anchors_preset(Control.PRESET_FULL_RECT)
	capa.mouse_filter = Control.MOUSE_FILTER_STOP
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 16.0
	col.offset_right = -16.0
	col.offset_top = Tema.margen_superior() + 8.0
	col.offset_bottom = -12.0 - Tema.margen_inferior()
	col.add_theme_constant_override("separation", 10)
	capa.add_child(col)
	var cab := HBoxContainer.new()
	var tit := VBoxContainer.new()
	tit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tit.add_theme_constant_override("separation", -2)
	tit.add_child(Tema.etiqueta_corta("GRAN SANTIAGO", 10, Tema.GRIS_CLARO, false, 700))
	tit.add_child(Tema.etiqueta_corta("Tu red", 26, Tema.TINTA, true))
	cab.add_child(tit)
	var volver := boton_borde("Volver")
	volver.pressed.connect(capa.queue_free)
	cab.add_child(volver)
	col.add_child(cab)
	var marco := PanelContainer.new()
	marco.add_theme_stylebox_override("panel", Tema.caja(RedVista.PAPEL, 16, Tema.BORDE_CLARO, 1))
	marco.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var plano := RedVista.new()
	plano.name = "Plano"
	plano.custom_minimum_size = Vector2(0, 160)
	marco.add_child(plano)
	var horizontal := Disposicion.activa()
	var der: BoxContainer = col  # teléfono: todo en una columna; escritorio: el plano grande y los mandos a la derecha
	if horizontal:
		var cuerpo := HBoxContainer.new()
		cuerpo.add_theme_constant_override("separation", 16)
		cuerpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
		marco.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cuerpo.add_child(marco)
		der = VBoxContainer.new()
		der.custom_minimum_size = Vector2(360, 0)
		der.add_theme_constant_override("separation", 12)
		cuerpo.add_child(der)
		col.add_child(cuerpo)
	else:
		marco.size_flags_stretch_ratio = 2.5
		col.add_child(marco)
	var numeros := VBoxContainer.new()  # las cifras siguen a la barra de tiempo, como el plano
	numeros.name = "Cifras"
	der.add_child(numeros)
	var marcas := RedCrecimiento.hitos(motor)
	var hoy := RedCrecimiento.hoy(motor)
	var momento := Tema.etiqueta("", 13, Tema.TINTA, false, 600)
	momento.name = "Momento"
	momento.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	momento.custom_minimum_size = Vector2(0, 40)
	der.add_child(momento)
	var refrescar := [Callable()]
	var ir := func(i: int) -> void:  # hito i (0 = antes de la primera línea; el último, hoy)
		var ultimo := i >= marcas.size()
		var dia: int = hoy if ultimo else (int(marcas[i]["dia"]) if i >= 0 else -1)
		plano.cargas = _cargas(motor) if ultimo else {}
		plano.poner(RedCrecimiento.lineas(motor, dia, marcas), RedCrecimiento.iso(motor, dia))
		for h in numeros.get_children():
			numeros.remove_child(h)
			h.queue_free()
		numeros.add_child(_fila_cifras(plano.lineas, roundi(20.0 * minf(Ajustes.escala_texto(), 1.3))))
		momento.text = (Idioma.t("Hoy, %s") % Hitos.fecha_corta(RedCrecimiento.iso(motor, hoy))) if ultimo \
				else (Idioma.t("La red al empezar tu gobierno") if i < 0 else "%s · %s" % [Hitos.fecha_corta(String(marcas[i]["iso"])), RedCrecimiento.texto(marcas[i])])
	var barra := HSlider.new()
	barra.name = "Tiempo"
	barra.min_value = -1.0
	barra.max_value = float(marcas.size())
	barra.step = 1.0
	barra.value = barra.max_value
	barra.custom_minimum_size = Vector2(0, 32)
	barra.value_changed.connect(func(v: float) -> void: ir.call(int(v)))
	barra.add_theme_stylebox_override("slider", Tema.caja(Tema.BORDE_CLARO, 6))
	barra.add_theme_stylebox_override("grabber_area", Tema.caja(Tema.ORO, 6))
	barra.add_theme_stylebox_override("grabber_area_highlight", Tema.caja(Tema.ORO, 6))
	barra.add_theme_icon_override("grabber", Tema.perilla(13.0, Tema.ORO, Tema.TINTA))
	barra.add_theme_icon_override("grabber_highlight", Tema.perilla(14.0, Tema.ORO, Tema.TINTA))
	barra.accessibility_name = Idioma.t("Momento de la red")
	der.add_child(barra)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 10)
	var ver := Tema.boton("Ver cómo creció", Tema.ORO, Tema.TINTA, 14, 48)
	ver.name = "VerCrecer"
	ver.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var reloj := Timer.new()
	reloj.wait_time = PASO_S
	reloj.timeout.connect(func() -> void:
		barra.value += 1.0
		if barra.value >= barra.max_value:
			reloj.stop())
	capa.add_child(reloj)
	ver.pressed.connect(func() -> void:
		barra.value = barra.min_value
		reloj.start())
	barra.drag_started.connect(reloj.stop)
	fila.add_child(ver)
	var aviso := Toast.new()
	fila.add_child(boton_guardar(capa, motor, aviso.mostrar))
	der.add_child(fila)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(0, 66.0 * minf(Ajustes.escala_texto(), 1.3))  # lo justo para una línea: en pantallas bajas el resto se desplaza
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var llenar := func() -> void:
		for h in sc.get_children():
			h.queue_free()
		sc.add_child(_lista(motor, func(ln: Dictionary) -> void: capa.add_child(PanelLinea.crear(motor, ln, aviso.mostrar, func() -> void: refrescar[0].call()))))
	refrescar[0] = func() -> void:
		llenar.call()
		ir.call(int(barra.value))
	llenar.call()
	capa.tree_exiting.connect(refrescar.clear)  # la función guardada se tiene a sí misma: sin esto la pantalla cerrada deja vivo el motor
	der.add_child(sc)
	capa.add_child(aviso)
	ir.call(marcas.size())
	return Tapa.cubrir(capa)
