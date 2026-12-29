class_name PulsacionLarga
extends Node
## Mejora #24 de docs/MEJORAS_PRUEBA_03DIC.md: mantener el dedo sobre una carta abre su ficha ampliada (FichaAmpliada) en todos
## los lugares que muestran cartas, no solo en la mano: buscador de cartas, agenda legislativa, «Mis leyes», baúl de
## facultades, delegación y canje de promesas. Mismo gesto que ManoUI: 450 ms quieto (menos de 14 px) abre la ficha; soltar la
## cierra. En Windows, el clic derecho mantenido la abre al instante. Soltar tras abrirla no cuenta como toque: un botón no se
## pulsa ni se cambia nada. Solo lectura.
##
## Uso: PulsacionLarga.enganchar(control, carta, motor). Va como hijo del control y escucha su gui_input (los Label se
## vuelven MOUSE_FILTER_PASS para recibir el toque sin quitárselo a la lista que se desplaza).

const MS := 450  # el mismo umbral que la mano (ManoUI.PULSACION_LARGA_MS)
const TOLERANCIA := 14.0  # px que el dedo se puede mover sin que deje de ser una pulsación quieta

var carta: Dictionary = {}
var costo: int = 0
var leyes: Dictionary = {}
var aviso: String = ""
var version: String = ""  # la reforma de reelección recuerda qué versión elegiste
var _dueno: Control
var _toque: int = 0
var _inicio := Vector2.ZERO
var _apretado := false
var _ficha: FichaAmpliada
var _deshabilitado := false  # el botón se deshabilitó mientras la ficha está abierta (para que soltar no lo pulse)


static func enganchar(c: Control, p_carta: Dictionary, motor: MotorTurno, p_costo: int = -2, p_aviso: String = "") -> PulsacionLarga:
	## p_costo: -2 = el costo de la carta según el motor; -1 = sin costo en movimientos (p. ej. una facultad presidencial).
	var p := PulsacionLarga.new()
	p.name = "PulsacionLarga"
	p.carta = p_carta
	p.leyes = motor.catalogo_leyes if motor != null and p_carta.has("efectos") and p_carta.has("requisitos") else {}
	p.costo = (motor.costo_carta(p_carta, "") if motor != null and p_carta.has("requisitos") else -1) if p_costo == -2 else p_costo
	p.version = ReeleccionTextos.linea_version(motor, String(p_carta.get("id", ""))) if motor != null else ""
	p.aviso = p_aviso if p_aviso != "" or motor == null else RegistroLeyes.aviso_espera(motor, String(p_carta.get("id", "")))
	p._dueno = c
	if c is Label:
		c.mouse_filter = Control.MOUSE_FILTER_PASS
	c.gui_input.connect(p._al_input)
	c.add_child(p)
	c.set_meta("pulsacion_larga", true)
	return p


func _al_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion:
		if _apretado and (ev as InputEventMouseMotion).global_position.distance_to(_inicio) > TOLERANCIA:
			_apretado = false  # se está desplazando la lista, no mirando la carta
			_toque += 1
		return
	if not (ev is InputEventMouseButton):
		return
	var mb := ev as InputEventMouseButton
	if Disposicion.escritorio and mb.button_index == MOUSE_BUTTON_RIGHT:  # Windows: clic derecho mantenido = ficha al instante
		if mb.pressed:
			abrir()
		else:
			cerrar()
		_dueno.accept_event()
		return
	if mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if mb.pressed:
		_toque += 1
		_apretado = true
		_inicio = mb.global_position
		var n := _toque
		get_tree().create_timer(MS / 1000.0).timeout.connect(func() -> void:
			if n == _toque and _apretado and is_inside_tree() and _dueno.is_visible_in_tree():
				abrir())
	else:
		_apretado = false
		_toque += 1
		if _ficha != null:
			cerrar()
			_dueno.accept_event()  # soltar tras mirar la ficha no pulsa el botón ni elige nada


func abrir() -> bool:
	## Abre la ficha ampliada encima de todo. Devuelve si la abrió.
	if _ficha != null or carta.is_empty() or not is_inside_tree():
		return false
	_ficha = FichaAmpliada.crear(carta, costo, leyes, aviso)
	_ficha.version = version
	get_tree().root.add_child(_ficha)
	if _dueno is BaseButton and not (_dueno as BaseButton).disabled:  # deshabilitado, el botón olvida que lo están apretando
		(_dueno as BaseButton).disabled = true
		_deshabilitado = true
	Feedback.vibrar(15)
	return true


func cerrar() -> void:
	if _ficha != null and is_instance_valid(_ficha):
		_ficha.queue_free()
	_ficha = null
	if _deshabilitado and is_instance_valid(_dueno):
		(_dueno as BaseButton).set_deferred("disabled", false)  # después de este evento: soltar no lo pulsa
	_deshabilitado = false


func abierta() -> bool:
	return _ficha != null and is_instance_valid(_ficha)


func _notification(what: int) -> void:
	## La app pierde el foco o el control se va con la ficha abierta: se cierra (como en la mano).
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_EXIT_TREE]:
		_toque += 1
		_apretado = false
		cerrar()
