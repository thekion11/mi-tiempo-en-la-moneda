class_name ListaVirtual
extends ScrollContainer
## Lista de filas de alto fijo que solo crea las que se ven (más unas de margen) y las reutiliza al desplazarse: la enciclopedia tiene más de
## dos mil cartas y casi doscientos países. Cada fila es un botón que `crear_fila` arma una vez y `pintar_fila` rellena con su dato.

const MARGEN := 3  # filas extra arriba y abajo: el foco del teclado siempre tiene una fila vecina a la que pasar
const SEP := 6.0

var alto: float = 60.0
var crear_fila := Callable()  # () -> Button
var pintar_fila := Callable()  # (fila: Button, dato: Dictionary) -> void
var al_elegir := Callable()  # (dato: Dictionary) -> void
var _datos: Array = []
var _lienzo: Control
var _filas: Array[Button] = []


func _init() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	follow_focus = true
	_lienzo = Control.new()
	_lienzo.name = "Lienzo"
	_lienzo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lienzo.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_lienzo)
	get_v_scroll_bar().value_changed.connect(func(_v: float) -> void: _acomodar())
	resized.connect(_acomodar)
	_lienzo.resized.connect(_acomodar)


func poner(datos: Array, arriba: bool = true) -> void:
	_datos = datos
	for f in _filas:
		f.set_meta("indice", -1)
	_lienzo.custom_minimum_size.y = maxf(0.0, float(datos.size()) * (alto + SEP) - SEP)
	if arriba:
		scroll_vertical = 0
	_acomodar()


func datos() -> Array:
	return _datos


func filas_visibles() -> Array[Button]:
	return _filas.filter(func(f: Button) -> bool: return f.visible)


func _acomodar() -> void:
	## Coloca las filas del tramo a la vista. Cada fila guarda el índice módulo el tamaño de la reserva: al desplazarse solo cambian las que entran.
	if not crear_fila.is_valid() or size.y <= 0.0:
		return
	var paso := alto + SEP
	var n := mini(_datos.size(), ceili(size.y / paso) + 1 + 2 * MARGEN)
	while _filas.size() < n:
		var b: Button = crear_fila.call()
		b.set_meta("indice", -1)
		b.mouse_filter = Control.MOUSE_FILTER_PASS  # el dedo sobre la fila también desplaza la lista
		b.pressed.connect(func() -> void: _pulsada(b))
		_lienzo.add_child(b)
		_filas.append(b)
		for f in _filas:
			f.set_meta("indice", -1)  # cambió el tamaño de la reserva: se reparten de nuevo
	var total := _filas.size()
	var primero := clampi(floori(float(scroll_vertical) / paso) - MARGEN, 0, maxi(0, _datos.size() - n))
	for k in range(total):
		var f := _filas[k]
		var i := primero + posmod(k - primero, total)
		if i >= _datos.size() or i >= primero + n:
			f.visible = false
			f.set_meta("indice", -1)
			continue
		f.visible = true
		f.position = Vector2(0.0, float(i) * paso)
		f.size = Vector2(_lienzo.size.x, alto)
		if int(f.get_meta("indice")) != i:
			f.set_meta("indice", i)
			pintar_fila.call(f, _datos[i])


func repintar() -> void:
	## Vuelve a pintar lo que está a la vista (una carta dejó de ser nueva) sin mover la lista.
	for f in _filas:
		if int(f.get_meta("indice")) >= 0:
			pintar_fila.call(f, _datos[int(f.get_meta("indice"))])


func _pulsada(b: Button) -> void:
	var i := int(b.get_meta("indice"))
	if i >= 0 and i < _datos.size() and al_elegir.is_valid():
		al_elegir.call(_datos[i])
