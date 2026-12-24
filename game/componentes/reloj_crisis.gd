class_name RelojCrisis
extends Control
## Reloj de la sala de crisis (idea 3 del dueño, 15-dic-2026): esfera roja con la aguja en la hora de la decisión, el rótulo «SALA DE
## CRISIS», la hora (H+1, H+6, H+24 o H+72) con la hora del día, y cuatro puntos con las horas ya decididas. Va arriba a la izquierda, en la
## fila del botón «Saltar» de la charla, y no toma toques. La aguja gira despacio mientras se decide (quieta sin animaciones). Solo presentación.

const HORAS_DIA := [1, 6, 24, 72]  # horas desde el inicio de cada etapa
var etapa := 0:
	set(v):
		var antes := etapa
		etapa = v
		_mover_aguja(antes)
		_titulo()
		queue_redraw()
var hora_inicio := "00:00"  # hora del día en que estalló la crisis («03:40»)
var horas: Array = ["H+1", "H+6", "H+24", "H+72"]
var _giro := 0.0
var _avance := 0.0  # etapa que marca la aguja: al decidir barre hasta la hora nueva (el texto y los puntos cambian de inmediato)
var _tw: Tween
var _etq: Label
var _sub: Label


func _init() -> void:
	name = "RelojCrisis"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(220, 44)
	_etq = Tema.etiqueta_corta("", 15, Tema.CREMA, true)
	_etq.name = "Hora"
	_etq.position = Vector2(50, -1)
	_etq.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_etq)
	_sub = Tema.etiqueta_corta("", 10, Tema.TEXTO_SUAVE, false, 700)
	_sub.position = Vector2(50, 21)
	_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sub)
	_titulo()


func _ready() -> void:
	set_process(Movimiento.activo() and not Ajustes.reducir)


func _mover_aguja(antes: int) -> void:
	if _tw != null:
		_tw.kill()
	if antes == etapa or not is_inside_tree() or not Movimiento.intenso():
		_avance = float(etapa)
		return
	_tw = create_tween()  # con el movimiento encendido _process ya redibuja la esfera
	_tw.tween_property(self, "_avance", float(etapa), 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func hora_texto() -> String:
	## Rótulo de la hora en curso: «H+6 · 09:40».
	var k := clampi(etapa, 0, horas.size() - 1)
	var p := hora_inicio.split(":")
	var minutos := (int(p[0]) if p.size() > 0 else 0) * 60 + (int(p[1]) if p.size() > 1 else 0) + int(HORAS_DIA[k]) * 60
	return "%s · %02d:%02d" % [String(horas[k]), (minutos / 60) % 24, minutos % 60]


func _titulo() -> void:
	if _etq == null:
		return
	_etq.text = hora_texto()
	_sub.text = Idioma.t("SALA DE CRISIS · DECISIÓN %d DE %d") % [mini(etapa + 1, horas.size()), horas.size()]


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_giro = fmod(_giro + delta * 0.8, TAU)
	if Movimiento.toca_redibujar(self, delta):  # vaivén lento: 30 dibujos por segundo bastan (batería)
		queue_redraw()


func _draw() -> void:
	draw_style_box(Tema.caja(Color(Tema.OCEANO.lerp(Color.BLACK, 0.3), 0.94), 12, Tema.ROJO, 2), Rect2(Vector2(-2, -1), size + Vector2(6, 3)))
	var c := Vector2(21, 22)
	draw_circle(c, 20.0, Tema.ROJO.lerp(Color.BLACK, 0.2))
	draw_arc(c, 20.0, 0.0, TAU, 40, Tema.CREMA, 2.0)
	for i in range(12):
		var a := TAU * float(i) / 12.0
		draw_line(c + Vector2.from_angle(a) * 15.0, c + Vector2.from_angle(a) * 18.0, Tema.CREMA, 1.0)
	var frac := (clampf(_avance, 0.0, 3.0) + 1.0) / 4.0
	draw_arc(c, 12.0, -PI / 2.0, -PI / 2.0 + TAU * frac, 24, Tema.ORO, 4.0)
	var aguja := -PI / 2.0 + TAU * frac + sin(_giro) * 0.08
	draw_line(c, c + Vector2.from_angle(aguja) * 14.0, Tema.CREMA, 2.0)
	draw_circle(c, 2.5, Tema.CREMA)
	var x0 := size.x - 4.0 * 12.0
	for i in range(4):
		var p := Vector2(x0 + float(i) * 12.0, 10.0)
		if i < etapa:
			draw_circle(p, 4.0, Tema.ORO)
		elif i == etapa:
			draw_circle(p, 5.0, Tema.CREMA)
		else:
			draw_arc(p, 4.0, 0.0, TAU, 16, Tema.TEXTO_SUAVE, 1.5)
