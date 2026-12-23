class_name PanelEncuestas
extends RefCounted
## Pestaña «Encuestas» de Nación › Redes (gobierno): gráfico de la aprobación según cada encuestadora en las últimas semanas, el promedio
## de las últimas mediciones y una tarjeta por encuestadora con su aprobación, la tendencia, la aprobación por tema y su ficha técnica al
## pie. Solo presentación: los números los publica Encuestadoras (sim). Cada encuestadora tiene su color y su forma de punto.

const SEMANAS_GRAFICO := 16
const FORMAS := ["circulo", "cuadrado", "rombo", "triangulo"]


static func colores() -> Array[Color]:
	return [Tema.ORO, Tema.CREMA, Tema.ESCALA_APROBACION[3], Tema.ESCALA_APROBACION[1]]


static func crear(motor: MotorTurno) -> Control:
	var col := FilasUI.col(10)
	col.name = "PanelEncuestas"
	var enc := motor.mod.prensa.encuestas
	var cfg: Dictionary = motor.catalogo_leyes["prensa"]
	var ult := enc.ultimas()
	if ult.is_empty():
		col.add_child(FilasUI.vacio(Idioma.t("Las encuestadoras publican desde la primera semana de gobierno."), "chart"))
		return FilasUI.scroll(col)
	var suma := 0.0
	for k in ult:
		suma += float(ult[k]["aprob"])
	var prom := Tema.etiqueta(Idioma.t("Promedio de las últimas encuestas: %s %%") % Tema.dec(suma / float(ult.size())), 15, Tema.TEXTO, true)
	prom.name = "PromedioEncuestas"
	col.add_child(prom)
	var g := Grafico.new()
	g.name = "GraficoEncuestas"
	var lista: Array = cfg["encuestadoras"]
	var desde := motor.eventos.semana_abs() - SEMANAS_GRAFICO
	for i in range(lista.size()):
		var serie: Array = enc.de(String(lista[i]["id"])).filter(func(x: Dictionary) -> bool: return int(x["semana"]) > desde)
		g.series.append({"color": colores()[i % 4], "forma": FORMAS[i % 4], "puntos": serie.map(func(x: Dictionary) -> Vector2: return Vector2(float(x["semana"]), float(x["aprob"])))})
	g.desde = desde + 1
	g.hasta = motor.eventos.semana_abs()
	g.desfase = motor.eventos.semana_abs() - motor.estado.turno_actual  # el eje dice la semana del mandato, como la cabecera
	g.custom_minimum_size = Vector2(0, 190)
	col.add_child(FilasUI.tarjeta(g, FilasUI.HONDO))
	var leyenda := HFlowContainer.new()
	leyenda.add_theme_constant_override("h_separation", 12)
	for i in range(lista.size()):
		var item := HBoxContainer.new()
		item.add_theme_constant_override("separation", 4)
		var marca := Marca.new()
		marca.color = colores()[i % 4]
		marca.forma = FORMAS[i % 4]
		marca.custom_minimum_size = Vector2(14, 14)
		marca.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		item.add_child(marca)
		item.add_child(Tema.etiqueta_corta(String(TextosPrensa.encuestadora(String(lista[i]["id"])).get("nombre", "")), 11, Tema.TEXTO_SUAVE))
		leyenda.add_child(item)
	col.add_child(leyenda)
	var rejilla := GridContainer.new()  # escritorio: dos tarjetas por fila
	rejilla.columns = 2 if Disposicion.activa() else 1
	rejilla.add_theme_constant_override("h_separation", 10)
	rejilla.add_theme_constant_override("v_separation", 10)
	for i in range(lista.size()):
		var id := String(lista[i]["id"])
		if ult.has(id):
			var tj := _tarjeta(motor, lista[i], ult[id], colores()[i % 4], FORMAS[i % 4])
			tj.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rejilla.add_child(tj)
	col.add_child(rejilla)
	var lec := EncuestasTextos.lecturas(motor)  # §R10: cómo lee cada medio la última cifra y las preguntas
	if lec != null:
		col.add_child(lec)
	col.add_child(Tema.etiqueta("Cada encuestadora mide distinto: su método inclina un poco los números hacia un lado (efecto de casa), y cada medición trae error de muestreo.", 11, Tema.TEXTO_SUAVE))
	return FilasUI.scroll(col)


static func _tarjeta(motor: MotorTurno, e: Dictionary, x: Dictionary, color: Color, forma: String) -> Control:
	var id := String(e["id"])
	var tx := TextosPrensa.encuestadora(id)
	var serie: Array = motor.mod.prensa.encuestas.de(id)
	var previa: Dictionary = serie[serie.size() - 2] if serie.size() > 1 else {}
	var v := FilasUI.col(6)
	var cab := HBoxContainer.new()
	cab.add_theme_constant_override("separation", 8)
	var marca := Marca.new()
	marca.color = color
	marca.forma = forma
	marca.custom_minimum_size = Vector2(16, 16)
	marca.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cab.add_child(marca)
	var nom := FilasUI.col(0)
	nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nom.add_child(Tema.etiqueta(String(tx.get("nombre", id)), 14, Tema.TEXTO, true))
	nom.add_child(Tema.etiqueta(Idioma.t("%s · %s · semana %d") % [String(tx.get("metodo", "")), TextosPrensa.cadencia(int(e["cadencia"])), int(x["turno"])], 11, Tema.TEXTO_SUAVE))
	cab.add_child(nom)
	for linea in EncuestasTextos.ficha(id):  # §R10: quién la encarga, su sesgo y su fama
		nom.add_child(Tema.etiqueta(linea, 11, Tema.TEXTO_SUAVE, false, 600))
	var cifra := Tema.etiqueta_corta("%s %%" % Tema.dec(float(x["aprob"])), 22, Tema.color_aprobacion(float(x["aprob"])), true)
	cifra.name = "Aprobacion_" + id
	cab.add_child(cifra)
	v.add_child(cab)
	if not previa.is_empty():
		var d := float(x["aprob"]) - float(previa["aprob"])
		var tend := Idioma.t("Sin cambios desde la medición anterior") if absf(d) < 0.05 else Idioma.t("%s %s puntos desde la medición anterior") % [Idioma.t("Sube") if d > 0.0 else Idioma.t("Baja"), Tema.dec(absf(d))]
		v.add_child(Tema.etiqueta(tend, 12, Tema.bien() if d >= 0.05 else (Tema.mal() if d <= -0.05 else Tema.TEXTO_SUAVE), false, 600))
	for t in motor.catalogo_leyes["prensa"]["temas"]:
		var tid := String(t["id"])
		var val := float(x["temas"].get(tid, 0.0))
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 8)
		var et := Tema.etiqueta_corta(TextosPrensa.tema(tid), 12, Tema.TEXTO)
		et.custom_minimum_size.x = 118
		fila.add_child(et)
		var barra := FilasUI.chip_barra(val, Tema.color_aprobacion(val))
		barra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		barra.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fila.add_child(barra)
		var dt := "" if previa.is_empty() else " (%s)" % Tema.dec_signo(val - float(previa["temas"].get(tid, val)))
		var num := Tema.etiqueta_corta("%s %%%s" % [Tema.dec(val), dt], 12, Tema.TEXTO_SUAVE)
		num.custom_minimum_size.x = 92
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		fila.add_child(num)
		v.add_child(fila)
	v.add_child(FilasUI.nota(Idioma.t("Ficha técnica: %s a %s personas, error de ±%s puntos, %s. Encuestadora ficticia; cifras ilustrativas.") % [String(tx.get("metodo", "")).to_lower(), Tema.miles(int(e["muestra"])), Tema.dec(float(e["margen"])), TextosPrensa.cadencia(int(e["cadencia"]))]))
	return FilasUI.tarjeta(v)


class Marca:
	extends Control
	## Punto de la leyenda con la forma de la encuestadora.
	var color := Tema.ORO
	var forma := "circulo"

	func _draw() -> void:
		PanelEncuestas.punto(self, size * 0.5, minf(size.x, size.y) * 0.45, forma, color)


static func punto(c: CanvasItem, p: Vector2, r: float, forma: String, color: Color) -> void:
	## Marca de un dato: círculo, cuadrado, rombo o triángulo (además del color, para distinguir sin depender de él).
	match forma:
		"cuadrado":
			c.draw_rect(Rect2(p - Vector2(r, r) * 0.85, Vector2(r, r) * 1.7), color)
		"rombo":
			c.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r * 1.1), p + Vector2(r * 1.1, 0), p + Vector2(0, r * 1.1), p + Vector2(-r * 1.1, 0)]), color)
		"triangulo":
			c.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r * 1.1), p + Vector2(r * 1.05, r * 0.8), p + Vector2(-r * 1.05, r * 0.8)]), color)
		_:
			c.draw_circle(p, r, color)


class Grafico:
	extends Control
	## Líneas de aprobación por encuestadora: eje vertical con el rango de los datos (redondeado de 5 en 5) y eje horizontal en semanas.
	var series: Array = []  # [{color, forma, puntos: [Vector2(semana, aprobación)]}]
	var desde := 1
	var hasta := 1
	var desfase := 0

	func _draw() -> void:
		var f := Tema.fuente_texto(500)
		var lo := 100.0
		var hi := 0.0
		for s in series:
			for p in s["puntos"]:
				lo = minf(lo, (p as Vector2).y)
				hi = maxf(hi, (p as Vector2).y)
		if hi < lo:
			return
		lo = maxf(0.0, floorf((lo - 2.0) / 5.0) * 5.0)
		hi = minf(100.0, ceilf((hi + 2.0) / 5.0) * 5.0)
		var area := Rect2(34.0, 8.0, size.x - 42.0, size.y - 30.0)
		var y_de := func(v: float) -> float: return area.end.y - (v - lo) / maxf(1.0, hi - lo) * area.size.y
		var x_de := func(s: float) -> float: return area.position.x + (s - float(desde)) / maxf(1.0, float(hasta - desde)) * area.size.x
		var paso := 5.0 if hi - lo <= 25.0 else 10.0
		var v := lo
		while v <= hi + 0.01:
			var y: float = y_de.call(v)
			draw_line(Vector2(area.position.x, y), Vector2(area.end.x, y), Color(Tema.TEXTO_SUAVE, 0.18), 1.0)
			draw_string(f, Vector2(0.0, y + 4.0), Idioma.t(Tema.pct(v)), HORIZONTAL_ALIGNMENT_RIGHT, 30.0, 10, Tema.TEXTO_SUAVE)
			v += paso
		draw_string(f, Vector2(area.position.x, size.y - 6.0), Idioma.t("semana %d") % maxi(1, desde - desfase), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Tema.TEXTO_SUAVE)
		draw_string(f, Vector2(area.end.x - 90.0, size.y - 6.0), Idioma.t("semana %d") % (hasta - desfase), HORIZONTAL_ALIGNMENT_RIGHT, 90.0, 10, Tema.TEXTO_SUAVE)
		for s in series:
			var pts := PackedVector2Array()
			for p in s["puntos"]:
				pts.append(Vector2(x_de.call((p as Vector2).x), y_de.call((p as Vector2).y)))
			if pts.size() > 1:
				draw_polyline(pts, s["color"], 2.0, true)
			for q in pts:
				PanelEncuestas.punto(self, q, 4.0, String(s["forma"]), s["color"])
