class_name InformeEconomico
extends RefCounted
## Informe trimestral de la economía (docs/DECISIONES.md §CL): tabla con el valor de cada indicador, su cambio desde el informe anterior y la
## proyección a un año; la inflación frente a su meta y su rango de tolerancia, con la serie de los últimos informes. Cifras ilustrativas
## (el aviso lo dice en su texto, arriba).
## No vive en ninguna pantalla fija: aparece con el aviso trimestral (MotorEconomia.evento_informe).


static func _num(x: float, decimales: int) -> String:
	var t := Tema.dec(absf(x), decimales) if decimales > 0 else Tema.miles(roundi(absf(x)))
	return ("−" if x < 0.0 and t.replace(",", "").replace(".", "").replace("0", "") != "" else "") + t


static func texto_valor(f: Dictionary, clave: String = "valor") -> String:
	## Solo la cifra, con coma decimal: «3,8», «950», «4,30» (la unidad va bajo el nombre del indicador).
	return _num(float(f[clave]), int(f["decimales"]))


static func texto_cambio(f: Dictionary) -> String:
	## «+0,3», «−12», «=» (sin cambio visible con sus decimales).
	var d := float(f["cambio"])
	var paso := pow(10.0, -float(int(f["decimales"])))
	if absf(d) < paso / 2.0:
		return "="
	return ("+" if d > 0.0 else "−") + _num(absf(d), int(f["decimales"]))


static func texto_proyeccion(f: Dictionary) -> String:
	## «2,1 a 3,1»: el rango proyectado a un año.
	return rango(float(f["proy_min"]), float(f["proy_max"]), int(f["decimales"]))


static func rango(desde: float, hasta: float, decimales: int) -> String:
	return ("%s to %s" if Idioma.ingles() else "%s a %s") % [_num(desde, decimales), _num(hasta, decimales)]  # i18n: no


static func color_cambio(f: Dictionary) -> Color:
	var bueno: Variant = f.get("bueno_si_sube", null)
	if bueno == null or texto_cambio(f) == "=":
		return Tema.TEXTO_SUAVE
	return Tema.bien() if (float(f["cambio"]) > 0.0) == bool(bueno) else Tema.mal()


static func crear(informe: Dictionary) -> Control:
	var col := VBoxContainer.new()
	col.name = "InformeEconomico"
	col.add_theme_constant_override("separation", 10)
	var filas: Array = informe["filas"]
	var por_id := {}
	for f in filas:
		por_id[String(f["id"])] = f
	var nuevo := es_nuevo(informe)  # el mismo informe abierto otra vez aparece quieto
	# Titulares: la decisión de tasa y la inflación frente a su meta.
	var tit := HBoxContainer.new()
	tit.add_theme_constant_override("separation", 10)
	var t: Dictionary = informe["tasa"]
	var ft: Dictionary = por_id["tasa"]
	tit.add_child(_titular(Idioma.t("TASA DE POLÍTICA"), "%s %%" % texto_valor(ft), Idioma.t(String(informe["texto_tasa"])) + ("" if String(t["decision"]) == "mantiene" else " " + _num(absf(float(t["cambio"])), 2)),
			Tema.ORO if String(t["decision"]) != "mantiene" else Tema.TEXTO_SUAVE, ft if nuevo else {}))
	var fi: Dictionary = por_id["inflacion"]
	tit.add_child(_titular(Idioma.t("INFLACIÓN ANUAL"), "%s %%" % texto_valor(fi), Idioma.t(String(informe["inflacion"]["texto"])), Tema.bien() if String(informe["inflacion"]["estado"]) == "en_meta" else Tema.mal(), fi if nuevo else {}))
	col.add_child(tit)
	col.add_child(InformeSecciones.resumen(informe))  # §CW: como un informe de política monetaria, parte por el resumen
	# Gráfico de la inflación con su meta, su rango de tolerancia y la proyección a un año.
	var tarjeta := _tarjeta()
	var m: Dictionary = fi["meta"]
	tarjeta.get_child(0).add_child(_encabezado(Idioma.t("Inflación y proyección a un año")))
	tarjeta.get_child(0).add_child(_grafico(informe["serie"], fi, nuevo))
	var nota := Tema.etiqueta(Idioma.t("Meta %s %% · tolerancia %s a %s · proyección %s") % [_num(float(m["centro"]), 1), _num(float(m["min"]), 1), _num(float(m["max"]), 1), texto_proyeccion(fi)], 10, Tema.TEXTO_SUAVE)
	tarjeta.get_child(0).add_child(nota)
	col.add_child(tarjeta)
	col.add_child(InformeSecciones.corredor(informe, nuevo))
	# Una tarjeta por sección: nombre y unidad, tendencia, valor de hoy, cambio y proyección.
	col.add_child(Tema.etiqueta(Idioma.t("Toca un indicador para ver la cifra real de Chile y su fuente."), 12, Tema.TEXTO_SUAVE))
	for g in informe["grupos"]:
		var caja := _tarjeta()
		var cc: VBoxContainer = caja.get_child(0)
		cc.add_child(_encabezado(Idioma.t(String(g["nombre"]))))
		for f in filas:
			if String(f["grupo"]) == String(g["id"]):
				cc.add_child(FuenteIndicador.sobre(_fila(f, informe["serie"]), String(f["id"]), Idioma.t(String(f["nombre"])), "%s %s" % [texto_valor(f), Idioma.t(String(f["unidad"]))]))  # §C5-5
				if f.has("sectores"):
					cc.add_child(InformeSecciones.sectores(f["sectores"], nuevo))
		col.add_child(caja)
	col.add_child(InformeSecciones.tabla(informe))
	col.add_child(InformeSecciones.escenarios(informe))
	col.add_child(FuenteIndicador.otras())
	return col


static func es_nuevo(informe: Dictionary) -> bool:
	return CifraViva.es_nuevo("informe", hash((informe["filas"] as Array).map(func(f: Dictionary) -> String: return texto_valor(f) + texto_cambio(f))))


static func _tarjeta() -> PanelContainer:
	var caja := PanelContainer.new()
	var est := Tema.caja(Color("#14405F"), 14)
	est.content_margin_left = 14.0
	est.content_margin_right = 14.0
	est.content_margin_top = 10.0
	est.content_margin_bottom = 12.0
	caja.add_theme_stylebox_override("panel", est)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	caja.add_child(v)
	return caja


static func _encabezado(texto: String) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.add_child(Tema.etiqueta_corta(texto.to_upper(), 10, Tema.ORO, true))
	var raya := ColorRect.new()
	raya.color = Color(Tema.ORO, 0.25)
	raya.custom_minimum_size = Vector2(0, 1)
	raya.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	raya.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	raya.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(raya)
	return h


static func _titular(rotulo: String, cifra: String, estado: String, color: Color, f: Dictionary = {}) -> Control:
	## Con `f` (la fila del indicador), la cifra cuenta desde el informe anterior hasta el de hoy.
	var caja := PanelContainer.new()
	caja.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var est := Tema.caja(FilasUI.HONDO, 14, Color(Tema.ORO, 0.45), 1)
	est.content_margin_left = 12.0
	est.content_margin_right = 12.0
	est.content_margin_top = 10.0
	est.content_margin_bottom = 10.0
	caja.add_theme_stylebox_override("panel", est)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.add_child(Tema.etiqueta_corta(rotulo, 10, Tema.TEXTO_SUAVE, false, 600))
	var num := Tema.etiqueta_corta(cifra, 28, Tema.TEXTO, true)
	if not f.is_empty() and texto_cambio(f) != "=":
		Movimiento.contar(num, float(f["valor"]), func(x: float) -> String: return "%s %%" % _num(x, int(f["decimales"])), float(f["valor"]) - float(f["cambio"]), CifraViva.DUR, 0.2)
	v.add_child(num)
	var chip := PanelContainer.new()
	chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var ec := Tema.caja(Color(color, 0.18), 9)
	ec.content_margin_left = 8.0
	ec.content_margin_right = 8.0
	ec.content_margin_top = 2.0
	ec.content_margin_bottom = 2.0
	chip.add_theme_stylebox_override("panel", ec)
	chip.add_child(Tema.etiqueta_corta(estado, 11, color, false, 600))
	v.add_child(chip)
	caja.add_child(v)
	return caja


static func _fila(f: Dictionary, serie: Array) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var nom := VBoxContainer.new()
	nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nom.add_theme_constant_override("separation", 0)
	var n := Tema.etiqueta_corta(Idioma.t(String(f["nombre"])), 12, Tema.TEXTO, false, 600)
	n.clip_text = true
	nom.add_child(n)
	var sub := Tema.etiqueta_corta(Idioma.t("%s · a un año %s") % [Idioma.t(String(f["unidad"])), texto_proyeccion(f)], 10, Tema.TEXTO_SUAVE)
	sub.clip_text = true
	nom.add_child(sub)
	h.add_child(nom)
	h.add_child(_tendencia(f, serie))
	var val := Tema.etiqueta_corta(texto_valor(f), 15, Tema.TEXTO, true)
	val.custom_minimum_size = Vector2(50, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(val)
	var cam := Tema.etiqueta_corta(texto_cambio(f), 12, color_cambio(f), false, 600)
	cam.custom_minimum_size = Vector2(42, 0)
	cam.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(cam)
	return h


static func _puntos(serie: Array, f: Dictionary) -> Array[float]:
	var pts: Array[float] = []
	for p in serie:
		if (p["valores"] as Dictionary).has(String(f["id"])):
			pts.append(float(p["valores"][String(f["id"])]))
	if pts.is_empty() or absf(pts.back() - float(f["valor"])) >= maxf(absf(float(f["proy_max"]) - float(f["proy_min"])) / 8.0, 0.0001):  # el informe redondea: no es un punto nuevo
		pts.append(float(f["valor"]))
	return pts


static func _tendencia(f: Dictionary, serie: Array) -> Control:
	## Línea pequeña con los últimos informes del indicador.
	var g := Control.new()
	g.custom_minimum_size = Vector2(46, 22)
	g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pts := _puntos(serie, f)
	var color := color_cambio(f)
	g.draw.connect(func() -> void:
		var lo: float = pts.min()
		var hi: float = pts.max()
		if hi - lo < 0.0001:
			hi = lo + 1.0
			lo -= 1.0
		var linea := PackedVector2Array()
		for i in range(pts.size()):
			linea.append(Vector2(3.0 + (g.size.x - 6.0) * (float(i) / float(maxi(1, pts.size() - 1))), g.size.y - 3.0 - (pts[i] - lo) / (hi - lo) * (g.size.y - 6.0)))
		if linea.size() > 1:
			g.draw_polyline(linea, Color(color, 0.9), 1.5, true)
		g.draw_circle(linea[linea.size() - 1], 2.5, color))
	return g


static func _grafico(serie: Array, f: Dictionary, animar: bool = false) -> Control:
	## Serie de la inflación en los últimos informes sobre la banda de tolerancia y la meta, con el abanico de la proyección a un año.
	var g := Control.new()
	g.name = "GraficoInflacion"
	g.custom_minimum_size = Vector2(0, 104)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var meta: Dictionary = f["meta"]
	var pts := _puntos(serie, f)
	var lo := minf(float(meta["min"]) - 1.0, float(f["proy_min"]) - 0.5)
	var hi := maxf(float(meta["max"]) + 1.0, float(f["proy_max"]) + 0.5)
	for x in pts:
		lo = minf(lo, x - 0.5)
		hi = maxf(hi, x + 0.5)
	var fuente := Tema.fuente_texto(600)
	g.draw.connect(func() -> void:
		var eje := 24.0  # columna de las cifras del eje
		var w := g.size.x - eje
		var h := g.size.y
		var y := func(x: float) -> float: return h - (x - lo) / (hi - lo) * h
		g.draw_rect(Rect2(eje, y.call(float(meta["max"])), w, y.call(float(meta["min"])) - y.call(float(meta["max"]))), Color(Tema.bien(), 0.14))
		for marca in [float(meta["min"]), float(meta["centro"]), float(meta["max"])]:
			g.draw_string(fuente, Vector2(0, y.call(marca) + 4.0), Idioma.t(_num(marca, 0)), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Tema.TEXTO_SUAVE)
		g.draw_dashed_line(Vector2(eje, y.call(float(meta["centro"]))), Vector2(eje + w, y.call(float(meta["centro"]))), Color(Tema.bien(), 0.75), 1.0, 4.0)
		var corte := eje + w * 0.72  # a la derecha del corte, la proyección
		var n := pts.size()
		var linea := PackedVector2Array()
		for i in range(n):
			linea.append(Vector2(eje + 4.0 + (corte - eje - 4.0) * (float(i) / float(maxi(1, n - 1))), y.call(pts[i])))
		var t := float(g.get_meta("avance", 1.0))  # primero la serie; al llegar a hoy se abre el abanico de la proyección
		var fin_serie: Vector2 = linea[n - 1]
		linea = CifraViva.recorte(linea, t / 0.7)
		var fin: Vector2 = linea[linea.size() - 1]
		var abre := clampf((t - 0.7) / 0.3, 0.0, 1.0)
		var a := fin_serie.lerp(Vector2(eje + w - 2.0, y.call(float(f["proy_max"]))), abre)
		var b := fin_serie.lerp(Vector2(eje + w - 2.0, y.call(float(f["proy_min"]))), abre)
		if abre > 0.01:
			g.draw_colored_polygon(PackedVector2Array([fin, a, b]), Color(Tema.ORO, 0.22))
			g.draw_dashed_line(fin, (a + b) / 2.0, Color(Tema.ORO, 0.8), 1.5, 3.0)
		g.draw_line(Vector2(corte, 0), Vector2(corte, h), Color(Tema.TEXTO_SUAVE, 0.25), 1.0)
		if n > 1 and fin.x > linea[0].x + 0.5:
			var relleno := linea.duplicate()
			relleno.append(Vector2(fin.x, h))
			relleno.append(Vector2(linea[0].x, h))
			g.draw_colored_polygon(relleno, Color(Tema.ORO, 0.10))
			g.draw_polyline(linea, Tema.ORO, 2.5, true)
		g.draw_circle(fin, 5.0, Color("#14405F"))
		g.draw_circle(fin, 3.5, Tema.ORO))
	if animar:
		CifraViva.trazar(g)
	return g
