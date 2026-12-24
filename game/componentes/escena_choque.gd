class_name EscenaChoque
extends RefCounted
## Escena breve de un choque entre dos ministros (sim/choques_ministros.gd; dueño, 16-dic-2026: «que los ministros renuncien o se peleen
## entre ellos según tu aprobación, para que el gabinete se sienta vivo»): los dos bustos frente a frente con el ceño fruncido, un sello
## rojo «VS» entre ellos y, bajo cada uno, nombre, cargo, partido y lo que dice en una burbuja crema (borde oro a la izquierda, rojo a la
## derecha). Arriba, la franja «CHOQUE EN EL GABINETE» y la insignia «DURO» si lo es; abajo, la nota de qué tan dura es la pelea. Solo
## presentación: lee ev["choque"] (ChoquesTextos.evento).

const ESCALA := 3  # px por pixel del busto: 96 × 108 px
const CENTRO := 46.0  # ancho de la columna del sello


static func crear(ch: Dictionary) -> Control:
	var caja := VBoxContainer.new()
	caja.name = "EscenaChoque"
	caja.add_theme_constant_override("separation", 6)
	caja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cab := HBoxContainer.new()
	cab.alignment = BoxContainer.ALIGNMENT_CENTER
	cab.add_theme_constant_override("separation", 8)
	cab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cab.add_child(Tema.etiqueta_corta(Idioma.t("CHOQUE EN EL GABINETE"), 11, Tema.ORO, true))
	if bool(ch.get("duro", false)):
		cab.add_child(_insignia(Idioma.t("DURO")))
	caja.add_child(cab)
	var fila := HBoxContainer.new()
	fila.name = "Frente"
	fila.add_theme_constant_override("separation", 0)
	fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fila.add_child(_lado(ch.get("a", {}), false))
	fila.add_child(_sello())
	fila.add_child(_lado(ch.get("b", {}), true))
	caja.add_child(fila)
	if String(ch.get("nota", "")) != "":
		var n := Tema.etiqueta(String(ch["nota"]), 12, Tema.ROJO.lerp(Tema.CREMA, 0.45) if bool(ch.get("duro", false)) else Tema.TEXTO_SUAVE, false, 600)
		n.name = "Nota"
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		caja.add_child(n)
	return caja


static func _insignia(texto: String) -> PanelContainer:
	var p := PanelContainer.new()
	p.name = "Duro"
	var sb := Tema.caja(Tema.ROJO, 8)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 1
	sb.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", sb)
	p.add_child(Tema.etiqueta_corta(texto, 10, Tema.CREMA, true))
	return p


static func _sello() -> Control:
	## Sello redondo rojo con «VS», a la altura de las caras.
	var c := CenterContainer.new()
	c.name = "Sello"
	c.custom_minimum_size = Vector2(CENTRO, PersonajePixel.FILAS * ESCALA)
	c.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(40, 40)
	p.add_theme_stylebox_override("panel", Tema.caja(Tema.ROJO, 20, Tema.ORO, 2))
	var l := Tema.etiqueta_corta("VS", 14, Tema.CREMA, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	c.add_child(p)
	return c


static func _lado(d: Dictionary, espejo: bool) -> Control:
	var v := VBoxContainer.new()
	v.name = "LadoB" if espejo else "LadoA"
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 3)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var soporte := Control.new()  # el busto dentro de un soporte de su tamaño, centrado
	soporte.custom_minimum_size = Vector2(PersonajePixel.COLUMNAS * ESCALA, PersonajePixel.FILAS * ESCALA)
	soporte.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	soporte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cara := FichaPersonaje.cara(String(d.get("id", "")), String(d.get("nombre", "")), String(d.get("rol", "ministro")), ESCALA, "busto")
	cara.name = "Cara"
	cara.emocion(LineasPersonajes.emocion_de(String(d.get("animo", "molesto"))))
	soporte.add_child(cara)
	v.add_child(soporte)
	var nombre := Tema.etiqueta(String(d.get("nombre", "")), 13, Tema.TEXTO, true)
	nombre.name = "Nombre"
	nombre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nombre.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(nombre)
	var cargo := String(Idioma.t(String(d.get("cargo", ""))))
	if String(d.get("partido", "")) != "":
		cargo += " · " + String(d["partido"])
	var c := Tema.etiqueta(cargo, 11, Tema.TEXTO_SUAVE)
	c.name = "Cargo"
	c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(c)
	if String(d.get("linea", "")) != "":
		var b := PanelContainer.new()
		b.name = "Burbuja"
		var sb := Tema.caja(Tema.CREMA, 12, Tema.ROJO if espejo else Tema.ORO, 2)
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		sb.content_margin_top = 5
		sb.content_margin_bottom = 6
		b.add_theme_stylebox_override("panel", sb)
		var t := Tema.etiqueta("«%s»" % String(d["linea"]), 12, Tema.TINTA, false, 600)
		t.name = "Linea"
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_child(t)
		v.add_child(b)
	return v
