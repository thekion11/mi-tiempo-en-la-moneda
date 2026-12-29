class_name UrbanoCache
extends SubViewport
## Capa base del mapa urbano (relieve, parques, río, ~23.000 tramos de calle y el Metro) pintada una sola vez en una
## textura del tamaño de la vista. Sin esto, el renderizador 2D rearmaba cada cuadro unos 160.000 vértices de una
## cartografía que no cambia (tests/medir_transiciones.gd). La vista se pinta a la escala real de la pantalla (en el
## teléfono, canvas_items dibuja ~2,75× la resolución lógica) para que la textura no se vea borrosa. Se repinta solo
## cuando cambia algo de la clave: tamaño, zoom, desplazamiento, líneas ocultas o propias, fecha o modo.
## La última textura pintada se guarda copiada (una sola, compartida): volver a abrir el mapa con la misma vista no repinta
## los ~160.000 vértices (antes ~290 ms por apertura en la prueba de aguante con ventana).

static var _guardada: Texture2D = null
static var _clave_guardada: String = ""
static var _pintando: Dictionary = {}  # clave -> la vista que la pinta en este cuadro (ver _seguir_a)

var pintar: Callable  # pintar(ci: CanvasItem): dibuja la capa base en coordenadas de la vista ya escaladas
var _clave: String = ""
var _lienzo: Node2D
var _usa_guardada := false
var _pedido: Array = []  # [tam, escala, clave] del último preparar() del cuadro
var _aplicar_pendiente := false
var guardar_copia := false  # solo el mapa urbano (su vista inicial se repite en cada apertura); el mapa de Chile cambia cada semana
var _lider: UrbanoCache = null  # otra vista que pinta esta misma clave en este cuadro: se muestra su textura (_seguir_a)


func _init() -> void:
	disable_3d = true
	transparent_bg = true  # las esquinas redondeadas del mapa quedan transparentes, como al dibujar en vivo
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	_lienzo = Node2D.new()
	_lienzo.draw.connect(func() -> void:
		if pintar.is_valid():
			pintar.call(_lienzo))
	add_child(_lienzo)


func preparar(tam: Vector2, escala: float, clave: String) -> void:
	## Repinta la textura si cambió la clave; si no, la deja como está (cero trabajo por cuadro). La decisión se toma al
	## final de la cola diferida del cuadro, con el último tamaño pedido: si el diseño pasa por un alto intermedio dentro del
	## mismo cuadro, no cuenta como dos cambios.
	_pedido = [tam, escala, clave]
	if not _aplicar_pendiente:
		_aplicar_pendiente = true
		_aplicar.call_deferred()


func _aplicar() -> void:
	_aplicar_pendiente = false
	if _pedido.is_empty() or not is_inside_tree():
		return
	var tam: Vector2 = _pedido[0]
	var escala: float = _pedido[1]
	var px := Vector2i(maxi(1, ceili(tam.x * escala)), maxi(1, ceili(tam.y * escala)))
	var c := "%s|%d|%d" % [_pedido[2], px.x, px.y]
	if c == _clave:
		return
	_clave = c
	var antes := _usa_guardada
	_usa_guardada = guardar_copia and c == _clave_guardada and _guardada != null
	if antes != _usa_guardada and get_parent() is CanvasItem:
		(get_parent() as CanvasItem).queue_redraw()  # cambió qué textura se dibuja (la copia guardada o la de la vista)
	if _usa_guardada:
		render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	if guardar_copia and _seguir_a(c):
		return
	_lider = null
	if guardar_copia:
		_pintando[c] = self
	size = px
	_lienzo.queue_redraw()
	render_target_update_mode = SubViewport.UPDATE_ONCE
	if guardar_copia and not RenderingServer.frame_post_draw.is_connected(_guardar):
		RenderingServer.frame_post_draw.connect(_guardar, CONNECT_ONE_SHOT)


func textura() -> Texture2D:
	## La textura de la capa base para la clave pedida: la copia guardada si coincide, la de la vista que pinta lo mismo
	## en este cuadro (_seguir_a) o la recién pintada.
	if _usa_guardada:
		return _guardada
	if _lider != null and is_instance_valid(_lider) and _lider._clave == _clave:
		return _lider.get_texture()
	return get_texture()


func _seguir_a(c: String) -> bool:
	## El Comité abre con una propuesta por mapa (hasta tres) y todos piden la misma capa base en el mismo cuadro: antes
	## se pintaban las ~160.000 piezas una vez por mapa (~140 ms cada una en la primera apertura). Si otra vista ya está
	## pintando esta clave, esta muestra esa textura y, cuando quede copiada (_guardar), la copia: mismos píxeles, un solo
	## pintado.
	var otro: Variant = _pintando.get(c)
	if otro == null or not is_instance_valid(otro) or otro == self or (otro as UrbanoCache)._clave != c or not (otro as UrbanoCache).is_inside_tree():
		return false
	_lider = otro
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	if get_parent() is CanvasItem:
		(get_parent() as CanvasItem).queue_redraw()
	if not RenderingServer.frame_post_draw.is_connected(_tras_lider):
		RenderingServer.frame_post_draw.connect(_tras_lider, CONNECT_ONE_SHOT)  # va después del _guardar del que pinta
	return true


func _tras_lider() -> void:
	## Ya copiada la textura del que pintó: esta vista pasa a la copia. Si no quedó copia de esta clave (cambió algo), se
	## pinta sola como antes.
	if not is_inside_tree() or _lider == null:
		return
	_lider = null
	if _clave_guardada == _clave and _guardada != null:
		_usa_guardada = true
	else:
		_clave = ""
		if not _aplicar_pendiente and not _pedido.is_empty():
			_aplicar_pendiente = true
			_aplicar.call_deferred()
	if get_parent() is CanvasItem:
		(get_parent() as CanvasItem).queue_redraw()


func _guardar() -> void:
	## Ya pintada la vista (después del cuadro): se copia para las próximas aperturas con la misma clave.
	if not is_inside_tree() or _usa_guardada:
		return
	var img := get_texture().get_image()
	if img == null or img.is_empty():
		return
	_guardada = ImageTexture.create_from_image(img)
	_clave_guardada = _clave
	_pintando.erase(_clave)
