class_name PanelIndicadores
extends RefCounted
## Apartado «Indicadores» (dueño, 23-dic-2026: «a detalle los índices, como si fuera un informe … un apartado solo de los indicadores
## generales»; docs/INDICES_SOCIALES.md). Todos los indicadores de la partida en un solo lugar, agrupados (generales, económicos, sociales,
## educación y cultura, seguridad e instituciones): cada fila con su tendencia desde el inicio del mandato, el valor de hoy y el cambio en tu
## gobierno, en verde si mejoró y en rojo si empeoró. Arriba, el balance del gobierno (cuántos mejoraron y cuáles más). Al tocar una fila se
## abre su ficha: gráfico grande desde el inicio del mandato y la cifra real de Chile con su fuente (FuenteIndicador). Solo presentación: lee
## IndicesVista y MotorIndices.resumen_mandato; no cambia la partida. Se abre desde Gestión › «Indicadores» (HojasGestion).

const FONDO_TARJETA := Color("#14405F")
const ALTO_FILA := 52.0


static func crear(motor: MotorTurno, capa: Control) -> Control:
	var col := FilasUI.col(10)
	col.name = "PanelIndicadores"
	var r := motor.mod.indices.resumen_mandato()
	if r.is_empty():
		col.add_child(FilasUI.vacio(Idioma.t("Esta partida no trae indicadores.")))
		return FilasUI.scroll(col)
	var por_id := {}
	for f in r["filas"]:
		por_id[String(f["id"])] = f
	col.add_child(_balance(r))
	if motor.mod.indices.epoca():
		var ne := FilasUI.nota(Idioma.t("Gobierno de época: solo se muestran los indicadores que se medían entonces y tienen una cifra de la época."))
		ne.name = "NotaEpoca"
		col.add_child(ne)
	var sc := FilasUI.scroll(col)
	sc.name = "ListaIndicadores"
	var secs := IndicesVista.secciones(motor)
	var tarjetas: Array[Control] = []
	var cuerpo: Container = GridContainer.new() if Disposicion.activa() else FilasUI.col(10)
	if cuerpo is GridContainer:
		(cuerpo as GridContainer).columns = 2
		cuerpo.add_theme_constant_override("h_separation", 12)
		cuerpo.add_theme_constant_override("v_separation", 12)
	for s in secs:
		var t := _seccion(motor, s, por_id)
		tarjetas.append(t)
		cuerpo.add_child(t)
	col.add_child(_atajos(secs, tarjetas, sc))
	col.add_child(cuerpo)
	if motor.economia.informe_visible() and (motor.estado.economia.get("serie", []) as Array).size() > 1:
		var inf := Tema.boton_secundario("Informe económico  ›", Tema.CREMA, 44)
		inf.name = "BotonInformeDesdeIndicadores"
		inf.pressed.connect(func() -> void: capa.add_child(HojasGestion.informe(motor)))
		col.add_child(inf)
	col.add_child(FilasUI.nota(Idioma.t("Las cifras de tu partida son del juego. Toca un indicador para ver su gráfico y la cifra real de Chile con su fuente.")))
	return sc


static func _num(x: float, dec: int) -> String:
	return InformeEconomico.texto_valor({"valor": x, "decimales": dec})


static func _cambio(f: Dictionary) -> String:
	return InformeEconomico.texto_cambio(f)


static func _color(f: Dictionary) -> Color:
	return InformeEconomico.color_cambio(f)


static func _encabezado(texto: String) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.add_child(Tema.etiqueta_corta(texto.to_upper(), 11, Tema.ORO, true))
	var raya := ColorRect.new()
	raya.color = Color(Tema.ORO, 0.25)
	raya.custom_minimum_size = Vector2(0, 1)
	raya.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	raya.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	raya.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(raya)
	return h


static func _caja(color: Color = FONDO_TARJETA, borde: Color = Color(0, 0, 0, 0)) -> PanelContainer:
	var caja := PanelContainer.new()
	var est := Tema.caja(color, 14, borde, 1 if borde.a > 0.0 else 0)
	est.content_margin_left = 14.0
	est.content_margin_right = 14.0
	est.content_margin_top = 10.0
	est.content_margin_bottom = 12.0
	caja.add_theme_stylebox_override("panel", est)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	caja.add_child(v)
	return caja


static func _relevancia(f: Dictionary) -> float:
	## Tamaño del cambio relativo a la cifra de partida (para elegir lo que más se movió, no lo que tiene cifras más grandes).
	return absf(float(f["cambio"])) / maxf(absf(float(f["inicio"])), 1.0)


static func _balance(r: Dictionary) -> Control:
	## Balance del gobierno: semanas, cuántos indicadores mejoraron y empeoraron, y los tres que más subieron y bajaron.
	var caja := _caja(FilasUI.HONDO, Color(Tema.ORO, 0.45))
	caja.name = "BalanceIndicadores"
	var v: VBoxContainer = caja.get_child(0)
	v.add_child(_encabezado(Idioma.t("Tu gobierno en cifras")))
	var sem := int(r["semanas"])
	v.add_child(Tema.etiqueta(Idioma.t("Cambio desde el inicio del mandato, tras %s.") % Tema.cuantos(sem, "semana", "semanas") if sem > 0 else Idioma.t("Recién empieza el mandato: los cambios se verán con las semanas."), 12, Tema.TEXTO_SUAVE))
	var mejor: Array = []
	var peor: Array = []
	var igual := 0
	for f in r["filas"]:
		if int(f["mejora"]) > 0:
			mejor.append(f)
		elif int(f["mejora"]) < 0:
			peor.append(f)
		else:
			igual += 1
	var cifras := HBoxContainer.new()
	cifras.name = "Conteo"
	cifras.add_theme_constant_override("separation", 8)
	for par in [[mejor.size(), "Mejoraron", Tema.bien()], [peor.size(), "Empeoraron", Tema.mal()], [igual, "Sin cambio", Tema.TEXTO_SUAVE]]:
		var c := VBoxContainer.new()
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.add_theme_constant_override("separation", -2)
		c.add_child(Tema.etiqueta_corta(str(par[0]), 26, par[2], true))
		c.add_child(Tema.etiqueta_corta(Idioma.t(String(par[1])), 11, Tema.TEXTO_SUAVE, false, 600))
		cifras.add_child(c)
	v.add_child(cifras)
	mejor.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _relevancia(a) > _relevancia(b))
	peor.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _relevancia(a) > _relevancia(b))
	for par in [[mejor, "Lo que más mejoró"], [peor, "Lo que más empeoró"]]:
		if (par[0] as Array).is_empty():
			continue
		v.add_child(Tema.etiqueta_corta(Idioma.t(String(par[1])), 11, Tema.TEXTO, true))
		for f in (par[0] as Array).slice(0, 3):
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 6)
			var n := Tema.etiqueta_corta(Idioma.t(String(f["nombre"])), 12, Tema.TEXTO)
			n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			n.clip_text = true
			h.add_child(n)
			h.add_child(Tema.etiqueta_corta("%s → %s" % [_num(float(f["inicio"]), int(f["decimales"])), _num(float(f["fin"]), int(f["decimales"]))], 12, Tema.TEXTO_SUAVE))
			h.add_child(Tema.etiqueta_corta(_cambio(f), 12, _color(f), true))
			v.add_child(h)
	return caja


static func _atajos(secs: Array, tarjetas: Array[Control], sc: ScrollContainer) -> Control:
	## Fila de botones para saltar a cada sección (44 px de alto; se desliza de lado si no cabe).
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 6)
	for i in range(secs.size()):
		var b := Tema.boton(Idioma.t(String(secs[i]["nombre"])), Tema.PANEL, Tema.TEXTO, 12, 44)
		b.name = "Ir_" + String(secs[i]["id"])
		b.custom_minimum_size.x = maxf(Tema.TACTIL, Tema.fuente_titulo().get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 28.0)
		var t: Control = tarjetas[i]
		b.pressed.connect(func() -> void:
			if is_instance_valid(sc) and is_instance_valid(t):
				sc.scroll_vertical = int(t.get_global_rect().position.y - sc.get_global_rect().position.y) + sc.scroll_vertical)
		fila.add_child(b)
	var d := ScrollContainer.new()
	d.name = "AtajosSecciones"
	d.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	d.custom_minimum_size.y = 48.0
	d.add_child(fila)
	return d


static func _seccion(motor: MotorTurno, s: Dictionary, por_id: Dictionary) -> Control:
	var caja := _caja()
	caja.name = "Seccion_" + String(s["id"])
	caja.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caja.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var v: VBoxContainer = caja.get_child(0)
	v.add_child(_encabezado(Idioma.t(String(s["nombre"]))))
	if String(s["texto"]) != "":
		v.add_child(Tema.etiqueta(Idioma.t(String(s["texto"])), 11, Tema.TEXTO_SUAVE))
	for id in s["ids"]:
		if por_id.has(id):
			v.add_child(_fila(motor, por_id[id]))
	return caja


static func _fila(motor: MotorTurno, f: Dictionary) -> Control:
	var id := String(f["id"])
	var pts := IndicesVista.serie(motor, id)
	var color := _color(f)
	var caja := MarginContainer.new()
	caja.name = "Fila_" + id
	caja.custom_minimum_size.y = ALTO_FILA
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var marca := ColorRect.new()
	marca.color = color if int(f["mejora"]) != 0 else Color(Tema.TEXTO_SUAVE, 0.35)
	marca.custom_minimum_size = Vector2(3, 0)
	marca.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(marca)
	var nom := VBoxContainer.new()
	nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nom.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nom.add_theme_constant_override("separation", 0)
	var n := Tema.etiqueta(Idioma.t(String(f["nombre"])), 12, Tema.TEXTO, false, 600)  # el nombre completo, en dos líneas si hace falta
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nom.add_child(n)
	var sub := Tema.etiqueta_corta(Idioma.t("al empezar %s · %s") % [_num(float(f["inicio"]), int(f["decimales"])), Idioma.t(String(f["unidad"]))], 10, Tema.TEXTO_SUAVE)
	sub.clip_text = true
	nom.add_child(sub)
	h.add_child(nom)
	h.add_child(_mini(pts, color))
	var val := Tema.etiqueta_corta(_num(float(f["fin"]), int(f["decimales"])), 15, Tema.TEXTO, true)
	val.custom_minimum_size = Vector2(54, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(val)
	var cam := Tema.etiqueta_corta(_cambio(f), 12, color, false, 600)
	cam.custom_minimum_size = Vector2(46, 0)
	cam.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(cam)
	caja.add_child(h)
	var b := Button.new()
	b.name = "Ver"
	b.flat = true
	b.custom_minimum_size = Vector2(Tema.TACTIL, Tema.TACTIL)
	b.mouse_filter = Control.MOUSE_FILTER_PASS  # la lista sigue deslizándose bajo el dedo
	b.accessibility_name = "%s: %s, %s" % [Idioma.t(String(f["nombre"])), _num(float(f["fin"]), int(f["decimales"])), _cambio(f)]
	b.pressed.connect(func() -> void: abrir_ficha(b, motor, f))
	caja.add_child(b)
	return caja


static func _escala(pts: PackedVector2Array) -> Vector4:
	## (x_max, y_min, y_max, 0) para dibujar la serie.
	var lo := INF
	var hi := -INF
	var xm := 1.0
	for p in pts:
		lo = minf(lo, p.y)
		hi = maxf(hi, p.y)
		xm = maxf(xm, p.x)
	if hi - lo < 0.000001:
		var pad := maxf(absf(hi) * 0.02, 0.001)
		lo -= pad
		hi += pad
	return Vector4(xm, lo, hi, 0.0)


static func _mini(pts: PackedVector2Array, color: Color) -> Control:
	## Tendencia desde el inicio del mandato: línea, la cifra de partida punteada y el punto de hoy.
	var g := Control.new()
	g.name = "Tendencia"
	g.custom_minimum_size = Vector2(56, 26)
	g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var e := _escala(pts)
	g.draw.connect(func() -> void:
		if pts.is_empty():
			return
		var linea := PackedVector2Array()
		for p in pts:
			linea.append(Vector2(3.0 + (g.size.x - 6.0) * p.x / e.x, g.size.y - 3.0 - (p.y - e.y) / (e.z - e.y) * (g.size.y - 6.0)))
		g.draw_dashed_line(Vector2(3.0, linea[0].y), Vector2(g.size.x - 3.0, linea[0].y), Color(Tema.TEXTO_SUAVE, 0.4), 1.0, 2.0)
		if linea.size() > 1:
			g.draw_polyline(linea, Color(color, 0.95), 1.5, true)
		g.draw_circle(linea[linea.size() - 1], 2.5, color))
	return g


static func grafico(pts: PackedVector2Array, f: Dictionary) -> Control:
	## Gráfico grande de la ficha: serie desde el inicio del mandato con área, línea de partida, cifras del eje y semanas.
	var g := Control.new()
	g.name = "GraficoIndicador"
	g.custom_minimum_size = Vector2(0, 130)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var e := _escala(pts)
	var color := _color(f) if int(f["mejora"]) != 0 else Tema.ORO
	var dec := int(f["decimales"])
	var fuente := Tema.fuente_texto(600)
	g.draw.connect(func() -> void:
		if pts.is_empty():
			return
		var eje := 44.0
		var w := g.size.x - eje - 6.0
		var h := g.size.y - 18.0
		var a := func(p: Vector2) -> Vector2: return Vector2(eje + w * p.x / e.x, 4.0 + (h - 8.0) * (1.0 - (p.y - e.y) / (e.z - e.y)))
		for y in [e.y, e.z]:
			var py: float = (a.call(Vector2(0.0, y)) as Vector2).y
			g.draw_line(Vector2(eje, py), Vector2(eje + w, py), Color(Tema.TEXTO_SUAVE, 0.15), 1.0)
			g.draw_string(fuente, Vector2(0, py + 4.0), _num(y, dec), HORIZONTAL_ALIGNMENT_LEFT, eje - 4.0, 10, Tema.TEXTO_SUAVE)
		var linea := PackedVector2Array()
		for p in pts:
			linea.append(a.call(p))
		g.draw_dashed_line(Vector2(eje, linea[0].y), Vector2(eje + w, linea[0].y), Color(Tema.TEXTO_SUAVE, 0.55), 1.0, 4.0)
		if linea.size() > 1:
			var relleno := linea.duplicate()
			relleno.append(Vector2(linea[linea.size() - 1].x, h))
			relleno.append(Vector2(linea[0].x, h))
			g.draw_colored_polygon(relleno, Color(color, 0.12))
			g.draw_polyline(linea, color, 2.5, true)
		var fin: Vector2 = linea[linea.size() - 1]
		g.draw_circle(fin, 5.0, FONDO_TARJETA)
		g.draw_circle(fin, 3.5, color)
		g.draw_string(fuente, Vector2(eje, g.size.y - 2.0), Idioma.t("Inicio"), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Tema.TEXTO_SUAVE)
		g.draw_string(fuente, Vector2(eje, g.size.y - 2.0), Idioma.t("Semana %d") % int(e.x), HORIZONTAL_ALIGNMENT_RIGHT, w, 10, Tema.TEXTO_SUAVE))
	return g


static func abrir_ficha(desde: Control, motor: MotorTurno, f: Dictionary) -> CanvasLayer:
	## Ficha del indicador sobre la hoja: gráfico desde el inicio del mandato, al empezar, hoy y el cambio, y la cifra real con su fuente.
	var raiz := desde.get_tree().root
	var previa := raiz.get_node_or_null("FichaDeIndicador")
	if previa != null:
		previa.free()
	var capa := CanvasLayer.new()
	capa.name = "FichaDeIndicador"
	capa.layer = 80
	var hoja := Control.new()
	hoja.name = "Hoja"
	hoja.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hoja.set_meta("atras", capa.queue_free)  # botón Atrás de Android
	capa.add_child(hoja)
	var velo := ColorRect.new()
	velo.color = Color(0.02, 0.07, 0.12, 0.78)
	velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	velo.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and not ev.pressed:
			capa.queue_free())
	hoja.add_child(velo)
	var c := FilasUI.col(8)
	var nombre := Idioma.t(String(f["nombre"]))
	c.add_child(Tema.etiqueta(nombre, 18, Tema.TEXTO, true))
	c.add_child(Tema.etiqueta_corta(Idioma.t(String(f["unidad"])), 11, Tema.TEXTO_SUAVE))
	c.add_child(grafico(IndicesVista.serie(motor, String(f["id"])), f))
	var cifras := HBoxContainer.new()
	cifras.name = "Cifras"
	cifras.add_theme_constant_override("separation", 8)
	for par in [["Al empezar", _num(float(f["inicio"]), int(f["decimales"])), Tema.TEXTO], ["Hoy", _num(float(f["fin"]), int(f["decimales"])), Tema.TEXTO], ["En tu gobierno", _cambio(f), _color(f)]]:
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", -2)
		v.add_child(Tema.etiqueta_corta(Idioma.t(String(par[0])), 10, Tema.TEXTO_SUAVE, false, 600))
		v.add_child(Tema.etiqueta_corta(String(par[1]), 20, par[2], true))
		cifras.add_child(v)
	c.add_child(cifras)
	var real := FuenteIndicador.bloque(String(f["id"]))
	if real != null:
		c.add_child(real)
	var cerrar := Tema.boton("Cerrar", Tema.OCEANO, Tema.TEXTO, 13, 48)
	cerrar.name = "Cerrar"
	cerrar.pressed.connect(capa.queue_free)
	c.add_child(cerrar)
	var t := FilasUI.tarjeta(c)
	t.set_anchors_preset(Control.PRESET_CENTER)
	t.grow_horizontal = Control.GROW_DIRECTION_BOTH
	t.grow_vertical = Control.GROW_DIRECTION_BOTH
	t.custom_minimum_size.x = minf(desde.get_viewport_rect().size.x - 32.0, 520.0)
	hoja.add_child(t)
	raiz.add_child(capa)
	var ref: WeakRef = weakref(capa)
	desde.tree_exiting.connect(func() -> void:  # la ficha se va con su panel
		if ref.get_ref() != null:
			(ref.get_ref() as Node).queue_free(), CONNECT_ONE_SHOT)
	return capa
