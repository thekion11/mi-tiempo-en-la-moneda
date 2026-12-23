class_name Toast
extends Label
## Aviso breve sobre la pantalla (un mensaje a la vez; uno nuevo reemplaza al anterior).
## R1-pantallas (22-dic-2026): con `ancla` el aviso es una cinta de una sola línea apoyada sobre ese control (en el día, la mano),
## así no tapa el mapa ni la lista de regiones. Si el texto no cabe se corta con «…» y un toque lo despliega entero; el texto
## completo queda siempre en el registro de la semana (HistorialAvisos, menú de pausa).

const ALTO_TOQUE := 44.0  # zona táctil mínima (CLAUDE.md §5)
const MAX_LINEAS := 2  # R2-interfaz: un aviso ocupa a lo más dos líneas (fuera del modo cinta, que es de una)
const DEMORA_TONO := 0.35  # segundos entre el sonido de la jugada y la señal del aviso
const BUENOS := ["Salió bien:", "Funcionó:"]  # comienzos de un aviso con buena noticia
const MALOS := ["Salió mal:", "Salió mal: %s", "Falló", "Fracasó"]  # y con mala noticia («%s» se quita al comparar en inglés)
const SOLAPE := 10.0  # la cinta baja un poco sobre la ranura de la mano (sus cartas empiezan más abajo)

const ALZA := 12.0  # px que baja al entrar y sube al irse

var _tween: Tween
var _destino: Callable = Callable()  # mejora #34: panel que abre el aviso al tocarlo (vacío: el aviso no se toca)
var ancla: Control = null  # modo cinta: la cinta se apoya sobre el borde superior de este control
var desplegado := false  # cinta con el texto entero (tras un toque)
var cortado := false  # la cinta no muestra todo el texto
var _pendiente := false  # aviso que espera a que la mano tenga tamaño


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
	var t := tono(txt)
	var mal := t < 0  # malas noticias: rojo y crema (contraste 4,9:1), no oro
	set("accessibility_live", 2 if mal else 1)  # R2-interfaz: el lector de pantalla anuncia el aviso (asertivo si es malo, cortés si no)
	accessibility_name = txt
	max_lines_visible = MAX_LINEAS  # R2-interfaz: dos líneas como máximo; el texto entero queda en el registro de la semana
	text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if t != 0 and is_inside_tree():  # R2-interfaz: señal sonora distinta para un aviso bueno y uno malo, un instante después del sonido de la jugada
		get_tree().create_timer(DEMORA_TONO).timeout.connect(func() -> void: Feedback.sonar("exito" if t > 0 else "error"))
	add_theme_color_override("font_color", Tema.CREMA if mal else Tema.TINTA)
	add_theme_stylebox_override("normal", Tema.caja(Tema.ROJO if mal else Tema.ORO, 12))
	size = Vector2(350, 30)  # se reajusta al alto del texto
	var estaba := visible
	desplegado = false
	visible = true
	if es_cinta():
		if not ancla.item_rect_changed.is_connected(_reubicar):
			ancla.item_rect_changed.connect(_reubicar)  # la cinta sigue a la mano si cambia el tamaño de la ventana
		if ancla.size.x < 1.0:  # la pantalla aún no se arma (aviso al abrir el día): espera a que la mano tenga lugar
			visible = false
			_pendiente = true
		else:
			_poner_cinta()
	_temporizar(Toast.duracion(), 0.55 if estaba else 0.0)


func _temporizar(segundos: float, desde: float = 1.0) -> void:
	## Entra (si `desde` es menor que 1), queda a la vista `segundos` y se va. El desliz es solo visual (offset_transform): no toca la
	## posición, así la cinta puede seguir a la mano a mitad de la animación.
	_reposar()  # un aviso nuevo no debe ser ocultado por el temporizador del anterior
	_tween = create_tween()
	if not Movimiento.activo():
		_tween.tween_interval(segundos)
		_tween.tween_callback(_cerrar)
		return
	var alza := Vector2(0.0, -ALZA if Movimiento.intenso() else 0.0)
	offset_transform_enabled = true
	if desde < 1.0:
		modulate.a = desde
		offset_transform_position = alza * (1.0 - desde)
		_tween.tween_property(self, "modulate:a", 1.0, 0.18)
		_tween.parallel().tween_property(self, "offset_transform_position", Vector2.ZERO, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_interval(segundos)
	_tween.tween_property(self, "modulate:a", 0.0, 0.2)
	_tween.parallel().tween_property(self, "offset_transform_position", alza, 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_tween.tween_callback(_cerrar)


func _reposar() -> void:
	## Detiene la animación en curso y deja el aviso opaco y en su lugar.
	if _tween != null and _tween.is_valid():
		_tween.kill()
	offset_transform_position = Vector2.ZERO
	offset_transform_enabled = false
	modulate.a = 1.0


func _cerrar() -> void:
	visible = false
	_reposar()


func _reubicar() -> void:
	if not es_cinta() or ancla.size.x < 1.0:
		return
	if _pendiente and _tween != null and _tween.is_valid():  # el aviso sigue vigente: aparece ya en su lugar
		visible = true
	_pendiente = false
	if visible:
		_poner_cinta()


func es_cinta() -> bool:
	return ancla != null and is_instance_valid(ancla) and ancla.is_inside_tree() and is_inside_tree()


## Rectángulo de la cinta en coordenadas del padre: sobre el borde superior del ancla, con el ancho del ancla (tope 520 px).
func _caja_cinta() -> Rect2:
	var inv := (get_parent() as CanvasItem).get_global_transform().affine_inverse() if get_parent() is CanvasItem else Transform2D.IDENTITY
	var arriba_izq: Vector2 = inv * ancla.global_position
	var ancho := minf(maxf(ancla.size.x - 24.0, 200.0), 520.0)
	return Rect2(arriba_izq.x + (ancla.size.x - ancho) * 0.5, arriba_izq.y + SOLAPE, ancho, 0.0)


func _poner_cinta() -> void:
	var caja := _caja_cinta()
	var margen := get_theme_stylebox("normal").get_minimum_size()
	var f := get_theme_font("font")
	var tam := get_theme_font_size("font_size")
	cortado = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x > caja.size.x - margen.x
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if desplegado else TextServer.AUTOWRAP_OFF
	max_lines_visible = -1 if desplegado else MAX_LINEAS
	text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING if desplegado else TextServer.OVERRUN_TRIM_ELLIPSIS
	var tocable := _destino.is_valid() or cortado
	mouse_filter = Control.MOUSE_FILTER_STOP if tocable else Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(caja.size.x, ALTO_TOQUE if tocable else 0.0)
	var alto := maxf(custom_minimum_size.y, f.get_height(tam) + margen.y)
	if desplegado:
		alto = maxf(alto, f.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, caja.size.x - margen.x, tam).y + margen.y)
	vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	size = Vector2(caja.size.x, alto)
	alto = maxf(alto, get_combined_minimum_size().y)  # el alto real del texto con ajuste de línea
	size = Vector2(caja.size.x, alto)
	position = Vector2(caja.position.x, caja.position.y - alto)  # la base de la cinta queda fija: al desplegarse crece hacia arriba


static func tono(txt: String) -> int:
	## R2-interfaz: −1 mala noticia, +1 buena, 0 neutra. Mira el comienzo en español y en el idioma en uso (antes solo en español:
	## en inglés «Salió mal» no se pintaba de rojo).
	for lista: Array in [MALOS, BUENOS]:
		for p: String in lista:
			if txt.begins_with(p.replace(" %s", "")) or txt.begins_with(Idioma.t(p).replace(" %s", "")):
				return -1 if lista == MALOS else 1
	return 0


static func duracion() -> float:
	## Segundos que queda a la vista un aviso: 2,6 s, o el doble con «Avisos más largos» en Ajustes (#219).
	return 5.2 if Ajustes.avisos_largos else 2.6


func _gui_input(ev: InputEvent) -> void:
	## Mejora #34: tocar un aviso con destino abre el panel relacionado y lo cierra.
	var toque: bool = (ev is InputEventMouseButton and not ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and not ev.pressed)
	if toque and not _destino.is_valid() and es_cinta() and cortado and not desplegado:
		desplegado = true  # R1: el toque despliega el texto entero de la cinta (y lo deja a la vista un rato más)
		_poner_cinta()
		accept_event()
		_temporizar(Toast.duracion() * 2.0)
		return
	if toque and _destino.is_valid():
		var d := _destino
		_destino = Callable()
		_cerrar()
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		accept_event()
		d.call()
