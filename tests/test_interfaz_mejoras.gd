extends SceneTree
## Mejoras de interfaz autorizadas por el dueño el 9-dic-2026 (docs/MEJORAS_PRUEBA_03DIC.md #19, #21, #27, #28, #29, #30,
## #32, #35 y #62): orden del riel, texto bajo los íconos de la barra, deslizar entre pestañas SOLO desde la barra o la
## cabecera (nunca desde el mapa ni la mano), atajos F1-F6 y Ctrl+1-6, cerrar overlays tocando fuera con confirmación,
## buscador de cartas, avisos de la semana en la pausa y racha de aprobación. Nada de esto cambia el estado del motor.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO INTERFAZ MEJORAS: ", msg)


func _cuadros(n: int) -> void:
	for i in range(n):
		await process_frame


func _init() -> void:
	_correr.call_deferred()


func _tecla(codigo: Key, ctrl := false) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = codigo
	e.pressed = true
	e.ctrl_pressed = ctrl
	return e


func _arrastre(desde: Vector2, hasta: Vector2) -> void:
	## Arrastre real con el ratón (pulsar, mover en pasos, soltar), por el mismo camino que el sistema operativo.
	var p := InputEventMouseButton.new()
	p.button_index = MOUSE_BUTTON_LEFT
	p.pressed = true
	p.position = root.get_final_transform() * desde  # de lienzo a ventana, como test_toque_real
	p.global_position = p.position
	Input.parse_input_event(p)
	await _cuadros(1)
	for k in range(1, 6):
		var m := InputEventMouseMotion.new()
		m.position = root.get_final_transform() * desde.lerp(hasta, k / 5.0)
		m.global_position = m.position
		m.relative = (hasta - desde) / 5.0
		m.button_mask = MOUSE_BUTTON_MASK_LEFT
		Input.parse_input_event(m)
		await _cuadros(1)
	var s := InputEventMouseButton.new()
	s.button_index = MOUSE_BUTTON_LEFT
	s.pressed = false
	s.position = root.get_final_transform() * hasta
	s.global_position = s.position
	Input.parse_input_event(s)
	await _cuadros(3)


func _puras() -> void:
	# #19 orden del riel
	var ns: Array[String] = ["a", "b", "c"]
	_check(RielRegiones.ordenar_ids(ns, "norte_sur", {}, {}) == ns, "norte a sur deja el orden de los datos")
	_check(RielRegiones.ordenar_ids(ns, "aprobacion", {"a": 30.0, "b": 50.0, "c": 50.0}, {}) == (["b", "c", "a"] as Array[String]), "por aprobación: de mayor a menor y empate en orden norte-sur")
	_check(RielRegiones.ordenar_ids(ns, "nombre", {}, {"a": "Ñuble", "b": "Aysén", "c": "Maule"}) == (["b", "c", "a"] as Array[String]), "por nombre: alfabético sin tildes")
	# #27 deslizar
	_check(DeslizarPestanas.destino("mapa", Vector2(-120, 10)) == "comite", "deslizar a la izquierda pasa a la pestaña siguiente")
	_check(DeslizarPestanas.destino("comite", Vector2(120, 0)) == "mapa", "deslizar a la derecha vuelve")
	_check(DeslizarPestanas.destino("mapa", Vector2(120, 0)) == "", "antes de la primera pestaña no hay nada")
	_check(DeslizarPestanas.destino("mapa", Vector2(-30, 0)) == "", "un gesto corto no cuenta")
	_check(DeslizarPestanas.destino("mapa", Vector2(-90, 80)) == "", "un gesto en diagonal no cuenta")
	# #28 atajos de pestañas
	_check(AtajosPestanas.accion(_tecla(KEY_F2)) == "comite" and AtajosPestanas.accion(_tecla(KEY_3, true)) == "congreso", "F2 y Ctrl+3 eligen pestaña")
	_check(AtajosPestanas.accion(_tecla(KEY_3)) == "" and AtajosDia.accion(_tecla(KEY_3), 5)["tipo"] == "elegir", "el 3 solo sigue eligiendo carta (no choca)")
	_check(AtajosDia.accion(_tecla(KEY_3, true), 5).is_empty(), "Ctrl+3 no elige carta")
	_check(AtajosPestanas.atajo("gabinete") == "F4 o Ctrl+4", "texto del atajo para la pista (#29)")
	# #62 racha
	var reg: Array = []
	for v in [40.0, 41.0, 40.5, 41.0, 42.0, 43.5]:
		reg.append({"tipo": "cierre_turno", "detalle": {"aprobacion": v}})
	_check(Racha.semanas(reg) == 3, "racha: 3 semanas seguidas al alza")
	reg.append({"tipo": "cierre_turno", "detalle": {"aprobacion": 43.0}})
	_check(Racha.semanas(reg) == 0, "una semana a la baja corta la racha")
	reg.append({"tipo": "periodo_nuevo"})
	_check(Racha.semanas(reg) == 0, "un periodo nuevo empieza sin racha")
	# #35 historial
	HistorialAvisos.limpiar()
	HistorialAvisos.poner_semana("x")
	for i in range(13):
		HistorialAvisos.anotar("Aviso %d" % i)
	var l := HistorialAvisos.lista()
	_check(l.size() == 10 and l[0] == "Aviso 12" and l[9] == "Aviso 3", "se guardan los últimos 10, el más reciente primero")
	HistorialAvisos.poner_semana("y")
	_check(HistorialAvisos.lista().is_empty(), "semana nueva, lista vacía")


func _correr() -> void:
	_puras()
	Movimiento.forzado = 0
	Tutorial.ruta = "user://preferencias_interfaz_mejoras.json"
	Tutorial.marcar_visto()
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await _cuadros(2)
	var d: Dictionary = main.datos
	var resp: Array[Dictionary] = []
	for p in d["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var m := Partida.crear(d, 20261209, GeneradorPartido.construir_partido("Interfaz", "INT", "metropolitana", resp, d["ideologia"]))
	m.estado.etapa = "gobierno"
	m.estado.turno_actual = 6
	main.motor = m
	main.mostrar_dia()
	await _cuadros(4)
	var dia: PantallaDia = main._pantalla
	for h in dia._capa.get_children():
		if h != dia._toast:
			h.queue_free()
	await _cuadros(2)
	var entradas := m.estado.entradas.size()
	# #21: cada botón de la barra inferior lleva texto bajo el ícono
	for id in ["mapa", "comite", "congreso", "gabinete"]:
		var b := Barras.boton_nav(dia._nav, id)
		var etq := b.find_children("*", "Label", true, false).filter(func(x: Node) -> bool: return x.name != "Distintivo")
		_check(not etq.is_empty() and String((etq[0] as Label).text) != "" and (etq[0] as Label).is_visible_in_tree(), "la pestaña %s tiene texto bajo el ícono" % id)
	# #19: el riel parte norte-sur y la cabecera alterna los tres órdenes
	var riel: RielRegiones = dia._riel
	var ns: Array = d["regiones"].map(func(r: Dictionary) -> String: return String(r["id"]))
	_check(RielRegiones.orden == "norte_sur" and riel.orden_visible() == ns, "el riel parte de norte a sur")
	riel.cabecera.pressed.emit()
	var vis := riel.orden_visible()
	var ap: Dictionary = m.estado.aprobacion_regional
	_check(RielRegiones.orden == "aprobacion" and float(ap.get(vis[0], 0.0)) >= float(ap.get(vis[15], 0.0)), "un toque ordena por aprobación")
	riel.cabecera.pressed.emit()
	_check(RielRegiones.orden == "nombre" and riel.cabecera.text.contains("nombre"), "otro toque ordena por nombre")
	riel.cabecera.pressed.emit()
	_check(RielRegiones.orden == "norte_sur" and riel.orden_visible() == ns, "el tercer toque vuelve a norte-sur")
	# #27: deslizar sobre el mapa o la mano NO cambia de pestaña; sobre la barra o la cabecera, sí
	var mr := dia._mapa.get_global_rect()
	await _arrastre(mr.get_center() + Vector2(60, 0), mr.get_center() + Vector2(-80, 0))
	_check(dia._panel_actual == "mapa", "deslizar sobre el mapa no cambia de pestaña")
	var hr := dia._mano.get_global_rect()
	await _arrastre(hr.get_center() + Vector2(80, 0), hr.get_center() + Vector2(-80, 0))
	_check(dia._panel_actual == "mapa", "deslizar sobre la mano no cambia de pestaña")
	for h in dia._capa.get_children():  # si el arrastre abrió algo (hoja de delegar), se cierra
		if h != dia._toast:
			h.queue_free()
	await _cuadros(2)
	var nr := dia._nav.get_global_rect()
	await _arrastre(Vector2(nr.end.x - 30, nr.get_center().y), Vector2(nr.position.x + 30, nr.get_center().y))
	_check(dia._panel_actual == "comite", "deslizar a la izquierda sobre la barra pasa al Comité")
	var cr := (dia._raiz.get_child(0) as Control).get_global_rect()
	await _arrastre(Vector2(cr.position.x + 40, cr.position.y + 20), Vector2(cr.end.x - 40, cr.position.y + 20))
	_check(dia._panel_actual == "mapa", "deslizar a la derecha sobre la cabecera vuelve al Mapa")
	# #28 y #29: atajos en Windows
	Disposicion.escritorio = true
	AtajosDia.ejecutar(dia, _tecla(KEY_F3))
	await _cuadros(2)
	_check(dia._panel_actual == "congreso", "F3 abre el Congreso")
	AtajosDia.ejecutar(dia, _tecla(KEY_1, true))
	await _cuadros(2)
	_check(dia._panel_actual == "mapa", "Ctrl+1 vuelve al Mapa")
	_check(Barras.boton_nav(dia._nav, "comite").tooltip_text.contains("F2"), "la pista de la pestaña dice su atajo")
	Disposicion.escritorio = false
	# #30: la pausa se cierra al tocar fuera; delegar pide confirmar
	var pausa := PanelPausa.crear(func(_r: Control) -> void: pass, func(_r: Control) -> void: pass, func() -> void: pass, func() -> void: pass, m)
	dia._capa.add_child(pausa)
	await _cuadros(1)
	var velo_p: Control = pausa.get_child(0)
	_check(velo_p.has_meta("cerrar_fuera"), "el velo de la pausa cierra al tocar fuera")
	CerrarFuera.tocar(velo_p, func() -> void: pausa.queue_free())
	await _cuadros(1)
	_check(not is_instance_valid(pausa), "un toque fuera cierra la pausa")
	var hoja := PanelDelegar.crear(m, 0, "", func(_r: Dictionary) -> void: pass)
	dia._capa.add_child(hoja)
	await _cuadros(1)
	var velo_d: Control = hoja.get_child(0)
	var sin_mot := m.estado.delegadas_turno < int(m.catalogo_leyes["delegacion"]["max_por_turno"])
	var pierde := func() -> bool: return sin_mot
	_check(not CerrarFuera.tocar(velo_d, func() -> void: hoja.queue_free(), pierde, "x") or not sin_mot, "el primer toque fuera de delegar pide confirmar")
	_check(CerrarFuera.tocar(velo_d, func() -> void: hoja.queue_free(), pierde, "x"), "el segundo toque fuera cierra")
	await _cuadros(1)
	# #35: avisos en la pausa
	dia._avisar("Aviso de prueba de la semana")
	var p2 := PanelPausa.crear(func(_r: Control) -> void: pass, func(_r: Control) -> void: pass, func() -> void: pass, func() -> void: pass, m)
	dia._capa.add_child(p2)
	await _cuadros(1)
	(p2.find_child("PausaAvisos", true, false) as Button).pressed.emit()
	await _cuadros(1)
	var textos := p2.find_children("*", "Label", true, false).map(func(x: Node) -> String: return String((x as Label).text))
	_check(textos.has("Aviso de prueba de la semana"), "la pausa muestra los avisos de la semana")
	p2.queue_free()
	# #32: buscador de cartas
	(dia.find_child("AccesoBuscar", true, false) as Button).pressed.emit()
	await _cuadros(1)
	var bus := dia._capa.find_child("BuscadorCartas", false, false) as Control
	_check(bus != null, "la lupa abre el buscador")
	var titulo := String(m.estado.mano[0]["titulo"])
	var res := BuscadorCartas.buscar(m, titulo.substr(0, 6).to_upper())
	_check(not res.is_empty() and String(res[0]["id"]) == String(m.estado.mano[0]["id"]) or res.any(func(c: Dictionary) -> bool: return c["id"] == m.estado.mano[0]["id"]), "buscar encuentra la carta de la mano sin importar mayúsculas")
	_check(String(BuscadorCartas.estado(m, m.estado.mano[0])[0]) == "En tu mano ahora", "el buscador dice que está en tu mano")
	var campo := bus.find_child("CampoBuscar", true, false) as LineEdit
	campo.text = titulo
	campo.text_changed.emit(titulo)
	await _cuadros(1)
	_check(bus.find_child("Resultados", true, false).get_child_count() > 0, "el campo muestra resultados")
	bus.queue_free()
	# #62: racha en la cabecera
	for v in [40.0, 41.0, 42.0, 43.0]:
		m.estado.registro_acciones.append({"tipo": "cierre_turno", "etapa": "gobierno", "turno": 6, "detalle": {"aprobacion": v}})
	dia._refrescar()
	await _cuadros(1)
	var racha := dia._r.get("racha", null) as Label
	var tapa := dia.get_viewport_rect().size.x < Racha.ANCHO_JUNTAS and bool((dia._r["luna"] as Control).visible)  # en vertical la luna de miel manda
	_check(racha != null and racha.visible != tapa and racha.text == Racha.texto(3), "la cabecera muestra la racha de 3 semanas (o la luna de miel, en vertical)")
	if tapa:
		(dia._r["luna"] as Control).visible = false
		Racha.pintar(dia._r, m)
		_check(racha.visible, "sin la luna de miel la racha vuelve a la cabecera")
	_check(m.estado.entradas.size() == entradas, "nada de esto registra acciones en el motor")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.ruta))
	print("INTERFAZ MEJORAS: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)
