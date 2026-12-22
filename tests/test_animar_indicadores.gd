extends SceneTree
## Indicadores vivos (CifraViva): la primera pintura no cuenta ni inventa variaciones, repintar no repite, dos cambios seguidos terminan
## en el último, subir el riesgo o el rival es malo, lo tapado espera; apagado todo es inmediato y con «Reducir movimiento» nada se desplaza.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _esperar(seg: float) -> void:
	await create_timer(seg).timeout
	for i in range(3):
		await process_frame


func _init() -> void:
	_correr.call_deferred()


func _flotantes(c: Node) -> Array:
	return c.find_children("*", "Label", true, false).filter(func(n: Label) -> bool: return n.top_level and not n.get_parent().is_queued_for_deletion())


func _correr() -> void:
	var reducir := Ajustes.reducir
	Ajustes.reducir = false
	var datos := Datos.cargar_todo()
	var m := AyudaV2.gobierno(datos, 9, [])
	var est := m.estado
	est.indicadores["fiscal"] = 60.0
	est.indicadores["aprobacion"] = 41.4
	_check(CifraViva.conviene("aprobacion", 1.0) and not CifraViva.conviene("riesgo_ejecucion", 1.0) and CifraViva.conviene("riesgo_ejecucion", -1.0) and not CifraViva.conviene("rival", 1.0), "subir el riesgo o el rival es malo")

	# 1) Apagado: inmediato y sin adornos.
	Movimiento.forzado = 0
	var r0 := {}
	var cab0 := Barras.cabecera(r0)
	root.add_child(cab0)
	Barras.pintar_chips(r0, est, 30.0)
	est.indicadores["aprobacion"] = 44.6
	Barras.pintar_chips(r0, est, 30.0)
	var l0: Label = r0["chips"]["aprobacion"]
	var chip0: Control = l0.get_parent().get_parent()
	_check(l0.text == "45" and is_equal_approx(float(chip0.get_meta("frac")), 0.45) and chip0.modulate == Color.WHITE and _flotantes(chip0).is_empty(), "apagado: valor y barra finales al instante, sin destello ni cifra flotante")
	var g0 := Control.new()
	CifraViva.trazar(g0)
	_check(is_equal_approx(float(g0.get_meta("avance")), 1.0) and g0.get_child_count() == 0, "apagado: el gráfico está completo")
	g0.free()
	cab0.queue_free()

	# 2) Encendido.
	Movimiento.forzado = 1
	var capa := Control.new()
	capa.size = root.get_visible_rect().size
	capa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var r := {"capa": capa}
	var cab := Barras.cabecera(r)
	cab.size.x = 390.0
	root.add_child(cab)
	root.add_child(capa)
	Barras.pintar_chips(r, est, 30.0)
	var l: Label = r["chips"]["aprobacion"]
	var chip: Control = l.get_parent().get_parent()
	await _esperar(0.05)
	_check(l.text == "45" and is_equal_approx(float(chip.get_meta("frac")), 0.45) and _flotantes(chip).is_empty() and chip.modulate == Color.WHITE, "la primera pintura aparece en su valor: sin contar, sin llenarse desde cero y sin variación")
	est.indicadores["aprobacion"] = 60.6
	Barras.pintar_chips(r, est, 30.0)
	_check(l.text == "45", "la cuenta parte del valor anterior (%s)" % l.text)
	await _esperar(0.1)
	var rect := chip.get_rect()
	_check(int(l.text) >= 45 and int(l.text) < 61 and float(chip.get_meta("frac")) < 0.61, "a medio camino (%s)" % l.text)
	_check(_flotantes(chip).size() == 1 and (_flotantes(chip)[0] as Label).text == "+16,0", "la variación exacta flota junto al chip")
	_check(chip.modulate.g > chip.modulate.r, "sube la aprobación: destello verde")
	est.indicadores["aprobacion"] = 50.2  # segundo cambio antes de terminar el primero
	Barras.pintar_chips(r, est, 30.0)
	Barras.pintar_chips(r, est, 30.0)  # y un repintado sin cambios a mitad de la cuenta
	await _esperar(0.05)
	_check(_flotantes(chip).size() == 1 and (_flotantes(chip)[0] as Label).text == "−10,4" and chip.modulate.r > chip.modulate.g, "el segundo cambio reemplaza la cifra flotante y destella en coral")
	await _esperar(1.4)
	_check(l.text == "50" and is_equal_approx(float(chip.get_meta("frac")), 0.5) and chip.modulate == Color.WHITE and _flotantes(chip).is_empty() and chip.get_rect() == rect, "termina exacto en el último valor, sin restos y sin mover el chip (%s)" % l.text)
	Barras.pintar_chips(r, est, 30.0)
	await _esperar(0.05)
	_check(l.text == "50" and _flotantes(chip).is_empty() and chip.modulate == Color.WHITE, "repintar lo mismo no repite la animación")

	# 3) Tapado por una pantalla: espera y muestra la suma al destaparse.
	var telon := Control.new()
	telon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	capa.add_child(telon)
	est.indicadores["aprobacion"] = 51.2
	Barras.pintar_chips(r, est, 30.0)
	await _esperar(0.05)
	est.indicadores["aprobacion"] = 53.7
	est.indicadores["capital"] = est.ind("capital") - 4.0  # dos chips esperan a la misma pantalla
	Barras.pintar_chips(r, est, 30.0)
	await _esperar(0.7)
	_check(l.text == "54" and _flotantes(chip).is_empty(), "tapado: la cifra ya está al día y nada flota sobre la pantalla que tapa")
	telon.queue_free()
	await _esperar(0.05)
	_check(_flotantes(chip).size() == 1 and (_flotantes(chip)[0] as Label).text == "+3,5", "al destaparse flota la suma de los cambios")
	_check(_flotantes(r["chips"]["capital"].get_parent().get_parent()).size() == 1, "cada chip tapado muestra la suya")
	await _esperar(1.3)
	var aviso := Toast.new()
	capa.add_child(aviso)
	aviso.position = Vector2(0.0, chip.get_global_rect().end.y)
	aviso.mostrar("Aviso")
	est.indicadores["aprobacion"] = 57.0
	Barras.pintar_chips(r, est, 30.0)
	await _esperar(0.05)
	_check(_flotantes(chip).is_empty() and chip.modulate != Color.WHITE, "con un aviso abierto debajo solo destella: la variación no cae sobre su texto")
	aviso.free()
	await _esperar(0.6)

	# 4) Pasar a oposición cambia el chip Fiscal por el del rival: no es una variación.
	var f: Label = r["chips"]["fiscal"]
	var chip_f: Control = f.get_parent().get_parent()
	est.etapa = "oposicion"
	est.indicadores["rival"] = 35.0
	Barras.pintar_chips(r, est, 30.0)
	await _esperar(0.05)
	_check(f.text == "35" and _flotantes(chip_f).is_empty(), "de «Fiscal» a «Rival» no se anuncia una variación")
	est.indicadores["rival"] = 38.0
	Barras.pintar_chips(r, est, 30.0)
	await _esperar(0.05)
	_check(_flotantes(chip_f).size() == 1 and chip_f.modulate.r > chip_f.modulate.g, "si el rival sube, el destello es coral")

	# 5) Lo que se rehace recuerda por clave y por partida.
	var fmt := func(x: float) -> String: return Tema.dec(x)
	var a := Label.new()
	root.add_child(a)
	CifraViva.rehecha(a, m, "x", 10.0, fmt)
	_check(a.text == "10,0", "primera vez: sin cuenta")
	var b := Label.new()
	root.add_child(b)
	CifraViva.rehecha(b, m, "x", 12.0, fmt, "riesgo_ejecucion")
	_check(b.text == "10,0" and b.modulate.r > b.modulate.g, "al rehacerse cuenta desde lo que se veía (%s) y subir el riesgo es coral" % b.text)
	await _esperar(0.7)
	_check(b.text == "12,0", "y termina exacta")
	var c := Label.new()
	root.add_child(c)
	CifraViva.rehecha(c, AyudaV2.gobierno(datos, 10, []), "x", 30.0, fmt)
	_check(c.text == "30,0" and c.modulate == Color.WHITE, "otra partida no hereda la cifra anterior")
	var sc := ScrollContainer.new()
	sc.size = Vector2(200, 60)
	root.add_child(sc)
	var alto := Control.new()
	alto.custom_minimum_size = Vector2(180, 400)
	sc.add_child(alto)
	var lejos := Label.new()
	lejos.position = Vector2(0, 300)
	alto.add_child(lejos)
	await _esperar(0.05)
	CifraViva._flotar(lejos, 1.0, true)
	_check(_flotantes(lejos).is_empty(), "fuera de la ventana de una lista no flota nada")
	lejos.position.y = 10.0
	CifraViva._flotar(lejos, 1.0, true)
	_check(_flotantes(lejos).size() == 1, "dentro de la ventana sí")
	sc.free()
	_check(CifraViva.es_nuevo("p", 5) and not CifraViva.es_nuevo("p", 5) and CifraViva.es_nuevo("p", 6), "el mismo informe no repite su animación")
	var linea := PackedVector2Array([Vector2(0, 0), Vector2(10, 0), Vector2(20, 10)])
	_check(CifraViva.recorte(linea, 1.0) == linea and CifraViva.recorte(linea, 0.75)[2] == Vector2(15, 5) and CifraViva.recorte(linea, 0.0).size() == 2, "el trazo se corta con la punta interpolada")
	for i in range(3):  # el informe se arma completo en los dos modos
		Movimiento.forzado = i % 2
		var ui := InformeEconomico.crear(m.economia.informe())
		root.add_child(ui)
		await _esperar(0.05)
		ui.free()
	Movimiento.forzado = 1

	# 6) «Reducir movimiento»: la cifra flotante no se desplaza y nada cambia de tamaño.
	Ajustes.reducir = true
	est.etapa = "gobierno"
	est.indicadores["fiscal"] = 35.0
	Barras.pintar_chips(r, est, 30.0)
	await _esperar(0.05)
	est.indicadores["fiscal"] = 25.0  # cruza el umbral crítico
	Barras.pintar_chips(r, est, 30.0)
	await _esperar(0.05)
	var fl := _flotantes(chip_f)
	_check(fl.size() == 1 and chip_f.scale == Vector2.ONE, "reducido: hay aviso sin latido")
	if fl.size() == 1:
		var y0 := (fl[0] as Label).global_position.y
		await _esperar(0.3)
		_check(is_equal_approx((fl[0] as Label).global_position.y, y0) and chip_f.scale == Vector2.ONE, "reducido: la cifra flotante no sube")
	await _esperar(1.2)
	_check(f.text == "25" and is_equal_approx(float(chip_f.get_meta("frac")), 0.25) and chip_f.modulate == Color.WHITE, "reducido: termina en el estado final")

	# 7) Liberar a mitad de la animación no deja errores.
	est.indicadores["fiscal"] = 70.0
	Barras.pintar_chips(r, est, 30.0)
	cab.free()
	capa.free()
	await _esperar(0.3)
	Movimiento.forzado = -1
	Ajustes.reducir = reducir
	print("OK: indicadores vivos" if _fallos == 0 else "FALLOS: %d" % _fallos)
	quit(1 if _fallos > 0 else 0)
