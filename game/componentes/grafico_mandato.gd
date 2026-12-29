class_name GraficoMandato
extends Control
## Tu aprobación semana a semana en la pantalla de fin (pedido del usuario del 27-nov-2026: «Gráfico del mandato en el
## fin»). Lee el registro de acciones del motor (`cierre_turno` guarda la aprobación de cada semana) del periodo actual:
## curva con el color de la escala de aprobación, línea dorada del umbral, separación campaña / gobierno y un punto en
## cada hito. La curva se traza de izquierda a derecha; sin movimiento aparece completa. Bajo el eje van los años
## (2025 a 2030, del calendario de leyes.json) y una marca dorada en cada elección (pedido del 30-nov-2026).

var puntos: Array[Dictionary] = []  # {etapa, turno, aprobacion, anio}
var elecciones: Array = []  # [índice del punto, texto]: la presidencial (y las de mitad de mandato cuando las haya)
var hitos_turnos: Array = []  # [etapa, turno] de cada hito
var umbral := 50.0


static func crear(motor: MotorTurno) -> GraficoMandato:
	var g := GraficoMandato.new()
	var reg: Array = motor.estado.registro_acciones
	var desde := 0
	for i in range(reg.size()):
		if String(reg[i]["tipo"]) == "periodo_nuevo":
			desde = i + 1  # solo el periodo que termina
	for i in range(desde, reg.size()):
		var a: Dictionary = reg[i]
		if String(a["tipo"]) == "cierre_turno":
			var et := String(a["etapa"])
			var tu := int(a["turno"])
			var iso := Barras.fecha_iso(motor.catalogo_leyes, et, tu, (tu - 1) * 7 + 1, motor.estado.ciclo, motor.estado.dias_carrera, bool(motor.estado.partido.get("semana_partido", false)))
			g.puntos.append({"etapa": et, "turno": tu, "aprobacion": float(a["detalle"].get("aprobacion", 0.0)), "anio": int(iso.left(4))})
	for i in range(1, g.puntos.size()):
		if g.puntos[i - 1]["etapa"] == "campana" and g.puntos[i]["etapa"] != "campana":
			g.elecciones.append([i - 1, Idioma.t("Elección")])  # la última semana de campaña es la de la votación
	for h in motor.mandato.hitos(12):
		g.hitos_turnos.append(int(h["turno"]))
	var ue: Dictionary = motor.estado.ultima_eleccion
	g.umbral = UmbralEleccion.de_ronda(motor, 1) if ue.has("primarias") else float(ue.get("umbral", UmbralEleccion.de_ronda(motor)))  # el de la elección que se votó
	g.custom_minimum_size = Vector2(0, 184)
	return g


func _ready() -> void:
	if puntos.size() > 1:
		CifraViva.trazar(self, 1.2)  # parte al verse: el gráfico va más abajo en la pantalla de fin


func _y(v: float, r: Rect2) -> float:
	return r.end.y - clampf(v / 100.0, 0.0, 1.0) * r.size.y


func _draw() -> void:
	draw_style_box(Tema.caja(Tema.PANEL, 12), Rect2(Vector2.ZERO, size))
	var r := Rect2(Vector2(30, 12), size - Vector2(42, 48))  # abajo: fila de años y fila campaña / gobierno
	var f := Tema.fuente_texto(400)
	for v in [25, 50, 75]:  # guías con su porcentaje
		var y := _y(float(v), r)
		draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color(1, 1, 1, 0.08), 1.0)
		draw_string(f, Vector2(4, y + 4), "%d %%" % v, HORIZONTAL_ALIGNMENT_LEFT, 26, 10, Tema.TEXTO_SUAVE)
	var yu := _y(umbral, r)
	draw_dashed_line(Vector2(r.position.x, yu), Vector2(r.end.x, yu), Color(Tema.ORO, 0.8), 1.5, 5.0)
	if puntos.size() < 2:
		draw_string(f, r.position + Vector2(0, r.size.y * 0.69), tr("Sin semanas registradas en este periodo."), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 11, Tema.TEXTO_SUAVE)  # centrado entre las guías del 50 y el 25 %: antes tachaba la línea del umbral
		return
	var n := puntos.size()
	var paso := r.size.x / float(n - 1)
	var corte := -1  # primera semana de gobierno: línea vertical
	for i in range(n):
		if corte < 0 and puntos[i]["etapa"] == "gobierno":
			corte = i
	if corte > 0:
		var x := r.position.x + paso * float(corte)
		draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Color(1, 1, 1, 0.18), 1.0)
		var camp := tr("Campaña %d") % int(puntos[0]["anio"])  # el año de la campaña va aquí: en la fila de años se encima con el siguiente
		draw_string(f, Vector2(r.position.x + 2, r.end.y + 30), tr(camp), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Tema.TEXTO_SUAVE)
		var w_camp := f.get_string_size(camp, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string(f, Vector2(maxf(x + 4.0, r.position.x + w_camp + 12.0), r.end.y + 30), tr("Gobierno"), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Tema.TEXTO_SUAVE)
	_anios(f, r, paso)
	for el in elecciones:  # marca dorada en la semana de cada elección
		var xe := r.position.x + paso * float(el[0])
		draw_line(Vector2(xe, r.position.y), Vector2(xe, r.end.y), Color(Tema.ORO, 0.55), 1.0)
		draw_circle(Vector2(xe, r.end.y), 3.0, Tema.ORO)
	var avance := float(get_meta("avance", 1.0)) * float(n - 1)
	var hasta := mini(int(avance), n - 1)
	var punta := Vector2(r.position.x + paso * float(hasta), _y(float(puntos[hasta]["aprobacion"]), r))
	for i in range(mini(hasta + 1, n - 1)):  # el último tramo llega solo hasta el avance: la punta corre suave, no de semana en semana
		var a := Vector2(r.position.x + paso * float(i), _y(float(puntos[i]["aprobacion"]), r))
		var b := Vector2(r.position.x + paso * float(i + 1), _y(float(puntos[i + 1]["aprobacion"]), r))
		if i == hasta:
			b = a.lerp(b, avance - float(hasta))
			punta = b
		draw_line(a, b, Tema.color_aprobacion(float(puntos[i + 1]["aprobacion"])), 2.5, true)
	for i in range(hasta + 1):
		var p: Dictionary = puntos[i]
		if p["etapa"] == "gobierno" and hitos_turnos.has(int(p["turno"])):  # hito de tu mandato en esa semana
			draw_circle(Vector2(r.position.x + paso * float(i), _y(float(p["aprobacion"]), r)), 4.0, Tema.ORO)
	draw_circle(punta, 3.5, Tema.CREMA)


func _anios(f: Font, r: Rect2, paso: float) -> void:
	## Una marca bajo el eje en la primera semana de cada año, con el año. Se recorre de derecha a izquierda: si dos se
	## enciman (la campaña de 2025 dura pocas semanas) gana el más reciente, que es un año de gobierno.
	var inicio_siguiente := 100000.0
	for i in range(puntos.size() - 1, -1, -1):
		if i > 0 and int(puntos[i]["anio"]) == int(puntos[i - 1]["anio"]):
			continue
		var x := r.position.x + paso * float(i)
		var t := str(int(puntos[i]["anio"]))
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var x0 := clampf(x - w * 0.5, 2.0, size.x - w - 2.0)
		if i > 0:
			draw_line(Vector2(x, r.end.y), Vector2(x, r.end.y + 4), Color(1, 1, 1, 0.35), 1.0)
		if x0 + w > inicio_siguiente - 6.0:
			continue
		draw_string(f, Vector2(x0, r.end.y + 16), tr(t), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Tema.TEXTO_SUAVE)
		inicio_siguiente = x0
