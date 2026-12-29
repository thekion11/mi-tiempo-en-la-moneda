extends SceneTree
## La semana no se dibuja bajo la inauguración (arreglo 3 del plan de rendimiento, docs/DECISIONES.md): mientras la ceremonia o la
## cinemática de obra se ven enteras, la pantalla del día y el fondo de Main quedan apagados en el servidor de dibujo (TapaOpaca);
## durante los fundidos de entrada y de salida se siguen dibujando; al saltar la cinemática la ceremonia sigue tapando; al terminar
## todo vuelve a dibujarse y la interfaz queda igual (visible, procesos, foco). Lo que flota encima (z_index) no se apaga.

var _fallos := 0
var _t: GDScript


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _oculto(n: Node) -> bool:
	return _t != null and bool(_t.call("oculto", n))


func _foto(raiz: Node) -> Array:
	## Lo que la interfaz sabe de sí misma: visible y procesando de cada nodo de la semana.
	var r: Array = []
	for n in raiz.find_children("*", "", true, false):
		r.append([str(n.get_path()), (n as CanvasItem).visible if n is CanvasItem else null, n.is_processing()])
	return r


func _esperar(cond: Callable, maximo: int = 600) -> bool:
	for i in range(maximo):
		if cond.call():
			return true
		await process_frame
	return bool(cond.call())


func _cinematica(capa: Node) -> CinematicaObra:
	for h in capa.get_children():
		if h is CinematicaObra:
			return h
	return null


func _correr() -> void:
	_t = load("res://game/componentes/tapa_opaca.gd") if ResourceLoader.exists("res://game/componentes/tapa_opaca.gd") else null
	_check(_t != null, "existe TapaOpaca")
	Movimiento.forzado = 1
	Tutorial.ruta = "user://preferencias_tapa_opaca.json"
	Tutorial.marcar_visto()
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var resp: Array[Dictionary] = []
	for p in main.datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	main.motor = Partida.crear(main.datos, 11, GeneradorPartido.construir_partido("T", "T", "metropolitana", resp, main.datos["ideologia"]))
	main.mostrar_dia()
	await create_timer(2.0).timeout  # que la mano termine de repartirse y las cartas de voltearse
	var dia: PantallaDia = main._pantalla
	var fondo_main: CanvasItem = main.get_child(0) as CanvasItem
	dia._btn_jugar.grab_focus()
	var antes := _foto(dia._raiz)
	var obra := {"nombre": "Línea de Metro Centro-Norte", "propuesta": "prop_metro_norte", "variante": "B", "linea": "", "dias_totales": 1400,
		"dias_avanzados": 1400, "retrasos": 0, "carta_id": "", "region": "metropolitana", "efectos_final": []}

	# --- 1. Ceremonia: mientras entra con fundido la semana se dibuja; entera, no ---
	var fin := [false]
	var ina := Inauguracion.crear(main.motor, obra, 0, 1, [] as Array[String], func() -> void: fin[0] = true, true)
	dia._capa.add_child(ina)
	await process_frame
	_check(ina.modulate.a < 1.0 and not _oculto(dia._raiz), "durante el fundido de entrada la semana se sigue dibujando")
	_check(await _esperar(func() -> bool: return ina.modulate.a >= 1.0), "la ceremonia termina de entrar")
	await process_frame
	_check(_oculto(dia._raiz) and _oculto(fondo_main), "con la ceremonia entera la semana y el fondo de Main no se dibujan")
	_check(dia._raiz.visible and dia._raiz.is_visible_in_tree(), "apagarla no cambia `visible`")
	_check(_foto(dia._raiz) == antes, "nada de la semana cambia de visible ni de procesos")
	_check(dia.get_viewport().gui_get_focus_owner() == dia._btn_jugar, "el foco del teclado no se pierde")
	_check(not _oculto(ina), "la ceremonia misma se dibuja")

	# --- 2. Cinemática encima: apaga también la ceremonia; al saltarla, la ceremonia vuelve antes de que se vea el fondo ---
	ina.cortar()
	_check(await _esperar(func() -> bool: return _cinematica(dia._capa) != null), "tras la cinta parte la cinemática")
	var cine := _cinematica(dia._capa)
	await process_frame
	_check(cine.modulate.a < 1.0 and not _oculto(ina), "mientras la cinemática entra, la ceremonia se dibuja")
	_check(await _esperar(func() -> bool: return cine.modulate.a >= 1.0), "la cinemática termina de entrar")
	await process_frame
	_check(_oculto(ina) and _oculto(dia._raiz), "con la cinemática entera, la ceremonia y la semana no se dibujan")
	cine.salir()  # un toque la salta
	await process_frame
	await process_frame
	_check(cine.modulate.a < 1.0 and not _oculto(ina), "al saltarla, la ceremonia vuelve a dibujarse en el primer cuadro del fundido")
	_check(_oculto(dia._raiz), "la semana sigue apagada: la ceremonia aún la tapa")
	_check(await _esperar(func() -> bool: return fin[0]), "al terminar la cinemática sigue la semana")
	await process_frame
	_check(not _oculto(dia._raiz) and not _oculto(fondo_main), "al cerrarse todo, la semana y el fondo vuelven a dibujarse")
	_check(_foto(dia._raiz) == antes, "la semana vuelve igual que antes")
	_check(dia.get_viewport().gui_get_focus_owner() == dia._btn_jugar, "el foco vuelve donde estaba")

	# --- 3. Sin animaciones la ceremonia entra entera: tapa desde el primer cuadro ---
	Movimiento.forzado = 0
	var ina2 := Inauguracion.crear(main.motor, obra)
	dia._capa.add_child(ina2)
	await process_frame
	await process_frame
	_check(ina2.modulate.a >= 1.0 and _oculto(dia._raiz), "sin animaciones la semana se apaga de inmediato")
	ina2.seguir()
	await process_frame
	_check(not _oculto(dia._raiz), "al seguir vuelve la semana")

	# --- 4. Lo que flota encima (z_index positivo) no se apaga: se apagan solo sus vecinos ---
	var flota := Control.new()
	flota.z_index = 5
	dia._mano.add_child(flota)
	var ina3 := Inauguracion.crear(main.motor, obra)
	dia._capa.add_child(ina3)
	await process_frame
	await process_frame
	_check(not _oculto(dia._raiz) and not _oculto(dia._mano) and not _oculto(flota), "lo que lleva algo flotando sigue dibujándose")
	_check(_oculto(dia._mapa.get_parent()) or _oculto(dia._mapa), "lo demás de la semana se apaga")
	ina3.seguir()
	await process_frame
	_check(not _oculto(dia._mapa) and not _oculto(dia._mapa.get_parent()), "todo vuelve")
	flota.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.ruta))
	if _fallos == 0:
		print("TAPA OPACA OK")
	quit(1 if _fallos > 0 else 0)
