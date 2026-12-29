extends SceneTree
## La semana no se dibuja bajo la inauguración (arreglo 3 del plan de rendimiento, docs/DECISIONES.md): mientras la ceremonia o la
## cinemática de obra se ven enteras, la pantalla del día y el fondo de Main quedan apagados en el servidor de dibujo (TapaOpaca);
## durante los fundidos de entrada y de salida se siguen dibujando; al saltar la cinemática la ceremonia sigue tapando; al terminar
## todo vuelve a dibujarse y la interfaz queda igual (visible, procesos, foco). Lo que flota encima (z_index) no se apaga. Lo que
## se pone detrás después de empezar a tapar sigue dibujándose aunque la vista deje de verse entera un cuadro y vuelva, y lo que
## se trae al frente con move_child se ve (el traspaso del recorrido de #310); dos vistas cerradas en orden inverso, sacar la
## vista del árbol y salir al menú con la ceremonia entera no dejan nada apagado.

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


func _vista(padre: Control) -> Control:
	## Una vista de prueba opaca a pantalla completa, como la ceremonia sin fundido.
	var v := ColorRect.new()
	v.color = Color.BLACK
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	padre.add_child(v)
	_t.call("cubrir", v)
	await process_frame
	await process_frame
	return v


func _apagados() -> int:
	return (_t.get("_cuenta") as Dictionary).size()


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
	# Sin ventana no hay dibujo ni forma de leer en el servidor lo que dejó canvas_item_set_visible: desde aquí se comprueba la
	# cuenta interna (oculto y _cuenta). Lo que se ve con ventana se revisó aparte (docs/DECISIONES.md § «La semana no se dibuja»).

	# --- 5. Lo puesto detrás después de empezar a tapar sigue dibujándose aunque la vista deje de verse entera un cuadro ---
	var capa: Control = dia._capa
	var vecino := Control.new()  # ya estaba detrás al empezar a tapar
	capa.add_child(vecino)
	var v := await _vista(capa)
	_check(_oculto(dia._raiz) and _oculto(fondo_main) and _oculto(vecino), "la vista de prueba tapa")
	var detras := Control.new()  # como el recorrido de #310: se monta detrás de la ceremonia ya entera
	capa.add_child(detras)
	capa.move_child(detras, 0)
	await process_frame
	_check(not _oculto(detras), "lo puesto detrás después de empezar a tapar se dibuja")
	v.modulate.a = 0.5
	await process_frame
	_check(not _oculto(dia._raiz) and not _oculto(vecino), "sin verse entera, lo de abajo vuelve")
	v.modulate.a = 1.0
	await process_frame
	_check(_oculto(dia._raiz) and _oculto(vecino), "al volver a verse entera tapa otra vez")
	_check(not _oculto(detras), "y lo puesto detrás después se sigue dibujando")

	# --- 6. Lo apagado que se trae delante de la vista con move_child se ve en ese mismo cuadro ---
	capa.move_child(vecino, -1)
	await process_frame
	_check(not _oculto(vecino), "lo traído al frente se dibuja")
	_check(_oculto(dia._raiz), "lo demás sigue apagado")
	v.modulate.a = 0.5
	await process_frame
	v.modulate.a = 1.0
	await process_frame
	_check(not _oculto(vecino) and _oculto(dia._raiz), "al volver a tapar, lo que quedó delante no se apaga")
	capa.move_child(detras, -1)  # el traspaso de #310: el recorrido pasa al frente
	await process_frame
	_check(not _oculto(detras), "el recorrido que pasa al frente se ve")

	# --- 7. Dos vistas que se cierran en orden inverso: lo de abajo vuelve al soltar ambas ---
	var v2 := await _vista(capa)
	_check(_oculto(v) and _oculto(dia._raiz), "la segunda vista apaga la primera y la semana")
	v.queue_free()  # se cierra primero la de abajo
	await process_frame
	await process_frame
	_check(_oculto(dia._raiz) and _oculto(fondo_main), "con la de encima aún tapando, la semana sigue apagada")
	v2.queue_free()
	await process_frame
	await process_frame
	_check(not _oculto(dia._raiz) and not _oculto(fondo_main) and _apagados() == 0, "al cerrar ambas no queda nada apagado")

	# --- 8. remove_child de la vista: suelta todo ---
	var v3 := await _vista(capa)
	_check(_oculto(dia._raiz), "la tercera vista tapa")
	capa.remove_child(v3)
	await process_frame
	_check(not _oculto(dia._raiz) and not _oculto(fondo_main) and _apagados() == 0, "sacarla del árbol suelta todo")
	v3.free()
	vecino.queue_free()
	detras.queue_free()
	await process_frame

	# --- 9. Salir al menú con la ceremonia entera: el fondo de Main vuelve y no queda nada apagado ---
	var ina4 := Inauguracion.crear(main.motor, obra)
	dia._capa.add_child(ina4)
	await process_frame
	await process_frame
	_check(_oculto(fondo_main), "la ceremonia entera apaga el fondo de Main")
	main.mostrar_menu()
	await process_frame
	await process_frame
	_check(not _oculto(fondo_main) and _apagados() == 0, "al salir al menú el fondo vuelve y no queda nada apagado")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.ruta))
	if _fallos == 0:
		print("TAPA OPACA OK")
	quit(1 if _fallos > 0 else 0)
