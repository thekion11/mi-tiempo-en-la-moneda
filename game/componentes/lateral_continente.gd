class_name LateralContinente
extends RefCounted
## Formato horizontal (§CF): columna a la derecha del mapa de Sudamérica con la leyenda de colores, las potencias y los
## vecinos ordenados por su relación con Chile (cada fila elige el país en el mapa). En el teléfono no existe: la leyenda
## de potencias se dibuja dentro del mapa como siempre.

const FRACCION := 0.5  # parte del ancho que ocupa la columna (el mapa, limitado por el alto, cabe en la otra mitad)
const NOMBRES := {"BRA": "Brasil", "PER": "Perú", "SUR": "Surinam"}  # la geometría trae algunos nombres en inglés


static func nombre(cont: MapaContinente, iso: String) -> String:
	return Idioma.t(String(NOMBRES.get(iso, cont._geo["paises"][iso]["nombre"])))


static func crear(cont: MapaContinente, vec: Dictionary) -> Control:
	var caja := PanelContainer.new()
	caja.name = "LateralContinente"
	caja.add_theme_stylebox_override("panel", Tema.caja(Color(Tema.PANEL, 0.55), 16, Tema.PANEL.lightened(0.25), 1))
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	caja.add_child(sc)
	var v := FilasUI.col(6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	v.add_child(Tema.etiqueta("SUDAMÉRICA", 10, Tema.ORO, true))
	v.add_child(Tema.etiqueta("Relación de cada país con Chile, de 0 a 100. Toca un país en el mapa o en la lista.", 11, Tema.TEXTO_SUAVE))
	v.add_child(_leyenda())
	v.add_child(_seccion(Idioma.t("Potencias")))
	for p in vec.get("potencias", []):
		v.add_child(_ficha(Idioma.t(String(p["nombre"])), float(p["relacion"]), String(p.get("tema", "")), Callable()))
	v.add_child(_seccion(Idioma.t("Vecinos y región")))
	var isos: Array = (vec["paises"] as Dictionary).keys().filter(func(i: String) -> bool: return i != "CHL" and cont._geo.get("paises", {}).has(i))
	var rel := func(i: String) -> float: return float(cont.relaciones.get(i, vec["paises"][i]["relacion"]))
	isos.sort_custom(func(a: String, b: String) -> bool: return rel.call(a) > rel.call(b))
	var grilla := GridContainer.new()
	grilla.columns = 2
	grilla.add_theme_constant_override("h_separation", 6)
	grilla.add_theme_constant_override("v_separation", 6)
	for iso: String in isos:
		var elegir := func() -> void:
			cont.seleccion = iso
			cont.queue_redraw()
			cont.pais_tocado.emit(iso)
		grilla.add_child(_ficha(nombre(cont, iso), rel.call(iso), "", elegir))
	v.add_child(grilla)
	return caja


static func _seccion(texto: String) -> Label:
	var l := Tema.etiqueta(texto.to_upper(), 10, Tema.TEXTO_SUAVE, false, 700)
	l.custom_minimum_size.y = 18
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	return l


static func _leyenda() -> Control:
	## Barra con la misma escala de color del mapa, de «tensa» a «cercana».
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.add_child(Tema.etiqueta_corta("Tensa", 10, Tema.TEXTO_SUAVE))
	var barra := Control.new()
	barra.custom_minimum_size = Vector2(0, 10)
	barra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	barra.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	barra.draw.connect(func() -> void:
		var n := 24
		var w := barra.size.x / float(n)
		for k in range(n):
			barra.draw_rect(Rect2(w * float(k), 0.0, w + 0.5, barra.size.y), Tema.color_aprobacion(25.0 + 40.0 * float(k) / float(n - 1)).darkened(0.15)))
	h.add_child(barra)
	h.add_child(Tema.etiqueta_corta("Cercana", 10, Tema.TEXTO_SUAVE))
	return h


static func _ficha(nombre: String, relacion: float, tema: String, al_tocar: Callable) -> Control:
	## Tarjeta compacta: punto del color de la relación, nombre y cifra; con `al_tocar`, es un botón que elige el país.
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var punto := Control.new()
	punto.custom_minimum_size = Vector2(12, 12)
	punto.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	punto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := Tema.color_aprobacion(relacion).darkened(0.1)
	punto.draw.connect(func() -> void: punto.draw_circle(Vector2(6, 6), 6.0, col))
	h.add_child(punto)
	var tx := FilasUI.col(0)
	tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tx.custom_minimum_size.x = 1.0
	var n := Tema.etiqueta_corta(nombre, 12, Tema.TEXTO, false, 600)
	n.clip_text = true
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tx.add_child(n)
	if tema != "":
		var t := Tema.etiqueta(Idioma.t(tema), 10, Tema.TEXTO_SUAVE)
		tx.add_child(t)
	h.add_child(tx)
	h.add_child(Tema.etiqueta_corta(str(roundi(relacion)), 13, col.lightened(0.25), true))
	var m := MarginContainer.new()
	for lado in ["left", "right"]:
		m.add_theme_constant_override("margin_" + lado, 10)
	for lado in ["top", "bottom"]:
		m.add_theme_constant_override("margin_" + lado, 6)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(h)
	if not al_tocar.is_valid():
		var p := FilasUI.tarjeta(m)
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		return p
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, Tema.TACTIL)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.tooltip_text = Idioma.t("Ver %s en el mapa") % nombre
	b.add_theme_stylebox_override("normal", Tema.caja(Tema.PANEL, 12))
	b.add_theme_stylebox_override("hover", Tema.caja(Tema.PANEL.lightened(0.08), 12, Tema.PANEL.lightened(0.25), 1))
	b.add_theme_stylebox_override("pressed", Tema.caja(Tema.PANEL.darkened(0.15), 12, Tema.ORO, 1))
	b.add_theme_stylebox_override("focus", Tema.caja(Color(0, 0, 0, 0), 12, Tema.ORO, 2))
	b.pressed.connect(al_tocar)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.add_child(m)
	return b
