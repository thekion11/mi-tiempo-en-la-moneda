extends SceneTree
## §R23 «Buscar otro cargo público» en la interfaz: al dejar La Moneda la hoja «¿Qué quieres ser ahora?» ofrece el tercer camino (cabe en
## 390 px); al elegirlo se escribe y comprueba carrera.json antes de borrar la partida presidencial y se abre la Carrera con la tarjeta
## «Después de La Moneda» (quién gobierna, dieta, esperas); «Continuar» del menú da la misma vida; en escritorio (1280x720) también cabe;
## con un escenario el camino no aparece.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO OTRO CARGO UI: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _cuadros(n: int) -> void:
	for _i in range(n):
		await process_frame


func _dentro(raiz: Node, ancho: float, ctx: String) -> void:
	for b in raiz.find_children("*", "Control", true, false):
		var c := b as Control
		if c.is_visible_in_tree() and (c is Button or c is Label) and c.size.x > 0.0:
			_check(c.get_global_rect().end.x <= ancho + 0.5, "%s: «%s» cabe en %d px (%s)" % [ctx, c.name, int(ancho), c.get_global_rect()])


func _fin(main: Node, semilla: int, escenario: bool) -> PantallaFin:
	var datos: Dictionary = main.datos
	var p := GeneradorPartido.construir_partido_afiliado("existente", datos["coalicion"][0], "Partido Uno", "PU", "maule", [], datos["ideologia"], datos["leyes"]["afiliacion"])
	p["personaje"] = {"nombre": "Tomás Fuenzalida"}
	if escenario:
		p["escenario"] = {"id": "x"}
	var m := AyudaV2.gobierno(datos, semilla)
	m.estado.partido = EstadoSimulacion.normalizar(p)
	m.mandato.finalizar("fin_mandato")
	main.motor = m
	main.mostrar_fin()
	await _cuadros(3)
	(main._pantalla.find_child("SeguirCarrera", true, false) as Button).pressed.emit()
	await _cuadros(3)
	return main._pantalla as PantallaFin


func _correr() -> void:
	Movimiento.forzado = 0
	Tutorial.marcar_visto()
	root.size = Vector2i(390, 844)
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await _cuadros(2)
	var f := await _fin(main, 7101, true)
	var hoja := f.find_child("HojaQueSer", true, false)
	_check(hoja != null and hoja.find_child("Camino_cargo", true, false) == null, "con un escenario no se ofrece buscar otro cargo")
	f = await _fin(main, 7102, false)
	hoja = f.find_child("HojaQueSer", true, false)
	var b := hoja.find_child("Camino_cargo", true, false) as Button if hoja != null else null
	_check(b != null and b.get_global_rect().end.x <= 390.5 and b.size.y >= 44.0, "la hoja ofrece «Buscar otro cargo público» y cabe en 390 px")
	if b == null:
		quit(1)
		return
	_check(FileAccess.file_exists(main.RUTA_GUARDADO), "antes de elegir, la partida presidencial está guardada")
	b.pressed.emit()
	await _cuadros(4)
	var ruta := FlujoCarrera.ruta(Ajustes.ranura)
	_check(main._pantalla is PantallaCarrera and FileAccess.file_exists(ruta) and not FileAccess.file_exists(main.RUTA_GUARDADO), "se abre la Carrera con su guardado y la partida presidencial se cierra")
	var pc := main._pantalla as PantallaCarrera
	var vida := pc.vida
	_check(vida != null and CarreraMoneda.activa(vida) and vida.edad() == 52, "la vida vuelve de La Moneda a los 52 años")
	_check(pc.find_child("Dieta", true, false) != null and pc.find_child("Gobierna", true, false) != null, "la tarjeta «Después de La Moneda» dice quién gobierna y la dieta")
	var esp := pc.find_child("Espera_municipal", true, false) as Label
	_check(esp != null and "4" in esp.text, "la tarjeta dice cuánto falta para las municipales (%s)" % (esp.text if esp != null else ""))
	_dentro(pc, 390.0, "Carrera a 390 px")
	var st := JSON.stringify(vida.st)
	pc.hacer(func() -> Dictionary: return vida.avanzar_semestre(String(vida.focos_validos().keys()[0])) if vida.bloqueo() == "" else {"ok": true})
	await _cuadros(2)
	st = JSON.stringify(vida.st)
	main.mostrar_menu()
	await _cuadros(2)
	main.continuar_guardado()
	await _cuadros(3)
	_check(main._pantalla is PantallaCarrera and JSON.stringify((main._pantalla as PantallaCarrera).vida.st) == st, "guardar, cerrar y continuar da la misma vida")
	root.size = Vector2i(1280, 720)
	await _cuadros(3)
	_dentro(main._pantalla, 1280.0, "Carrera en escritorio")
	main.mostrar_menu()
	await _cuadros(2)
	FlujoCarrera.borrar(Ajustes.ranura)
	print("test_otro_cargo_ui: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)
