class_name FirmaLey
extends Control
## Firma presidencial animada al promulgar una ley (issue #101; docs/MEJORAS_PRUEBA_03DIC.md críticas 5 y 45).
## Una rúbrica que se traza con la pluma sobre la línea «Presidente(a) de la República» y el sello «PROMULGADA»,
## con el estilo del sello de votación (sello_voto.gd). Solo presentación. Sin animaciones queda firmada desde el inicio.
## El veto presidencial (Art. 73 CPR) queda fuera de este alcance: necesitaría una decisión y una votación nuevas.

var demora: float = 1.6
var progreso: float = 0.0:
	set(v):
		progreso = clampf(v, 0.0, 1.0)
		queue_redraw()
var _puntos := PackedVector2Array()  # rúbrica normalizada (0..1 en x, -1..1 en y)


static func crear(p_demora: float = 1.6) -> FirmaLey:
	var f := FirmaLey.new()
	f.demora = p_demora
	f.custom_minimum_size = Vector2(0, 74)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return f


func _ready() -> void:
	for i in range(101):  # rúbrica: bucles irregulares que avanzan y se achican (siempre la misma, sin azar)
		var t := float(i) / 100.0
		var x := 0.9 * t + 0.05 * sin(t * TAU * 6.0)
		var y := 0.8 * sin(t * TAU * 6.0 + 0.6) * (1.0 - 0.6 * t) + 0.3 * sin(t * TAU * 2.3) - 0.15 * sin(t * TAU * 11.0) * t
		_puntos.append(Vector2(x, y))
	for i in range(1, 25):  # remate: el subrayado que vuelve hacia la izquierda
		var t := float(i) / 24.0
		_puntos.append(Vector2(0.9 + 0.08 * sin(t * PI) - 0.8 * t, 0.55 + 0.4 * t - 0.25 * sin(t * PI)))
	if not Movimiento.activo():
		progreso = 1.0
		return
	var tw := create_tween()
	tw.tween_interval(demora)
	tw.tween_callback(func() -> void: Feedback.sonar("pluma"))  # ítem 206: la pluma suena mientras se traza la rúbrica
	tw.tween_property(self, "progreso", 1.0, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void: Feedback.sonar("exito"))


func _draw() -> void:
	var ancho := minf(size.x - 24.0, 280.0)
	var x0 := (size.x - ancho) * 0.5
	var base_y := 46.0
	draw_line(Vector2(x0, base_y + 4.0), Vector2(x0 + ancho, base_y + 4.0), Color(Tema.TEXTO_SUAVE, 0.7), 1.0)
	var etq := tr("Presidente(a) de la República")
	var fuente := Tema.fuente_texto(400)
	draw_string(fuente, Vector2(x0, base_y + 20.0), tr(etq), HORIZONTAL_ALIGNMENT_CENTER, ancho, 10, Tema.TEXTO_SUAVE)
	var n := int(round(progreso * float(_puntos.size() - 1)))
	if n >= 1:
		var trazo := PackedVector2Array()
		for i in range(n + 1):
			var p := _puntos[i]
			trazo.append(Vector2(x0 + 16.0 + p.x * (ancho - 32.0), base_y - 14.0 + p.y * 14.0))
		draw_polyline(trazo, Tema.CREMA, 2.0, true)
		if progreso < 1.0:
			var punta := trazo[trazo.size() - 1]  # la pluma: un trazo inclinado en la punta
			draw_line(punta, punta + Vector2(10, -16), Tema.ORO, 3.0, true)
			draw_circle(punta, 2.0, Tema.ORO)
	if progreso >= 1.0:
		var sello := tr("PROMULGADA")
		var f2 := Tema.fuente_titulo()
		var w := f2.get_string_size(sello, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		var r := Rect2(Vector2(x0 + ancho - w - 14.0, 2.0), Vector2(w + 12.0, 20.0))
		draw_rect(r, Color(Tema.bien(), 0.14))
		draw_rect(r, Tema.bien(), false, 2.0)
		draw_string(f2, r.position + Vector2(6.0, 15.0), tr(sello), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Tema.bien())
