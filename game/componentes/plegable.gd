class_name Plegable
extends RefCounted
## R2-interfaz (23-dic-2026, evaluación de la interfaz: «Textos y claridad» 55): una línea a la vista y el detalle (la explicación de una
## sigla, la cita de un artículo) plegado bajo un botón chico («¿Qué es esto?», «Fuente»). Menos texto por pantalla sin perder nada.

const RE_PREFIJO := '^((?:Arts?\\.|Artículos?) [^:]{1,40}):\\s*'  # «Art. 73 y 75 de la Constitución: …»
const RE_ARTICULO := '\\s*\\((?:[^()]*?)(?:[Aa]rt(?:s?\\.|ículos?)|[Ll]ey \\d)[^()]*\\)'  # «(art. 73 de la Constitución)», «(Ley 20.128)»


static func crear(visible: String, rotulo: String, detalle: String, tam: int = 12, color: Color = Tema.TEXTO_SUAVE) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 6)
	var l := Tema.etiqueta(visible, tam, color, false, 600)
	l.name = "Visible"
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size.x = 0.0
	fila.add_child(l)
	var d := Tema.etiqueta(detalle, tam, Tema.TEXTO_SUAVE)
	d.name = "Detalle"
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size.x = 0.0
	d.visible = false
	var b := Tema.boton_secundario(rotulo, Tema.ORO, 44)
	b.name = "Desplegar"
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.toggle_mode = true
	b.accessibility_name = "%s: %s" % [Idioma.t(rotulo), visible]
	b.toggled.connect(func(on: bool) -> void:
		d.visible = on
		if on:
			Movimiento.aparecer(d))
	fila.add_child(b)
	v.add_child(fila)
	v.add_child(d)
	return v


static func separar_fuente(texto: String) -> Array:
	## [texto sin las citas entre paréntesis, citas juntas]: «Promulgar o vetar (art. 73 de la Constitución).» se lee
	## «Promulgar o vetar.» y la cita queda en «Fuente». Sin citas, [texto, ""].
	var citas: Array[String] = []
	var pre := RegEx.create_from_string(RE_PREFIJO).search(texto)
	if pre != null:
		citas.append(pre.get_string(1))
		texto = texto.substr(pre.get_end())
		texto = texto.left(1).to_upper() + texto.substr(1)
	var re := RegEx.create_from_string(RE_ARTICULO)
	for m in re.search_all(texto):
		citas.append(m.get_string().strip_edges().trim_prefix("(").trim_suffix(")"))
	if citas.is_empty():
		return [texto, ""]
	return [re.sub(texto, "", true).replace(" .", ".").replace(" ;", ";").replace(" :", ":").strip_edges(), "; ".join(citas)]


static func con_fuente(texto: String, tam: int = 12, color: Color = Tema.TEXTO_SUAVE) -> Control:
	## Etiqueta con las citas de artículos plegadas en «Fuente»; sin citas, una etiqueta común.
	var p := separar_fuente(Idioma.t(texto))
	var out: Control
	if String(p[1]) == "":
		var l := Tema.etiqueta(texto, tam, color)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 0.0
		out = l
	else:
		out = crear(String(p[0]), Idioma.t("Fuente"), String(p[1]), tam, color)
	if RegEx.create_from_string("(?i)ficti|ilustrativ").search(texto) != null:  # integración con main: el rótulo legal sigue siendo nota al pie
		for l in [out] + out.find_children("*", "Label", true, false):
			if l is Label:
				(l as Label).set_meta("nota_legal", true)
	return out
