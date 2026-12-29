class_name ArmadoPorPartes
extends RefCounted
## FPS (29-dic-2026, docs/DECISIONES.md §FPS-paneles): un panel largo (Congreso, la lista del Comité) se armaba entero en el
## cuadro en que se abría aunque se viera una parte: Congreso crea ~830 piezas y se ven ~30, y el cuadro duraba 300-400 ms.
## Con esto se arma en el acto solo lo que cabe en la vista (hasta el «pliegue») y el resto en los cuadros siguientes, unos
## pocos milisegundos por cuadro, en el mismo orden. El árbol final es el mismo que antes, pieza por pieza: mismo orden (y por
## eso el mismo recorrido del teclado y de la accesibilidad) y mismo contenido.
##
## Uso: `var a := ArmadoPorPartes.new(pliegue, [columna])`, luego `a.poner(padre, func() -> Node: return ...)` por cada pieza,
## en el orden en que van, y al final `a.seguir(ancla)` con el nodo que entra al árbol. pliegue <= 0 (o `de_una`) arma todo en
## el acto, como antes. Las columnas son las raíces cuyo alto se va sumando; en el escritorio ancho, cada columna tiene su propio
## pliegue. Una pieza cuyo padre todavía no está armado espera su turno en la cola.
##
## Una pieza puede a su vez repartir sus partes con `ArmadoPorPartes.en(a, padre, crear)`: si la pieza se arma en el acto, sus partes
## también; si se arma después, sus partes van al final de la cola (cada padre conserva su orden, así que el árbol queda igual).
##
## Cuidados: las siglas tocables (GlosarioContextual) se marcan una sola vez al abrir el panel; lo que llega después se marca al
## entrar, si el panel ya las tenía marcadas. Si el panel se cierra o se libera antes, no se arma nada más (también si se libera sin
## haber entrado al árbol: la cola se vacía al liberarse el ancla, y nada queda retenido). Quien rehace en el acto una columna que
## todavía recibe piezas (las instituciones al tocar una) llama antes a `descartar(columna)`: lo pendiente de esa columna ya no llega.

const PRESUPUESTO_MS := 8.0  # armado por cuadro; su diseño en pantalla cuesta otro tanto
const META_GUARDIA := "armado_por_partes"
static var de_una := false  # pruebas: todo en el acto, para comparar con el armado por partes
static var presupuesto_ms := PRESUPUESTO_MS  # pruebas: casi 0 arma una pieza por cuadro (para tocar algo a medio armar)
static var _en_curso := 0  # armados con cola pendiente (ocupado())
static var _colas: Array = []  # las colas aún vivas (descartar() las recorre)

var pliegue := 0.0
var _alto := {}  # columna -> alto estimado de lo ya armado
var _raiz := {}  # nodo armado en el acto -> su columna
var _plegadas := {}  # columnas que ya pasaron el pliegue: el resto de sus piezas va a la cola
var _cola: Array = []  # [padre, crear] por armar en los cuadros siguientes (la misma lista que recorre la corrutina)
var _en_el_acto := false  # armando una pieza sobre el pliegue: sus partes van con ella


func _init(p_pliegue: float, columnas: Array) -> void:
	pliegue = 0.0 if de_una else p_pliegue
	for c: Node in columnas:
		_alto[c] = 0.0
		_raiz[c] = c


static func en(a: ArmadoPorPartes, padre: Node, crear: Callable) -> void:
	## Para quien arma piezas que a veces van por partes y a veces no (a == null): todo en el acto, como antes.
	if a == null:
		_armar_paso(padre, crear)
	else:
		a.poner(padre, crear)


func poner(padre: Node, crear: Callable) -> void:
	## crear() -> Node (o null): se llama ahora si la pieza cae sobre el pliegue y en un cuadro siguiente si no. Lo que devuelve
	## va al final de `padre`; también puede agregar ella misma hijos a `padre` y devolver null.
	if _en_el_acto:
		_armar_paso(padre, crear)
		return
	var col: Variant = _raiz.get(padre)
	if pliegue > 0.0 and (col == null or _plegadas.has(col) or float(_alto[col]) >= pliegue):
		if col != null:
			_plegadas[col] = true
		_cola.append([padre, crear])
		return
	var desde := padre.get_child_count()
	_en_el_acto = true
	_armar_paso(padre, crear)
	_en_el_acto = false
	if col == null:
		return
	var sep := (padre as Control).get_theme_constant("separation") if padre is BoxContainer else 0
	for i in range(desde, padre.get_child_count()):
		var n := padre.get_child(i)
		_raiz[n] = col
		if n is Control and (n as Control).visible and pliegue > 0.0:  # estimado con el ancho provisional de las etiquetas (AnchoPrevio)
			_alto[col] = float(_alto[col]) + (n as Control).get_combined_minimum_size().y + float(sep)


static func _armar_paso(padre: Node, crear: Callable) -> void:
	var n: Node = crear.call()
	if n != null:
		padre.add_child(n)


func pendientes() -> int:
	return _cola.size()


func seguir(ancla: Node) -> void:
	## Arma la cola en los cuadros siguientes, una vez que `ancla` está en el árbol.
	if _cola.is_empty():
		return
	_colas.append(_cola)
	var g := Guardia.new()  # solo la retiene el ancla: al liberarse el ancla (aunque nunca entre al árbol) vacía la cola
	g.cola = _cola
	ancla.set_meta(META_GUARDIA, g)
	if ancla.is_inside_tree():  # la corrutina es estática y recorre la misma cola: lo que las piezas repartan después entra al final
		_correr(_cola, ancla)
	else:
		ancla.tree_entered.connect(_correr.bind(_cola, ancla), CONNECT_ONE_SHOT)


func cancelar() -> void:
	## Lo que faltaba no se arma (y la cola suelta al armador y a las funciones que lo nombran).
	_soltar(_cola)


static func descartar(padre: Node) -> void:
	## La columna `padre` se rehace en el acto: sus piezas pendientes (y las de lo que tenía dentro) ya no llegan.
	for cola: Array in _colas:
		for i in range(cola.size() - 1, -1, -1):
			var p: Variant = cola[i][0]
			if not is_instance_valid(p) or is_same(p, padre) or padre.is_ancestor_of(p):
				cola.remove_at(i)


static func _soltar(cola: Array) -> void:
	cola.clear()
	for i in range(_colas.size() - 1, -1, -1):
		if is_same(_colas[i], cola):
			_colas.remove_at(i)


static func ocupado() -> bool:
	## ¿Queda algún panel a medio armar? (Para las pruebas que miran lo de abajo de un panel recién abierto.)
	return _en_curso > 0


static func _correr(cola: Array, ancla: Node) -> void:
	var tree := ancla.get_tree()
	_en_curso += 1
	while not cola.is_empty():
		await tree.process_frame
		if not is_instance_valid(ancla) or not ancla.is_inside_tree() or ancla.is_queued_for_deletion():
			cola.clear()  # cerrado a medio armar: lo que faltaba no se arma (y la cola suelta al armador)
			break
		var t0 := Time.get_ticks_usec()
		var primera := true  # al menos una pieza por cuadro, aunque el presupuesto sea mínimo o el cuadro llegue tarde
		while not cola.is_empty() and (primera or (Time.get_ticks_usec() - t0) < presupuesto_ms * 1000.0):
			primera = false
			var paso: Array = cola.pop_front()
			var v: Variant = paso[0]  # Variant: un padre ya liberado no se puede asignar a una variable Node
			if not is_instance_valid(v) or not (v as Node).is_inside_tree() or (v as Node).is_queued_for_deletion():
				continue  # su columna se rehizo o se cerró: la pieza ya no va
			var padre: Node = v
			var desde := padre.get_child_count()
			_armar_paso(padre, paso[1])
			if _glosado(ancla):
				for i in range(desde, padre.get_child_count()):
					GlosarioContextual.marcar(padre.get_child(i))
	_soltar(cola)
	if is_instance_valid(ancla):
		ancla.remove_meta(META_GUARDIA)
	_en_curso -= 1


static func _glosado(n: Node) -> bool:
	## ¿Ya se marcaron las siglas del panel? (PantallaDia lo hace al final del cuadro en que lo abre.)
	while n != null:
		if n.has_meta(GlosarioContextual.META_RAIZ):
			return true
		n = n.get_parent()
	return false


class Guardia:
	extends RefCounted
	## Va en un metadato del ancla y nada más la retiene: si el ancla se libera sin entrar al árbol (o a medio armar), la cola se
	## vacía. Sin esto, armador, cola y funciones se retienen entre sí y no se liberan nunca.
	var cola: Array = []

	func _notification(que: int) -> void:
		if que == NOTIFICATION_PREDELETE:
			ArmadoPorPartes._soltar(cola)
