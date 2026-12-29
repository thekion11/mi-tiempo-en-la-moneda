class_name TapaOpaca
extends RefCounted
## Arreglo 3 del plan de rendimiento (29-dic-2026, docs/DECISIONES.md § «La semana no se dibuja bajo la inauguración»): la
## inauguración y su cinemática de obra tapan la ventana entera con un fondo opaco, pero la semana de abajo (mapa, mano, paneles y el
## degradado de Main) se seguía dibujando en cada cuadro. Tapa, la de las vistas que se abren de golpe, oculta lo de abajo al entrar;
## aquí eso dejaría ver el fondo vacío durante el fundido de entrada y el de salida. Por eso lo de abajo deja de dibujarse recién
## cuando la vista se ve entera (sin fundido, visible y cubriendo la ventana) y vuelve a dibujarse antes del primer cuadro en que
## deja de verse entera: al empezar a desvanecerse, al saltarla con un toque o al cerrarse.
## Se decide justo antes de dibujar cada cuadro (RenderingServer.frame_pre_draw), cuando ya corrieron los tweens de ese cuadro, y
## también al empezar cada cuadro (sin ventana, en las pruebas, no se dibuja). Solo deja de dibujar: apaga lo de abajo en el
## servidor de dibujo sin tocar `visible` de ningún nodo. No cambia el foco del teclado, el desplazamiento, los paneles abiertos, las
## burbujas, los procesos ni las señales, y al volver no hay que redibujar ni reacomodar nada: el primer cuadro es el de antes.
## Lo de abajo se fija la primera vez que empieza a tapar; lo que se ponga debajo después (una vista que se prepara detrás de
## otra) se sigue dibujando, aunque la vista deje de verse entera un cuadro y vuelva (se reusa la lista, sin lo que ya no está
## detrás), y lo que se traiga delante de la vista (move_child) vuelve a dibujarse en ese mismo cuadro. Lo que tenga encima algo
## con z_index positivo (que se dibuja sobre la vista) no se apaga entero: se baja a sus hijos.

static var _cuenta: Dictionary = {}  # id de instancia → cuántas vistas lo tienen apagado (con dos encima vuelve al soltar ambas)


static func cubrir(vista: Control) -> void:
	## Llamar desde el _ready de una vista a pantalla completa con fondo opaco que entra o sale con fundido.
	var estado := {"fijo": null, "debajo": [] as Array[CanvasItem], "tapa": false}
	var mirar := func() -> void: _mirar(vista, estado)
	RenderingServer.frame_pre_draw.connect(mirar)  # sin ventana (headless) Godot no lo emite: basta process_frame
	vista.get_tree().process_frame.connect(mirar)
	vista.tree_exiting.connect(func() -> void:
		RenderingServer.frame_pre_draw.disconnect(mirar)
		if vista.get_tree().process_frame.is_connected(mirar):
			vista.get_tree().process_frame.disconnect(mirar)
		_soltar(estado), CONNECT_ONE_SHOT)


static func oculto(ci: CanvasItem) -> bool:
	## ¿Lo tiene apagado alguna vista? (para las pruebas: `visible` no cambia).
	return ci != null and _cuenta.has(ci.get_instance_id())


static func entera(vista: Control) -> bool:
	## La vista se ve entera: en el árbol, visible, sin fundido (ella y sus ancestros), sin despedirse y cubriendo la ventana.
	if not is_instance_valid(vista) or not vista.is_inside_tree() or vista.is_queued_for_deletion() or not vista.is_visible_in_tree():
		return false
	var n: Node = vista
	while n != null:
		if n.has_meta("_saliendo") or (n is CanvasItem and (n as CanvasItem).modulate.a < 0.999):
			return false
		n = n.get_parent()
	var ventana := Rect2(Vector2.ZERO, vista.get_viewport_rect().size).grow(-1.0)
	return vista.get_global_rect().encloses(ventana)


static func _mirar(vista: Control, estado: Dictionary) -> void:
	var tapa := entera(vista)
	if tapa == bool(estado["tapa"]):
		if tapa:
			_soltar_delante(vista, estado)
		return
	estado["tapa"] = tapa
	if not tapa:
		_soltar(estado)
		return
	if estado["fijo"] == null:  # lo de abajo se fija la primera vez que tapa; al volver a tapar se reusa esa lista
		var fijo: Array[CanvasItem] = []
		_juntar_debajo(vista, fijo)
		estado["fijo"] = fijo
	var debajo: Array[CanvasItem] = []
	for v: Variant in estado["fijo"]:
		if _sigue_detras(v, vista):
			debajo.append(v as CanvasItem)
	for ci in debajo:
		var id := ci.get_instance_id()
		_cuenta[id] = int(_cuenta.get(id, 0)) + 1
		if int(_cuenta[id]) == 1:
			RenderingServer.canvas_item_set_visible(ci.get_canvas_item(), false)
	estado["debajo"] = debajo


static func _sigue_detras(v: Variant, vista: Control) -> bool:
	if not is_instance_valid(v):
		return false
	var ci := v as CanvasItem
	return ci.is_inside_tree() and ci.is_visible_in_tree() and vista.is_greater_than(ci)


static func _soltar_delante(vista: Control, estado: Dictionary) -> void:
	## Mientras tapa: lo que se trajo delante de la vista (move_child) vuelve a dibujarse en este mismo cuadro.
	var quedan: Array[CanvasItem] = []
	for v: Variant in estado["debajo"]:
		if not is_instance_valid(v):
			continue
		var ci := v as CanvasItem
		if ci.is_inside_tree() and ci.is_greater_than(vista):
			_soltar_uno(ci)
		else:
			quedan.append(ci)
	estado["debajo"] = quedan


static func _soltar(estado: Dictionary) -> void:
	estado["tapa"] = false
	for v: Variant in estado["debajo"]:
		if is_instance_valid(v):
			_soltar_uno(v as CanvasItem)
	estado["debajo"] = [] as Array[CanvasItem]
	for id in _cuenta.keys():  # lo liberado mientras estaba apagado
		if not is_instance_id_valid(id):
			_cuenta.erase(id)


static func _soltar_uno(ci: CanvasItem) -> void:
	var id := ci.get_instance_id()
	var k := int(_cuenta.get(id, 0)) - 1
	if k > 0:
		_cuenta[id] = k
		return
	_cuenta.erase(id)
	RenderingServer.canvas_item_set_visible(ci.get_canvas_item(), ci.is_visible_in_tree())  # lo que Godot le habría puesto


static func _juntar_debajo(vista: Control, out: Array[CanvasItem]) -> void:
	## Como Tapa: los hermanos anteriores de la vista y de cada ancestro hasta la raíz, salvo los ocultos y los top_level.
	var n: Node = vista
	while n != null and n.get_parent() != null and not (n.get_parent() is Window):
		var padre := n.get_parent()
		for h in padre.get_children():
			if h == n:
				break
			_agregar(h, out)
		n = padre


static func _agregar(h: Node, out: Array[CanvasItem]) -> void:
	if not (h is CanvasItem) or not (h as CanvasItem).is_visible_in_tree() or (h as CanvasItem).top_level:
		return
	if not _flota_algo(h):
		out.append(h as CanvasItem)
		return
	for c in h.get_children():  # algo de adentro se dibuja sobre la vista: se apagan los hermanos que no lo llevan
		_agregar(c, out)


static func _flota_algo(h: Node) -> bool:
	if h is CanvasItem and (h as CanvasItem).z_index > 0 and (h as CanvasItem).is_visible_in_tree():
		return true
	for c in h.get_children():
		if c is CanvasItem and not (c as CanvasItem).top_level and _flota_algo(c):
			return true
	return false
