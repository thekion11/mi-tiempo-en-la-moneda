class_name TextoAvance
extends RefCounted
## Texto del botón central de la barra de Nación: «Terminar · N sin usar» (o «Siguiente»), con N = movimientos disponibles según el motor.


static func texto(motor: MotorTurno) -> String:
	var n := int(motor.movimientos.ahorro_movimientos()["disponibles"])
	return Idioma.t("Terminar · %d sin usar") % n if n > 0 else Idioma.t("Siguiente")  # F6: el mismo verbo que el botón del mapa («Terminar semana» / «Siguiente semana»)


static func refrescar(nav: Control, motor: MotorTurno) -> void:
	## Reescribe la etiqueta del botón central (el único Button no plano de la barra) con el estado actual del motor.
	if nav == null or not is_instance_valid(nav):
		return
	var partes := texto(motor).split(" · ", true, 1)  # dos líneas: «Terminar» y, debajo y más chico, «N sin usar» (ver boton)
	for b in nav.find_children("*", "Button", true, false):
		if not (b as Button).flat:
			for l in b.find_children("*", "Label", true, false):
				if l.name == "TextoSinUsar":
					(l as Label).text = partes[1] if partes.size() > 1 else ""
					l.visible = partes.size() > 1
				else:
					(l as Label).text = partes[0]


static func boton(texto: String, al_avanzar: Callable) -> Control:
	## Botón central redondo de la barra de Nación (antes Barras._boton_central): «Terminar» y, debajo y más chico, «N sin usar».
	var b := Button.new()
	b.custom_minimum_size = Vector2(64, 64)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for e in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(e, Tema.caja_degradada(Color("#D65545") if e != "pressed" else Color("#A92F27"), Color("#B7332A"), 32, Color("#F4F0E4"), 3))
	b.add_theme_stylebox_override("focus", Tema.foco())  # ronda 6: foco de teclado visible en escritorio
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vc := VBoxContainer.new()
	vc.add_theme_constant_override("separation", -2)
	vc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ip := Icono.crear("play", Tema.TEXTO, 16.0)
	ip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vc.add_child(ip)
	var partes := texto.split(" · ", true, 1)  # «Terminar · 10 sin usar»: en dos líneas, porque en una no cabe en el botón redondo (se montaba sobre «Congreso»)
	var l2 := Tema.etiqueta_corta(partes[0], 13, Tema.TEXTO, true)  # destino, como la maqueta («▶ Día 37»); la cabecera muestra el día actual
	l2.name = "TextoAvanzar"
	l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vc.add_child(l2)
	var l3 := Tema.etiqueta_corta(partes[1] if partes.size() > 1 else "", 10, Tema.TEXTO, false)
	l3.name = "TextoSinUsar"
	l3.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l3.visible = partes.size() > 1
	vc.add_child(l3)
	cc.add_child(vc)
	b.add_child(cc)
	b.pressed.connect(al_avanzar)
	return b
