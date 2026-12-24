class_name GraficoHacienda
extends Control
## R2-interfaz (23-dic-2026, evaluación de la interfaz: «Hacienda» 58, «ningún gráfico en el tiempo»): la caja fiscal, la deuda pública, la
## recaudación permanente de tus leyes y el balance de cada semana (lo que la caja ganó o perdió) en las últimas 26 semanas de gobierno,
## en cuatro franjas con su cifra actual.
## Los puntos los toma la interfaz al cerrar cada semana (HistorialFiscal, archivo aparte del guardado): la simulación, el guardado y la
## huella no cambian. Cifras ilustrativas, como todo el juego.

const SEMANAS := 26
const ALTO_FRANJA := 46.0
const SERIES := [["caja", "Caja fiscal", "pts"], ["deuda", "Deuda pública", "% PIB"], ["recaudacion", "Recaudación", "pts/sem."], ["balance", "Balance de la semana", "pts"]]

var puntos: Array = []  # [[turno, caja, deuda]] en orden


static func crear(motor: MotorTurno) -> GraficoHacienda:
	var g := GraficoHacienda.new()
	g.name = "GraficoHacienda"
	HistorialFiscal.anotar(motor)  # la semana en curso también entra
	g.puntos = HistorialFiscal.ultimos(motor, SEMANAS)
	g.custom_minimum_size = Vector2(0, 26.0 + ALTO_FRANJA * SERIES.size())
	g.accessibility_name = g.resumen()
	return g


func serie(clave: String) -> PackedFloat32Array:
	## Valores de una franja en orden; el balance es la diferencia de la caja con la semana anterior (sin la primera).
	var res := PackedFloat32Array()
	for i in range(puntos.size()):
		match clave:
			"caja": res.append(float(puntos[i][1]))
			"deuda": res.append(float(puntos[i][2]))
			"recaudacion": res.append(float(puntos[i][3]) if (puntos[i] as Array).size() > 3 else 0.0)
			_:
				if i > 0:
					res.append(float(puntos[i][1]) - float(puntos[i - 1][1]))
	return res


func resumen() -> String:
	## Una línea con las tres cifras actuales (lector de pantalla y pruebas).
	var partes: Array[String] = []
	for s: Array in SERIES:
		var v := serie(String(s[0]))
		if not v.is_empty():
			partes.append("%s %s" % [Idioma.t(String(s[1])), Tema.dec_signo(v[v.size() - 1]) if s[0] == "balance" else Tema.dec(v[v.size() - 1], 1)])
	return Idioma.t("Últimas %d semanas: %s") % [puntos.size(), ", ".join(partes)]


func _draw() -> void:
	var f := Tema.fuente_texto(600)
	var t := roundi(11.0 * Ajustes.escala_boton())
	draw_string(f, Vector2(0, 13), Idioma.t("Últimas %d semanas") % SEMANAS if puntos.size() >= SEMANAS else Idioma.t("Desde que gobiernas (%s)") % Tema.cuantos(puntos.size(), "semana", "semanas"), HORIZONTAL_ALIGNMENT_LEFT, size.x, t, Tema.TEXTO_SUAVE)
	for k in range(SERIES.size()):
		var s: Array = SERIES[k]
		var r := Rect2(0, 22.0 + float(k) * ALTO_FRANJA, size.x, ALTO_FRANJA - 6.0)
		draw_style_box(CajasCompartidas.caja(Color("#0F3355"), 8, Color("#2A6290"), 1), r)
		var v := serie(String(s[0]))
		var actual := "—" if v.is_empty() else (Tema.dec_signo(v[v.size() - 1]) if s[0] == "balance" else Tema.dec(v[v.size() - 1], 1))
		draw_string(f, r.position + Vector2(8, 15), Idioma.t(String(s[1])), HORIZONTAL_ALIGNMENT_LEFT, 150, t, Tema.TEXTO)
		draw_string(Tema.fuente_titulo(), r.position + Vector2(8, 32), "%s %s" % [actual, Idioma.t(String(s[2]))], HORIZONTAL_ALIGNMENT_LEFT, 150, t + 2, Tema.ORO)
		_curva(Rect2(r.position.x + 160.0, r.position.y + 6.0, r.size.x - 170.0, r.size.y - 12.0), v, s[0] == "balance", k == 0)


func _curva(r: Rect2, v: PackedFloat32Array, barras: bool, con_nota: bool) -> void:
	if v.size() < 2 or r.size.x < 20.0:
		var guia := r.end.y - 1.0 if con_nota else r.get_center().y  # la explicación va una vez, no en las cuatro franjas
		draw_dashed_line(Vector2(r.position.x, guia), Vector2(r.end.x - 6.0, guia), Color(Tema.TEXTO_SUAVE, 0.35), 1.0, 4.0)
		if not v.is_empty():
			draw_circle(Vector2(r.end.x - 3.0, guia), 3.0, Tema.CREMA, true, -1.0, true)
		if not con_nota:
			return
		draw_string(Tema.fuente_texto(400), r.position + Vector2(0, r.size.y * 0.5 + 4.0), Idioma.t("Se dibuja al pasar las semanas"), HORIZONTAL_ALIGNMENT_LEFT, r.size.x, 10, Tema.TEXTO_SUAVE)
		return
	var mn := v[0]
	var mx := v[0]
	for x in v:
		mn = minf(mn, x)
		mx = maxf(mx, x)
	if barras:
		mn = minf(mn, 0.0)
		mx = maxf(mx, 0.0)
	var alto := maxf(mx - mn, 0.001)
	var paso := r.size.x / float(maxi(1, SEMANAS - 1))
	var x0 := r.end.x - paso * float(v.size() - 1)
	var y_de := func(x: float) -> float: return r.end.y - (x - mn) / alto * r.size.y
	if barras:
		var cero: float = y_de.call(0.0)
		draw_line(Vector2(r.position.x, cero), Vector2(r.end.x, cero), Color(Tema.TEXTO_SUAVE, 0.5), 1.0)
		for i in range(v.size()):
			var y: float = y_de.call(v[i])
			draw_rect(Rect2(x0 + paso * float(i) - 2.0, minf(y, cero), 4.0, maxf(1.0, absf(cero - y))), Tema.bien() if v[i] >= 0.0 else Tema.mal())
		return
	var pts := PackedVector2Array()
	for i in range(v.size()):
		pts.append(Vector2(x0 + paso * float(i), y_de.call(v[i])))
	var area := pts.duplicate()
	area.append(Vector2(pts[pts.size() - 1].x, r.end.y + 2.0))  # 2 px bajo el mínimo: un punto en el piso dejaría un área sin alto
	area.append(Vector2(pts[0].x, r.end.y + 2.0))
	draw_colored_polygon(area, Color(Tema.ORO, 0.13))
	draw_polyline(pts, Tema.ORO, 2.0, true)
	draw_circle(pts[pts.size() - 1], 3.0, Tema.CREMA)
