class_name ProcesoVisible
extends RefCounted
## #228 (batería): un componente con _process que suele quedar oculto (el mapa de Chile bajo un panel o el mapa urbano,
## su decorado, un retrato en una hoja cerrada, la vista 3D en otra pestaña, la pila de tecnologías vacía) deja de
## procesar mientras no se ve y vuelve a hacerlo al verse. Godot emite visibility_changed también cuando se oculta o
## se muestra un ancestro, así que basta escuchar al propio nodo (o al contenedor, si el nodo no es CanvasItem).
## Solo presentación: lo que se dibuja no cambia, porque esos _process ya no hacían nada con el nodo oculto.
## `querido` (opcional) dice si el nodo quiere procesar al verse (por ejemplo, solo con animaciones); sin él, sí.


static func atar(nodo: Node, mirar: CanvasItem = null, querido: Callable = Callable()) -> void:
	var ojo: CanvasItem = mirar if mirar != null else nodo as CanvasItem
	if ojo == null:
		return
	# Una función anónima por llamada, no ProcesoVisible.aplicar.bind(...): Godot compara las funciones atadas solo por su base y
	# la cantidad de argumentos, así que dos nodos mirando al mismo `ojo` (la obra 3D y su VigiaCalidad) chocaban y el
	# segundo connect fallaba con «already connected» (el vigía quedaba sin enterarse de que la vista se ocultó).
	var aplicar := func() -> void: ProcesoVisible.aplicar(nodo, ojo, querido)
	ojo.visibility_changed.connect(aplicar)
	nodo.tree_entered.connect(aplicar)
	nodo.ready.connect(aplicar)  # Godot enciende _process al estar listo: se corrige justo después
	if nodo.is_node_ready():
		aplicar.call()


static func aplicar(nodo: Node, ojo: CanvasItem, querido: Callable) -> void:
	if not is_instance_valid(nodo) or not is_instance_valid(ojo) or not nodo.is_inside_tree():
		return
	if not ojo.is_visible_in_tree():
		nodo.set_process(false)
	else:
		nodo.set_process(bool(querido.call()) if querido.is_valid() else true)
