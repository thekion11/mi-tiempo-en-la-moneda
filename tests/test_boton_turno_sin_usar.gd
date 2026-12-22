extends SceneTree
## El botón central de la barra de Nación dice «Avanzar · N sin usar» con los movimientos reales del motor,
## y no se desincroniza tras jugar una carta ni al quedarse sin movimientos.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _cuadros(n: int) -> void:
	for i in range(n):
		await process_frame


func _etiqueta(dia: PantallaDia) -> String:
	for b in dia._nav.find_children("*", "Button", true, false):
		if not (b as Button).flat:
			var t: Array[String] = []  # «Avanzar» y, en su segunda línea, «N sin usar»
			for l in b.find_children("*", "Label", true, false):
				if (l as Label).visible and (l as Label).text != "":
					t.append((l as Label).text)
			return " · ".join(t)
	return ""


func _esperado(motor: MotorTurno) -> String:
	var n: int = motor.estado.pa_actual
	return "Terminar · %d sin usar" % n if n > 0 else "Siguiente"


func _correr() -> void:
	Movimiento.forzado = 0
	Tutorial.ruta = "user://preferencias_boton_turno.json"
	Tutorial.marcar_visto()
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await _cuadros(2)
	var d: Dictionary = main.datos
	var resp: Array[Dictionary] = []
	for p in d["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var motor := Partida.crear(d, 7, GeneradorPartido.construir_partido("Boton", "BOT", "metropolitana", resp, d["ideologia"]))
	main.motor = motor
	main.mostrar_dia()
	await _cuadros(2)
	var dia: PantallaDia = main._pantalla
	dia._abrir_panel("nacion")
	await _cuadros(2)
	_check(motor.estado.pa_actual > 0, "hay movimientos al empezar")
	_check(int(motor.movimientos.ahorro_movimientos()["disponibles"]) == motor.estado.pa_actual, "el motor informa los movimientos disponibles")
	_check(_etiqueta(dia) == _esperado(motor), "al abrir: «%s» vs «%s»" % [_etiqueta(dia), _esperado(motor)])
	var antes: int = motor.estado.pa_actual
	dia._jugar()
	await _cuadros(2)
	_check(_etiqueta(dia) == _esperado(motor), "tras jugar: «%s» vs «%s»" % [_etiqueta(dia), _esperado(motor)])
	_check(motor.estado.pa_actual <= antes, "jugar no sube los movimientos")
	motor.estado.pa_actual = 0
	dia._refrescar()
	await _cuadros(1)
	_check(_etiqueta(dia) == "Siguiente", "sin movimientos dice solo «Siguiente» (dice «%s»)" % _etiqueta(dia))
	motor.estado.pa_actual = 3
	dia._refrescar()
	await _cuadros(1)
	_check(_etiqueta(dia) == "Terminar · 3 sin usar", "con 3 dice «Terminar · 3 sin usar» (dice «%s»)" % _etiqueta(dia))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.ruta))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(main.RUTA_GUARDADO))
	if _fallos == 0:
		print("BOTON TURNO OK")
	quit(1 if _fallos > 0 else 0)
