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
var salida: Control  # a dónde va Tab desde una fila (las flechas recorren la lista, que puede tener miles)
var _datos: Array = []
var _lienzo: Control
var _filas: Array[Button] = []
var _pide_foco: Array = []  # [id, sin_anillo] de un enfocar() que llegó antes que las filas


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


func enfocar(id: String, sin_anillo: bool) -> bool:
	## Pone el foco en la fila de ese dato, si está armada; si no, en la primera que se ve entera.
	var primera: Button = null
	for f in filas_visibles():
		if String(_datos[int(f.get_meta("indice"))]["id"]) == id:
			f.grab_focus(sin_anillo)
			return true
		if f.position.y >= float(scroll_vertical) and (primera == null or f.position.y < primera.position.y):
			primera = f
	if primera != null:
		primera.grab_focus(sin_anillo)
	elif not _datos.is_empty():  # recién mostrada: todavía no tiene alto ni filas
		_pide_foco = [id, sin_anillo]
	return primera != null or not _datos.is_empty()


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
		if salida != null:
			b.focus_next = b.get_path_to(salida)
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
	for i in range(n):  # el lector de pantalla lee en el orden del árbol: el mismo de la lista, aunque las filas se reutilicen
		var f := _filas[(primero + i) % total]
		if f.get_index() != i:
			_lienzo.move_child(f, i)
	if not _pide_foco.is_empty() and n > 0 and is_visible_in_tree():
		var pide := _pide_foco
		_pide_foco = []
		if get_viewport().gui_get_focus_owner() == null:
			enfocar(pide[0], pide[1])


func repintar() -> void:
	## Vuelve a pintar lo que está a la vista (una carta dejó de ser nueva) sin mover la lista.
	for f in _filas:
		if int(f.get_meta("indice")) >= 0:
			pintar_fila.call(f, _datos[int(f.get_meta("indice"))])


func _pulsada(b: Button) -> void:
	var i := int(b.get_meta("indice"))
	if i >= 0 and i < _datos.size() and al_elegir.is_valid():
		al_elegir.call(_datos[i])
