class_name EscenaMovilizacion
extends RefCounted
## Escena de una movilización de un gremio (sim/movilizaciones.gd; dueño, 16-dic-2026, «Súmalas todas»: «Paros y marchas: gremios que
## se movilizan si una ley los golpea, y negocias o resistes»): arriba, la franja «MOVILIZACIÓN · GREMIO» y la semana; la escalera de
## tres fases (marcha, paro, paro nacional, con los nombres del gremio) con la actual en rojo y las pasadas en oro; quien habla por el
## gremio con su cara y lo que dice; la ley que lo detonó y si sigue en trámite o ya rige; y cuánto cuesta cada semana sin acuerdo. Solo
## presentación: lee ev["movilizacion"] (MovilizacionesTextos.evento).

const ESCALA := 2  # px por pixel del busto: 64 × 72 px


static func crear(mv: Dictionary) -> Control:
	var caja := VBoxContainer.new()
	caja.name = "EscenaMovilizacion"
	caja.add_theme_constant_override("separation", 8)
	caja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cab := HBoxContainer.new()
	cab.alignment = BoxContainer.ALIGNMENT_CENTER
	cab.add_theme_constant_override("separation", 8)
	cab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cab.add_child(Tema.etiqueta_corta(Idioma.t("MOVILIZACIÓN") + " · " + Idioma.t(String(mv.get("nombre", ""))).to_upper(), 11, Tema.ORO, true))
	cab.add_child(_insignia(Idioma.t("SEMANA %d") % int(mv.get("semanas", 1)), Tema.PANEL))
	caja.add_child(cab)
	caja.add_child(_escalera(mv.get("fases", []), int(mv.get("fase", 0))))
	caja.add_child(_lider(mv.get("lider", {})))
	var ley := Tema.etiqueta(Idioma.t("Por la ley «%s» · %s") % [Idioma.t(String(mv.get("ley", ""))),
		Idioma.t("en trámite") if bool(mv.get("tramite", false)) else Idioma.t("ya rige")], 12, Tema.TEXTO)
	ley.name = "Ley"
	ley.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caja.add_child(ley)
	var costo := Tema.etiqueta(costo_texto(mv), 11, Tema.ROJO.lerp(Tema.CREMA, 0.45), false, 600)
	costo.name = "Costo"
	costo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caja.add_child(costo)
	if int(mv.get("bonos", 0)) > 0:  # precedente: cada bono del gobierno encarece el siguiente (leyes.json › movilizaciones › opciones › compensar)
		var pre := Tema.etiqueta(Idioma.t("Bonos pagados a gremios en este gobierno: %d. El próximo sale más caro.") % int(mv["bonos"]), 11,
			Tema.TEXTO_SUAVE, false, 600)
		pre.name = "Precedente"
		pre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caja.add_child(pre)
	caja.add_child(FilasUI.nota(Idioma.t("Gremios, dirigentes y cifras ilustrativos y ficticios.")))
	return caja


static func costo_texto(mv: Dictionary) -> String:
	## «Cada semana sin acuerdo: Aprob. −0,4 · Riesgo +0,8 · Fiscal −0,3 · y −0,8 en sus 3 regiones».
	var partes: Array[String] = []
	for ef in mv.get("costo", []):
		partes.append("%s %s" % [Idioma.t(String(TableroGabinete.NOMBRES_IND.get(String(ef["ind"]), ef["ind"]))), Tema.dec_signo(float(ef["delta"]))])
	var t := Idioma.t("Cada semana sin acuerdo: %s") % " · ".join(partes)
	var n := int(mv.get("regiones", 0))
	if n > 0 and float(mv.get("regional", 0.0)) != 0.0:
		t += " · " + Idioma.t("y %s en sus %d regiones") % [Tema.dec_signo(float(mv["regional"])), n]
	return t


static func _insignia(texto: String, fondo: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := Tema.caja(fondo, 8)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 1
	sb.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(Tema.etiqueta_corta(texto, 10, Tema.CREMA, true))
	return p


static func _escalera(fases: Array, actual: int) -> Control:
	## Las tres fases en fila: la actual en rojo, las pasadas con borde oro y las que vienen apagadas.
	var fila := HBoxContainer.new()
	fila.name = "Escalera"
	fila.add_theme_constant_override("separation", 4)
	fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in range(fases.size()):
		if i > 0:
			var f := Tema.etiqueta_corta("›", 14, Tema.ORO if i <= actual else Tema.TEXTO_SUAVE, true)
			f.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			fila.add_child(f)
		var p := PanelContainer.new()
		p.name = "Fase%d" % i
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.size_flags_stretch_ratio = 1.0
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb: StyleBoxFlat
		var color := Tema.TEXTO_SUAVE
		if i == actual:
			sb = Tema.caja(Tema.ROJO, 10, Tema.ORO, 2)
			color = Tema.CREMA
		elif i < actual:
			sb = Tema.caja(Tema.PANEL, 10, Tema.ORO, 1)
			color = Tema.TEXTO
		else:
			sb = Tema.caja(Tema.PANEL.darkened(0.25), 10)
		sb.content_margin_left = 6
		sb.content_margin_right = 6
		sb.content_margin_top = 5
		sb.content_margin_bottom = 6
		p.add_theme_stylebox_override("panel", sb)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var n := Tema.etiqueta(str(i + 1), 10, Tema.ORO if i <= actual else Tema.TEXTO_SUAVE, true)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(n)
		var l := Tema.etiqueta(Idioma.t(String(fases[i])), 11, color, i == actual, 600)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
		p.add_child(v)
		fila.add_child(p)
	return fila


static func _lider(d: Dictionary) -> Control:
	## Quien habla por el gremio: su busto y, a la derecha, nombre, cargo y su línea en una burbuja crema.
	var h := HBoxContainer.new()
	h.name = "Lider"
	h.add_theme_constant_override("separation", 10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var soporte := Control.new()
	soporte.custom_minimum_size = Vector2(PersonajePixel.COLUMNAS * ESCALA, PersonajePixel.FILAS * ESCALA)
	soporte.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	soporte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pistas: Dictionary = {"retrato": d["retrato"]} if d.get("retrato", {}) is Dictionary and not (d.get("retrato", {}) as Dictionary).is_empty() else {}
	var cara := FichaPersonaje.cara(String(d.get("id", "")), String(d.get("nombre", "")), String(d.get("rol", "otro")), ESCALA, "busto", pistas)
	cara.name = "Cara"
	cara.emocion(LineasPersonajes.emocion_de(String(d.get("animo", "molesto"))))
	soporte.add_child(cara)
	h.add_child(soporte)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nombre := Tema.etiqueta(String(d.get("nombre", "")), 13, Tema.TEXTO, true)
	nombre.name = "Nombre"
	v.add_child(nombre)
	var cargo := Tema.etiqueta(Idioma.t(String(d.get("cargo", ""))), 11, Tema.TEXTO_SUAVE)
	cargo.name = "Cargo"
	v.add_child(cargo)
	if String(d.get("linea", "")) != "":
		var b := PanelContainer.new()
		b.name = "Burbuja"
		var sb := Tema.caja(Tema.CREMA, 12, Tema.ROJO, 2)
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		sb.content_margin_top = 5
		sb.content_margin_bottom = 6
		b.add_theme_stylebox_override("panel", sb)
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var t := Tema.etiqueta("«%s»" % Idioma.t(String(d["linea"])), 12, Tema.TINTA, false, 600)
		t.name = "Linea"
		b.add_child(t)
		v.add_child(b)
	h.add_child(v)
	return h
