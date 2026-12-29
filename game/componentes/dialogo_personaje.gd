class_name DialogoPersonaje
extends Control
## Diálogo con personajes de pixel art (pedido del dueño del 9-dic-2026: «los mini menús pasen a ser una animación de
## charla con los personajes, así el jugador no anda buscando dónde están las cosas»). Capa a pantalla completa: velo
## oscuro que bloquea lo de abajo, el personaje que habla de pie abajo (izquierda o derecha, alternando por hablante)
## y una burbuja crema grande con su nombre, su cargo y el texto, que se escribe letra a letra.
## Un toque completa la línea; el siguiente pasa a la próxima. Tras la última línea pueden aparecer opciones como
## tarjetas grandes (cada una con su acción); elegir una la ejecuta y cierra. «Saltar» va directo a las opciones (o
## cierra si no hay); Atrás de Android y Esc cierran. Con Ajustes › Reducir movimiento o sin animaciones el texto sale
## entero y los personajes quedan quietos. Funciona en 390×844 y en el formato horizontal de 1280×720.
## Solo presentación: las acciones de las opciones las pone quien abre el diálogo.

signal cerrado

const VELOCIDAD := 70.0  # letras por segundo del texto que se escribe
const ANCHO_MAX := 720.0  # ancho máximo de la burbuja en pantallas anchas
const COLA := 16.0  # largo de la cola de la burbuja (px)
const OPCIONES_VISIBLES := 4  # tarjetas que se ven sin desplazar
const TAM_TEXTO := 18

## Opciones tras la última línea: {"texto", "detalle" (opcional), "cara" (opcional: {"nombre", "rol", "id"}), "accion": Callable}.
var opciones: Array = []

var _lineas: Array = []
var _i := -1
var _revelado := 0.0
var _total := 0
var _con_opciones := false
var _cerrado := false
var _lados := {}  # quién → 0 (izquierda) o 1 (derecha)
var _activo := 0
var _personajes: Array[PersonajePixel] = []
var _burbuja: PanelContainer
var _nombre: Label
var _cargo: Label
var _texto: Label
var _pista: Label
var _cola: Control
var _saltar: Button
var _scroll: ScrollContainer
var _lista: VBoxContainer


## Crea el diálogo, lo agrega a `capa`, lo arranca y lo devuelve.
static func abrir(capa: Control, lineas: Array, ops: Array = []) -> DialogoPersonaje:
	var d := DialogoPersonaje.new()
	d.opciones = ops
	capa.add_child(d)
	d.decir(lineas)
	return d


func _init() -> void:
	name = "DialogoPersonaje"
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_meta("atras", cerrar)  # botón Atrás de Android (Main.atras) y Esc
	_armar()


func _armar() -> void:
	var velo := ColorRect.new()
	velo.name = "Velo"
	velo.color = Color(Tema.OCEANO, 0.74)
	velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(velo)
	for k in range(2):
		var p := PersonajePixel.new()
		p.name = "Personaje%d" % k
		p.visible = false
		add_child(p)
		_personajes.append(p)
	_burbuja = PanelContainer.new()
	_burbuja.name = "Burbuja"
	_burbuja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := Tema.caja(Tema.CREMA, 26, Tema.OCEANO.lerp(Color.BLACK, 0.45), 3)
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 14
	sb.content_margin_bottom = 12
	sb.shadow_color = Color(Color.BLACK, 0.35)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, 4)
	_burbuja.add_theme_stylebox_override("panel", sb)
	_burbuja.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_burbuja)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_burbuja.add_child(v)
	var cab := HBoxContainer.new()
	cab.add_theme_constant_override("separation", 8)
	cab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(cab)
	_nombre = Tema.etiqueta("", 14, Tema.ROJO.lerp(Color.BLACK, 0.25), true)
	_nombre.autowrap_mode = TextServer.AUTOWRAP_OFF
	cab.add_child(_nombre)
	_cargo = Tema.etiqueta("", 11, Tema.GRIS_CLARO, false, 600)
	_cargo.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _cargo.offset_right = 0.0  # la burbuja se mide al entrar: sin ancho previo (Tema.etiqueta)
	_cargo.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_cargo.max_lines_visible = 2  # un cargo largo («Jefa de bancada y enlace legislativo») baja a una segunda línea en vez de cortarse
	_cargo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cab.add_child(_cargo)
	_texto = Tema.etiqueta("", TAM_TEXTO, Tema.TINTA, true)
	_texto.name = "Texto"; _texto.offset_right = 0.0
	_texto.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING  # el texto no se reacomoda al escribirse
	_texto.custom_minimum_size.y = roundf(TAM_TEXTO * Ajustes.escala_texto() * 2.6)
	v.add_child(_texto)
	_pista = Tema.etiqueta("Toca para seguir", 11, Tema.GRIS_CLARO, false, 600)
	_pista.name = "Pista"; _pista.offset_right = 0.0
	_pista.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; _pista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pie := HBoxContainer.new(); pie.name = "Pie"; pie.alignment = BoxContainer.ALIGNMENT_END; v.add_child(pie); pie.add_child(_pista)  # §R13: «Saltar» va dentro de la burbuja
	_cola = Control.new()
	_cola.name = "Cola"
	_cola.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cola.draw.connect(_dibujar_cola)
	add_child(_cola)
	_scroll = ScrollContainer.new()
	_scroll.name = "Opciones"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.visible = false
	add_child(_scroll)
	_lista = VBoxContainer.new()
	_lista.add_theme_constant_override("separation", 10)
	_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_lista)
	_saltar = Tema.boton_secundario("Saltar", Tema.CREMA, Tema.TACTIL)
	_saltar.name = "Saltar"; _saltar.custom_minimum_size.y = Tema.TACTIL; Ajustes.fijar_ancho(_saltar, 104.0)
	_saltar.pressed.connect(saltar)
	pie.add_child(_saltar)
	_burbuja.resized.connect(_colocar)
	_lista.resized.connect(_colocar)


## Arranca el diálogo con `lineas` ({"quien", "rol", "texto"} y, si se quiere, "cargo", "id" y "emocion"; sin "emocion", la cara
## muestra el ánimo del personaje en la partida).
func decir(lineas: Array) -> void:
	_lineas = lineas.duplicate()
	_i = -1
	_lados.clear()
	_con_opciones = false
	_siguiente()
	if Movimiento.activo():
		Movimiento.aparecer(_burbuja)


## Índice de la línea en pantalla (-1 antes de empezar).
func linea_actual() -> int:
	return _i


## true mientras la línea actual se sigue escribiendo.
func escribiendo() -> bool:
	return _texto.visible_characters >= 0 and _texto.visible_characters < _total


## true cuando las tarjetas de opciones están en pantalla.
func con_opciones() -> bool:
	return _con_opciones


## Un toque en la pantalla: completa la línea que se escribe o pasa a la siguiente.
func tocar() -> void:
	if _cerrado or _con_opciones:
		return
	if escribiendo():
		_completar()
		return
	_siguiente()


## Botón «Saltar»: va a las opciones (con la última línea entera) o cierra si no hay o ya están a la vista.
func saltar() -> void:
	if _cerrado:
		return
	if opciones.is_empty() or _con_opciones:
		cerrar()
		return
	if _lineas.size() > 0 and _i < _lineas.size() - 1:
		_mostrar_linea(_lineas.size() - 1)
	_completar()
	_mostrar_opciones()


## Elige la opción `k`: ejecuta su acción y cierra.
func elegir(k: int) -> void:
	if _cerrado or k < 0 or k >= opciones.size():
		return
	var accion: Variant = (opciones[k] as Dictionary).get("accion")
	if accion is Callable and (accion as Callable).is_valid():
		(accion as Callable).call()
	cerrar()


## Cierra el diálogo (una sola vez) y emite `cerrado`.
func cerrar() -> void:
	if _cerrado:
		return
	_cerrado = true
	for p in _personajes:
		p.hablando = false
	cerrado.emit()
	queue_free()


## Personaje que habla ahora (para pruebas y para quien quiera cambiarle la emoción).
func personaje() -> PersonajePixel:
	return _personajes[_activo]


func _siguiente() -> void:
	_i += 1
	if _i < _lineas.size():
		_mostrar_linea(_i)
		return
	_i = _lineas.size() - 1
	if opciones.is_empty():
		cerrar()
	else:
		_mostrar_opciones()


func _mostrar_linea(k: int) -> void:
	_i = k
	var l: Dictionary = _lineas[k] if _lineas[k] is Dictionary else {"texto": str(_lineas[k])}
	var quien := String(l.get("quien", ""))
	var rol := String(l.get("rol", ""))
	if not _lados.has(quien):
		_lados[quien] = _lados.size() % 2
	_activo = int(_lados[quien])
	var p := _personajes[_activo]
	p.id = String(l.get("id", ""))
	p.nombre = quien
	p.rol = rol
	if l.has("emocion"):  # la línea manda; si no dice nada, el ánimo del personaje en la partida (Animo)
		p.emocion(String(l["emocion"]))
	else:
		p.emocion_de_estado()
	p.visible = true
	for j in range(_personajes.size()):
		_personajes[j].modulate = Color.WHITE if j == _activo else Color(Tema.TEXTO_SUAVE, 0.75)
		_personajes[j].hablando = false
	_nombre.text = quien
	var cargo := Idioma.t(String(l.get("cargo", Elenco.cargo(rol) if not rol.is_empty() else "")))  # cargos que llegan de datos o de reservas en español
	_cargo.text = cargo
	_cargo.visible = not cargo.is_empty()
	_texto.text = String(l.get("texto", "")); Voces.hablar(Voces.clave(l), p.emocion_actual(), _texto.text)  # voz con pausa
	_total = _texto.get_total_character_count()
	_revelado = 0.0
	var animar := Movimiento.activo() and not Ajustes.reducir and _total > 0
	_texto.visible_characters = 0 if animar else -1
	p.hablando = animar
	_actualizar_pista()
	_colocar()


func _completar() -> void:
	_texto.visible_characters = -1
	_personajes[_activo].hablando = false
	_actualizar_pista()


func _actualizar_pista() -> void:
	var ultima := _i >= _lineas.size() - 1
	if _con_opciones:
		_pista.text = "Elige una opción"
	elif ultima and opciones.is_empty():
		_pista.text = "Toca para cerrar"
	else:
		_pista.text = "Toca para seguir"
	_saltar.text = tr("Cerrar") if _con_opciones or (ultima and opciones.is_empty()) else tr("Saltar")


func _process(delta: float) -> void:
	if _cerrado or not escribiendo():
		return
	_revelado += delta * VELOCIDAD * Ajustes.ritmo()
	_texto.visible_characters = mini(int(_revelado), _total)
	if _texto.visible_characters >= _total:
		_completar()


func _mostrar_opciones() -> void:
	_con_opciones = true
	for h in _lista.get_children():
		h.queue_free()
	for k in range(opciones.size()):
		_lista.add_child(_tarjeta(k, opciones[k] as Dictionary))
	_scroll.visible = true
	_actualizar_pista()
	_colocar()
	Movimiento.escalonar(_lista)


func _tarjeta(k: int, op: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = "Tarjeta%d" % k
	var normal := Tema.caja(Tema.CREMA, 18, Tema.ORO, 2)
	normal.content_margin_left = 16
	normal.content_margin_right = 16
	normal.content_margin_top = 10
	normal.content_margin_bottom = 10
	var apretada := normal.duplicate() as StyleBoxFlat
	apretada.bg_color = Tema.CREMA.lerp(Tema.ORO, 0.3)
	apretada.border_color = Tema.ROJO
	card.add_theme_stylebox_override("panel", normal)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if op.get("cara") is Dictionary:  # la carta lleva la cara de quien atiende esa área
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 12)
		fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fila.add_child(_cara_opcion(op["cara"] as Dictionary))
		fila.add_child(v)
		card.add_child(fila)
	else:
		card.add_child(v)
	v.add_child(Tema.etiqueta(String(op.get("texto", "")), 15, Tema.TINTA, true))
	var detalle := String(op.get("detalle", ""))
	if not detalle.is_empty():
		v.add_child(Tema.etiqueta(detalle, 12, Tema.GRIS_CLARO))
	if String(op.get("nota", "")) != "":  # al pie, más chica: de dónde sale (SalaCrisisUI)
		v.add_child(Tema.etiqueta(String(op["nota"]), 11, Tema.GRIS_CLARO))
	var b := Button.new()  # toda la tarjeta se toca: botón plano encima del texto
	b.name = "Opcion%d" % k
	b.flat = true
	b.custom_minimum_size = Vector2(Tema.TACTIL, Tema.TACTIL)
	b.tooltip_text = String(op.get("texto", ""))
	for est in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(est, StyleBoxEmpty.new())
	b.add_theme_stylebox_override("focus", Tema.foco())
	b.button_down.connect(func() -> void: card.add_theme_stylebox_override("panel", apretada))
	b.button_up.connect(func() -> void: card.add_theme_stylebox_override("panel", normal))
	b.pressed.connect(elegir.bind(k))
	card.add_child(b)
	return card


static func _cara_opcion(c: Dictionary) -> PersonajePixel:
	## Cabeza de 48 px (24 × 24 a 2 px) para una carta de opción: {"nombre", "rol", "id"} como en una línea.
	var p := PersonajePixel.new()
	p.id = String(c.get("id", ""))
	p.nombre = String(c.get("nombre", ""))
	p.rol = String(c.get("rol", ""))
	p.encuadre = "cara"
	p.escala = 2
	p.animado = false
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if c.has("emocion"):
		p.emocion(String(c["emocion"]))
	else:
		p.emocion_de_estado()
	return p


# --- disposición ---------------------------------------------------------------------------------------------------

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_colocar()


func _colocar() -> void:
	var w := size.x
	var h := size.y
	if w <= 0.0 or h <= 0.0 or _burbuja == null:
		return
	var ancho := w > h or Disposicion.activa()
	var m := 24.0 if ancho else 14.0
	var abajo := h * float(get_meta("arriba")) if has_meta("arriba") and not _scroll.visible else h - Tema.margen_inferior(14.0)  # §R13: meta «arriba» = la burbuja sobre el mapa
	var esc := 5 if ancho else 4  # px por pixel del busto (32 × 36): 160 × 180 en horizontal, 128 × 144 en el teléfono
	if h < 700.0 and not ancho:
		esc = 3
	for k in range(_personajes.size()):
		var p := _personajes[k]
		p.escala = esc
		var ps := Vector2(PersonajePixel.COLUMNAS * esc, PersonajePixel.FILAS * esc)
		p.size = ps
		p.position = Vector2(m + 8.0 if k == 0 else w - m - 8.0 - ps.x, abajo - ps.y)
	var alto_pers := PersonajePixel.FILAS * esc
	var bw := minf(w - 2.0 * m, ANCHO_MAX)
	var p_act := _personajes[_activo]
	var punta := Vector2(p_act.position.x + p_act.size.x * 0.5, p_act.position.y + esc * 1.0)
	var bx := clampf(punta.x - 70.0 if _activo == 0 else punta.x + 70.0 - bw, m, w - m - bw)  # la burbuja se acerca a quien habla
	var base_burbuja := abajo - alto_pers - COLA + 4.0
	var interior := bw - 46.0  # márgenes de la burbuja (20 + 20) y su borde (3 + 3)
	_texto.custom_minimum_size.x = interior; _texto.size.x = interior; _pista.custom_minimum_size.x = maxf(0.0, interior - _saltar.custom_minimum_size.x - 8.0)  # alto del texto ya a este ancho
	_burbuja.custom_minimum_size.x = bw
	_burbuja.size = Vector2(bw, 0.0)  # se ajusta a su alto mínimo
	var bh := _burbuja.get_combined_minimum_size().y
	_burbuja.size.y = bh
	_burbuja.position = Vector2(bx, base_burbuja - bh)
	_cola.position = Vector2(0.0, base_burbuja - 6.0)
	_cola.size = Vector2(w, maxf(punta.y - _cola.position.y, 8.0))
	_cola.set_meta("punta", punta - _cola.position)
	_cola.set_meta("base", clampf(punta.x, bx + 40.0, bx + bw - 40.0))
	_cola.queue_redraw()
	var arriba := Tema.margen_superior(12.0)
	if _scroll.visible:
		var tope := arriba + Tema.TACTIL + 12.0
		var fin := _burbuja.position.y - 12.0
		var contenido := _lista.get_combined_minimum_size().y
		var max_vis := 0.0
		for c in range(mini(OPCIONES_VISIBLES, _lista.get_child_count())):
			max_vis += (_lista.get_child(c) as Control).get_combined_minimum_size().y + 10.0
		var alto := minf(contenido, minf(max_vis, maxf(fin - tope, Tema.TACTIL + 20.0)))
		_scroll.position = Vector2(bx, fin - alto)
		_scroll.size = Vector2(bw, alto)


func _dibujar_cola() -> void:
	if not _cola.has_meta("punta"):
		return
	var punta: Vector2 = _cola.get_meta("punta")
	var bx: float = _cola.get_meta("base")
	var base_y := 3.0
	var mitad := 13.0
	var borde := Tema.OCEANO.lerp(Color.BLACK, 0.45)
	var pts := PackedVector2Array([Vector2(bx - mitad, base_y), Vector2(bx + mitad, base_y), punta])
	_cola.draw_colored_polygon(pts, Tema.CREMA)
	_cola.draw_line(Vector2(bx - mitad, base_y), punta, borde, 3.0, true)
	_cola.draw_line(Vector2(bx + mitad, base_y), punta, borde, 3.0, true)
	_cola.draw_rect(Rect2(bx - mitad + 1.5, base_y - 3.0, mitad * 2.0 - 3.0, 4.0), Tema.CREMA)


# --- entrada ---------------------------------------------------------------------------------------------------------

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if not (ev as InputEventMouseButton).pressed:
			tocar()


func _unhandled_key_input(ev: InputEvent) -> void:
	if _cerrado or not is_visible_in_tree():
		return
	if ev.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		cerrar()
	elif ev.is_action_pressed("ui_accept") and not _con_opciones:
		get_viewport().set_input_as_handled()
		tocar()
