extends SceneTree
## FPS (29-dic-2026, docs/DECISIONES.md §FPS-paneles): Congreso, la lista del Comité y la ficha oculta del Gabinete se arman por
## partes (ArmadoPorPartes): lo que cabe en la vista en el acto y el resto en los cuadros siguientes. Esta prueba comprueba que
## el panel armado por partes queda igual, pieza por pieza, al armado de una vez (orden, textos, visibilidad, foco, ratón y siglas
## tocables), que en el cuadro de la apertura se arma solo una parte, y el armador en sí (pliegue, columnas, piezas anidadas).
## También: el escritorio ancho (dos columnas, cada una con su pliegue), tocar una institución mientras el Congreso se arma (sin
## botones repetidos y sin quedar ocupado), que un panel liberado a medio armar, o sin entrar nunca al árbol, no retenga nada, y
## que un panel guardado no se reutilice si la interfaz fijó por fuera algo que muestra (_interfaz_fija).
##
## Ojo al esperar el final: la agenda legislativa no va en la cola del armador sino con Diferido (se arma en el cuadro siguiente
## al que entra su columna), así que después de que ArmadoPorPartes.ocupado() vuelve a false faltan dos cuadros más para verla.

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
	await _institucion_a_medio_armar(dia)
	await _interfaz_fija(dia)
	await _horizontal(main)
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
			if i == 5:  # una pieza que reparte sus partes
				var sub := VBoxContainer.new()
				sub.name = "Sub"
				for j in range(3):
					ArmadoPorPartes.en(a, sub, func() -> Node:
						var x := Label.new()
						x.name = "S%d" % j
						return x)
				return sub
			var l := Label.new()
			l.name = "P%d" % i
			l.custom_minimum_size = Vector2(10, 30)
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
	var n_al_cerrar := col4.get_child_count()
	_check(n_al_cerrar < 5 and d.pendientes() > 0 and ArmadoPorPartes.ocupado(), "precondición: col4 queda a medio armar (%d piezas, %d en cola)" % [n_al_cerrar, d.pendientes()])
	await _cuadros(1)
	col4.queue_free()
	await _cuadros(3)
	_check(d.pendientes() == 0, "un panel liberado antes de terminar no arma más: su cola queda vacía (%d)" % d.pendientes())
	_check(not ArmadoPorPartes.ocupado(), "tras liberarlo a medio armar, ocupado() vuelve a false (la corrutina terminó sin errores)")
	await _dos_columnas(raiz)
	raiz.queue_free()
	await _cuadros(1)
	_check(_sin_retener(false), "un panel liberado sin entrar nunca al árbol suelta su cola: armador, funciones y lo que nombran se liberan")
	_check(_sin_retener(true), "cancelar() antes de liberar también suelta todo")


func _dos_columnas(raiz: Control) -> void:
	## Escritorio ancho: dos columnas, cada una con su propio pliegue.
	var dos := HBoxContainer.new()
	var izq := VBoxContainer.new()
	var der := VBoxContainer.new()
	dos.add_child(izq)
	dos.add_child(der)
	var a := ArmadoPorPartes.new(100.0, [izq, der])
	for i in range(6):
		for c: VBoxContainer in [izq, der]:
			a.poner(c, func() -> Node:
				var l := Label.new()
				l.name = "%s%d" % ["I" if c == izq else "D", i]
				l.custom_minimum_size = Vector2(10, 30)
				return l)
	_check(izq.get_child_count() == 3 and der.get_child_count() == 3 and a.pendientes() == 6, "dos columnas: cada una arma en el acto hasta su propio pliegue (%d y %d, %d en cola)" % [izq.get_child_count(), der.get_child_count(), a.pendientes()])
	raiz.add_child(dos)
	a.seguir(dos)
	await _cuadros(4)
	_check(izq.get_children().map(func(h: Node) -> String: return String(h.name)) == ["I0", "I1", "I2", "I3", "I4", "I5"] and der.get_children().map(func(h: Node) -> String: return String(h.name)) == ["D0", "D1", "D2", "D3", "D4", "D5"], "dos columnas: el resto llega en orden a cada una")
	dos.queue_free()


func _sin_retener(cancelando: bool) -> bool:
	## Un armador con piezas pendientes cuyo panel se libera sin haber entrado al árbol (o tras cancelar): el centinela que nombra
	## una de sus funciones no debe quedar vivo (antes, armador, cola y funciones se retenían entre sí).
	var ref := _armado_suelto(cancelando)
	return ref.get_ref() == null


func _armado_suelto(cancelando: bool) -> WeakRef:
	var centinela := RefCounted.new()
	var ref: WeakRef = weakref(centinela)
	var col := VBoxContainer.new()
	var a := ArmadoPorPartes.new(10.0, [col])
	for i in range(4):
		a.poner(col, func() -> Node:
			var l := Label.new()
			l.custom_minimum_size = Vector2(10, 30)
			l.set_meta("centinela", centinela)
			ArmadoPorPartes.en(a, l, func() -> Node: return null)  # la función nombra al armador: el ciclo de antes
			return l)
	var sc := ScrollContainer.new()
	sc.add_child(col)
	a.seguir(sc)
	if cancelando:
		a.cancelar()
	sc.free()
	return ref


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


func _hasta_libre() -> void:
	## Hasta que el armado termine, más los dos cuadros de lo que va con Diferido (la agenda).
	for i in range(3000):
		if not ArmadoPorPartes.ocupado():
			break
		await process_frame
	await _cuadros(2)


func _institucion_a_medio_armar(dia: PantallaDia) -> void:
	## Tocar una institución mientras el Congreso todavía se arma: la columna se rehace en el acto y lo que faltaba de la vieja no
	## llega encima (antes: botones repetidos y, con un padre ya liberado, la corrutina moría y ocupado() quedaba en true).
	ArmadoPorPartes.presupuesto_ms = 0.0  # una pieza por cuadro: da tiempo de tocar a medio armar
	dia._abrir_panel("mapa")
	for h in dia._zona_panel.get_children():
		h.queue_free()
	await _cuadros(2)
	dia._abrir_panel("congreso")
	var p: Control = CachePanel.vigente(dia)
	var tocado := ""
	for i in range(3000):
		await process_frame
		var bs: Array = p.find_children("*", "Button", true, false).filter(func(b: Node) -> bool: return b.has_meta("institucion") and not b.is_queued_for_deletion())
		if bs.size() >= 2 and ArmadoPorPartes.ocupado():
			tocado = String((bs[1] as Node).get_meta("institucion"))
			(bs[1] as Button).pressed.emit()
			break
	ArmadoPorPartes.presupuesto_ms = ArmadoPorPartes.PRESUPUESTO_MS
	_check(tocado != "", "precondición: se tocó una institución con el Congreso a medio armar")
	await _hasta_libre()
	_check(not ArmadoPorPartes.ocupado(), "tras tocar a medio armar, ocupado() vuelve a false")
	var ids: Array = p.find_children("*", "Button", true, false).filter(func(b: Node) -> bool: return b.has_meta("institucion") and not b.is_queued_for_deletion()).map(func(b: Node) -> String: return String(b.get_meta("institucion")))
	var unicos := {}
	for x in ids:
		unicos[x] = true
	var n_cat: int = dia.motor.mod.instituciones.catalogo.size()
	_check(ids.size() == unicos.size() and ids.size() <= n_cat and ids.size() > 1, "sin botones de institución repetidos (%d botones, %d distintos, %d en el catálogo)" % [ids.size(), unicos.size(), n_cat])
	var fichas: Array = p.find_children("*", "PanelContainer", true, false).filter(func(f: Node) -> bool: return f.has_meta("ficha") and not f.is_queued_for_deletion())
	_check(fichas.size() == 1 and String((fichas[0] as Node).get_meta("ficha")) == tocado, "la ficha de la institución tocada se abre una sola vez (%d)" % fichas.size())
	var cols: Array = p.find_children("PanelInstituciones", "", true, false).filter(func(c: Node) -> bool: return not c.is_queued_for_deletion())
	_check(cols.size() == 1, "una sola columna de instituciones (%d)" % cols.size())


func _horizontal(main: Node) -> void:
	## Escritorio ancho: Congreso en dos columnas, cada una con su pliegue, igual al armado de una vez.
	var tam := root.size
	var aspecto := root.content_scale_aspect
	var lienzo := root.content_scale_size
	Disposicion.escritorio = true
	root.size = Vector2i(1280, 720)
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	root.content_scale_size = Disposicion.base(Vector2i(1280, 720))
	main.mostrar_dia(false)
	await _cuadros(4)
	var dia: PantallaDia = main._pantalla
	for h in dia._capa.get_children():
		if h != dia._toast:
			h.queue_free()
	await _cuadros(2)
	_check(Disposicion.activa(), "precondición: formato horizontal")
	await _igual_que_de_una(dia, "congreso")
	var p := await _armar_en_zona(dia, "congreso", true)
	var dos: Array = p.find_children("*", "HBoxContainer", true, false).filter(func(h: Node) -> bool: return h.get_child_count() == 2 and h.get_child(0) is VBoxContainer and h.get_child(1) is VBoxContainer and h.get_parent() is ScrollContainer)
	_check(dos.size() == 1, "horizontal: Congreso en dos columnas")
	if dos.size() == 1:
		var izq: Node = (dos[0] as Node).get_child(0)
		var der: Node = (dos[0] as Node).get_child(1)
		var n_izq := izq.get_child_count()
		var n_der := der.get_child_count()
		await _hasta_libre()
		_check(n_izq > 0 and n_der > 0, "horizontal: las dos columnas arman algo en el acto (%d y %d)" % [n_izq, n_der])
		_check(n_der < der.get_child_count(), "horizontal: la columna derecha tiene su propio pliegue (%d de %d en el acto)" % [n_der, der.get_child_count()])
	Disposicion.escritorio = false
	root.size = tam
	root.content_scale_aspect = aspecto
	root.content_scale_size = lienzo


func _interfaz_fija(dia: PantallaDia) -> void:
	## FPS (29-dic-2026): lo que la interfaz fija por fuera antes de abrir un panel guardado (Despacho › «Negociar votos», el atajo de
	## promesas al canje) o al abrir o cerrar una sección lo rehace; la pestaña de Gestión elegida dentro queda en su huella; y la
	## burbuja de primera vez del panel anterior no queda encima del guardado que vuelve (§R9).
	dia._abrir_panel("congreso")
	await _cuadros(1)
	var pc := CachePanel.vigente(dia)
	dia._abrir_panel("gabinete")
	await _cuadros(1)
	var pg := CachePanel.vigente(dia)
	SeccionBancadas.abierto = "carta_cualquiera"
	dia._abrir_panel("congreso")
	await _cuadros(1)
	_check(not is_same(CachePanel.vigente(dia), pc), "FPS: con otra sección de bancadas abierta, Congreso se rehace (no el guardado)")
	SeccionBancadas.abierto = ""
	PanelCanjePromesa.destacada = "carta_cualquiera"
	dia._abrir_panel("gabinete")
	await _cuadros(1)
	_check(not is_same(CachePanel.vigente(dia), pg), "FPS: con una promesa destacada para el canje, Gestión se rehace (no la guardada)")
	PanelCanjePromesa.destacada = ""
	dia._abrir_panel("gabinete")
	await _cuadros(1)
	pg = CachePanel.vigente(dia)
	var gest: Array = pg.find_children("*", "PanelGestion", true, false)
	_check(gest.size() == 1, "precondición: Gestión en la zona")
	if gest.size() == 1:
		PanelGestion.pestana = "coalicion"
		(gest[0] as PanelGestion).reconstruir()
		dia._abrir_panel("congreso")
		await _cuadros(1)
		dia._abrir_panel("gabinete")
		await _cuadros(1)
		_check(is_same(CachePanel.vigente(dia), pg), "FPS: cambiar de pestaña dentro de Gestión deja su huella al día: volver la reutiliza")
		dia._abrir_panel("congreso")
		PanelGestion.pestana = "gabinete"
		dia._abrir_panel("gabinete")
		await _cuadros(1)
		_check(not is_same(CachePanel.vigente(dia), pg), "FPS: si la pestaña cambió por fuera, Gestión se rehace en ella")
	AvisoPersonaje.en_pruebas = true
	dia._abrir_panel("congreso")
	await _cuadros(1)
	pc = CachePanel.vigente(dia)
	dia._abrir_panel("gabinete")
	await _cuadros(1)
	AvisoPersonaje.mostrar(dia._capa, Elenco.linea("jefe_gabinete", "Prueba: burbuja de primera vez de Gestión."))
	_check(AvisoPersonaje.actual(dia._capa) != null, "precondición: hay una burbuja sobre Gestión")
	dia._abrir_panel("congreso")
	_check(is_same(CachePanel.vigente(dia), pc) and AvisoPersonaje.actual(dia._capa) == null, "FPS: volver a un panel guardado cierra la burbuja del anterior (§R9)")
	AvisoPersonaje.en_pruebas = false
	dia._abrir_panel("mapa")
	await _cuadros(2)
