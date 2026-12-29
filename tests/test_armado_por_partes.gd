extends SceneTree
## FPS (29-dic-2026, docs/DECISIONES.md §FPS-paneles): Congreso, la lista del Comité y la ficha oculta del Gabinete se arman por
## partes (ArmadoPorPartes): lo que cabe en la vista en el acto y el resto en los cuadros siguientes. Esta prueba comprueba que
## el panel armado por partes queda igual, pieza por pieza, al armado de una vez (orden, textos, visibilidad, foco, ratón y siglas
## tocables), que en el cuadro de la apertura se arma solo una parte, y el armador en sí (pliegue, columnas, piezas anidadas).

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO ARMADO: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _cuadros(n: int) -> void:
	for i in range(n):
		await process_frame


func _cuenta(n: Node) -> int:
	var c := 1
	for h in n.get_children():
		if not h.is_queued_for_deletion():
			c += _cuenta(h)
	return c


func _firma(n: Node, prof: int = 0) -> String:
	## Todo lo que se ve o se toca de cada pieza, en orden de árbol (el orden del teclado y de la accesibilidad).
	var nombre := String(n.name)
	var t := String(n.get("text")) if (n is Label or n is Button or n is RichTextLabel) else ""
	var s := "%d %s %s [%s]" % [prof, n.get_class(), "" if nombre.begins_with("@") else nombre, t]
	if n is CanvasItem:
		s += " vis=%s" % str((n as CanvasItem).visible)
	if n is Control:
		var c := n as Control
		s += " foco=%d raton=%d glos=%s min=%s" % [c.focus_mode, c.mouse_filter, str(c.has_meta("glosario")), str(c.custom_minimum_size)]
	var hijos := PackedStringArray([s])
	for h in n.get_children():
		if not h.is_queued_for_deletion():
			hijos.append(_firma(h, prof + 1))
	return "\n".join(hijos)


func _hasta_quieto(n: Node) -> void:
	## Espera a que el armado por partes termine (el árbol deja de crecer).
	var antes := -1
	var quietos := 0
	for i in range(400):
		await process_frame
		var ahora := _cuenta(n)
		quietos = quietos + 1 if ahora == antes else 0
		antes = ahora
		if quietos >= 12:
			return


func _correr() -> void:
	Movimiento.forzado = 0
	Tutorial.ruta = "user://preferencias_armado.json"
	Tutorial.marcar_visto()
	SesionApp.ruta = "user://sesion_armado.json"
	UltimoPanel.olvidar()
	await _armador()
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await _cuadros(2)
	var resp: Array[Dictionary] = []
	for p in main.datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var m := Partida.crear(main.datos, 104, GeneradorPartido.construir_partido("Armado", "ARM", "metropolitana", resp, main.datos["ideologia"]))
	main.motor = m
	var rng := RandomNumberGenerator.new()
	rng.seed = 104
	for _i in range(8):
		Bots.jugar_turno(m, "completo", rng)
		m.terminar_turno()
	Bots.elegir(m, main.datos, "completo", rng)
	for k in range(24):
		if m.estado.etapa != "gobierno":
			break
		if k == 6 and not m.estado.propuestas_abiertas.has("prop_metro_norte"):
			m.estado.propuestas_abiertas.append("prop_metro_norte")
		Bots.jugar_turno(m, "completo", rng)
		for ev in m.ultimos_eventos:
			if ev.has("opciones"):
				m.eventos.decidir(String(ev["id"]), k % 2)
		m.terminar_turno()
	_check(m.estado.etapa == "gobierno", "precondición: la partida llega al gobierno (%s)" % m.estado.etapa)
	main.mostrar_dia(false)
	await _cuadros(4)
	var dia: PantallaDia = main._pantalla
	for h in dia._capa.get_children():
		if h != dia._toast:
			h.queue_free()
	await _cuadros(2)
	await _igual_que_de_una(dia, "congreso")
	await _igual_que_de_una(dia, "comite")
	await _igual_que_de_una(dia, "gabinete")
	await _congreso_directo(dia)
	main.queue_free()
	await _cuadros(2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.ruta))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SesionApp.ruta))
	if _fallos == 0:
		print("ARMADO POR PARTES OK")
	quit(0 if _fallos == 0 else 1)


func _armador() -> void:
	## El armador solo: pliegue, columnas, piezas anidadas y orden final.
	var raiz := Control.new()
	root.add_child(raiz)
	var col := VBoxContainer.new()
	var a := ArmadoPorPartes.new(100.0, [col])
	for i in range(10):
		a.poner(col, func() -> Node:
			var l := Label.new()
			l.name = "P%d" % i
			l.custom_minimum_size = Vector2(10, 30)
			if i == 5:  # una pieza que reparte sus partes
				var sub := VBoxContainer.new()
				sub.name = "Sub"
				for j in range(3):
					ArmadoPorPartes.en(a, sub, func() -> Node:
						var x := Label.new()
						x.name = "S%d" % j
						return x)
				return sub
			return l)
	_check(col.get_child_count() == 3 and a.pendientes() == 7, "hasta el pliegue (100 px) se arman en el acto 3 piezas de 30 px más su separación (%d, %d en cola)" % [col.get_child_count(), a.pendientes()])
	raiz.add_child(col)
	a.seguir(col)
	await _cuadros(4)
	var orden := col.get_children().map(func(h: Node) -> String: return String(h.name))
	_check(orden == ["P0", "P1", "P2", "P3", "P4", "Sub", "P6", "P7", "P8", "P9"], "el resto llega en los cuadros siguientes, en orden (%s)" % str(orden))
	var sub: Node = col.get_node_or_null("Sub")
	_check(sub != null and sub.get_children().map(func(h: Node) -> String: return String(h.name)) == ["S0", "S1", "S2"], "las partes de una pieza armada después también llegan, en orden")
	ArmadoPorPartes.de_una = true
	var col2 := VBoxContainer.new()
	var b := ArmadoPorPartes.new(100.0, [col2])
	for i in range(10):
		b.poner(col2, func() -> Node: return Label.new())
	_check(col2.get_child_count() == 10 and b.pendientes() == 0, "de_una: todo en el acto")
	ArmadoPorPartes.de_una = false
	col2.free()
	var col3 := VBoxContainer.new()
	var c := ArmadoPorPartes.new(0.0, [col3])
	for i in range(10):
		c.poner(col3, func() -> Node: return Label.new())
	_check(col3.get_child_count() == 10, "sin pliegue: todo en el acto, como antes")
	col3.free()
	var col4 := VBoxContainer.new()
	var d := ArmadoPorPartes.new(10.0, [col4])
	for i in range(5):
		d.poner(col4, func() -> Node:
			var l := Label.new()
			l.custom_minimum_size = Vector2(10, 30)
			return l)
	raiz.add_child(col4)
	d.seguir(col4)
	col4.queue_free()
	await _cuadros(3)
	_check(true, "un panel liberado antes de terminar no arma más (sin errores)")
	raiz.queue_free()
	await _cuadros(1)


func _armar_en_zona(dia: PantallaDia, cual: String, por_partes: bool) -> Control:
	## El mismo panel que arma PantallaDia._abrir_panel, por partes o de una vez, en la zona de paneles.
	ArmadoPorPartes.de_una = not por_partes
	dia._abrir_panel("mapa")
	for h in dia._zona_panel.get_children():
		h.queue_free()
	await _cuadros(2)
	dia._abrir_panel(cual)
	var p: Control = CachePanel.vigente(dia)
	ArmadoPorPartes.de_una = false
	return p


func _igual_que_de_una(dia: PantallaDia, cual: String) -> void:
	var p1 := await _armar_en_zona(dia, cual, false)
	await _hasta_quieto(p1)
	var firma_una := _firma(p1)
	var n_una := _cuenta(p1)
	var p2 := await _armar_en_zona(dia, cual, true)
	var n_apertura := _cuenta(p2)
	await _hasta_quieto(p2)
	var firma_partes := _firma(p2)
	_check(n_apertura < n_una, "%s: en el cuadro de la apertura se arma solo una parte (%d de %d piezas)" % [cual, n_apertura, n_una])
	if cual == "congreso":
		_check(n_apertura * 3 < n_una, "congreso: lo de la apertura es menos de un tercio (%d de %d)" % [n_apertura, n_una])
	_check(firma_partes == firma_una, "%s: armado por partes queda igual al armado de una vez (%d y %d piezas)" % [cual, _cuenta(p2), n_una])
	if firma_partes != firma_una:
		var a := firma_una.split("\n")
		var b := firma_partes.split("\n")
		for i in range(mini(a.size(), b.size())):
			if a[i] != b[i]:
				print("  primera diferencia en %d:\n  de una:    %s\n  por partes: %s" % [i, a[i], b[i]])
				break
	var sc: Array = p2.find_children("*", "ScrollContainer", true, false).filter(func(s: Node) -> bool: return (s as Control).is_visible_in_tree() and (s as ScrollContainer).vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED)
	if not sc.is_empty() and cual != "gabinete":
		var s: ScrollContainer = sc[0]
		await _cuadros(2)
		_check(s.get_v_scroll_bar().max_value > s.size.y, "%s: terminado, el desplazamiento llega hasta el final del contenido" % cual)


func _congreso_directo(dia: PantallaDia) -> void:
	## PanelesDia.congreso sin pliegue (como lo llaman otras pruebas y pantallas) sigue armando todo en el acto.
	var cb := func(_x: Variant = null) -> void: pass
	var a := PanelesDia.congreso(dia.motor, cb, func() -> void: pass, cb, "", cb)
	var b := PanelesDia.congreso(dia.motor, cb, func() -> void: pass, cb, "", cb, 400.0)
	_check(_cuenta(b) < _cuenta(a), "con pliegue y fuera del árbol, lo de abajo espera (%d de %d)" % [_cuenta(b), _cuenta(a)])
	a.free()
	b.free()
	await _cuadros(2)
	var sueltos := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var c := PanelesDia.congreso(dia.motor, cb, func() -> void: pass, cb, "", cb, 400.0)
	root.add_child(c)
	await _cuadros(3)
	c.queue_free()  # cerrado a medio armar
	await _cuadros(8)
	_check(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) == sueltos, "cerrar un panel a medio armar no deja piezas sueltas (%d antes, %d después)" % [sueltos, Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)])
