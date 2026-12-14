extends SceneTree
## Ajustes de escritorio (E3): volumen en decibelios, guardado y carga con valores dañados, buses de música y de efectos, borrar la partida (con confirmación)
## y la sección «Escritorio» de la pantalla de Ajustes, que solo existe en Windows. Usa archivos propios (AjustesEscritorio.prefijo): nunca toca el guardado real.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _cuadros(n: int) -> void:
	for i in range(n):
		await process_frame


func _init() -> void:
	_correr.call_deferred()


func _buscar(n: Node, clase: String) -> Array:
	return n.find_children("*", clase, true, false)


func _correr() -> void:
	AjustesEscritorio.prefijo = "user://prueba_ajustes_"
	# Decibelios
	_check(AjustesEscritorio.db(0.0) == -80.0 and absf(AjustesEscritorio.db(1.0)) < 0.001 and absf(AjustesEscritorio.db(0.5) + 6.02) < 0.05, "0 es silencio, 1 es 0 dB y 0,5 son unos −6 dB")
	# Guardado y carga
	AjustesEscritorio.modo = AjustesEscritorio.MODO_SIN_BORDES
	AjustesEscritorio.musica = 0.3
	AjustesEscritorio.efectos = 0.6
	AjustesEscritorio.guardar()
	AjustesEscritorio.modo = 0
	AjustesEscritorio.musica = 1.0
	AjustesEscritorio.efectos = 1.0
	AjustesEscritorio.cargar()
	_check(AjustesEscritorio.modo == 2 and is_equal_approx(AjustesEscritorio.musica, 0.3) and is_equal_approx(AjustesEscritorio.efectos, 0.6), "lo guardado se carga igual")
	var f := FileAccess.open(AjustesEscritorio.RUTA, FileAccess.WRITE)
	f.store_string('{"modo": 9, "musica": 5.0, "efectos": -2}')
	f.close()
	AjustesEscritorio.cargar()
	_check(AjustesEscritorio.modo == 2 and AjustesEscritorio.musica == 1.0 and AjustesEscritorio.efectos == 0.0, "valores fuera de rango se acotan (modo %d, música %s, efectos %s)" % [AjustesEscritorio.modo, AjustesEscritorio.musica, AjustesEscritorio.efectos])
	f = FileAccess.open(AjustesEscritorio.RUTA, FileAccess.WRITE)
	f.store_string("esto no es json")
	f.close()
	AjustesEscritorio.cargar()  # no debe fallar
	_check(true, "un archivo dañado no rompe la carga")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(AjustesEscritorio.RUTA))
	# Buses
	if AudioServer.get_bus_index(Musica.BUS) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, Musica.BUS)
	AjustesEscritorio.asegurar_bus_efectos()
	AjustesEscritorio.asegurar_bus_efectos()
	var cuantos := 0
	for i in range(AudioServer.bus_count):
		if AudioServer.get_bus_name(i) == AjustesEscritorio.BUS_EFECTOS:
			cuantos += 1
	_check(cuantos == 1, "el bus de efectos se crea una sola vez (%d)" % cuantos)
	AjustesEscritorio.musica = 0.5
	AjustesEscritorio.efectos = 0.25
	Musica.atenuada = false
	AjustesEscritorio.aplicar_volumenes()
	_check(absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(Musica.BUS)) + 6.02) < 0.05 and absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(AjustesEscritorio.BUS_EFECTOS)) + 12.04) < 0.05, "los volúmenes llegan a sus buses")
	Disposicion.escritorio = true
	Musica.atenuar(true)
	_check(absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(Musica.BUS)) - (-6.02 + Musica.ATENUACION)) < 0.05, "al perder el foco la música baja 14 dB sobre el volumen elegido")
	Musica.atenuar(false)
	_check(absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(Musica.BUS)) + 6.02) < 0.05, "al recuperar el foco vuelve al volumen elegido, no a 0 dB")
	Disposicion.escritorio = false
	# Borrar la partida: solo sus archivos
	for r in AjustesEscritorio.archivos_de_partida():
		var g := FileAccess.open(r, FileAccess.WRITE)
		g.store_string("x")
		g.close()
	var otro := FileAccess.open("user://prueba_ajustes_ultima.json", FileAccess.WRITE)
	otro.store_string("x")
	otro.close()
	_check(AjustesEscritorio.borrar_partida() == 3, "borra los tres archivos de la partida")
	_check(AjustesEscritorio.borrar_partida() == 0, "borrar sin partida no falla y no cuenta nada")
	_check(FileAccess.file_exists("user://prueba_ajustes_ultima.json"), "no toca otros archivos")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://prueba_ajustes_ultima.json"))
	# Pantalla de Ajustes: la sección solo existe en Windows
	Disposicion.escritorio = false
	var a1 := PantallaAjustes.new()
	root.add_child(a1)
	await _cuadros(3)
	_check(_buscar(a1, "HSlider").size() == 3 and _buscar(a1, "OptionButton").is_empty(), "fuera de Windows (Android) Ajustes muestra solo los volúmenes de música, efectos (§FB #203) y voces, sin ventana ni tamaño de interfaz")
	a1.queue_free()
	await _cuadros(2)
	Disposicion.escritorio = true
	var a2 := PantallaAjustes.new()
	root.add_child(a2)
	await _cuadros(3)
	_check(_buscar(a2, "HSlider").size() == 3 and _buscar(a2, "OptionButton").size() == 2, "en Windows Ajustes muestra tres deslizadores (música, efectos y voces) y los selectores de ventana y de tamaño de interfaz (§EF punto 7)")
	var borrar: Array = _buscar(a2, "Button").filter(func(b: Button) -> bool: return b.text == "Borrar la partida guardada")
	var abrir: Array = _buscar(a2, "Button").filter(func(b: Button) -> bool: return b.text.begins_with("Abrir la carpeta"))
	_check(not borrar.is_empty() and not abrir.is_empty(), "están los botones de abrir la carpeta y de borrar la partida")
	if not borrar.is_empty():
		var g2 := FileAccess.open(AjustesEscritorio.archivos_de_partida()[0], FileAccess.WRITE)
		g2.store_string("x")
		g2.close()
		var bb: Button = borrar[0]
		_check(bb.get_global_rect().size.y >= 44.0, "el botón de borrar mantiene la zona táctil de 44 px")
		bb.pressed.emit()
		_check(bb.text.begins_with("Toca otra vez") and FileAccess.file_exists(AjustesEscritorio.archivos_de_partida()[0]), "el primer toque pide confirmar y no borra nada")
		bb.pressed.emit()
		_check(not FileAccess.file_exists(AjustesEscritorio.archivos_de_partida()[0]) and bb.text == "Partida borrada", "el segundo toque borra la partida")
	Disposicion.escritorio = false
	if _fallos == 0:
		print("AJUSTES DE ESCRITORIO OK")
	quit(1 if _fallos > 0 else 0)
