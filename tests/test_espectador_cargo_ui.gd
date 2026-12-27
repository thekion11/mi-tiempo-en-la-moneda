extends SceneTree
## De espectador a otro cargo público en la interfaz (26-dic-2026): tras «Mirar desde fuera» los 8 trimestres, la lista de destinos ofrece
## «Buscar otro cargo público» (cabe en 390 px); al elegirlo el epílogo muestra el botón que abre la Carrera dos años después, a los 54, y
## «Continuar» del menú da la misma vida. Desde la pantalla de fin, el botón principal también lleva a la Carrera elegida. Con un argumento (carpeta) guarda capturas: godot --path . --resolution 390x844 -s
## tests/test_espectador_cargo_ui.gd -- /tmp/capturas [es|en] [1280x720]

var _fallos := 0
var _dir := ""


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO ESPECTADOR CARGO UI: ", msg)
		_fallos += 1


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_dir = a[0]
		DirAccess.make_dir_recursive_absolute(_dir)
	if a.size() > 2:  # tamaño de ventana, p. ej. 1280x720 (escritorio)
		var wh := a[2].split("x")
		DisplayServer.window_set_size(Vector2i(int(wh[0]), int(wh[1])))
		Disposicion.escritorio = int(wh[0]) > int(wh[1])
	_correr.call_deferred()


func _cuadros(n: int) -> void:
	for _i in range(n):
		await process_frame


func _foto(nombre: String) -> void:
	if _dir == "":
		return
	await _cuadros(4)
	await create_timer(1.2).timeout
	root.get_texture().get_image().save_png("%s/%s.png" % [_dir, nombre])


func _ver(raiz: Node, nombre: String) -> void:
	var n := raiz.find_child(nombre, true, false) as Control
	var sc: Node = n.get_parent() if n != null else null
	while sc != null and not (sc is ScrollContainer):
		sc = sc.get_parent()
	if sc != null:
		await _cuadros(2)
		(sc as ScrollContainer).ensure_control_visible(n)


func _correr() -> void:
	Movimiento.forzado = 0
	Tutorial.marcar_visto()
	if _dir == "":
		root.size = Vector2i(390, 844)
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await _cuadros(2)
	Idioma.aplicar("en" if OS.get_cmdline_user_args().size() > 1 and OS.get_cmdline_user_args()[1] == "en" else "es")
	var datos: Dictionary = main.datos
	var p := GeneradorPartido.construir_partido_afiliado("existente", datos["coalicion"][0], "Partido Uno", "PU", "maule", [], datos["ideologia"], datos["leyes"]["afiliacion"])
	p["personaje"] = {"nombre": "Tomás Fuenzalida"}
	var m := AyudaV2.gobierno(datos, 7102)
	m.estado.partido = EstadoSimulacion.normalizar(p)
	m.mandato.finalizar("fin_mandato")
	main.motor = m
	main.mostrar_fin()
	await _cuadros(3)
	(main._pantalla.find_child("SeguirCarrera", true, false) as Button).pressed.emit()
	await _cuadros(3)
	(main._pantalla.find_child("Camino_mirar", true, false) as Button).pressed.emit()
	await _cuadros(3)
	_check(main._pantalla is PantallaExpresidente, "«Mirar desde fuera» abre «Después de La Moneda»")
	for _i in range(int(m.mod.expres.cfg()["trimestres"])):
		m.mod.expres.enfocar(Expresidente.MIRAR)
	var pe := main._pantalla as PantallaExpresidente
	pe._armar()
	await _cuadros(3)
	var b := pe.find_child("Destino_otro_cargo", true, false) as Button
	_check(b != null and b.get_global_rect().end.x <= root.size.x + 0.5 and b.size.y >= 44.0, "la lista de destinos ofrece «Buscar otro cargo público» y cabe")
	if b == null:
		quit(1)
		return
	await _ver(pe, "Destino_otro_cargo")
	await _foto("esp_01_destinos")
	b.pressed.emit()
	await _cuadros(3)
	var c := pe.find_child("OtroCargo", true, false) as Button
	_check(c != null and pe.find_child("Competir", true, false) == null, "el epílogo ofrece el botón de la Carrera, no el de volver a competir")
	_check(String(m.mod.expres.epilogo()["titulo"]) == String(m.mod.expres.cfg()["titulos"]["mirar"]), "solo miraste: el título es «El expresidente que miró desde fuera» (%s)" % m.mod.expres.epilogo()["titulo"])
	await _ver(pe, "OtroCargo")
	await _foto("esp_02_epilogo")
	# Repaso 27-dic: si vuelves a la pantalla de fin (Volver, o cerrar y continuar), el botón principal lleva a la Carrera elegida y no a
	# «Volver al inicio», que borra la partida.
	main.mostrar_fin()
	await _cuadros(3)
	var pie := main._pantalla.find_child("SeguirCarrera", true, false) as Button
	_check(pie != null and pie.text == tr("Buscar otro cargo público"), "en la pantalla de fin el botón principal es «Buscar otro cargo público» (%s)" % (pie.text if pie != null else "sin botón"))
	_check(FileAccess.file_exists(main.RUTA_GUARDADO), "la partida sigue guardada en la pantalla de fin")
	pie.pressed.emit()
	await _cuadros(4)
	_check(main._pantalla is PantallaCarrera and not FileAccess.file_exists(main.RUTA_GUARDADO), "se abre la Carrera y la partida presidencial se cierra")
	var pc := main._pantalla as PantallaCarrera
	var vida := pc.vida
	_check(vida != null and CarreraMoneda.activa(vida) and vida.edad() == 54 and int(vida.st["moneda"]["espera"]) == 4, "la vida vuelve dos años después, a los 54")
	var esp := pc.find_child("Espera_municipal", true, false) as Label
	_check(esp != null and CarreraPolitica.inscripcion_abierta(vida, "municipal"), "ese semestre abre la inscripción municipal (%s)" % (esp.text if esp != null else ""))
	await _foto("esp_03_carrera")
	var st := JSON.stringify(vida.st)
	main.mostrar_menu()
	await _cuadros(2)
	main.continuar_guardado()
	await _cuadros(3)
	_check(main._pantalla is PantallaCarrera and JSON.stringify((main._pantalla as PantallaCarrera).vida.st) == st, "guardar, cerrar y continuar da la misma vida")
	main.mostrar_menu()
	await _cuadros(2)
	FlujoCarrera.borrar(Ajustes.ranura)
	print("test_espectador_cargo_ui: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)
