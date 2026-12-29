class_name BotonPastilla
extends RefCounted
## Botón con ícono, nombre y globo de pendientes (acceso a Redes sobre el mapa). Salió de Barras para dejarla bajo 450 líneas.


const ANCHO_FICHA := 44.5  # cuatro por fila sobre el riel (178 px)
const CORTO := {"Social media": "Social", "Objetivos": "Metas", "Objectives": "Goals"}  # nombres que no caben en la ficha
static var compacta := false  # el teléfono en vertical usa fichas chicas (CuerpoDia._equipo lo fija al armar el día)


static func crear(tipo: String, texto: String) -> Button:
	## Botón redondeado con ícono y nombre (dueño, 16-dic-2026: «el sistema de redes sociales es difícil de acceder»): mismo estilo que
	## boton_redondo, 48 px de alto, y un globo «Pendientes» a la derecha que se llena con aviso.
	var b := Barras.boton_redondo(tipo)
	if compacta:
		return _ficha(b, tipo, texto)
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
	var nombre := Tema.etiqueta_corta(texto, 13, Tema.TEXTO, true)
	nombre.name = "Nombre"
	fila.add_child(nombre)
	var globo := Tema.etiqueta_corta("", 11, Tema.TINTA, true)
	globo.name = "Pendientes"
	globo.add_theme_stylebox_override("normal", Tema.caja(Tema.ORO, 9))
	globo.visible = false
	fila.add_child(globo)
	b.add_child(fila)
	_ancho(b)
	return b


static func _ancho(b: Button) -> void:
	## «Social media» en inglés: el nombre y el globo caben; y no más, para no tapar Chile.
	b.custom_minimum_size.x = maxf(112.0, (b.get_child(0) as Control).get_combined_minimum_size().x + 40.0)


static func _ficha(b: Button, tipo: String, texto: String) -> Button:
	## La misma pastilla en chico, para el teléfono en vertical: ícono arriba, nombre debajo y el globo en la esquina.
	for h in b.get_children():
		b.remove_child(h)
		h.queue_free()
	var i := Icono.crear(tipo, Tema.TEXTO, 20.0)
	i.position = Vector2(8.0, 8.0)  # corrido a la izquierda: el globo queda al lado, sin taparlo
	b.add_child(i)
	var globo := Tema.etiqueta_corta("", 10, Tema.TINTA, true)
	globo.name = "Pendientes"
	var sb := Tema.caja(Tema.ORO, 7)
	sb.set_content_margin_all(0.0)
	globo.add_theme_stylebox_override("normal", sb)
	globo.anchor_left = 1.0
	globo.anchor_right = 1.0
	globo.offset_left = -2.0
	globo.offset_right = -2.0
	globo.offset_top = 2.0
	globo.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	globo.visible = false
	rotular(b, texto)
	b.add_child(globo)
	return b


static func rotular(b: Button, texto: String) -> void:
	## Deja el botón como ficha del teléfono: 44 px de ancho y su nombre dentro, abajo. Si el nombre no cabe, la letra baja.
	b.custom_minimum_size = Vector2(ANCHO_FICHA, 48.0)
	EstiloBoton.degradado(b, Color("#1B4F78"), Color("#0F2F4A"), 11, Color("#4C84AE"), 1)
	var l := Tema.etiqueta_corta(texto, 10, Tema.CREMA, false, 700)
	l.name = "Nombre"
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	l.offset_top = -17.0
	l.offset_bottom = -2.0
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(l)
	nombrar(b, texto)


static func nombrar(b: Button, texto: String) -> void:
	## Cambia el nombre de la pastilla (p. ej. las semanas de la hoja de ruta).
	var l := b.find_child("Nombre", true, false) as Label
	if l == null:
		return
	l.text = texto
	if compacta:
		l.text = String(CORTO.get(texto, texto))
		var f := l.get_theme_font("font")
		var t := 10
		while t > 8 and f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, t).x > ANCHO_FICHA - 2.0:
			t -= 1
		l.add_theme_font_size_override("font_size", t)
	else:
		_ancho(b)


static func aviso(b: Button, n: int) -> void:
	## Muestra en la pastilla cuántas cosas esperan (0 la oculta).
	var g := b.find_child("Pendientes", true, false) as Label
	if g != null:
		g.text = " %d " % n
		g.visible = n > 0
