extends SceneTree
## Menú de pausa de escritorio (E5): con el día a la vista y nada encima, Esc (Main.atras) abre la pausa solo en Windows; Esc de nuevo y «Continuar» la cierran,
## «Opciones» abre Ajustes encima y «Guardar y volver al menú» deja el menú. Con un panel abierto Esc sigue volviendo al mapa y en Android sigue pidiendo un segundo Atrás.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _cuadros(n: int) -> void:
	for i in range(n):
		await process_frame


func _init() -> void:
	_correr.call_deferred()


func _pausas(dia: PantallaDia) -> Array:
	return dia._capa.get_children().filter(func(h: Node) -> bool: return h.has_meta("pausa") and not h.is_queued_for_deletion())


func _correr() -> void:
	Tutorial.ruta = "user://preferencias_pausa.json"
	Disposicion.escritorio = true
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await _cuadros(2)
	var d: Dictionary = main.datos
	var resp: Array[Dictionary] = []
	for p in d["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Movimiento Cívico Austral", "MCA", "metropolitana", resp, d["ideologia"])
	main.motor = Partida.crear(d, 20260415, partido)
	main.mostrar_dia()
	await _cuadros(4)
	var dia: PantallaDia = main._pantalla
	for h in dia._capa.get_children():  # el tutorial del primer día no cuenta
		if h != dia._toast:
			h.queue_free()
	await _cuadros(2)
	# Con un panel abierto, Esc vuelve al mapa (no abre la pausa)
	dia._abrir_panel("congreso")
	main.atras()
	await _cuadros(2)
	_check(dia._panel_actual == "mapa" and _pausas(dia).is_empty(), "con un panel abierto Esc vuelve al mapa y no abre la pausa")
	# Esc con el día a la vista: abre la pausa
	main.atras()
	await _cuadros(3)
	_check(_pausas(dia).size() == 1, "Esc con el día a la vista abre la pausa en Windows")
	var textos: Array = _pausas(dia)[0].find_children("*", "Button", true, false).map(func(b: Button) -> String: return b.text)
	_check(textos == ["Continuar", "Opciones", "Tus habilidades", "Avisos de la semana", "Glosario", "Enciclopedia", "Tu personaje", "Guardar y volver al menú", "Guardar y salir del juego"], "la pausa ofrece las nueve opciones (V3-20 y V3-22: «Tu personaje»; §EU: «Avisos de la semana»; §FB #80: «Glosario»; 22-dic-2026: «Enciclopedia» en la misma fila) (%s)" % [textos])
	var botones: Array = _pausas(dia)[0].find_children("*", "Button", true, false)
	_check(botones.all(func(b: Button) -> bool: return b.get_global_rect().size.y >= 44.0), "los botones de la pausa mantienen la zona táctil de 44 px")
	_check(_pausas(dia)[0].get_child(1).get_global_rect().size.x > 300.0, "la pausa es un cuadro centrado")
	# Esc de nuevo la cierra
	main.atras()
	await _cuadros(3)
	_check(_pausas(dia).is_empty(), "Esc de nuevo cierra la pausa")
	# Continuar la cierra
	main.atras()
	await _cuadros(3)
	var seguir: Button = _pausas(dia)[0].find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Continuar")[0]
	seguir.pressed.emit()
	await _cuadros(3)
	_check(_pausas(dia).is_empty(), "«Continuar» cierra la pausa")
	# Opciones abre Ajustes encima y Esc cierra solo Ajustes
	main.atras()
	await _cuadros(3)
	var opciones: Button = _pausas(dia)[0].find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Opciones")[0]
	opciones.pressed.emit()
	await _cuadros(3)
	_check(not _pausas(dia)[0].find_children("*", "PantallaAjustes", true, false).is_empty() or _pausas(dia)[0].get_children().any(func(h: Node) -> bool: return h is PantallaAjustes), "«Opciones» abre Ajustes encima de la pausa")
	main.atras()
	await _cuadros(3)
	_check(_pausas(dia).size() == 1 and not _pausas(dia)[0].get_children().any(func(h: Node) -> bool: return h is PantallaAjustes and not h.is_queued_for_deletion()), "Esc cierra Ajustes y deja la pausa")
	# Guardar y volver al menú
	var menu: Button = _pausas(dia)[0].find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Guardar y volver al menú")[0]
	menu.pressed.emit()
	await _cuadros(4)
	_check(main._pantalla is PantallaMenu and FileAccess.file_exists(main.RUTA_GUARDADO), "«Guardar y volver al menú» guarda y muestra el menú")
	# Android: sin pausa; el primer Atrás avisa y el segundo vuelve al menú
	Disposicion.escritorio = false
	main.motor = Partida.crear(d, 20260415, partido)  # el menú soltó la partida anterior: se arma otra, como al continuar
	main.mostrar_dia()
	await _cuadros(4)
	dia = main._pantalla
	for h in dia._capa.get_children():
		if h != dia._toast:
			h.queue_free()
	await _cuadros(2)
	main.atras()
	await _cuadros(2)
	_check(_pausas(dia).is_empty() and main._pantalla == dia, "en Android el primer Atrás no abre pausa ni cambia de pantalla")
	main.atras()
	await _cuadros(3)
	_check(main._pantalla is PantallaMenu, "en Android el segundo Atrás vuelve al menú")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.ruta))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(main.RUTA_GUARDADO))
	if _fallos == 0:
		print("PAUSA DE ESCRITORIO OK")
	quit(1 if _fallos > 0 else 0)
