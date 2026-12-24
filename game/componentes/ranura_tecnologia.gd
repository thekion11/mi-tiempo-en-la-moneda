class_name RanuraTecnologia
extends Control
## Ranura fija a la izquierda de la mano con las cartas permanentes de tecnología (dueño, 7-dic-2026: «las cartas de investigación son
## especiales y deben estar como agregado al mazo pudiendo ejecutarlas siempre al tenerlas en la mano … con borde celeste» y «si autorizo»).
## No se baraja ni ocupa cupo de la mano: varias se apilan con «×N» y al tocar la pila se despliegan para elegir; tocar una carta la elige
## y tocarla de nuevo la juega (motor.mod.tecnologias.jugar_carta). En recarga se ve apagada con «vuelve en N sem».
## Al completarse una tecnología, su carta vuela desde la tarjeta «Ciencia e innovación» (o desde arriba si no está abierta) y sale un
## titular breve. Solo lee el motor y llama a su API; se repinta sola cuando cambia lo que muestra.

const ANCHO := 64.0
const ALTO_PILA := 96.0
const PERIODO_BRILLO := 3.0  # segundos de un latido completo del borde

var _motor: MotorTurno
var _al_jugar: Callable  # (mensaje) -> repinta la pantalla del día
var _avisar: Callable
var _firma := ""
var _conocidas: Array = []
var _iniciada := false
var _despliegue: Control
var _elegida := ""


static func crear(motor: MotorTurno, al_jugar: Callable, avisar: Callable) -> RanuraTecnologia:
	var r := RanuraTecnologia.new()
	r.name = "RanuraTecnologia"
	r._motor = motor
	r._al_jugar = al_jugar
	r._avisar = avisar
	r.custom_minimum_size = Vector2(ANCHO, 0)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.visible = false
	return r


func _process(_delta: float) -> void:
	if _motor == null:
		return
	var mt := _motor.mod.tecnologias
	var ids: Array = mt.cartas_permanentes()
	var firma := "%s|%d|%d" % [",".join(ids), _motor.estado.pa_actual, _motor.eventos.semana_abs()]
	if firma != _firma:
		_firma = firma
		var nuevas: Array = []
		for id in ids:
			if not _conocidas.has(id):
				nuevas.append(id)
		_conocidas = ids.duplicate()
		_pintar()
		if _iniciada:
			for id in nuevas:
				_llegada(String(id))
		_iniciada = true


func _pintar() -> void:
	for c in get_children():
		if c != _despliegue:
			c.queue_free()
	var ids: Array = _motor.mod.tecnologias.cartas_permanentes()
	visible = not ids.is_empty()
	if ids.is_empty():
		return
	var pila := CartaTecnologia.crear(_motor, String(ids[ids.size() - 1]), ids.size())
	pila.name = "PilaTecnologia"
	pila.size = Vector2(ANCHO - 6, ALTO_PILA)
	pila.position = Vector2(4, 46)
	pila.tocada.connect(func(_id: String) -> void: _desplegar())
	add_child(pila)
	if _despliegue != null:
		_desplegar()


func _desplegar() -> void:
	## Abre (o repinta) la fila con todas las cartas permanentes para elegir una.
	if _despliegue != null:
		_despliegue.queue_free()
	var capa := ColorRect.new()
	capa.name = "DespliegueTecnologia"
	capa.color = Color(Tema.OCEANO, 0.82)
	capa.set_anchors_preset(Control.PRESET_FULL_RECT)
	capa.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed:
			_cerrar())
	var caja := VBoxContainer.new()
	caja.set_anchors_preset(Control.PRESET_CENTER)
	caja.add_theme_constant_override("separation", 8)
	var rotulo := Tema.etiqueta("Tecnologías · toca una y tócala de nuevo para jugarla", 12, Tema.CELESTE, false, 600)
	rotulo.offset_right = 0.0  # la caja se centra al entrar: sin ancho previo (Tema.etiqueta)
	caja.add_child(rotulo)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(minf(Tema.ANCHO - 32, get_viewport_rect().size.x - 32), CartaTecnologia.ALTO + 8)
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	sc.add_child(fila)
	caja.add_child(sc)
	for id in _motor.mod.tecnologias.cartas_permanentes():
		var c := CartaTecnologia.crear(_motor, String(id), 1, String(id) == _elegida)
		c.custom_minimum_size = Vector2(CartaTecnologia.ANCHO, CartaTecnologia.ALTO)
		c.tocada.connect(_tocar)
		fila.add_child(c)
	var cerrar := Tema.boton("Cerrar", Tema.PANEL, Tema.TEXTO, 13, 44)
	cerrar.name = "CerrarTecnologias"
	cerrar.pressed.connect(_cerrar)
	caja.add_child(cerrar)
	capa.add_child(caja)
	get_tree().root.add_child(capa)
	caja.position = (capa.size - caja.get_combined_minimum_size()) / 2.0
	capa.resized.connect(func() -> void: caja.position = (capa.size - caja.get_combined_minimum_size()) / 2.0)
	_despliegue = capa
	tree_exiting.connect(_cerrar, CONNECT_ONE_SHOT)


func _cerrar() -> void:
	if _despliegue != null and is_instance_valid(_despliegue):
		_despliegue.queue_free()
	_despliegue = null
	_elegida = ""


func _tocar(id: String) -> void:
	## Primer toque elige; el segundo juega (como la mano).
	if id != _elegida:
		_elegida = id
		_desplegar()
		return
	var r := _motor.mod.tecnologias.jugar_carta(id)
	if not bool(r.get("ok", false)):
		_avisar.call(Razones.texto(r))
		return
	Feedback.sonar("decision")
	_cerrar()
	_al_jugar.call(tr("Aplicaste %s.") % String(_motor.mod.tecnologias.definicion(id)["nombre"]))


func _llegada(id: String) -> void:
	## Titular breve y vuelo de la carta desde «Ciencia e innovación» hasta la ranura.
	_avisar.call(_motor.mod.tecnologias.titular_nueva(id))
	if not Movimiento.activo() or not is_inside_tree():
		return
	var desde := Vector2(get_viewport_rect().size.x / 2.0 - CartaTecnologia.ANCHO / 2.0, 80.0)
	var ciencia := get_tree().root.find_child("SeccionCiencia", true, false) as Control
	if ciencia != null and ciencia.is_visible_in_tree():
		desde = ciencia.get_global_rect().position
	var c := CartaTecnologia.crear(_motor, id, 1)
	c.size = Vector2(CartaTecnologia.ANCHO, CartaTecnologia.ALTO)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.top_level = true
	c.global_position = desde
	add_child(c)
	var hasta := get_global_rect().position + Vector2(4, 46)
	var tw := c.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(c, "global_position", hasta, Movimiento.ENFASIS)
	tw.parallel().tween_property(c, "scale", Vector2(ANCHO / CartaTecnologia.ANCHO, ALTO_PILA / CartaTecnologia.ALTO), Movimiento.ENFASIS)
	tw.tween_callback(c.queue_free)
