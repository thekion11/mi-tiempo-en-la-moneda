class_name CarreraMedidor
extends Control
## Medidor circular de un indicador de tu vida (0 a 100): aro que se llena, ícono al centro. La marca clara del aro es el valor de antes de
## cerrar el último semestre. Solo presentación.

const LADO := 62.0
const DESDE := 0.75 * PI  # el aro deja abierto un cuarto abajo
const VUELTA := 1.5 * PI

var valor := 0.0
var previo := 0.0
var icono := "reputacion"
var _vista := 0.0


static func crear(p_icono: String, p_valor: float, p_previo: float) -> CarreraMedidor:
	var m := CarreraMedidor.new()
	m.name = "Medidor"
	m.icono = p_icono
	m.valor = clampf(p_valor, 0.0, 100.0)
	m.previo = clampf(p_previo, 0.0, 100.0)
	m._vista = m.valor
	m.custom_minimum_size = Vector2(LADO, LADO)
	m.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return m


func llenar(desde: float) -> void:
	create_tween().tween_method(pintar, clampf(desde, 0.0, 100.0), valor, CifraViva.DUR).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func pintar(x: float) -> void:
	_vista = x
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var r := LADO * 0.5 - 5.0
	var col := Tema.color_aprobacion(_vista)
	draw_arc(c, r, DESDE, DESDE + VUELTA, 48, Color(Tema.OCEANO, 0.75), 7.0, true)
	if _vista > 0.5:
		draw_arc(c, r, DESDE, DESDE + VUELTA * _vista / 100.0, 48, col, 7.0, true)
		draw_circle(c + Vector2.from_angle(DESDE + VUELTA * _vista / 100.0) * r, 3.5, col, true, -1.0, true)
	draw_circle(c + Vector2.from_angle(DESDE) * r, 3.5, col if _vista > 0.5 else Color(Tema.OCEANO, 0.75), true, -1.0, true)
	if absf(previo - valor) >= 0.5:
		var u := Vector2.from_angle(DESDE + VUELTA * previo / 100.0)
		draw_line(c + u * (r - 4.0), c + u * (r + 4.0), Tema.CREMA, 2.0, true)
	draw_texture_rect(CarreraIcono.textura(icono, Tema.CREMA, 26.0), Rect2(c - Vector2(13, 13), Vector2(26, 26)), false)
