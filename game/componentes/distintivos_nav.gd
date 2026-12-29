class_name DistintivosNav
extends RefCounted
## Números sobre los botones «Comité», «Congreso» y «Gestión» de la barra de navegación (pendiente rápida 23; Gestión: lo que queda
## sin hacer esta semana, Pendientes, dueño 8-dic-2026).


static func pintar(nav: Control, motor: MotorTurno) -> void:
	## Pendiente rápida 23: un número sobre «Comité» (propuestas abiertas) y «Congreso» (proyectos propios en trámite); solo en gobierno.
	var gob := motor.estado.etapa == "gobierno"
	var vistos: Dictionary = motor.get_meta("_distintivos", {})  # lo último que se mostró: solo late cuando hay algo más que antes
	comite(nav, motor)
	AtajosPestanas.pistas(nav)  # #29: en Windows, la pista de cada pestaña dice su atajo
	for par in [["comite", motor.estado.propuestas_abiertas.size() if gob else 0], ["congreso", motor.agenda.en_tramite().size() + Pendientes.por_pestana(motor, "congreso") if gob else 0], ["gabinete", Pendientes.por_pestana(motor, "gabinete")]]:
		var b := nav.find_child("Nav_" + String(par[0]), true, false) as Control
		if b == null:
			continue
		var d := b.get_node_or_null("Distintivo") as Label
		if d == null:
			d = Tema.etiqueta_corta("", 10, Tema.TINTA, true)
			d.name = "Distintivo"
			d.mouse_filter = Control.MOUSE_FILTER_IGNORE
			d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			d.add_theme_stylebox_override("normal", Tema.caja(Tema.ORO, 8))
			d.set_anchors_preset(Control.PRESET_CENTER_TOP)
			d.offset_left = 6.0
			d.offset_right = 24.0
			d.offset_top = 2.0
			d.offset_bottom = 18.0
			b.add_child(d)
		d.text = str(par[1])
		d.visible = int(par[1]) > 0
		if int(par[1]) > int(vistos.get(par[0], 0)):
			VidaIconos.atencion.call_deferred(d)  # en diferido: la barra nueva aún no tiene medidas
		vistos[par[0]] = int(par[1])
	motor.set_meta("_distintivos", vistos)


static func comite(nav: Control, motor: MotorTurno) -> void:
	## R2-epocas_cascara: sin Metro en la época del escenario (antes de 1968) no hay pestaña «Comité» (Desbloqueos.visible, «comite»).
	var b := nav.find_child("Nav_comite", true, false) as Control
	if b != null:
		b.visible = Desbloqueos.visible(motor, "comite")
