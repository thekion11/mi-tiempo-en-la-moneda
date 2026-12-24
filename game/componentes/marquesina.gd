class_name Marquesina
extends Control
## R2-interfaz (23-dic-2026, evaluación de la interfaz: «el titular de la cabecera se corta, · Se p…»): una franja que recorta su etiqueta
## y, si el texto no cabe, lo desplaza despacio de derecha a izquierda, con una pausa al principio. Con «Reducir movimiento», sin
## animaciones o en headless queda quieto y corta con «…» como antes. La etiqueta sigue siendo la misma (quien la llena no cambia).

const VELOCIDAD := 28.0  # px por segundo
const PAUSA := 1.6  # segundos quieto al empezar cada vuelta
const HUECO := 40.0  # espacio entre el final del texto y el comienzo de la vuelta siguiente

var etiqueta: Label
var _t := 0.0
var _ultimo := ""  # el texto con el que se ubicó (al cambiar el texto se vuelve a medir)


static func envolver(l: Label) -> Marquesina:
	var m := Marquesina.new()
	m.etiqueta = l
	m.clip_contents = true
	m.size_flags_horizontal = l.size_flags_horizontal
	m.size_flags_stretch_ratio = l.size_flags_stretch_ratio
	m.mouse_filter = Control.MOUSE_FILTER_PASS
	m.custom_minimum_size.y = l.get_combined_minimum_size().y
	m.add_child(l)
	return m


func _ready() -> void:
	resized.connect(_ubicar)
	etiqueta.draw.connect(func() -> void:
		if etiqueta.text != _ultimo:
			_ubicar.call_deferred())
	_ubicar()


func _ancho_texto() -> float:
	return etiqueta.get_theme_font("font").get_string_size(etiqueta.text, HORIZONTAL_ALIGNMENT_LEFT, -1, etiqueta.get_theme_font_size("font_size")).x


func se_mueve() -> bool:
	return Movimiento.activo() and not Ajustes.reducir and _ancho_texto() > size.x + 1.0


func _ubicar() -> void:
	## Sin desplazamiento la etiqueta ocupa la franja y corta con «…»; desplazándose, mide lo que su texto.
	_ultimo = etiqueta.text
	var mover := se_mueve()
	etiqueta.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING if mover else TextServer.OVERRUN_TRIM_ELLIPSIS
	etiqueta.clip_text = not mover
	etiqueta.size = Vector2(_ancho_texto() + 2.0 if mover else size.x, size.y)
	etiqueta.position = Vector2.ZERO
	_t = 0.0
	set_process(mover)


func _process(delta: float) -> void:
	_t += delta
	var largo := _ancho_texto() + HUECO
	var avance := maxf(0.0, _t - PAUSA) * VELOCIDAD
	if avance >= largo:
		_t = 0.0
		avance = 0.0
	etiqueta.position.x = -avance
