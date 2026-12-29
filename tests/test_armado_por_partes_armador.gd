extends SceneTree
## FPS (29-dic-2026, docs/DECISIONES.md §FPS-paneles): el armador por partes solo (ArmadoPorPartes), sin pantallas: pliegue,
## columnas, piezas anidadas y orden final; un panel liberado a medio armar no recibe más piezas y, como uno que nunca entró al
## árbol, no retiene nada; dos armadores con la misma ancla (cada uno con su guardia); un panel oculto a medio armar espera al que
## está a la vista y sigue si aquel se libera o se oculta; varios ocultos se turnan una pieza por cuadro con presupuesto 0 y
## comparten el presupuesto por cuadro; dos columnas con su pliegue cada una. Los paneles de verdad (Congreso,
## Comité, Gabinete) van en tests/test_armado_por_partes.gd.

var _fallos := 0


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	await _armador()
	if _fallos == 0:
		print("ARMADOR OK")
	quit(0 if _fallos == 0 else 1)

func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO ARMADOR: ", msg)

func _cuadros(n: int) -> void:
	for i in range(n):
		await process_frame

func _hasta_libre() -> void:
	## Hasta que el armado termine, más los dos cuadros de lo que va con Diferido (la agenda).
	for i in range(3000):
		if not ArmadoPorPartes.ocupado():
			break
		await process_frame
	await _cuadros(2)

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
	await _liberado_a_medio_armar(raiz)
	await _misma_ancla(raiz)
	await _oculto_espera(raiz)
	await _visible_liberado(raiz)
	await _visible_se_oculta(raiz)
	await _tres_ocultos(raiz)
	await _presupuesto_compartido(raiz)
	await _dos_columnas(raiz)
	raiz.queue_free()
	await _cuadros(1)
	_check(_sin_retener(false), "un panel liberado sin entrar nunca al árbol suelta su cola: armador, funciones y lo que nombran se liberan")
	_check(_sin_retener(true), "cancelar() antes de liberar también suelta todo")

func _liberado_a_medio_armar(raiz: Control) -> void:
	## Un panel liberado a medio armar no recibe más piezas. El ancla (caja4) se libera en el mismo cuadro en que el armador
	## retoma, antes que él: lo que lo detiene es que el ancla está por liberarse (aún válida y en el árbol), y la columna (col4,
	## dentro del ancla) no lo está, así que el resguardo de la pieza no basta.
	ArmadoPorPartes.presupuesto_ms = 0.0  # una pieza por cuadro: con 8 ms las cinco llegarían antes de liberarlo
	var caja4 := VBoxContainer.new()
	var col4 := VBoxContainer.new()
	caja4.add_child(col4)
	var d := ArmadoPorPartes.new(10.0, [col4])
	for i in range(5):
		d.poner(col4, func() -> Node:
			var l := Label.new()
			l.custom_minimum_size = Vector2(10, 30)
			return l)
	raiz.add_child(caja4)
	# Los nodos van en el diccionario (no capturados por la función): la función sigue conectada tras liberarlos.
	var al_liberar := {"cuadro": 0, "n": -1, "ocupado": false, "pendientes": 0, "caja": caja4, "col": col4}
	var liberar := func() -> void:  # conectada antes que la corrutina del armador: corre antes que él en cada cuadro
		al_liberar["cuadro"] = int(al_liberar["cuadro"]) + 1
		if int(al_liberar["cuadro"]) == 2:
			al_liberar["n"] = (al_liberar["col"] as Node).get_child_count()
			al_liberar["ocupado"] = ArmadoPorPartes.ocupado()
			al_liberar["pendientes"] = d.pendientes()
			(al_liberar["caja"] as Node).queue_free()
	process_frame.connect(liberar)
	d.seguir(caja4)
	var al_salir := {"n": -1}
	col4.tree_exiting.connect(func() -> void: al_salir["n"] = (al_liberar["col"] as Node).get_child_count())
	await _cuadros(4)
	process_frame.disconnect(liberar)
	al_liberar.erase("caja")
	al_liberar.erase("col")
	ArmadoPorPartes.presupuesto_ms = ArmadoPorPartes.PRESUPUESTO_MS
	var n_al_liberar := int(al_liberar["n"])
	_check(n_al_liberar > 0 and n_al_liberar < 5 and int(al_liberar["pendientes"]) > 0 and bool(al_liberar["ocupado"]), "precondición: col4 queda a medio armar al liberarlo (%d piezas, %d en cola)" % [n_al_liberar, int(al_liberar["pendientes"])])
	_check(int(al_salir["n"]) == n_al_liberar, "un panel liberado a medio armar no recibe más piezas (%d al liberarlo, %d al salir)" % [n_al_liberar, int(al_salir["n"])])
	_check(d.pendientes() == 0, "un panel liberado antes de terminar no arma más: su cola queda vacía (%d)" % d.pendientes())
	_check(not ArmadoPorPartes.ocupado(), "tras liberarlo a medio armar, ocupado() vuelve a false (la corrutina terminó sin errores)")

func _columna_con(n: int, pre: String) -> Array:
	## [columna, armador] con n piezas de 30 px y pliegue de 10 px: una en el acto y el resto en la cola.
	var col := VBoxContainer.new()
	var a := ArmadoPorPartes.new(10.0, [col])
	for i in range(n):
		a.poner(col, func() -> Node:
			var l := Label.new()
			l.name = "%s%d" % [pre, i]
			l.custom_minimum_size = Vector2(10, 30)
			return l)
	return [col, a]

func _misma_ancla(raiz: Control) -> void:
	## Dos armadores con la misma ancla: cada uno tiene su guardia (antes el segundo reemplazaba el del primero, que al soltarse le
	## vaciaba la cola) y los dos arman todas sus piezas.
	var caja := VBoxContainer.new()
	var x := _columna_con(6, "A")
	var y := _columna_con(6, "B")
	caja.add_child(x[0])
	caja.add_child(y[0])
	raiz.add_child(caja)
	(x[1] as ArmadoPorPartes).seguir(caja)
	(y[1] as ArmadoPorPartes).seguir(caja)
	await _hasta_libre()
	_check((x[0] as Node).get_child_count() == 6 and (y[0] as Node).get_child_count() == 6, "misma ancla: los dos armadores arman todas sus piezas (%d y %d de 6)" % [(x[0] as Node).get_child_count(), (y[0] as Node).get_child_count()])
	_check(caja.get_meta_list().filter(func(m: StringName) -> bool: return String(m).begins_with(ArmadoPorPartes.META_GUARDIA)).is_empty(), "misma ancla: al terminar no quedan guardias en el ancla")
	caja.queue_free()
	await _cuadros(1)

func _oculto_espera(raiz: Control) -> void:
	## Presupuesto compartido: un panel oculto que aún se arma espera mientras se arma uno a la vista, y sigue cuando aquel termina.
	ArmadoPorPartes.presupuesto_ms = 0.0
	var o := _columna_con(6, "O")
	var v := _columna_con(4, "V")
	(o[0] as Control).visible = false
	raiz.add_child(o[0])
	raiz.add_child(v[0])
	(o[1] as ArmadoPorPartes).seguir(o[0])
	(v[1] as ArmadoPorPartes).seguir(v[0])
	await _cuadros(2)
	_check((o[0] as Node).get_child_count() == 1 and (v[0] as Node).get_child_count() == 3, "oculto espera: mientras el panel a la vista se arma, el oculto no avanza (%d y %d)" % [(o[0] as Node).get_child_count(), (v[0] as Node).get_child_count()])
	await _hasta_libre()
	ArmadoPorPartes.presupuesto_ms = ArmadoPorPartes.PRESUPUESTO_MS
	_check((o[0] as Node).get_child_count() == 6 and (v[0] as Node).get_child_count() == 4, "oculto espera: al final los dos están completos (%d y %d)" % [(o[0] as Node).get_child_count(), (v[0] as Node).get_child_count()])
	(o[0] as Node).queue_free()
	(v[0] as Node).queue_free()
	await _cuadros(1)

func _visible_liberado(raiz: Control) -> void:
	## Presupuesto 0: se libera el panel a la vista a medio armar; el oculto que esperaba sigue, termina y ocupado() vuelve a false.
	ArmadoPorPartes.presupuesto_ms = 0.0
	var o := _columna_con(5, "O")
	var v := _columna_con(6, "V")
	(o[0] as Control).visible = false
	raiz.add_child(o[0])
	raiz.add_child(v[0])
	(o[1] as ArmadoPorPartes).seguir(o[0])
	(v[1] as ArmadoPorPartes).seguir(v[0])
	await _cuadros(2)
	_check((o[0] as Node).get_child_count() == 1 and (v[0] as Node).get_child_count() < 6, "visible liberado: precondición, el visible a medio armar y el oculto esperando (%d y %d)" % [(o[0] as Node).get_child_count(), (v[0] as Node).get_child_count()])
	(v[0] as Node).queue_free()
	await _hasta_libre()
	ArmadoPorPartes.presupuesto_ms = ArmadoPorPartes.PRESUPUESTO_MS
	_check((o[0] as Node).get_child_count() == 5, "visible liberado: el oculto termina (%d de 5)" % (o[0] as Node).get_child_count())
	_check(not ArmadoPorPartes.ocupado(), "visible liberado: ocupado() vuelve a false")
	(o[0] as Node).queue_free()
	await _cuadros(1)

func _visible_se_oculta(raiz: Control) -> void:
	## Presupuesto 0: se oculta el panel a la vista a medio armar; el oculto que esperaba avanza (los dos, por turnos) y terminan.
	ArmadoPorPartes.presupuesto_ms = 0.0
	var o := _columna_con(5, "O")
	var v := _columna_con(6, "V")
	(o[0] as Control).visible = false
	raiz.add_child(o[0])
	raiz.add_child(v[0])
	(o[1] as ArmadoPorPartes).seguir(o[0])
	(v[1] as ArmadoPorPartes).seguir(v[0])
	await _cuadros(2)
	_check((o[0] as Node).get_child_count() == 1, "visible se oculta: precondición, el oculto espera (%d)" % (o[0] as Node).get_child_count())
	(v[0] as Control).visible = false
	await _cuadros(4)
	_check((o[0] as Node).get_child_count() > 1, "visible se oculta: el oculto que esperaba avanza (%d)" % (o[0] as Node).get_child_count())
	await _hasta_libre()
	ArmadoPorPartes.presupuesto_ms = ArmadoPorPartes.PRESUPUESTO_MS
	_check((o[0] as Node).get_child_count() == 5 and (v[0] as Node).get_child_count() == 6, "visible se oculta: los dos terminan (%d y %d)" % [(o[0] as Node).get_child_count(), (v[0] as Node).get_child_count()])
	(o[0] as Node).queue_free()
	(v[0] as Node).queue_free()
	await _cuadros(1)

func _tres_ocultos(raiz: Control) -> void:
	## Presupuesto 0 y tres paneles ocultos, ninguno a la vista: una sola pieza por cuadro entre los tres (antes, una cada uno),
	## por turnos (todos avanzan, no uno tras otro), y todos terminan.
	ArmadoPorPartes.presupuesto_ms = 0.0
	var cols: Array = []
	for k in range(3):
		var x := _columna_con(5, "T%d_" % k)
		(x[0] as Control).visible = false
		raiz.add_child(x[0])
		cols.append(x[0])
		(x[1] as ArmadoPorPartes).seguir(x[0])
	var total := func() -> int: return cols.reduce(func(acc: int, c: Node) -> int: return acc + c.get_child_count(), 0)
	var antes: int = total.call()
	var max_por_cuadro := 0
	var cuadros := 0
	var tras_tres: Array = []
	while ArmadoPorPartes.ocupado() and cuadros < 100:
		await process_frame
		cuadros += 1
		var ahora: int = total.call()
		max_por_cuadro = maxi(max_por_cuadro, ahora - antes)
		antes = ahora
		if cuadros == 3:
			tras_tres = cols.map(func(c: Node) -> int: return c.get_child_count())
	ArmadoPorPartes.presupuesto_ms = ArmadoPorPartes.PRESUPUESTO_MS
	_check(max_por_cuadro == 1, "tres ocultos: una pieza por cuadro entre todos (hasta %d en un cuadro)" % max_por_cuadro)
	_check(tras_tres == [2, 2, 2], "tres ocultos: se turnan, cada uno avanzó una pieza en los tres primeros cuadros (%s)" % str(tras_tres))
	_check(cols.all(func(c: Node) -> bool: return c.get_child_count() == 5) and not ArmadoPorPartes.ocupado(), "tres ocultos: todos terminan (%s)" % str(cols.map(func(c: Node) -> int: return c.get_child_count())))
	for c: Node in cols:
		c.queue_free()
	await _cuadros(1)

func _presupuesto_compartido(raiz: Control) -> void:
	## Con el presupuesto de verdad (8 ms) y piezas de 2 ms, tres ocultos no suman 8 ms cada uno: entre todos, a lo más 4 piezas
	## antes de agotarlo más la segura del turno, 5 (sin turnos, 6; sin presupuesto compartido, 12). La carga solo baja la cuenta: tope estricto de 5.
	var cols: Array = []
	for k in range(3):
		var col := VBoxContainer.new()
		col.visible = false
		var a := ArmadoPorPartes.new(10.0, [col])
		for i in range(8):
			a.poner(col, func() -> Node:
				OS.delay_usec(2000)
				var l := Label.new()
				l.custom_minimum_size = Vector2(10, 30)
				return l)
		raiz.add_child(col)
		cols.append(col)
		a.seguir(col)
	var total := func() -> int: return cols.reduce(func(acc: int, c: Node) -> int: return acc + c.get_child_count(), 0)
	var antes: int = total.call()
	var max_por_cuadro := 0
	var cuadros := 0
	while ArmadoPorPartes.ocupado() and cuadros < 100:
		await process_frame
		cuadros += 1
		var ahora: int = total.call()
		max_por_cuadro = maxi(max_por_cuadro, ahora - antes)
		antes = ahora
	_check(max_por_cuadro >= 1 and max_por_cuadro <= 5, "presupuesto compartido: piezas de 2 ms, a lo más 5 por cuadro entre tres armados (%d)" % max_por_cuadro)
	_check(cols.all(func(c: Node) -> bool: return c.get_child_count() == 8), "presupuesto compartido: todos terminan")
	for c: Node in cols:
		c.queue_free()
	await _cuadros(1)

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
