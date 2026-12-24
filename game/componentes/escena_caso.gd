class_name EscenaCaso
extends RefCounted
## Escena de un caso de corrupción (sim/casos_corrupcion.gd; dueño, 16-dic-2026, «Súmalas todas»: «Escándalos de corrupción: un
## ministro aparece en un caso y eliges entre defenderlo, sacarlo o investigar»): la franja «CASO DE CORRUPCIÓN» con el estado del caso
## (abierto, sin o con responsabilidad, pruebas nuevas, archivado), una portada del medio ficticio con el titular y el nombre del caso, y
## las caras de quien dirige el ministerio y de quien lo destapó con lo que dice cada uno. Solo presentación: lee ev["caso"]
## (CasosTextos). El caso y el medio son ficticios: la nota al pie lo dice.

const ESCALA := 2  # px por pixel del busto: 64 × 72 px
const _ESTADOS := {"abierto": "CASO ABIERTO", "limpio": "SIN RESPONSABILIDAD", "culpable": "CON RESPONSABILIDAD", "reaparece": "PRUEBAS NUEVAS",
	"archiva_def": "ARCHIVADO", "archiva_sac": "ARCHIVADO"}


static func crear(c: Dictionary) -> Control:
	var caja := VBoxContainer.new()
	caja.name = "EscenaCaso"
	caja.add_theme_constant_override("separation", 8)
	caja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var estado := String(c.get("estado", "abierto"))
	var cab := HBoxContainer.new()
	cab.alignment = BoxContainer.ALIGNMENT_CENTER
	cab.add_theme_constant_override("separation", 8)
	cab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cab.add_child(Tema.etiqueta_corta(Idioma.t("CASO DE CORRUPCIÓN"), 11, Tema.ORO, true))
	var bueno := estado in ["limpio", "archiva_def"]
	cab.add_child(_insignia(Idioma.t(String(_ESTADOS.get(estado, "CASO ABIERTO"))), Tema.bien().darkened(0.35) if bueno else Tema.ROJO))
	caja.add_child(cab)
	caja.add_child(_portada(c))
	var mi: Dictionary = c.get("ministro", {})
	var pj: Dictionary = c.get("periodista", {})
	if not mi.is_empty() or not pj.is_empty():
		var fila := HBoxContainer.new()
		fila.name = "Caras"
		fila.add_theme_constant_override("separation", 10)
		fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not mi.is_empty():
			fila.add_child(_lado(mi, Tema.ORO))
		if not pj.is_empty():
			fila.add_child(_lado(pj, Tema.ROJO))
		caja.add_child(fila)
	if String(c.get("nota", "")) != "":
		caja.add_child(FilasUI.nota(Idioma.t(String(c["nota"]))))
	return caja


static func _insignia(texto: String, fondo: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.name = "Estado"
	var sb := Tema.caja(fondo, 8)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 1
	sb.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(Tema.etiqueta_corta(texto, 10, Tema.CREMA, true))
	return p


static func _portada(c: Dictionary) -> Control:
	## Recorte de diario: el medio en versalitas, una raya, el titular grande en tinta y el nombre del caso.
	var p := PanelContainer.new()
	p.name = "Portada"
	var sb := Tema.caja(Tema.CREMA, 6, Tema.TINTA, 1)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 10
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var medio := Tema.etiqueta(String(c.get("medio", "")).to_upper(), 11, Tema.TINTA, true)
	medio.name = "Medio"
	medio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(medio)
	var raya := ColorRect.new()
	raya.color = Tema.TINTA
	raya.custom_minimum_size = Vector2(0, 2)
	raya.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(raya)
	var tit := Tema.etiqueta(Idioma.t(String(c.get("titular", ""))), 17, Tema.TINTA, true)
	tit.name = "Titular"
	v.add_child(tit)
	var nombre := Tema.etiqueta(Idioma.t(String(c.get("nombre", ""))), 11, Tema.ROJO.darkened(0.2), false, 600)
	nombre.name = "NombreCaso"
	v.add_child(nombre)
	p.add_child(v)
	return p


static func _lado(d: Dictionary, borde: Color) -> Control:
	## Busto con nombre, cargo y, si dice algo, su línea en una burbuja crema.
	var v := VBoxContainer.new()
	v.name = "Lado_" + String(d.get("id", ""))
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 3)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var soporte := Control.new()
	soporte.custom_minimum_size = Vector2(PersonajePixel.COLUMNAS * ESCALA, PersonajePixel.FILAS * ESCALA)
	soporte.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	soporte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cara := FichaPersonaje.cara(String(d.get("id", "")), String(d.get("nombre", "")), String(d.get("rol", "ministro")), ESCALA, "busto")
	cara.name = "Cara"
	cara.emocion(LineasPersonajes.emocion_de(String(d.get("animo", "neutral"))))
	soporte.add_child(cara)
	v.add_child(soporte)
	var nombre := Tema.etiqueta(String(d.get("nombre", "")), 12, Tema.TEXTO, true)
	nombre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(nombre)
	var cargo := Idioma.t(String(d.get("cargo", "")))
	if String(d.get("partido", "")) != "":
		cargo += " · " + String(d["partido"])
	var c := Tema.etiqueta(cargo, 10, Tema.TEXTO_SUAVE)
	c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(c)
	if String(d.get("linea", "")) != "":
		var b := PanelContainer.new()
		b.name = "Burbuja"
		var sb := Tema.caja(Tema.CREMA, 12, borde, 2)
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		sb.content_margin_top = 5
		sb.content_margin_bottom = 6
		b.add_theme_stylebox_override("panel", sb)
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var t := Tema.etiqueta("«%s»" % Idioma.t(String(d["linea"])), 12, Tema.TINTA, false, 600)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_child(t)
		v.add_child(b)
	return v
