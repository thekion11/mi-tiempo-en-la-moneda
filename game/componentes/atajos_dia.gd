class_name AtajosDia
extends RefCounted
## Atajos de teclado de la pantalla del día (Windows): 1 a 5 eligen carta, las flechas izquierda y derecha la cambian, Enter la juega,
## D la delega y Espacio termina la semana. La decisión de qué hace cada tecla es una función pura (se prueba sin ventana).
## Pedido por la auditoría del 1-dic-2026: antes el escritorio exigía ratón para todo.

const ELEGIR := "elegir"
const MOVER := "mover"
const JUGAR := "jugar"
const DELEGAR := "delegar"
const AVANZAR := "avanzar"

const AYUDA := "Teclado: 1 a 5 eligen carta · Enter la juega · D delega · Espacio termina la semana · F1 a F6 cambian de pestaña"


## Acción de un evento de teclado: {"tipo", "valor"} (valor = índice de carta o paso) o {} si no es un atajo. `cartas` es el tamaño de la mano.
static func accion(ev: InputEvent, cartas: int) -> Dictionary:
	var k := ev as InputEventKey
	if k == null or not k.pressed or k.echo or k.ctrl_pressed or k.alt_pressed or k.meta_pressed:
		return {}
	if k.keycode >= KEY_1 and k.keycode <= KEY_5:
		var i: int = k.keycode - KEY_1
		return {"tipo": ELEGIR, "valor": i} if i < cartas else {}
	match k.keycode:
		KEY_LEFT:
			return {"tipo": MOVER, "valor": -1}
		KEY_RIGHT:
			return {"tipo": MOVER, "valor": 1}
		KEY_ENTER, KEY_KP_ENTER:
			return {"tipo": JUGAR, "valor": 0}
		KEY_D:
			return {"tipo": DELEGAR, "valor": 0}
		KEY_SPACE:
			return {"tipo": AVANZAR, "valor": 0}
	return {}


## Ejecuta el atajo en la pantalla del día, solo si el día está a la vista y sin nada abierto encima (evento, votación, tutorial, panel).
static func ejecutar(dia: PantallaDia, ev: InputEvent) -> void:
	if not Disposicion.escritorio or dia.motor == null:
		return
	if TransicionVista.abiertos(dia._capa, dia._toast):
		return
	if AtajosPestanas.ejecutar(dia, ev) or dia._panel_actual != "mapa":  # #28: F1-F6 o Ctrl+1-6 cambian de pestaña desde cualquiera
		return
	var a := accion(ev, dia.motor.estado.mano.size())
	if a.is_empty():
		return
	dia.get_viewport().set_input_as_handled()
	match String(a["tipo"]):
		ELEGIR:
			dia._mano_tocada = true
			dia._sel = int(a["valor"])
			dia._pintar_mano()
			dia._actualizar_botones()
		MOVER:
			dia._mano_tocada = true
			dia._sel = clampi(dia._sel + int(a["valor"]), 0, maxi(0, dia.motor.estado.mano.size() - 1))
			dia._pintar_mano()
			dia._actualizar_botones()
		JUGAR:
			dia._jugar()
		DELEGAR:
			if not dia._btn_deleg.disabled:
				dia._delegar()
		AVANZAR:
			dia._avanzar()
