class_name BotonPastilla
extends RefCounted
## Botón con ícono, nombre y globo de pendientes (acceso a Redes sobre el mapa). Salió de Barras para dejarla bajo 450 líneas.


static func crear(tipo: String, texto: String) -> Button:
	## Botón redondeado con ícono y nombre (dueño, 16-dic-2026: «el sistema de redes sociales es difícil de acceder»): mismo estilo que
	## boton_redondo, 48 px de alto, y un globo «Pendientes» a la derecha que se llena con aviso.
	var b := Barras.boton_redondo(tipo)
	for h in b.get_children():
		b.remove_child(h)
		h.queue_free()
	b.custom_minimum_size = Vector2(112, 48)
	var fila := HBoxContainer.new()
	fila.set_anchors_preset(Control.PRESET_FULL_RECT)
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fila.add_theme_constant_override("separation", 6)
	fila.add_child(Icono.crear(tipo, Tema.TEXTO, 20.0))
	fila.add_child(Tema.etiqueta_corta(texto, 13, Tema.TEXTO, true))
	var globo := Tema.etiqueta_corta("", 11, Tema.TINTA, true)
	globo.name = "Pendientes"
	globo.add_theme_stylebox_override("normal", Tema.caja(Tema.ORO, 9))
	globo.visible = false
	fila.add_child(globo)
	b.add_child(fila)
	b.custom_minimum_size.x = maxf(112.0, fila.get_combined_minimum_size().x + 40.0)  # «Social media» en inglés: el nombre y el globo caben
	return b


static func aviso(b: Button, n: int) -> void:
	## Muestra en la pastilla cuántas cosas esperan (0 la oculta).
	var g := b.find_child("Pendientes", true, false) as Label
	if g != null:
		g.text = " %d " % n
		g.visible = n > 0
