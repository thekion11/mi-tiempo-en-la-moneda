extends SceneTree
## Botones compartidos (24-dic-2026): estados (reposo, ratón, presionado, foco, deshabilitado), confirmación breve y halo, con las
## animaciones encendidas, apagadas y con «Reducir movimiento»; un botón liberado a media animación; y el mismo tamaño mínimo siempre.

const FONDOS: Array[Color] = [Tema.PANEL, Tema.ROJO, Tema.ORO, Tema.CREMA, Tema.OCEANO, Tema.SUBE, Tema.BAJA, FilasUI.HONDO]

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _luz(c: Color) -> float:
	var f := func(x: float) -> float: return x / 12.92 if x <= 0.04045 else pow((x + 0.055) / 1.055, 2.4)
	return 0.2126 * float(f.call(c.r)) + 0.7152 * float(f.call(c.g)) + 0.0722 * float(f.call(c.b))


func _contraste(a: Color, b: Color) -> float:
	var x := _luz(a)
	var y := _luz(b)
	return (maxf(x, y) + 0.05) / (minf(x, y) + 0.05)


func _ecos(n: Node) -> int:
	return n.find_children("*", "EcoBoton", true, false).filter(func(e: Node) -> bool: return not e.is_queued_for_deletion()).size()


func _tocar(b: Button) -> void:
	b.button_down.emit()
	b.pressed.emit()
	b.button_up.emit()


func _nuevo(vista: Control, texto: String = "Asignar") -> Button:
	var b := Tema.boton(texto, Tema.PANEL)
	b.position = Vector2(60, 200)
	Movimiento.presion(b)
	Movimiento.sobrevolar(b)
	vista.add_child(b)
	b.size = Vector2(200, 52)
	return b


func _estados() -> void:
	var piezas := {"secundario": Tema.boton_secundario("Volver"), "principal": Barras.boton_jugar(), "redondo": Barras.boton_redondo("map"),
		"fila": FilasUI.fila_boton([["Perú", 13, Tema.TEXTO, true]], FilasUI.HONDO, 52.0)}
	var tarjeta := Button.new()
	Tema.estilo_tarjeta(tarjeta)
	piezas["tarjeta"] = tarjeta
	for f in FONDOS:
		piezas["liso " + f.to_html()] = Tema.boton("Cerrar", f)
		var col := Button.new()
		Tema.colorear(col, f, Tema.TEXTO, 14, Tema.ORO, 1)
		piezas["elegido " + f.to_html()] = col
	for k: String in piezas:
		var b: Button = piezas[k]
		root.add_child(b)
		var base := b.get_theme_stylebox("normal").get_minimum_size()
		for e: String in ["hover", "pressed", "disabled"]:
			_check(b.get_theme_stylebox(e).get_minimum_size().is_equal_approx(base), "%s: «%s» mide lo mismo que en reposo" % [k, e])
			_check(b.get_theme_stylebox(e) != b.get_theme_stylebox("normal"), "%s: «%s» se distingue del reposo" % [k, e])
		_check(b.get_theme_stylebox("pressed").content_margin_top > b.get_theme_stylebox("normal").content_margin_top, "%s: al presionar, el texto baja" % k)
		var apagado := b.get_theme_stylebox("disabled")
		if apagado is StyleBoxFlat and k != "fila":
			var fondo := Tema.OCEANO.blend((apagado as StyleBoxFlat).bg_color)
			var c := _contraste(b.get_theme_color("font_disabled_color"), fondo)
			_check(c >= 4.5, "%s: deshabilitado se lee (%.2f:1)" % [k, c])
		b.free()
	_check(_contraste(Tema.TEXTO_SUAVE, EstiloBoton.apagar(Color("#D65545"))) >= 4.5, "principal: deshabilitado se lee")
	Disposicion.escritorio = true
	var foco := Tema.boton("Con foco", Tema.PANEL)
	_check(foco.get_theme_stylebox("focus") is StyleBoxFlat, "en escritorio el foco de teclado se ve")
	Disposicion.escritorio = false
	foco.free()


func _pestanas() -> void:
	## Gestión: al rehacerse el panel, la pestaña elegida sigue a la vista; y con letra ×1,5 su nombre cabe entero.
	var m := AyudaV2.gobierno(Datos.cargar_todo(), 7)
	for i in range(14):
		m.terminar_turno()
	var letra := Ajustes.tamano_letra
	var previa := PanelGestion.pestana
	for t: int in [0, 3]:
		Ajustes.tamano_letra = t
		PanelGestion.pestana = "nombramientos"
		var g := PanelGestion.crear(m, func(_x: String) -> void: pass, func() -> void: pass)
		g.size = Vector2(334, 560)
		root.add_child(g)
		for i in range(4):
			await process_frame
		var activa := g.find_child("PestanaActiva", true, false) as Button
		var zona := (g.find_child("PestanasGestion", true, false) as Control).get_global_rect()
		_check(activa != null and zona.grow(1.0).encloses(Rect2(activa.global_position, Vector2(activa.size.x, 1.0))), "letra %d: la pestaña elegida queda a la vista" % t)
		for b: Button in g.find_child("PestanasGestion", true, false).find_children("*", "Button", true, false) + g.find_child("FilaHojasGestion", true, false).find_children("*", "Button", true, false):
			var w := b.get_theme_font("font").get_string_size(Idioma.t(b.text), HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x
			_check(b.size.x - b.get_theme_stylebox("normal").get_minimum_size().x >= w - 1.0, "letra %d: «%s» cabe entero (%.0f de %.0f)" % [t, b.text, b.size.x, w])
		g.free()
	Ajustes.tamano_letra = letra
	PanelGestion.pestana = previa


func _correr() -> void:
	_estados()
	var vista := Control.new()
	vista.size = Vector2(390, 844)
	var raiz := Control.new()
	root.add_child(raiz)
	raiz.add_child(vista)
	# --- apagado: estado final, sin nodos de más
	Movimiento.forzado = 0
	var b0 := _nuevo(vista)
	_tocar(b0)
	b0.mouse_entered.emit()
	await process_frame
	_check(b0.scale == Vector2.ONE and b0.self_modulate == Color.WHITE and _ecos(raiz) == 0, "apagado: el botón no cambia ni deja eco")
	Movimiento.halo(b0)
	_check(not b0.has_meta("_halo_panel"), "apagado: sin halo")
	b0.free()
	# --- encendido
	Movimiento.forzado = 1
	var b := _nuevo(vista)
	var minimo := b.get_combined_minimum_size()
	var sitio := b.position
	b.button_down.emit()
	await create_timer(Movimiento.RAPIDO + 0.06).timeout
	_check(is_equal_approx(b.scale.x, Movimiento.HUNDIDO), "presionado se hunde (%s)" % b.scale)
	_check(b.position == sitio and b.size == Vector2(200, 52) and b.get_combined_minimum_size() == minimo, "hundido conserva sitio y mínimo")
	b.pressed.emit()
	b.button_up.emit()
	await process_frame
	await process_frame
	_check(_ecos(raiz) == 1, "al completar el toque hay un eco (%d)" % _ecos(raiz))
	for i in range(5):
		_tocar(b)
	await process_frame
	await process_frame
	_check(_ecos(raiz) <= 1, "tocar rápido no acumula ecos (%d)" % _ecos(raiz))
	await create_timer(0.6).timeout
	_check(b.scale.is_equal_approx(Vector2.ONE) and _ecos(raiz) == 0, "todo vuelve a su sitio (%s)" % b.scale)
	b.button_down.emit()  # toque muy corto: igual alcanza a hundirse
	b.button_up.emit()
	var menor := 1.0
	for i in range(20):
		await process_frame
		menor = minf(menor, b.scale.x)
		if menor < 0.96:
			break
	_check(menor < 0.98, "un toque muy corto también se hunde (%.3f)" % menor)
	b.size = Vector2(200, 52)
	b.mouse_entered.emit()
	_tocar(b)
	await create_timer(0.6).timeout
	_check(is_equal_approx(b.scale.x, 1.03), "tras el toque, con el ratón encima, vuelve al tamaño del ratón (%s)" % b.scale)
	b.button_down.emit()
	b.disabled = true
	b.button_up.emit()
	await create_timer(0.6).timeout
	_check(b.scale.is_equal_approx(Vector2.ONE) and b.self_modulate.is_equal_approx(Color.WHITE), "deshabilitado por su acción: sin realce del ratón")
	b.free()
	# --- liberado a media animación, con el panel rehecho o la hoja cerrada
	var zona := Control.new()
	zona.size = vista.size
	vista.add_child(zona)
	var b2 := _nuevo(zona)
	b2.pressed.connect(zona.queue_free)
	_tocar(b2)
	await process_frame
	await process_frame
	_check(not is_instance_valid(b2) and _ecos(raiz) == 1, "panel rehecho: el eco queda en la vista que sigue")
	await create_timer(0.5).timeout
	_check(_ecos(raiz) == 0, "y se va solo")
	var hoja := Control.new()
	hoja.size = vista.size
	hoja.set_meta("atras", hoja.queue_free)
	vista.add_child(hoja)
	var b3 := _nuevo(hoja)
	b3.pressed.connect(hoja.queue_free)
	_tocar(b3)
	await process_frame
	await process_frame
	_check(_ecos(raiz) == 0, "hoja cerrada: sin eco sobre lo que había debajo")
	var b4 := _nuevo(vista)
	b4.button_down.emit()
	await process_frame
	b4.free()
	await process_frame
	# --- «Reducir movimiento»
	var antes := Ajustes.reducir
	Ajustes.reducir = true
	var b5 := _nuevo(vista)
	_tocar(b5)
	await process_frame
	await process_frame
	_check(b5.scale == Vector2.ONE, "reducido: el botón no cambia de tamaño")
	var ecos := raiz.find_children("*", "EcoBoton", true, false)
	_check(ecos.size() == 1 and (ecos[0] as Control).size.is_equal_approx(b5.size), "reducido: el eco solo se apaga, no se abre")
	b5.free()
	Ajustes.reducir = antes
	# --- halo del botón principal
	var p := Barras.boton_jugar()
	vista.add_child(p)
	Movimiento.halo(p)
	var h := p.get_meta("_halo_panel") as Panel
	p.disabled = true
	p.draw.emit()
	_check(not h.visible, "principal deshabilitado: sin resplandor")
	Movimiento.realzar(p, true)
	_check(not h.visible, "realzarlo deshabilitado no lo enciende")
	p.disabled = false
	p.draw.emit()
	_check(h.visible and (h.get_meta("_tw") as Tween).is_valid(), "al habilitarse vuelve a respirar")
	# --- la cifra que cuenta reserva su ancho final
	var fila := HBoxContainer.new()
	vista.add_child(fila)
	var l := Tema.etiqueta_corta("", 15)
	fila.add_child(l)
	Movimiento.contar(l, 1240.0, func(x: float) -> String: return Tema.miles(roundi(x)), 0.0, 0.2)
	var reservado := l.get_combined_minimum_size().x
	await create_timer(0.35).timeout
	_check(l.text == "1.240" and l.custom_minimum_size.x == 0.0 and absf(l.get_combined_minimum_size().x - reservado) <= 1.0, "la cuenta no corre a sus vecinos (%s, %s)" % [reservado, l.get_combined_minimum_size().x])
	# --- deslizar dos veces termina en su sitio
	var d := Control.new()
	d.position = Vector2(40, 40)
	vista.add_child(d)
	Movimiento.deslizar(d, Vector2(0, 30), 0.0, 0.15)
	await process_frame
	Movimiento.deslizar(d, Vector2(0, 30), 0.0, 0.15)
	await create_timer(0.4).timeout
	_check(d.position.is_equal_approx(Vector2(40, 40)) and is_equal_approx(d.modulate.a, 1.0), "deslizar repetido termina en su sitio (%s)" % d.position)
	await _pestanas()
	Movimiento.forzado = -1
	raiz.queue_free()
	await process_frame
	print("test_animar_botones: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)
