class_name OfertaMusica
extends RefCounted
## R2-interfaz (23-dic-2026, evaluación de la interfaz, «Sonido»): en Android la música parte apagada para respetar el modo silencio
## (dueño, 7-dic-2026, #211). La primera vez que se abre el menú, una tarjeta al pie ofrece encenderla con un toque; cualquiera de
## las dos respuestas queda guardada y no vuelve a preguntar (Ajustes.musica_ofrecida). Solo presentación.


static func crear() -> Control:
	var tarjeta := PanelContainer.new()
	tarjeta.name = "OfertaMusica"
	tarjeta.add_theme_stylebox_override("panel", Tema.caja(Color("#FBEFD2"), 14, Tema.ORO, 2))
	tarjeta.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	tarjeta.offset_left = 16.0
	tarjeta.offset_right = -16.0
	tarjeta.offset_bottom = -12.0 - Tema.margen_inferior()
	tarjeta.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	tarjeta.add_child(v)
	v.add_child(Tema.etiqueta("¿Encender la música? En el teléfono empieza apagada para respetar el modo silencio.", 13, Tema.TINTA, false, 600))
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	var si := Tema.boton("Encender música", Tema.ROJO, Tema.CREMA, 14, 46)
	si.name = "EncenderMusica"
	si.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var no := Tema.boton("Ahora no", Tema.PANEL, Tema.CREMA, 14, 46)
	no.name = "AhoraNo"
	no.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(si)
	fila.add_child(no)
	v.add_child(fila)
	si.pressed.connect(func() -> void: responder(tarjeta, true))
	no.pressed.connect(func() -> void: responder(tarjeta, false))
	return tarjeta


static func responder(tarjeta: Control, encender: bool) -> void:
	Ajustes.musica_ofrecida = true
	if encender:
		Ajustes.poner("musica", true)
	Ajustes.guardar()
	tarjeta.queue_free()
