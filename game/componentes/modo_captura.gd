class_name ModoCaptura
extends Node
## Modo de captura para grabar el video del Fondo Audiovisual (lista de cambios, punto 3; guion en docs/VIDEO_CAPTURA.md). Se enciende con el
## argumento `--modo-captura` al abrir el juego o, sin consola, con 7 toques seguidos sobre el número de versión al final de Ajustes. Mientras
## está encendido: no hay consola de trucos ni el botón «Informe de prueba», y en la pantalla del día F8, F9 y F10 juegan 1, 4 y 13 semanas
## con decisiones automáticas (eventos, sala de crisis y cartas) y se detienen antes si llega una elección, una crisis, la Ley de Presupuestos
## o el final. Las semanas avanzadas se guardan como cualquier otra (en la partida abierta). Solo presentación: no cambia datos ni simulación.

const ARGUMENTO := "--modo-captura"
const TECLAS := {KEY_F8: 1, KEY_F9: 4, KEY_F10: 13}
const TOQUES := 7
const VENTANA_S := 3.0

static var activo := false

var main: Node


## Lo llama Main al arrancar: lee el argumento y deja el nodo que escucha las teclas.
static func iniciar(p_main: Node) -> void:
	if (Array(OS.get_cmdline_args()) + Array(OS.get_cmdline_user_args())).has(ARGUMENTO):
		activo = true
	var n := ModoCaptura.new()
	n.name = "ModoCaptura"
	n.main = p_main
	p_main.add_child(n)


## Enciende o apaga el modo (gesto oculto de Ajustes). Devuelve el estado nuevo.
static func alternar() -> bool:
	activo = not activo
	return activo


## Texto del aviso al encender o apagar el modo.
static func aviso() -> String:
	return Idioma.t("Modo captura activado: F8, F9 y F10 avanzan 1, 4 y 13 semanas.") if activo else Idioma.t("Modo captura desactivado.")


## Deja `etiqueta` escuchando el gesto oculto (TOQUES toques en VENTANA_S segundos); `avisar` recibe el texto del aviso.
static func vigilar(etiqueta: Label, avisar: Callable) -> void:
	etiqueta.mouse_filter = Control.MOUSE_FILTER_STOP
	var toques: Array[float] = []
	etiqueta.gui_input.connect(func(ev: InputEvent) -> void:
		var suelta: bool = (ev is InputEventMouseButton and not ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and not ev.pressed)
		if not suelta:
			return
		var ahora := Time.get_ticks_msec() / 1000.0
		toques.append(ahora)
		while not toques.is_empty() and ahora - toques[0] > VENTANA_S:
			toques.pop_front()
		if toques.size() >= TOQUES:
			toques.clear()
			alternar()
			avisar.call(aviso()))


func _unhandled_key_input(ev: InputEvent) -> void:
	if not activo or not (ev is InputEventKey) or not ev.pressed or ev.echo:
		return
	var n: int = TECLAS.get((ev as InputEventKey).keycode, 0)
	if n > 0 and main.get("_pantalla") is PantallaDia and main.get("motor") is MotorTurno:
		get_viewport().set_input_as_handled()
		var hechas := avanzar(main.get("motor") as MotorTurno, n)
		print("Modo captura: %d semanas avanzadas" % hechas)
		main.call("guardar")
		main.call("mostrar_dia")


## Juega hasta `semanas` semanas con decisiones automáticas. Para antes de una elección, del gabinete tras ganarla y del final, y después de
## la semana en que se abre una crisis o el plazo de la Ley de Presupuestos (para grabarlas). Devuelve cuántas semanas cerró.
static func avanzar(motor: MotorTurno, semanas: int) -> int:
	var est := motor.estado
	var sc := int(motor.catalogo_leyes["hemiciclo"]["semanas_campana"])
	var hechas := 0
	while hechas < semanas:
		if not MotorTurno.ETAPAS_JUEGO.has(est.etapa) or est.eleccion_pendiente(sc) or PanelGabinete.transicion_pendiente(motor):
			break
		var antes := _hitos(motor)
		_decidir(motor)
		_jugar_cartas(motor)
		motor.terminar_turno()
		hechas += 1
		var ahora := _hitos(motor)
		if (ahora[0] and not antes[0]) or (ahora[1] and not antes[1]):
			break
	return hechas


static func _hitos(motor: MotorTurno) -> Array[bool]:
	## [crisis abierta, plazo de la Ley de Presupuestos abierto]
	var gob := motor.estado.etapa == "gobierno"
	return [gob and not motor.mod.sala.pendiente().is_empty(), gob and motor.mod.ley_presupuestos.pendiente()]


static func _decidir(motor: MotorTurno) -> void:
	## Eventos con opciones: la primera. Sala de crisis: la primera opción disponible de cada hora.
	var est := motor.estado
	for ev in motor.ultimos_eventos:
		if ev.has("opciones") and not est.decisiones.has(String(ev["id"])):
			motor.eventos.decidir(String(ev["id"]), 0)
	var guardia := 4
	while guardia > 0 and est.etapa == "gobierno" and not motor.mod.sala.pendiente().is_empty():
		guardia -= 1
		var act := motor.mod.sala.pendiente()
		for o in motor.mod.sala.opciones_etapa(String(act["tipo"]), int(act["etapa"]), act["marcas"]):
			if bool(o["disponible"]):
				motor.mod.sala.decidir(int(o["idx"]))
				break


static func _jugar_cartas(motor: MotorTurno) -> void:
	## Juega las cartas que convienen (aprobación, capital y caja) mientras alcancen los movimientos; las que restan se guardan.
	var est := motor.estado
	for _i in range(12):
		var mejor := -1
		var mejor_v := 0.0
		for i in range(est.mano.size()):
			var c: Dictionary = est.mano[i]
			if motor.costo_carta(c) > est.pa_actual or (est.etapa == "gobierno" and motor.es_unica(c) and est.cartas_ejecutadas.has(String(c["id"]))):
				continue
			var caja := motor.legal.presupuesto(c["efectos"], est) if est.etapa == "gobierno" else {}
			if not caja.is_empty() and not motor.cartas._version_viable(c, caja):
				continue
			var v := _valor(c) / maxf(1.0, float(motor.costo_carta(c)))
			if v > mejor_v:
				mejor_v = v
				mejor = i
		if mejor < 0:
			return
		motor.jugar_carta(mejor, "", _region(est) if est.etapa == "campana" else "")


static func _valor(c: Dictionary) -> float:
	var pesos := {"aprobacion": 1.0, "capital": 0.5, "cohesion": 0.4, "fiscal": 0.6, "riesgo_ejecucion": -0.5}
	var v := 0.0
	for ef in c["efectos"]:
		v += float(pesos.get(String(ef["ind"]), 0.0)) * float(ef["delta"])
	return v


static func _region(est: EstadoSimulacion) -> String:
	## En campaña, la región con menos aprobación.
	var mejor := ""
	var menor := 1.0e9
	var ap: Dictionary = est.aprobacion_regional
	for r in ap:
		if float(ap[r]) < menor:
			menor = float(ap[r])
			mejor = String(r)
	return mejor
