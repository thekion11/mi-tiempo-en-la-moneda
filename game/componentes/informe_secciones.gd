class_name InformeSecciones
extends RefCounted
## Secciones largas del informe económico (docs/DECISIONES.md §CW), al estilo de un informe de política monetaria: resumen por temas, corredor
## de la tasa, tabla de proyecciones a uno, dos y tres años, escenarios de sensibilidad y balance de riesgos. Solo presentación: las cifras y
## los textos vienen de MotorEconomia.informe() (InformeEconomia.ampliar).


static func texto_resumen(p: Dictionary) -> String:
	## Rellena la plantilla del párrafo con sus cifras, con coma decimal.
	var t := Idioma.t(String(p["plantilla"]))
	if String(p["tema"]) == "politica":  # junta dos frases (decisión y corredor): se traducen por separado
		var frases: Array[String] = []
		for x in String(p["plantilla"]).split(". "):
			frases.append(Idioma.t(x.trim_suffix(".") + "."))
		t = " ".join(frases)
	for clave in p["cifras"].keys():
		t = t.replace("{%s}" % clave, InformeEconomico._num(float(p["cifras"][clave][0]), int(p["cifras"][clave][1])))
	return t


static func texto_rango(r: Dictionary, decimales: int) -> String:
	return InformeEconomico.rango(float(r["min"]), float(r["max"]), decimales)


static func resumen(informe: Dictionary) -> Control:
	var caja := InformeEconomico._tarjeta()
	caja.name = "ResumenInforme"
	var v: VBoxContainer = caja.get_child(0)
	v.add_child(InformeEconomico._encabezado(Idioma.t("Resumen")))
	for p in informe["resumen"]:
		v.add_child(Tema.etiqueta_corta(Idioma.t(String(p["titulo"])), 11, Tema.TEXTO, false, 600))
		var parrafo := Tema.etiqueta(texto_resumen(p), 12, Tema.TEXTO_SUAVE)
		parrafo.set_meta("tema", String(p["tema"]))
		v.add_child(parrafo)
	return caja


static func corredor(informe: Dictionary, animar: bool = false) -> Control:
	## Corredor de la tasa: la trayectoria central por trimestre y la banda que se abre con el tiempo.
	var caja := InformeEconomico._tarjeta()
	caja.name = "CorredorTasa"
	var v: VBoxContainer = caja.get_child(0)
	v.add_child(InformeEconomico._encabezado(Idioma.t("Corredor de la tasa a dos años")))
	var pts: Array = informe["corredor"]
	var hoy := float(informe["tasa"]["valor"])
	var lo := hoy
	var hi := hoy
	for p in pts:
		lo = minf(lo, float(p["min"]))
		hi = maxf(hi, float(p["max"]))
	lo -= 0.25
	hi += 0.25
	var g := Control.new()
	g.custom_minimum_size = Vector2(0, 96)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fuente := Tema.fuente_texto(600)
	g.draw.connect(func() -> void:
		var eje := 30.0
		var w := g.size.x - eje - 4.0
		var h := g.size.y
		var y := func(x: float) -> float: return h - (x - lo) / (hi - lo) * h
		var n := pts.size()
		var arriba := PackedVector2Array([Vector2(eje, y.call(hoy))])
		var abajo := PackedVector2Array([Vector2(eje, y.call(hoy))])
		var centro := PackedVector2Array([Vector2(eje, y.call(hoy))])
		for i in range(n):
			var x := eje + w * float(i + 1) / float(n)
			arriba.append(Vector2(x, y.call(float(pts[i]["max"]))))
			abajo.append(Vector2(x, y.call(float(pts[i]["min"]))))
			centro.append(Vector2(x, y.call(float(pts[i]["centro"]))))
			if (i + 1) % 4 == 0:  # una marca por año
				g.draw_line(Vector2(x, 0), Vector2(x, h), Color(Tema.TEXTO_SUAVE, 0.2), 1.0)
		var t := float(g.get_meta("avance", 1.0))  # el corredor se abre desde hoy hacia adelante
		arriba = CifraViva.recorte(arriba, t)
		abajo = CifraViva.recorte(abajo, t)
		centro = CifraViva.recorte(centro, t)
		var banda := arriba.duplicate()
		for i in range(abajo.size() - 1, 0, -1):
			banda.append(abajo[i])
		if t > 0.01:
			g.draw_colored_polygon(banda, Color(Tema.ORO, 0.2))
			g.draw_polyline(centro, Tema.ORO, 2.5, true)
		g.draw_circle(centro[0], 3.5, Tema.ORO)
		for marca in [lo + 0.25, hi - 0.25]:
			g.draw_string(fuente, Vector2(0, clampf(y.call(marca) + 4.0, 10.0, h)), Idioma.t(InformeEconomico._num(marca, 1)), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Tema.TEXTO_SUAVE))
	v.add_child(g)
	if animar:
		CifraViva.trazar(g)
	var fin: Dictionary = pts.back()
	v.add_child(Tema.etiqueta(Idioma.t("Hoy %s %% · en dos años %s %% (entre %s y %s)") % [InformeEconomico._num(hoy, 2), InformeEconomico._num(float(fin["centro"]), 2), InformeEconomico._num(float(fin["min"]), 2), InformeEconomico._num(float(fin["max"]), 2)], 10, Tema.TEXTO_SUAVE))
	return caja


static func tabla(informe: Dictionary) -> Control:
	var caja := InformeEconomico._tarjeta()
	caja.name = "TablaProyecciones"
	var v: VBoxContainer = caja.get_child(0)
	v.add_child(InformeEconomico._encabezado(Idioma.t("Proyecciones")))
	var rej := GridContainer.new()
	rej.columns = 1 + (informe["horizontes"] as Array).size()
	rej.add_theme_constant_override("h_separation", 6)
	rej.add_theme_constant_override("v_separation", 6)
	var vacio := Control.new()
	vacio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rej.add_child(vacio)
	for i in range((informe["horizontes"] as Array).size()):
		rej.add_child(_celda(("In %s" if Idioma.ingles() else "A %s") % Tema.cuantos(i + 1, Idioma.t("año"), Idioma.t("años")), Tema.ORO))  # i18n: no
	for f in informe["tabla"]:
		var nombre := Tema.etiqueta("%s\n%s" % [Idioma.t(String(f["nombre"])), Idioma.t(String(f["unidad"]))], 10, Tema.TEXTO)
		nombre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rej.add_child(nombre)
		for r in f["rangos"]:
			rej.add_child(_celda(texto_rango(r, int(f["decimales"])), Tema.TEXTO_SUAVE))
	v.add_child(rej)
	return caja


static func _celda(texto: String, color: Color) -> Label:
	var l := Tema.etiqueta_corta(texto, 10, color, false, 600)
	l.custom_minimum_size = Vector2(68, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l


static func escenarios(informe: Dictionary) -> Control:
	var caja := InformeEconomico._tarjeta()
	caja.name = "EscenariosRiesgos"
	var v: VBoxContainer = caja.get_child(0)
	v.add_child(InformeEconomico._encabezado(Idioma.t("Escenarios y riesgos")))
	for es in informe["escenarios"]:
		v.add_child(Tema.etiqueta_corta(Idioma.t(String(es["nombre"])), 11, Tema.TEXTO, false, 600))
		v.add_child(Tema.etiqueta(Idioma.t("%s Tasa en dos años: %s %% · inflación: %s %%.") % [Idioma.t(String(es["texto"])), InformeEconomico._num(float(es["tasa"]), 2), InformeEconomico._num(float(es["inflacion"]), 1)], 12, Tema.TEXTO_SUAVE))
	var sesgo := String(informe["riesgos"]["sesgo"])
	var riesgo := Tema.etiqueta(Idioma.t(String(informe["riesgos"]["texto"])), 12, Tema.TEXTO if sesgo == "equilibrado" else Tema.ORO)
	riesgo.name = "BalanceRiesgos"
	v.add_child(riesgo)
	return caja


static func sectores(s: Dictionary, animar: bool = false) -> Control:
	## #178: desglose de referencia bajo la fila de exportaciones (participación por sector, rotulada como ilustrativa, con su fuente).
	var v := VBoxContainer.new()
	v.name = "ExportacionesSector"
	v.add_theme_constant_override("separation", 3)
	v.add_child(Tema.etiqueta_corta(Idioma.t(String(s["titulo"])), 10, Tema.TEXTO_SUAVE, false, 600))
	for p in s["partes"]:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		var n := Tema.etiqueta_corta(Idioma.t(String(p["nombre"])), 10, Tema.TEXTO)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n.clip_text = true
		h.add_child(n)
		var pct := float(p["pct"])
		var barra := Control.new()
		barra.custom_minimum_size = Vector2(110, 10)
		barra.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
		barra.draw.connect(func() -> void:
			barra.draw_rect(Rect2(Vector2.ZERO, barra.size), Color(Tema.TEXTO_SUAVE, 0.15))
			barra.draw_rect(Rect2(Vector2.ZERO, Vector2(barra.size.x * clampf(pct / 100.0, 0.0, 1.0) * float(barra.get_meta("avance", 1.0)), barra.size.y)), Color(Tema.ORO, 0.8)))
		if animar:
			CifraViva.trazar(barra, Movimiento.ENFASIS)
		h.add_child(barra)
		var l := Tema.etiqueta_corta("%s %%" % InformeEconomico._num(pct, 1), 10, Tema.TEXTO_SUAVE, false, 600)
		l.custom_minimum_size = Vector2(46, 0)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(l)
		v.add_child(h)
	v.add_child(Tema.etiqueta(Idioma.t(String(s.get("texto_fuente", ""))), 10, Tema.TEXTO_SUAVE))
	return v
