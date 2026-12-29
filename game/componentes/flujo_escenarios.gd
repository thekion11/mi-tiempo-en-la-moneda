class_name FlujoEscenarios
extends RefCounted
## Escenario elegido para la próxima partida nueva (§FD, Fase 2). main.gd lo consulta en tres puntos: los datos que ven
## la afiliación y el partido (los partidos del escenario), y el partido con que se crea la partida (lleva el escenario,
## así el guardado y el replay lo reconstruyen). Volver al menú lo borra: una partida normal nunca hereda un escenario.

static var directo := false  # «Decidir ya» (DilemaEntrada): la próxima elección entra sin pasar por afiliación ni partido
static var elegido: Variant = null  # Dictionary del escenario o null (partida normal)
static var _datos_base: Dictionary = {}
static var _datos_esc: Dictionary = {}


static func elegir(esc: Variant, d: Dictionary = {}) -> void:
	## Con `d` (los datos del juego) solo se acepta un escenario sin nada por corregir: un borrador nunca llega a la partida.
	elegido = esc if Escenario.hay(esc) and (d.is_empty() or Escenario.errores(esc, d).is_empty()) else null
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


static func desde_partido(partido: Dictionary, d: Dictionary) -> void:
	## «Volver a jugar» desde el final de una partida con escenario (también continuada): se repite el mismo escenario.
	elegir(partido.get("escenario"), d)


static func reintentar(main: Node) -> void:
	## «Intentar de nuevo» tras perder, con el mismo escenario: al partido de siempre o, con «Jugar como» (EscenarioModos.jugador), a la
	## afiliación, que solo ofrece entrar al partido del gobernante (un partido propio no calzaría con el nombre que muestra la partida).
	if EscenarioModos.jugador(elegido).is_empty():
		main.mostrar_partido()
	else:
		main.mostrar_afiliacion()


static func jugar(main: Node, esc: Dictionary) -> void:
	## Fija el escenario elegido y sigue con la afiliación de siempre (o, con «Decidir ya», directo a la primera decisión). Lo usan la
	## lista de escenarios y «Jugar el gobierno siguiente» de la pantalla final de una época.
	elegir(esc, main.datos)
	var ya := directo and Escenario.hay(elegido)
	directo = false
	if ya:
		main._iniciar_campana(InicioRapido.partido_defecto(datos(main.datos)), true)
		if bool(main.motor.gabinete.elegir(main.motor.estado.gabinete)["ok"]):  # el gabinete que ya viene armado: directo a la decisión
			main.guardar()
			main.mostrar_dia()
	else:
		main.mostrar_afiliacion()


static func abrir(main: Node) -> void:
	## Lista de escenarios; «Jugar» fija el escenario y sigue con la afiliación de siempre.
	var p := PantallaEscenarios.new()
	p.datos = main.datos
	p.jugar.connect(func(esc: Dictionary) -> void: jugar(main, esc))
	p.editar.connect(func(esc: Dictionary, origen: String) -> void: abrir_editor(main, esc, origen))
	p.volver.connect(func() -> void: main.mostrar_afiliacion())  # se abre desde la afiliación y vuelve a ella con lo elegido
	main._cambiar(p)


static func abrir_editor(main: Node, esc: Dictionary, origen: String) -> void:
	var ed := PantallaEditorEscenario.new()
	ed.datos = main.datos
	ed.escenario = esc
	ed.origen = origen
	ed.salir.connect(func() -> void: abrir(main))
	ed.jugar.connect(func(e: Dictionary) -> void:
		elegir(e, main.datos)
		main.mostrar_afiliacion())
	main._cambiar(ed)
