class_name FlujoEscenarios
extends RefCounted
## Escenario elegido para la próxima partida nueva (§FD, Fase 2). main.gd lo consulta en tres puntos: los datos que ven
## la afiliación y el partido (los partidos del escenario), y el partido con que se crea la partida (lleva el escenario,
## así el guardado y el replay lo reconstruyen). Volver al menú lo borra: una partida normal nunca hereda un escenario.

static var elegido: Variant = null  # Dictionary del escenario o null (partida normal)
static var _datos_base: Dictionary = {}
static var _datos_esc: Dictionary = {}


static func elegir(esc: Variant) -> void:
	elegido = esc if Escenario.hay(esc) else null
	_datos_base = {}
	_datos_esc = {}


static func datos(d: Dictionary) -> Dictionary:
	## Los datos del juego con el escenario aplicado (o los mismos datos sin escenario). Se calcula una vez por elección.
	if not Escenario.hay(elegido):
		return d
	if _datos_base.is_empty() or not is_same(_datos_base, d):
		_datos_base = d
		_datos_esc = Escenario.aplicar(d, elegido)
	return _datos_esc


static func al_iniciar(partido: Dictionary) -> Dictionary:
	## El partido con el escenario elegido; sin elección deja el partido como viene (la partida rápida repite el suyo).
	if not Escenario.hay(elegido):
		return partido
	var p := partido.duplicate(true)
	p["escenario"] = (elegido as Dictionary).duplicate(true)
	return p


static func abrir(main: Node) -> void:
	## Lista de escenarios; «Jugar» fija el escenario y sigue con la afiliación de siempre.
	var p := PantallaEscenarios.new()
	p.datos = main.datos
	p.jugar.connect(func(esc: Dictionary) -> void:
		elegir(esc)
		main.mostrar_afiliacion())
	p.editar.connect(func(esc: Dictionary, origen: String) -> void: abrir_editor(main, esc, origen))
	p.volver.connect(func() -> void: main.mostrar_menu())
	main._cambiar(p)


static func abrir_editor(main: Node, esc: Dictionary, origen: String) -> void:
	var ed := PantallaEditorEscenario.new()
	ed.datos = main.datos
	ed.escenario = esc
	ed.origen = origen
	ed.salir.connect(func() -> void: abrir(main))
	ed.jugar.connect(func(e: Dictionary) -> void:
		elegir(e)
		main.mostrar_afiliacion())
	main._cambiar(ed)
