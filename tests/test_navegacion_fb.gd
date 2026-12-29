extends SceneTree
## Mejoras de navegación de docs/MEJORAS_PRUEBA_03DIC.md hechas en §FB:
## #17 migas de pan en los paneles anidados (Migas), #20 último panel recordado entre sesiones (UltimoPanel), #24 pulsación larga
## sobre una carta en todos los contextos (PulsacionLarga), #152 etapa en que se juega la carta (FichaCarta.etapa), #155 semanas
## que dura o tarda el efecto de un evento (DuracionEfecto) y #236 el panel se reutiliza si nada cambió (CachePanel).

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO NAVEGACION: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _cuadros(n: int) -> void:
	for i in range(n):
		await process_frame


func _vivo(n: Variant) -> bool:
	return n != null and is_instance_valid(n) and not (n as Node).is_queued_for_deletion()


func _migas(n: Node) -> Migas:
	for m in n.find_children("*", "Label", true, false):
		if m is Migas and _vivo(m) and (not m.is_inside_tree() or m.is_visible_in_tree()):  # no las de un panel guardado oculto
			return m
	return null


func _fichas() -> Array:
	return root.get_children().filter(func(h: Node) -> bool: return h is FichaAmpliada and _vivo(h))


func _panel(dia: PantallaDia) -> Node:
	## El panel a la vista (Congreso, Gabinete y Nación pueden quedar además guardados ocultos en la zona).
	var v := dia._zona_panel.get_children().filter(func(h: Node) -> bool: return _vivo(h) and (h as Control).visible)
	return v[0] if v.size() == 1 else null


func _limpiar(dia: PantallaDia) -> void:
	for h in dia._capa.get_children():
		if h != dia._toast:
			h.queue_free()
	await _cuadros(2)


func _correr() -> void:
	Movimiento.forzado = 0
	Tutorial.ruta = "user://preferencias_navegacion.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.ruta))
	SesionApp.ruta = "user://sesion_navegacion.json"
	UltimoPanel.olvidar()
	Tutorial.marcar_visto()
	_puros()
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await _cuadros(2)
	var resp: Array[Dictionary] = []
	for p in main.datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	main.motor = Partida.crear(main.datos, 11, GeneradorPartido.construir_partido("Nav", "NAV", "metropolitana", resp, main.datos["ideologia"]))
	main.guardar()
	main.mostrar_dia()
	await _cuadros(3)
	var dia: PantallaDia = main._pantalla
	await _limpiar(dia)
	await _migas_nacion(dia)
	await _migas_gestion(dia)
	await _cache(dia)
	await _ultimo_panel(main)
	dia = main._pantalla
	await _limpiar(dia)
	await _pulsacion(dia)
	await _contextos(main)
	main.queue_free()
	await _cuadros(2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.ruta))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SesionApp.ruta))
	if _fallos == 0:
		print("NAVEGACION FB OK")
	quit(0 if _fallos == 0 else 1)


func _puros() -> void:
	## #152 y #155: funciones de texto, sin escena.
	_check(FichaCarta.etapa({"categoria": "oposicion"}) == "se juega en la oposición", "#152 carta de oposición")
	_check(FichaCarta.etapa({"categoria": "salud"}) == "se juega en campaña y en el gobierno", "#152 carta sin condiciones")
	_check(FichaCarta.etapa({"categoria": "salud", "disponibilidad": {"anio_desde": 3, "anio_hasta": null}}) == "se juega en el gobierno, desde el año 3", "#152 desde un año")
	_check(FichaCarta.etapa({"categoria": "salud", "disponibilidad": {"anio_desde": 2, "anio_hasta": 3}}) == "se juega en el gobierno, año 2 a 3", "#152 entre años")
	_check(FichaCarta.etapa({"categoria": "salud", "disponibilidad": {"anio_desde": null, "anio_hasta": 1}}).ends_with("hasta el año 1"), "#152 hasta un año")
	_check(FichaCarta.etiquetas({"id": "x", "efectos": []}) == "", "#152 sin categoría no agrega línea (test_civica_s8)")
	var ev := {"id": "e", "ventana": {"semanas": 5, "categoria": "obras", "factor": 1.4, "opcion": 0}}
	var t := DuracionEfecto.linea_evento(ev)
	_check(t.contains("5 semanas") and t.contains("opción 1"), "#155 ventana con opción: %s" % t)
	_check(DuracionEfecto.linea_evento({"plazo": {"semanas": 3}}).contains("3 semanas"), "#155 plazo")
	_check(DuracionEfecto.linea_evento({"id": "x"}) == "", "#155 evento sin nada programado: sin línea")
	_check(DuracionEfecto.marca_opcion({"diferido": {"semanas": 12, "efectos": []}}) == "efecto en 12 semanas", "#155 opción diferida")
	_check(DuracionEfecto.marca_opcion({"cadena": {"semanas": 1, "evento": "x"}}) == "sigue en 1 semana", "#155 opción en cadena (singular)")
	var c := CartaOpcion.crear({"texto": "Sí", "efectos": [], "diferido": {"semanas": 8, "efectos": []}}, 0)
	var textos := c.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	_check(textos.any(func(s: String) -> bool: return s.contains("EFECTO EN 8 SEMANAS")), "#155 la carta de opción dice las semanas (%s)" % str(textos))
	c.free()


func _migas_nacion(dia: PantallaDia) -> void:
	dia._abrir_panel("nacion")
	await _cuadros(3)
	var m := _migas(dia._zona_panel)
	_check(m != null, "#17 Nación lleva migas")
	if m == null:
		return
	_check(m.text == "Nación › Chile", "#17 Nación abre en Chile (%s)" % m.text)
	var cont: MapaContinente = dia._zona_panel.find_children("*", "MapaContinente", true, false)[0]
	var caja := cont.get_parent()
	_check(caja.get_child_count() == 7, "el selector conserva sus 7 hijos (test_cache_nacion)")
	var fila := caja.get_child(0)
	(fila.get_child(1) as Button).pressed.emit()
	await _cuadros(2)
	_check(m.text == "Nación › Continente", "#17 Continente (%s)" % m.text)
	var iso := ""
	for k in PanelNacionCompleto.datos_vecinos()["paises"].keys():
		if PanelNacionCompleto.datos_sudamerica()["paises"].has(k):
			iso = String(k)
			break
	cont.pais_tocado.emit(iso)
	await _cuadros(1)
	var nombre := String(PanelNacionCompleto.datos_sudamerica()["paises"][iso]["nombre"])
	_check(m.text == "Nación › Continente › " + nombre, "#17 país tocado (%s)" % m.text)
	if (fila.get_child(4) as Button).visible:
		(fila.get_child(4) as Button).pressed.emit()
		await _cuadros(2)
		_check(m.text.begins_with("Nación › Mundo › "), "#17 Mundo con su continente (%s)" % m.text)
		var paises := dia._zona_panel.find_children("*", "Button", true, false).filter(func(b: Node) -> bool: return b.has_meta("pais") and (b as Control).is_visible_in_tree())
		_check(not paises.is_empty(), "Mundo lista países")
		if not paises.is_empty():
			(paises[0] as Button).pressed.emit()
			await _cuadros(2)
			_check(m.tramos().size() == 4, "#17 Nación › Mundo › continente › país (%s)" % m.text)
		(fila.get_child(1) as Button).pressed.emit()
		await _cuadros(1)
		_check(m.text == "Nación › Continente › " + nombre, "#17 al volver a Continente reaparece el país visto (%s)" % m.text)
	dia._abrir_panel("mapa")
	await _cuadros(1)


func _migas_gestion(dia: PantallaDia) -> void:
	PanelGestion.pestana = "gabinete"
	dia._abrir_panel("gabinete")
	await _cuadros(3)
	var m := _migas(dia._zona_panel)
	_check(m != null and m.text == "Gestión › Gabinete", "#17 Gestión en Gabinete (%s)" % (m.text if m != null else "sin migas"))
	var b := dia._zona_panel.find_children("*", "Button", true, false).filter(func(x: Node) -> bool: return (x as Button).text == "Coalición" and (x as Control).is_visible_in_tree())
	if not b.is_empty():
		(b[0] as Button).pressed.emit()
		await _cuadros(3)
		m = _migas(dia._zona_panel)
		_check(m != null and m.text == "Gestión › Coalición", "#17 Gestión › Coalición (%s)" % (m.text if m != null else "sin migas"))
	var hoja := HojasGestion.abrir(dia._zona_panel, "mundo", dia.motor, func(_t: String) -> void: pass, func() -> void: pass)
	await _cuadros(2)
	var mh := _migas(hoja)
	_check(mh != null and mh.text.begins_with("Gobierno › Mundo › "), "#17 hoja Mundo: Gobierno › Mundo › continente (%s)" % (mh.text if mh != null else "sin migas"))
	hoja.queue_free()
	PanelGestion.pestana = "gabinete"
	dia._abrir_panel("mapa")
	await _cuadros(2)


func _cache(dia: PantallaDia) -> void:
	## #236: misma pestaña sin cambios = mismo panel; ir al Mapa lo deja oculto y en pausa; cualquier acción lo rehace.
	dia._abrir_panel("congreso")
	await _cuadros(2)
	var p1 := _panel(dia)
	_check(p1 != null, "#236 Congreso armado")
	var t0 := Time.get_ticks_usec()
	dia._abrir_panel("congreso")
	var us_reusar := Time.get_ticks_usec() - t0
	await _cuadros(1)
	_check(is_same(_panel(dia), p1), "#236 tocar de nuevo Congreso reutiliza el panel")
	dia._abrir_panel("mapa")
	await _cuadros(1)
	_check(_vivo(p1) and not dia._zona_panel.visible, "#236 en el Mapa el panel queda oculto (sin pausar sus tweens de entrada)")
	dia._abrir_panel("congreso")
	await _cuadros(1)
	_check(is_same(_panel(dia), p1) and dia._zona_panel.visible and p1.process_mode == Node.PROCESS_MODE_INHERIT, "#236 volver a Congreso sin cambios reutiliza el panel")
	_check(is_equal_approx((p1 as Control).modulate.a, 1.0) or Movimiento.activo(), "#236 el panel reutilizado se ve entero")
	dia._abrir_panel("mapa")
	await _cuadros(1)
	var antes := dia.motor.estado.entradas.size()
	dia._on_carta(0)
	dia._jugar()
	await _cuadros(2)
	_check(dia.motor.estado.entradas.size() > antes, "precondición: jugar una carta queda en el guardado")
	var t1 := Time.get_ticks_usec()
	dia._abrir_panel("congreso")
	var us_rehacer := Time.get_ticks_usec() - t1
	await _cuadros(1)
	var p2 := _panel(dia)
	_check(p2 != null and not is_same(p2, p1) and not _vivo(p1), "#236 tras una acción el panel se rehace con el estado nuevo")
	print("NAVEGACION: reabrir Congreso sin cambios %.2f ms; rehacerlo %.2f ms" % [us_reusar / 1000.0, us_rehacer / 1000.0])
	dia._abrir_panel("gabinete")
	await _cuadros(1)
	var pg := _panel(dia)
	_check(_vivo(p2) and not (p2 as Control).visible and pg != null and not is_same(pg, p2), "FPS: otra pestaña deja Congreso guardado y oculto")
	dia._abrir_panel("nacion")
	await _cuadros(1)
	var pn0 := _panel(dia)
	dia._abrir_panel("comite")
	await _cuadros(1)
	var pc := _panel(dia)
	_check(pc != null and _vivo(p2) and _vivo(pg) and _vivo(pn0), "FPS: abrir el Comité no bota los tres guardados")
	dia._abrir_panel("congreso")
	await _cuadros(1)
	_check(is_same(_panel(dia), p2) and not _vivo(pc), "FPS: volver a Congreso sin cambios, tras Gabinete, Nación y Comité, reutiliza el panel y libera el Comité")
	dia._abrir_panel("gabinete")
	await _cuadros(1)
	_check(is_same(_panel(dia), pg) and not (p2 as Control).visible, "FPS: volver a Gabinete sin cambios lo reutiliza")
	_check(CachePanel.guardados(dia).size() == 3, "FPS: a lo más tres paneles guardados (%d)" % CachePanel.guardados(dia).size())
	dia._abrir_panel("comite")
	await _cuadros(1)
	pc = _panel(dia)
	dia._abrir_panel("mapa")
	await _cuadros(1)
	_check(not _vivo(pc), "#236 el Comité (vista 3D) se libera al ir al Mapa, como antes")
	_check(_vivo(p2) and _vivo(pg) and _vivo(pn0) and not dia._zona_panel.visible, "FPS: en el Mapa los tres guardados siguen ocultos")
	dia._on_carta(0)
	dia._jugar()
	await _cuadros(2)
	dia._abrir_panel("gabinete")
	await _cuadros(1)
	_check(not _vivo(p2) and not _vivo(pn0) and not _vivo(pg), "FPS: tras una acción los guardados viejos se liberan y no ocupan memoria")
	_check(_panel(dia) != null and CachePanel.guardados(dia).size() == 1, "FPS: tras una acción Gabinete se rehace con el estado nuevo")
	dia._abrir_panel("nacion")
	await _cuadros(1)
	var pn := _panel(dia)
	dia.set_meta("vista_nacion", 4)
	dia._abrir_panel("nacion")
	dia.remove_meta("vista_nacion")
	await _cuadros(1)
	_check(not is_same(_panel(dia), pn), "#236 el acceso «Mundo» rehace Nación en su vista")
	dia.motor.terminar_turno()
	dia._abrir_panel("nacion")
	await _cuadros(1)
	_check(not is_same(_panel(dia), pn), "#236 una semana nueva rehace el panel")
	dia._abrir_panel("mapa")
	await _cuadros(1)


func _ultimo_panel(main: Node) -> void:
	## #20: al continuar desde el menú, la pantalla del día vuelve al último panel, con su pestaña o vista; la sesión del sistema manda.
	var dia: PantallaDia = main._pantalla
	PanelGestion.pestana = "coalicion"
	dia._abrir_panel("gabinete")
	await _cuadros(2)
	var reg: Dictionary = Tutorial.prefs().get(UltimoPanel.PREF, {}).get(str(Ajustes.ranura), {})
	_check(String(reg.get("panel", "")) == "gabinete" and String(reg.get("pestana", "")) == "coalicion", "#20 se anota el panel y su pestaña (%s)" % str(reg))
	main.guardar()
	main.mostrar_menu()
	await _cuadros(2)
	PanelGestion.pestana = "gabinete"
	main.continuar_guardado()
	await _cuadros(3)
	dia = main._pantalla
	_check(dia._panel_actual == "gabinete" and PanelGestion.pestana == "coalicion", "#20 al continuar vuelve a Gabinete › Coalición (%s, %s)" % [dia._panel_actual, PanelGestion.pestana])
	dia.set_meta("vista_nacion", 1)
	dia._abrir_panel("nacion")
	dia.remove_meta("vista_nacion")
	await _cuadros(2)
	main.guardar()
	main.mostrar_menu()
	await _cuadros(2)
	main.continuar_guardado()
	await _cuadros(3)
	dia = main._pantalla
	var cont := dia._zona_panel.find_children("*", "MapaContinente", true, false)
	_check(dia._panel_actual == "nacion" and not cont.is_empty() and (cont[0] as Control).visible, "#20 al continuar vuelve a Nación › Continente")
	dia._abrir_panel("mapa")
	await _cuadros(1)
	main.guardar()
	main.mostrar_menu()
	await _cuadros(2)
	main.continuar_guardado()
	await _cuadros(3)
	_check((main._pantalla as PantallaDia)._panel_actual == "mapa", "#20 si se dejó en el Mapa, se continúa en el Mapa")
	(main._pantalla as PantallaDia)._abrir_panel("congreso")
	await _cuadros(1)
	main.guardar()
	main.mostrar_menu()
	await _cuadros(2)
	SesionApp.retomar(main, {"pantalla": "dia", "panel": "mapa"})  # la app murió con el Mapa a la vista: manda la sesión
	await _cuadros(3)
	_check((main._pantalla as PantallaDia)._panel_actual == "mapa", "#20 la sesión del sistema (SesionApp) tiene prioridad")


func _pulsacion(dia: PantallaDia) -> void:
	## #24: un botón con pulsación larga: 450 ms quieto abre la ficha; soltar la cierra y no pulsa el botón; un toque corto sí lo pulsa.
	var carta: Dictionary = dia.motor.estado.mano[0]
	var b := Tema.boton("Probar", Tema.PANEL, Tema.TEXTO, 14, 60)
	b.position = Vector2(40, 300)
	b.size = Vector2(300, 60)
	dia._capa.add_child(b)
	var veces := [0]
	b.pressed.connect(func() -> void: veces[0] += 1)
	PulsacionLarga.enganchar(b, carta, dia.motor)
	await _cuadros(2)
	var centro := b.get_global_rect().get_center()
	_soltar(centro, true)
	await create_timer(0.6).timeout
	await _cuadros(1)
	_check(_fichas().size() == 1, "#24 mantener 450 ms abre la ficha ampliada")
	if _fichas().size() == 1:
		_check((_fichas()[0] as FichaAmpliada).carta == carta, "#24 la ficha es la de esa carta")
	_soltar(centro, false)
	await _cuadros(3)
	_check(_fichas().is_empty(), "#24 soltar cierra la ficha")
	_check(veces[0] == 0, "#24 soltar tras mirar la ficha no pulsa el botón")
	_check(not b.disabled, "#24 el botón queda habilitado")
	_soltar(centro, true)
	await _cuadros(2)
	_soltar(centro, false)
	await _cuadros(2)
	_check(veces[0] == 1 and _fichas().is_empty(), "#24 un toque corto sigue pulsando el botón (%d)" % veces[0])
	_soltar(centro, true)
	await _cuadros(1)
	var mov := InputEventScreenDrag.new()
	mov.index = 0
	mov.position = root.get_final_transform() * (centro + Vector2(0, 40))
	mov.relative = root.get_final_transform().basis_xform(Vector2(0, 40))
	Input.parse_input_event(mov)
	await create_timer(0.6).timeout
	_check(_fichas().is_empty(), "#24 arrastrar (desplazar la lista) no abre la ficha")
	_soltar(centro + Vector2(0, 40), false)
	await _cuadros(2)
	b.queue_free()


func _soltar(pos: Vector2, apretar: bool) -> void:
	## Como en Android (test_toque_real): un toque de pantalla, que el motor emula como clic.
	var ev := InputEventScreenTouch.new()
	ev.index = 0
	ev.pressed = apretar
	ev.position = root.get_final_transform() * pos
	Input.parse_input_event(ev)


func _contextos(main: Node) -> void:
	## #24: cada lugar que muestra cartas engancha la pulsación larga (buscador, agenda, Mis leyes, baúl, delegar y canje).
	var m := AyudaV2.gobierno(main.datos, 7)
	for i in range(3):
		m.terminar_turno()
	m.ultimos_eventos = []
	main.motor = m
	main.mostrar_dia()
	await _cuadros(3)
	var dia: PantallaDia = main._pantalla
	await _limpiar(dia)
	var bus := BuscadorCartas.crear(m)
	dia._capa.add_child(bus)
	var campo: LineEdit = bus.find_child("CampoBuscar", true, false)
	campo.text = "salud"
	campo.text_changed.emit("salud")
	await _cuadros(1)
	_check(not bus.find_children("PulsacionLarga", "Node", true, false).is_empty(), "#24 buscador de cartas")
	bus.queue_free()
	dia._abrir_panel("congreso")
	await _cuadros(2)
	for i in range(300):  # la agenda va bajo la vista: se arma en los cuadros siguientes (ArmadoPorPartes)
		if not ArmadoPorPartes.ocupado():
			break
		await process_frame
	await _cuadros(2)
	_check(CachePanel.vigente(dia) != null and CachePanel.vigente(dia).find_children("PulsacionLarga", "Node", true, false).size() > 0, "#24 agenda legislativa del Congreso")  # en el panel a la vista, no en uno guardado oculto
	PanelBalas.abrir(dia._capa, dia._r["baul"], m, func(_t: String) -> void: pass, func() -> void: pass)
	await _cuadros(2)
	var baul := dia._capa.get_children().filter(func(h: Node) -> bool: return _vivo(h) and h != dia._toast and not h.find_children("PulsacionLarga", "Node", true, false).is_empty())
	_check(not baul.is_empty(), "#24 baúl de facultades")
	if not baul.is_empty():
		var pl: PulsacionLarga = baul[0].find_children("PulsacionLarga", "Node", true, false)[0]
		_check(pl.costo == -1 and String(pl.carta.get("etapa_texto", "")) != "", "#24 la facultad se muestra sin costo en movimientos y dice que es del gobierno")
		_check(pl.abrir() and _fichas().size() == 1, "#24 la ficha de la facultad se abre")
		pl.cerrar()
		await _cuadros(1)
	await _limpiar(dia)
	dia._sel = 0
	dia._delegar()
	await _cuadros(2)
	_check(not dia._capa.find_children("PulsacionLarga", "Node", true, false).is_empty(), "#24 hoja de delegar")
	await _limpiar(dia)
	var prometida: Dictionary = m.catalogo_cartas.filter(func(c: Dictionary) -> bool: return not m.estado.mano.any(func(x: Dictionary) -> bool: return x["id"] == c["id"]))[0]
	m.estado.promesas_campana.append({"carta_id": String(prometida["id"]), "titulo": String(prometida["titulo"]), "cumplida": false})  # solo para mirar el panel
	var canje := PanelCanjePromesa.crear(m, func(_r: Dictionary, _t: String) -> void: pass)
	dia._capa.add_child(canje)
	await _cuadros(1)
	if m.mod.canje.promesas().is_empty():
		print("NAVEGACION: sin promesas pendientes en esta partida (el canje no se revisa)")
	else:
		_check(not canje.find_children("PulsacionLarga", "Node", true, false).is_empty(), "#24 canje de promesas")
	canje.queue_free()
	var leyes := SeccionMisLeyes._plegable("Mis leyes (1)", ["Ley N° 1 · x"] as Array[String], "nota", "MisLeyes", [String(m.catalogo_cartas[0]["id"])], m)
	dia._capa.add_child(leyes)
	(leyes.find_child("BotonMisLeyes", true, false) as Button).pressed.emit()
	await _cuadros(1)
	_check(not leyes.find_children("PulsacionLarga", "Node", true, false).is_empty(), "#24 Mis leyes")
	leyes.queue_free()
	await _cuadros(1)
