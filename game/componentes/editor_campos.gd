class_name EditorCampos
extends RefCounted
## Controles comunes de las pestañas del editor de escenarios (R2-editor, 23-dic-2026): texto de una línea, texto de varias líneas con
## contador, número con − y +, selector y casilla. Todos con alto táctil de 44 px o más y su rótulo arriba; llaman a `al_cambiar` con el
## valor nuevo. Solo presentación: quien llama escribe en el escenario.


static func rotulo(caja: Control, texto: String) -> void:
	caja.add_child(Tema.etiqueta(texto, 12, Tema.TEXTO_SUAVE))


static func texto(caja: Control, nombre: String, rot: String, valor: String, maximo: int, al_cambiar: Callable, pista: String = "") -> LineEdit:
	rotulo(caja, rot)
	var le := Tema.campo(Idioma.t(pista), maximo, valor)
	le.name = nombre
	le.text_changed.connect(func(t: String) -> void: al_cambiar.call(t))
	caja.add_child(le)
	return le


static func parrafo(caja: Control, nombre: String, rot: String, valor: String, maximo: int, al_cambiar: Callable, pista: String = "") -> TextEdit:
	## Texto de varias líneas con contador «N de M»: no deja pasar del máximo (recorta lo que se pega de más) ni saltos de línea, que el
	## formato no admite en los textos de un escenario.
	rotulo(caja, rot)
	var te := TextEdit.new()
	te.name = nombre
	te.text = valor
	te.placeholder_text = Idioma.t(pista)
	te.custom_minimum_size = Vector2(0, 96)
	te.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	te.scroll_fit_content_height = true
	te.add_theme_font_override("font", Tema.fuente_texto(500))
	te.add_theme_font_size_override("font_size", 14)
	te.add_theme_color_override("font_color", Tema.CREMA)
	te.add_theme_color_override("font_placeholder_color", Color("#8FA6BA"))
	te.add_theme_color_override("caret_color", Tema.ORO)
	te.add_theme_stylebox_override("normal", Tema.caja(Color("#0F2D46"), 10, Color("#5D7A94"), 1))
	te.add_theme_stylebox_override("focus", Tema.caja(Color("#0F2D46"), 10, Tema.ORO, 2))
	Tema.subir_al_enfocar(te)
	caja.add_child(te)
	var cuenta := Tema.etiqueta("", 11, Tema.TEXTO_SUAVE)
	cuenta.name = nombre + "_Cuenta"
	cuenta.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	caja.add_child(cuenta)
	var contar := func() -> void: cuenta.text = Idioma.t("%d de %d caracteres") % [te.text.length(), maximo]
	contar.call()
	te.text_changed.connect(func() -> void:
		var limpio := te.text.replace("\n", " ").replace("\r", " ").replace("\t", " ")
		if limpio.length() > maximo:
			limpio = limpio.left(maximo)
		if limpio != te.text:
			var col := mini(te.get_caret_column(), limpio.length())
			te.text = limpio
			te.set_caret_column(col)
		contar.call()
		al_cambiar.call(te.text))
	return te


static func numero(caja: Control, nombre: String, rot: String, valor: float, minimo: float, maximo: float, paso: float, al_cambiar: Callable, decimales: int = 0) -> HBoxContainer:
	## Fila «Rótulo: valor» con − y + (topa en [minimo, maximo]).
	var fila := HBoxContainer.new()
	fila.name = nombre
	fila.add_theme_constant_override("separation", 8)
	var et := Tema.etiqueta("", 14, Tema.TEXTO, false, 600)
	et.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	et.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fila.add_child(et)
	var actual := [valor]
	var mostrar := func() -> void: et.text = "%s: %s" % [Idioma.t(rot), Tema.dec(float(actual[0]), decimales) if decimales > 0 else str(roundi(float(actual[0])))]
	mostrar.call()
	for s in [-1, 1]:
		var b := Tema.boton_secundario("−" if s < 0 else "+", Tema.CREMA, 44)
		b.name = "Menos" if s < 0 else "Mas"
		b.custom_minimum_size = Vector2(52, 44)
		b.accessibility_name = Idioma.t("Bajar") if s < 0 else Idioma.t("Subir")
		b.pressed.connect(func() -> void:
			actual[0] = clampf(snappedf(float(actual[0]) + float(s) * paso, paso), minimo, maximo)
			mostrar.call()
			al_cambiar.call(float(actual[0])))
		fila.add_child(b)
	caja.add_child(fila)
	return fila


static func selector(caja: Control, nombre: String, rot: String, opciones: Array, actual: String, al_cambiar: Callable) -> OptionButton:
	## `opciones`: [[valor, texto], …]. El texto se traduce al mostrarse.
	if rot != "":
		rotulo(caja, rot)
	var op := OptionButton.new()
	op.name = nombre
	op.fit_to_longest_item = false  # el nombre más largo no ensancha la pantalla
	op.clip_text = true
	op.custom_minimum_size = Vector2(0, 48)
	for o in opciones:
		op.add_item(Idioma.t(String(o[1])))
		op.set_item_metadata(op.item_count - 1, o[0])
		if str(o[0]) == actual:
			op.select(op.item_count - 1)
	op.item_selected.connect(func(i: int) -> void: al_cambiar.call(op.get_item_metadata(i)))
	caja.add_child(op)
	return op


static func casilla(caja: Control, nombre: String, texto_c: String, valor: bool, al_cambiar: Callable) -> CheckButton:
	var cb := CheckButton.new()
	cb.name = nombre
	cb.text = Idioma.t(texto_c)
	cb.button_pressed = valor
	cb.custom_minimum_size = Vector2(0, 48)
	cb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cb.add_theme_font_override("font", Tema.fuente_texto(500))
	cb.add_theme_font_size_override("font_size", roundi(13.0 * Ajustes.escala_texto()))
	cb.add_theme_color_override("font_color", Tema.CREMA)
	cb.add_theme_color_override("font_pressed_color", Tema.CREMA)
	cb.toggled.connect(func(v: bool) -> void: al_cambiar.call(v))
	caja.add_child(cb)
	return cb


static func seccion(caja: Control, titulo: String) -> void:
	var t := Tema.etiqueta(titulo, 15, Tema.ORO, true)
	caja.add_child(t)


static func poner(d: Dictionary, clave: String, v: Variant) -> void:
	## Escribe `v` en `d[clave]`, o lo quita si es "" (texto en blanco), null o un diccionario vacío: el escenario solo lleva lo que cambia.
	if v == null or (v is String and Escenario.en_blanco(v)) or (v is Dictionary and (v as Dictionary).is_empty()):
		d.erase(clave)
	else:
		d[clave] = v
