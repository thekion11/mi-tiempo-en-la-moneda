class_name CabeceraGobierno
extends RefCounted
## Lo que la cabecera del día muestra solo gobernando, separado de Barras (que estaba al límite de 450 líneas): el botón
## del baúl de balas de plata, la píldora junto a la fecha (luna de miel o elecciones de mitad de mandato) y la marca del
## piso ideológico en la mini barra de aprobación, con su rebote cuando la base te sostuvo.


static func boton_baul(refs: Dictionary) -> Button:
	## Ícono propio del baúl con el número de balas que quedan (pedido del usuario: «falta poder usar las balas de plata»).
	var b := Button.new()
	b.custom_minimum_size = Vector2(Tema.TACTIL, Tema.TACTIL)
	b.tooltip_text = "Facultades presidenciales"
	for e in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(e, Tema.caja(Tema.PANEL, 22, Tema.ORO, 1))
	var ic := Icono.crear("baul", Tema.ORO, 24.0)
	ic.position = Vector2(10, 10)
	b.add_child(ic)
	var n := Tema.etiqueta_corta("", 10, Tema.TINTA, true)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	n.add_theme_stylebox_override("normal", Tema.caja(Tema.ORO, 8))
	n.position = Vector2(28, -2)
	n.custom_minimum_size = Vector2(18, 16)
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(n)
	b.visible = false
	refs["baul"] = b
	refs["baul_n"] = n
	return b


static func pintar_gobierno(refs: Dictionary, motor: MotorTurno) -> void:
	## Píldora «Luna de miel · N sem» junto al día (semanas que quedan del impulso inicial) y marca del piso ideológico en la
	## mini barra de aprobación (pedido del usuario: «Falta el llamado piso ideológico, y el periodo de luna de miel»).
	var est := motor.estado
	var luna := LunaDeMiel.vista(est, motor.catalogo_leyes)
	refs["luna"].visible = bool(luna["activa"]) and est.etapa == "gobierno"
	refs["luna"].text = Idioma.t("Luna de miel · %d sem") % int(luna["semanas_restantes"])
	var apagado := Tema.TEXTO_SUAVE.lerp(Tema.ORO, clampf(float(luna["intensidad"]), 0.0, 1.0))  # la luna de miel se va apagando: el fondo pasa de oro a gris azulado, siempre opaco (con transparencia el texto caía bajo 4,5:1)
	var elec := IntermediasUI.aviso(motor)  # sin luna de miel, la misma píldora avisa las elecciones de mitad de mandato
	if elec != "" and not refs["luna"].visible:
		refs["luna"].visible = true
		refs["luna"].text = elec
		apagado = Tema.ORO
	var gira: Dictionary = motor.mod.giras.activa() if est.etapa == "gobierno" else {}
	refs["luna"].set_meta("gira", not gira.is_empty())
	if not gira.is_empty():  # de gira (r13): la píldora lo dice antes que la luna de miel, porque cambia lo que cuestan las cartas
		refs["luna"].visible = true
		refs["luna"].text = Idioma.t("De gira · %d sem") % (int(gira["semanas"]) - int(gira["hechas"]) + 1)
		apagado = Tema.ORO
	((refs["luna"] as Label).get_theme_stylebox("normal") as StyleBoxFlat).bg_color = apagado
	var fila_luna := (refs["luna"] as Control).get_parent() as Control
	fila_luna.custom_minimum_size.y = Tema.TACTIL if bool(refs["luna"].visible) else 0.0  # la píldora se toca: la fila mide 44 px mientras está
	var chip_ap: Control = refs["chips"]["aprobacion"].get_parent().get_parent()
	var piso := motor.piso.resumen()
	chip_ap.set_meta("piso", float(piso["nacional"]) / 100.0)
	chip_ap.queue_redraw()
	var clave := "%d|%d" % [est.ciclo, est.turno_actual]
	HistorialAvisos.poner_semana("%s|%s" % [est.etapa, clave])  # #35: semana nueva, lista de avisos nueva
	Racha.pintar(refs, motor)  # #62: semanas seguidas con la aprobación al alza
	if float(piso["frenado"]) > 0.05 and Movimiento.activo() and String(chip_ap.get_meta("piso_visto", "")) != clave:  # tu base te sostuvo: rebote
		chip_ap.set_meta("piso_visto", clave)
		Movimiento.latido(chip_ap, 1.1)
		Movimiento.destello(chip_ap, Tema.CREMA)


static func conectar_pildora(refs: Dictionary, motor: MotorTurno, avisar: Callable) -> void:
	## Tocar la píldora junto a la fecha explica lo que muestra: la luna de miel o las elecciones de mitad de mandato.
	(refs["luna"] as Control).gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			if bool((refs["luna"] as Control).get_meta("gira", false)):
				avisar.call(PanelGira.estado_corto(motor) + Idioma.t(" Mientras estés fuera tienes un movimiento interno menos por semana y las cartas que van al Congreso cuestan más."))
				return
			if String(refs["luna"].text).begins_with("Elecciones"):
				avisar.call(Idioma.t("Elecciones regionales y municipales: tu aprobación en cada región decide gobernaciones y alcaldías."))
				return
			var lv := LunaDeMiel.vista(motor.estado, motor.catalogo_leyes)
			avisar.call(Idioma.t("%s. %s: frena la caída de tu aprobación y se desvanece de a poco.") % [String(motor.catalogo_leyes["luna_de_miel"]["texto_motivo"]), (Idioma.t("Queda 1 semana") if int(lv["semanas_restantes"]) == 1 else Idioma.t("Quedan %d semanas") % int(lv["semanas_restantes"]))]))
