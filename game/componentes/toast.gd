class_name Toast
extends Label
## Aviso breve sobre la pantalla (un mensaje a la vez; uno nuevo reemplaza al anterior).

const ALZA := 12.0  # px que baja al entrar y sube al irse

var _tween: Tween
var _sitio := Vector2.INF  # su lugar mientras se desliza (INF: está en reposo)
var _destino: Callable = Callable()  # mejora #34: panel que abre el aviso al tocarlo (vacío: el aviso no se toca)


func _init() -> void:
	set_meta("sin_tapa", true)  # se muestra y oculta solo: Tapa no lo toca
	add_theme_font_override("font", Tema.fuente_titulo())
	add_theme_font_size_override("font_size", 12)
	add_theme_color_override("font_color", Tema.TINTA)
	add_theme_stylebox_override("normal", Tema.caja(Tema.ORO, 12))
	position = Vector2(20, 112)
	size = Vector2(350, 30)
	custom_minimum_size = Vector2(350, 0)
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # con consecuencias el aviso puede ocupar dos líneas
	visible = false


func mostrar(txt: String, destino: Callable = Callable()) -> void:
	text = txt
	HistorialAvisos.anotar(txt)  # #35: la pausa muestra los últimos 10 avisos de la semana
	_destino = destino
	mouse_filter = Control.MOUSE_FILTER_STOP if destino.is_valid() else Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(350, 44 if destino.is_valid() else 0)  # tocable: zona de 44 px (CLAUDE.md §5)
	var mal := txt.begins_with("Salió mal") or txt.begins_with("Falló") or txt.begins_with("Fracasó")  # malas noticias: rojo y crema (contraste 4,9:1), no oro
	add_theme_color_override("font_color", Tema.CREMA if mal else Tema.TINTA)
	add_theme_stylebox_override("normal", Tema.caja(Tema.ROJO if mal else Tema.ORO, 12))
	size = Vector2(350, 30)  # se reajusta al alto del texto
	var estaba := visible
	_reposar()  # un aviso nuevo no debe ser ocultado por el temporizador del anterior
	visible = true
	_tween = create_tween()
	if Movimiento.activo():
		_sitio = position
		var alza := ALZA if Movimiento.intenso() else 0.0
		modulate.a = 0.55 if estaba else 0.0
		position.y = _sitio.y - (alza * 0.4 if estaba else alza)
		_tween.tween_property(self, "modulate:a", 1.0, 0.18)
		_tween.parallel().tween_property(self, "position:y", _sitio.y, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_tween.tween_interval(Toast.duracion())
		_tween.tween_property(self, "modulate:a", 0.0, 0.2)
		_tween.parallel().tween_property(self, "position:y", _sitio.y - alza, 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	else:
		_tween.tween_interval(Toast.duracion())
	_tween.tween_callback(_cerrar)


func _reposar() -> void:
	## Detiene la animación en curso y deja el aviso opaco y en su lugar.
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if _sitio != Vector2.INF:
		position = _sitio
		_sitio = Vector2.INF
	modulate.a = 1.0


func _cerrar() -> void:
	visible = false
	_reposar()


static func duracion() -> float:
	## Segundos que queda a la vista un aviso: 2,6 s, o el doble con «Avisos más largos» en Ajustes (#219).
	return 5.2 if Ajustes.avisos_largos else 2.6


func _gui_input(ev: InputEvent) -> void:
	## Mejora #34: tocar un aviso con destino abre el panel relacionado y lo cierra.
	var toque: bool = (ev is InputEventMouseButton and not ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and not ev.pressed)
	if toque and _destino.is_valid():
		var d := _destino
		_destino = Callable()
		_cerrar()
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		accept_event()
		d.call()
