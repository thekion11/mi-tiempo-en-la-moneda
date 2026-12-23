extends SceneTree
## Vida de la interfaz: pantalla de fin por actos (ActosFin), aviso que se desliza (Toast), interruptor, distintivos e íconos
## (VidaIconos). Estado final exacto, apagado inmediato, «Reducir movimiento» sin desplazar ni escalar, y un toque que termina el acto.

var _fallos := 0
var _datos: Dictionary
var _tintas: Array = []  # opacidades de reposo de la pantalla sin animaciones (hay notas a media tinta)


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO VIDA: ", msg)
		_fallos += 1


func _esperar(seg: float) -> void:
	await create_timer(seg).timeout
	for i in range(3):
		await process_frame


func _init() -> void:
	_correr.call_deferred()


func _fin(etapa: String, aprobacion: float = 60.0) -> PantallaFin:
	var m := AyudaV2.gobierno(_datos, 11)
	m.estado.etapa = etapa
	m.estado.resultado_final = {"aprobacion": aprobacion, "puntaje": 1234, "voto_final": 41.0}
	var f := PantallaFin.new()
	f.motor = m
	f.datos = _datos
	f.size = Vector2(390, 844)
	root.add_child(f)
	return f


func _escalas(raiz: Node) -> Array:
	## Controles de la pantalla fuera de su estado de reposo (la ilustración tiene su propia escala final).
	return raiz.find_children("*", "Control", true, false).filter(func(n: Node) -> bool:
		var c := n as Control
		return c.name != "Ilustracion" and (not c.scale.is_equal_approx(Vector2.ONE) or (not _tintas.has(snappedf(c.modulate.a, 0.001)) and not c.has_meta("_halo_panel") and not (c.get_parent() is Button))))


func _final_exacto(f: PantallaFin, caso: String) -> void:
	_check(_escalas(f).is_empty(), "%s: todo queda opaco y a escala 1 (%s)" % [caso, _escalas(f).slice(0, 3)])
	var img := f.find_child("Ilustracion", true, false) as Control
	_check(img == null or is_zero_approx(img.position.y), "%s: la ilustración vuelve a su lugar" % caso)
	var s := f.find_child("SelloPuntaje", true, false) as Control
	if f.motor.estado.etapa != "derrota_electoral":
		_check(s != null and is_equal_approx(s.rotation_degrees, ActosFin.GIRO_SELLO), "%s: el sello queda girado" % caso)
		_check(s != null and (s.find_children("*", "Label", true, false)[0] as Label).text == "1.234", "%s: el sello dice el puntaje" % caso)
	else:
		_check(s == null, "%s: sin puntaje no hay sello" % caso)


func _correr() -> void:
	_datos = Datos.cargar_todo()
	# 1) Apagado: estado final en el primer cuadro.
	Movimiento.forzado = 0
	for e in ["fin_mandato", "crisis", "derrota_electoral"]:
		var f0 := _fin(e)
		for c: Control in f0.find_children("*", "Control", true, false):
			if not _tintas.has(snappedf(c.modulate.a, 0.001)) and c.modulate.a >= 0.5:
				_tintas.append(snappedf(c.modulate.a, 0.001))
		_final_exacto(f0, "apagado " + e)
		_check(f0.find_children("*", "Particulas", true, false).is_empty() and f0._actos._pendientes.is_empty(), "apagado: sin partículas ni nada por animar")
		f0.queue_free()
	var t := Toast.new()
	root.add_child(t)
	t.mostrar("Aviso")
	_check(t.visible and t.modulate.a == 1.0 and t.position == Vector2(20, 112), "apagado: el aviso aparece en su lugar")
	var cb := CheckButton.new()
	Interruptor.aplicar(cb)
	root.add_child(cb)
	var encendido := cb.get_theme_icon("checked")
	var apagado := cb.get_theme_icon("unchecked")
	cb.button_pressed = true
	_check(cb.get_theme_icon("checked") == encendido and encendido != apagado, "apagado: el interruptor cambia al instante")

	# 2) Encendido: anima, los botones responden desde el inicio y termina exacto.
	Movimiento.forzado = 1
	var f := _fin("fin_mandato")
	var titular := f.find_child("Titular", true, false) as Label
	_check(titular.modulate.a < 0.1 and titular.text == "Fin del mandato", "el título entra animado y su texto ya está puesto")
	_check(f.find_children("*", "Particulas", true, false).size() == 1, "un buen final trae confeti")
	_check(f._actos.mouse_filter == Control.MOUSE_FILTER_IGNORE, "la puesta en escena no recibe toques")
	var pulsado := [false]
	f.otra_vez.connect(func() -> void: pulsado[0] = true)
	for b: Button in f.find_children("*", "Button", true, false):
		if b.text == "Volver al inicio":
			_check(b.mouse_filter == Control.MOUSE_FILTER_STOP and not b.disabled and b.is_visible_in_tree() and b.modulate.a == 1.0, "el botón del pie está disponible desde el primer cuadro")
			b.pressed.emit()
	_check(pulsado[0], "el botón del pie funciona durante la entrada")
	await _esperar(3.2)
	_final_exacto(f, "encendido")
	f.queue_free()
	var fs := _fin("fin_mandato")  # un toque termina el acto en curso
	await process_frame
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	fs._actos._input(ev)
	_final_exacto(fs, "saltado")
	_check(fs._actos._confeti.duracion == 0.0, "al saltar deja de caer confeti nuevo")
	var barra_v := fs._actos._lista.get_v_scroll_bar()  # lo de más abajo se anima al verse y también termina exacto
	await process_frame
	fs._actos._lista.scroll_vertical = int(barra_v.max_value)
	_check(fs._actos._pendientes.is_empty(), "al llegar al final de la lista no queda nada por animar")
	await _esperar(1.6)
	_final_exacto(fs, "recorrido")
	var graf := fs.find_children("*", "GraficoMandato", true, false)[0] as GraficoMandato
	_check(is_equal_approx(float(graf.get_meta("avance", 1.0)), 1.0), "la curva del mandato queda completa (%s)" % graf.get_meta("avance", "sin meta"))
	fs.queue_free()
	var fv := _fin("fin_mandato")  # saltar justo cuando empieza a revisarse lo de abajo: ese acto también se puede saltar
	var pie := fv.find_child("Titular", true, false) as Control
	fv._actos.al_ver(pie, func() -> void: fv._actos.entrar(pie, 0.0, 0.5))
	await process_frame
	fv._actos._input(ev)
	fv._actos._input(ev)
	_final_exacto(fv, "saltado dos veces")
	fv.queue_free()
	var motas := Particulas.new()
	root.add_child(motas)
	motas.hide()
	var t0 := motas._t
	await _esperar(0.1)
	_check(motas._t == t0, "las motas escondidas no gastan cuadros")
	motas.show()
	await _esperar(0.1)
	_check(motas._t > t0, "a la vista vuelven a moverse")
	motas.queue_free()
	var fd := _fin("derrota_electoral")
	_check(fd._actos._confeti != null and fd._actos._confeti.estilo == "ceniza", "la derrota deja caer ceniza, no confeti")
	fd.queue_free()  # liberar a medio camino no debe dar errores
	var fb := _fin("fin_mandato", 12.0)
	_check(fb._actos._confeti == null, "un mandato con baja aprobación termina sobrio, sin confeti")
	fb.queue_free()
	t.mostrar("Primero")
	await _esperar(0.05)
	t.mostrar("Segundo")  # uno encima del otro no acumula desplazamiento
	await _esperar(0.4)
	_check(t.visible and t.modulate.a == 1.0 and t.position.is_equal_approx(Vector2(20, 112)), "el aviso se asienta en su lugar (%s)" % t.position)
	await _esperar(Toast.duracion() + 0.2)
	_check(not t.visible and t.position.is_equal_approx(Vector2(20, 112)) and t.modulate.a == 1.0, "el aviso se va y queda listo para el siguiente")
	cb.button_pressed = false
	_check(cb.get_theme_icon("unchecked") != apagado, "la perilla parte a medio camino")
	cb.button_pressed = true
	cb.button_pressed = false
	await _esperar(0.35)
	_check(cb.get_theme_icon("unchecked") == apagado and cb.get_theme_icon("checked") == encendido, "tras cambios rápidos el interruptor termina en sus dibujos finales")
	var nav := Barras.nav(func(_p: String) -> void: pass, false, "", Callable(), "Gabinete", "comite")
	root.add_child(nav)
	var b_nav := Barras.boton_nav(nav, "comite")
	var d := Label.new()
	d.text = "3"
	b_nav.add_child(d)
	VidaIconos.atencion(d)
	await _esperar(0.15)
	_check(d.scale.x > 1.0, "el distintivo late")
	await _esperar(1.9)
	var ic := b_nav.find_children("*", "Icono", true, false)[0] as Control
	_check(d.scale == Vector2.ONE and ic.scale.is_equal_approx(Vector2.ONE) and is_equal_approx(float(b_nav.get_meta("filo")), 1.0), "distintivo, ícono y filo de la pestaña terminan quietos")

	# 3) «Reducir movimiento»: solo fundidos.
	Ajustes.reducir = true
	var fr := _fin("fin_mandato")
	await process_frame
	var quietos := fr.find_children("*", "Control", true, false).filter(func(n: Node) -> bool: return n.name != "Ilustracion" and (n as Control).scale != Vector2.ONE)
	_check(quietos.is_empty() and fr.find_children("*", "Particulas", true, false).is_empty(), "reducido: nada escala ni hay partículas (%s)" % [quietos.slice(0, 3)])
	_check((fr.find_child("SelloPuntaje", true, false) as Control).rotation_degrees < ActosFin.GIRO_SELLO + 0.01, "reducido: el sello no gira")
	await _esperar(1.0)
	_final_exacto(fr, "reducido")
	fr.queue_free()
	var hijos := root.get_child_count()
	Particulas.lanzar(self, "metas", 5, 0.5)
	await _esperar(0.05)
	_check(root.find_children("*", "Particulas", true, false).is_empty(), "reducido: el confeti no deja un nodo colgado de la raíz (%d hijos antes)" % hijos)
	t.mostrar("Reducido")
	_check(t.position == Vector2(20, 112), "reducido: el aviso no se desliza")
	cb.button_pressed = true
	_check(cb.get_theme_icon("checked") == encendido, "reducido: el interruptor no se desliza")
	Ajustes.reducir = false
	Movimiento.forzado = -1
	if _fallos == 0:
		print("ANIMAR VIDA OK")
	quit(1 if _fallos > 0 else 0)
