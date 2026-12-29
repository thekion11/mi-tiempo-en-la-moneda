extends SceneTree
## Fondo Audiovisual, puntos 1 a 3 (docs/DECISIONES.md, sección de la ronda 9): versión visible, partida de muestra del año 3 y modo captura.
## (1) La muestra incluida (res://muestras/partida_anio3.json) es de estos datos: si falla, regenerarla con
##     `godot --headless --path . -s tools/generar_muestra.gd` (cualquier cambio en data/ cambia la huella).
## (2) Cargada, está en el año 3 del mandato, juega una semana sin errores y el guardado sigue siendo válido y se reproduce igual.
## (3) Por la interfaz: el menú ofrece «Partida de muestra (año 3)» y la versión; abrirla no toca el guardado del jugador y vuelve a su ranura.
## (4) Modo captura: sin «Informe de prueba», F9 avanza semanas y el número de versión de Ajustes lo enciende con 7 toques.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _cuadros(n: int) -> void:
	for i in range(n):
		await process_frame


func _correr() -> void:
	Movimiento.forzado = 0
	Tutorial.ruta = "user://preferencias_muestra.json"
	var d := Datos.cargar_todo()
	var huella := Datos.huella(d)  # la huella de verdad, no la caché de user:// (28-dic: una caché de otra carpeta de trabajo, compartida en las corridas en paralelo, la hacía fallar)
	var g := PartidaMuestra.leer()
	_check(not g.is_empty(), "el juego trae la partida de muestra")
	_check(PartidaMuestra.vale_para(g, huella), "la muestra es de estos datos (si no: godot --headless --path . -s tools/generar_muestra.gd)")
	if _fallos > 0:
		_fin()
		return
	_motor(d, g, huella)
	await _interfaz()
	_fin()


func _motor(d: Dictionary, g: Dictionary, huella: String) -> void:
	var m := Partida.cargar(d, g)
	var e := m.estado
	_check(e.etapa == "gobierno" and e.ciclo == 1, "la muestra está gobernando en el primer periodo (%s, ciclo %d)" % [e.etapa, e.ciclo])
	_check(ceili(e.turno_actual / 52.0) == 3, "la muestra está en el año 3 del mandato (semana %d)" % e.turno_actual)
	var t0 := e.turno_actual
	_check(ModoCaptura.avanzar(m, 1) == 1 and e.turno_actual == t0 + 1, "la muestra juega una semana (%d → %d)" % [t0, e.turno_actual])
	var g2: Variant = JSON.parse_string(e.exportar_json(huella))
	_check(g2 is Dictionary and ValidarGuardado.guardado_valido(g2), "tras la semana el guardado sigue siendo válido")
	if g2 is Dictionary:
		var r := Partida.cargar(d, g2)
		_check(r.estado.turno_actual == e.turno_actual and str(r.estado.indicadores) == str(e.indicadores) and r.estado.entradas.size() == e.entradas.size(),
				"el guardado de la muestra tras una semana se reproduce igual")
		r.cerrar()
	m.cerrar()


func _interfaz() -> void:
	var propio := "user://guardado.json"
	var previo := FileAccess.get_file_as_string(propio) if FileAccess.file_exists(propio) else ""
	var marca := "{\"guardado del jugador\": true}"
	var f := FileAccess.open(propio, FileAccess.WRITE)
	f.store_string(marca)
	f.close()
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await _cuadros(2)
	var menu: Control = main._pantalla
	_check(menu.find_child("PartidaMuestra", true, false) == null, "R1: la muestra no está en la portada del menú, sino en Extras")
	(menu.find_child("Extras", true, false) as Button).pressed.emit()  # R1: submenú Extras
	await _cuadros(2)
	var boton := menu.find_child("PartidaMuestra", true, false) as Button
	_check(boton != null and boton.text == TranslationServer.translate("Muestra: año 3"), "el menú ofrece la partida de muestra del año 3")
	var ver := menu.find_child("VersionJuego", true, false) as Label
	_check(ver != null and ver.text.contains(VersionJuego.numero()) and VersionJuego.numero() == String(ProjectSettings.get_setting("application/config/version")),
			"el menú muestra la versión del proyecto (%s)" % (ver.text if ver != null else "sin etiqueta"))
	_check(_textos(menu).has(TranslationServer.translate("Informe de prueba")), "fuera del modo captura el menú ofrece «Informe de prueba»")
	if boton != null:
		boton.pressed.emit()
		await _cuadros(3)
	_check(main._pantalla is PantallaDia, "la muestra abre la pantalla del día")
	_check(main.RUTA_GUARDADO == PartidaMuestra.RUTA and FileAccess.file_exists(PartidaMuestra.RUTA), "la muestra se guarda en su propio archivo")
	_check(FileAccess.get_file_as_string(propio) == marca, "abrir la muestra no toca el guardado del jugador (%s)" % FileAccess.get_file_as_string(propio).left(80))
	if main.motor != null:
		_check(ceili(main.motor.estado.turno_actual / 52.0) == 3, "la muestra abierta está en el año 3")
		var t0: int = main.motor.estado.turno_actual
		ModoCaptura.activo = true
		var ev := InputEventKey.new()
		ev.keycode = KEY_F9
		ev.pressed = true
		(main.get_node("ModoCaptura") as ModoCaptura)._unhandled_key_input(ev)
		await _cuadros(3)
		_check(main.motor.estado.turno_actual > t0 and main._pantalla is PantallaDia, "en modo captura F9 avanza semanas (%d → %d)" % [t0, main.motor.estado.turno_actual])
		var g: Variant = JSON.parse_string(FileAccess.get_file_as_string(PartidaMuestra.RUTA))
		_check(g is Dictionary and ValidarGuardado.guardado_valido(g), "las semanas avanzadas quedan en el guardado de la muestra")
		ev.keycode = KEY_F10  # resto del mandato en tramos de 13 semanas (se detiene en crisis y Ley de Presupuestos) hasta la pantalla final
		for _i in range(30):
			if not (main._pantalla is PantallaDia):
				break
			(main.get_node("ModoCaptura") as ModoCaptura)._unhandled_key_input(ev)
			await _cuadros(2)
		_check(main._pantalla is PantallaFin, "en modo captura F10 lleva la muestra hasta el final del mandato (%s, semana %d)" % [main._pantalla.get_class(), main.motor.estado.turno_actual])
	_check(FileAccess.get_file_as_string(propio) == marca, "avanzar la muestra no toca el guardado del jugador")
	main.mostrar_menu()
	await _cuadros(2)
	_check(main.RUTA_GUARDADO == Ranuras.guardado(Ajustes.ranura), "al volver al menú el guardado vuelve a la ranura del jugador")
	(main._pantalla.find_child("Extras", true, false) as Button).pressed.emit()
	await _cuadros(2)
	_check(main._pantalla.find_child("MenuExtras", true, false) != null and not _textos(main._pantalla).has(TranslationServer.translate("Informe de prueba")), "en modo captura el menú no ofrece «Informe de prueba»")
	ModoCaptura.activo = false
	var aj := PantallaAjustes.new()
	main.add_child(aj)
	await _cuadros(2)
	var va := aj.find_child("VersionJuego", true, false) as Label
	_check(va != null and va.text.contains(VersionJuego.numero()), "Ajustes muestra la versión")
	if va != null:
		for i in range(ModoCaptura.TOQUES):
			var t := InputEventMouseButton.new()
			t.button_index = MOUSE_BUTTON_LEFT
			t.pressed = false
			va.gui_input.emit(t)
		_check(ModoCaptura.activo, "7 toques sobre la versión de Ajustes encienden el modo captura")
	ModoCaptura.activo = false
	main.queue_free()
	await _cuadros(2)
	if previo != "":
		f = FileAccess.open(propio, FileAccess.WRITE)
		f.store_string(previo)
		f.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(propio))
	for r in [PartidaMuestra.RUTA, PartidaMuestra.RESPALDO, PartidaMuestra.CACHE]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(r))


func _textos(n: Node) -> Array[String]:
	var t: Array[String] = []
	for b in n.find_children("*", "Button", true, false):
		t.append((b as Button).text)
	return t


func _fin() -> void:
	print("PARTIDA DE MUESTRA %s (%d fallos)" % ["OK" if _fallos == 0 else "CON FALLOS", _fallos])
	quit(1 if _fallos > 0 else 0)
