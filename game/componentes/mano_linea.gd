class_name ManoLinea
extends Control
## Abanico de cartas para construir una línea (CartaLinea), con el reparto y el levantar de la mano del juego (ManoAnimada). Un toque elige;
## otro sobre la elegida, o deslizarla hacia arriba, la juega. Quien la crea decide qué hace cada carta.

signal elegida(id: String)
signal jugada(id: String)

const SEPARA := 8.0  # entre filas
const DESLIZA := 60.0  # px hacia arriba para jugar la elegida

var escala := 1.0
var filas := 1  # con dos, las cartas van en mesa: enteras, para comparar
var _cartas: Array = []
var _sel := ""
var _toque := Vector2.INF


func _ready() -> void:
	resized.connect(func() -> void: _acomodar(false))


func alto() -> float:
	## Alto que pide la zona de la mano, con la elegida levantada.
	return ManoUI.ALTO * escala * (filas + (0.06 if filas > 1 else 0.12)) + 14.0 + SEPARA * (filas - 1)


func donde(id: String) -> Vector2:
	## Dónde está esa carta en la pantalla: de ahí sale volando al elegirla.
	for h in get_children():
		if h is CartaUI and not h.is_queued_for_deletion() and String((h as CartaUI).carta.get("id", "")) == id:
			return (h as CartaUI).global_position
	return Vector2.INF


func pintar(cartas: Array, sel: String = "") -> void:
	## Muestra estas cartas; las que ya estaban se deslizan a su lugar nuevo y las nuevas se reparten.
	if hash(cartas) == hash(_cartas) and sel == _sel:
		return
	_cartas = cartas
	_sel = sel
	_acomodar(true)


func seleccion() -> String:
	return _sel


func _acomodar(anima: bool) -> void:
	if size.x < 1.0 or _cartas.is_empty() and get_child_count() == 0:
		return
	var foto := ManoAnimada.foto(self)
	for h in get_children():
		h.queue_free()
	var n := _cartas.size()
	var aw := ManoUI.ANCHO * escala
	CartaUI.escala_mano = escala
	var por := ceili(float(n) / filas)
	var orden: Array = range(n)
	for i in range(n):
		if String(_cartas[i]["id"]) == _sel:
			orden.erase(i)
			orden.append(i)
	var k := 0
	var abierto := 1.0 if n <= 5 else 4.0 / float(n - 1) * 0.6  # un abanico de muchas cartas se abre menos: las de las puntas quedaban cortadas
	for i in orden:
		var id := String(_cartas[i]["id"])
		var c := CartaLinea.crear(_cartas[i])
		c.name = "Carta_" + id.validate_node_name()
		c.elegida = id == _sel
		c.size = Vector2(ManoUI.ANCHO, ManoUI.ALTO)
		c.pivot_offset = Vector2(ManoUI.ANCHO * 0.5, ManoUI.ALTO)
		var fila: int = int(i) / por
		var en_fila: int = mini(por, n - fila * por)
		var paso := 0.0 if en_fila < 2 else minf(aw + 10.0, (size.x - 26.0 - aw) / float(en_fila - 1))
		var abre := float(i % por) - (en_fila - 1) * 0.5
		var destino := Vector2((size.x - ManoUI.ANCHO) * 0.5 + paso * abre, alto() - ManoUI.ALTO - 6.0 - (ManoUI.ALTO * escala + SEPARA) * (filas - 1 - fila) + (absf(abre) * absf(abre) * 1.6 * abierto if filas == 1 else 0.0))
		var rot := 0.0 if c.elegida or filas > 1 else abre * abierto * (3.2 if n > 2 else 1.6)
		c.tocada.connect(func(_c: CartaUI) -> void: _tocar(id))
		add_child(c)
		ManoAnimada.colocar(c, destino - Vector2(0, 8 if c.elegida else 0), rot, Vector2.ONE * escala * ((1.05 if filas > 1 else 1.1) if c.elegida else 1.0))
		if not anima or not Movimiento.activo():
			continue
		if foto.has(id):
			ManoAnimada.acomodar(c, foto[id])
		else:
			ManoAnimada.repartir(c, k, Vector2(size.x + 24.0, alto() * 0.4), false)
			k += 1


func _tocar(id: String) -> void:
	if id == _sel:
		jugada.emit(id)
	else:
		elegir(id)


func elegir(id: String) -> void:
	## Levanta una carta y avisa.
	_sel = id
	_acomodar(true)
	Feedback.vibrar(10)
	elegida.emit(id)


func _input(ev: InputEvent) -> void:
	## Deslizar hacia arriba la carta elegida la juega, como en la mano del juego.
	if not (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT) or not is_visible_in_tree():
		return
	if ev.pressed:
		var sobre := get_viewport().gui_get_hovered_control()
		_toque = ev.position if sobre is CartaUI and is_ancestor_of(sobre) and String((sobre as CartaUI).carta.get("id", "")) == _sel else Vector2.INF
	elif _toque != Vector2.INF:
		var d: Vector2 = ev.position - _toque
		_toque = Vector2.INF
		if _sel != "" and not ev.canceled and d.y < -DESLIZA and absf(d.x) < absf(d.y):
			jugada.emit(_sel)
