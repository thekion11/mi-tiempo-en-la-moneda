extends SceneTree
## Capturas del editor de escenarios (§FD): afiliación con un escenario elegido, la lista (cada pestaña), los gobiernos de una época,
## la hoja «¿Desde dónde quieres jugar?» y las pestañas del editor (General con bancada propia, Partidos, un partido, Congreso fijo
## y por región, Gabinete, Revisar y Revisar con escaños que no caben). R2-editor: también las pestañas Época, Eventos y Cartas con un
## formulario abierto, el buscador del gabinete, la hoja «Compartir», la hoja «Importar», la búsqueda de la lista y el filtro por
## década de las épocas. Herramienta de revisión visual, no una prueba.
## Vertical:    xvfb-run -a godot --path . --rendering-method gl_compatibility --resolution 390x844 -s tests/captura_escenarios.gd -- /tmp/capturas v
## Horizontal:  xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-method gl_compatibility --resolution 1280x720 -s tests/captura_escenarios.gd -- /tmp/capturas h
## Inglés, letra máxima y 390×693 (360×640): ... --resolution 390x693 -s tests/captura_escenarios.gd -- /tmp/capturas en

var _dir := "/tmp"
var _modo := "v"
var _main: Node


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_dir = a[0]
	if a.size() > 1:
		_modo = a[1]
	if _modo == "h":
		Disposicion.escritorio = true
	_correr.call_deferred()


func _guardar(nombre: String) -> void:
	for i in range(4):
		await process_frame
	await create_timer(Movimiento.ENFASIS + 0.4).timeout
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [_dir, _modo, nombre])
	print("captura ", _modo, "_", nombre)


func _boton(raiz: Node, nombre: String) -> Button:
	var hs := raiz.find_children(nombre, "Button", true, false).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())
	return hs[0] if not hs.is_empty() else null


func _del_juego(id: String) -> Dictionary:
	for e in AlmacenEscenarios.del_juego():
		if String(e["id"]) == id:
			return e
	return {}


func _al_fondo(raiz: Node) -> void:
	for _i in range(3):
		await process_frame
	for sc in raiz.find_children("*", "ScrollContainer", true, false):
		(sc as ScrollContainer).scroll_vertical = 100000


func _correr() -> void:
	Movimiento.forzado = 0
	Tutorial.ruta = "user://preferencias_captura_escenarios.json"
	Tutorial.marcar_visto()
	AlmacenEscenarios.ruta_base = "user://captura_escenarios"
	Idioma.aplicar("en" if _modo == "en" else "es")  # sin esto, una ventana real toma el idioma del sistema
	if _modo == "en":
		Ajustes.escala_prueba = 1.5
		root.content_scale_size = Vector2i(390, 693)
	_main = load("res://game/main.tscn").instantiate()
	root.add_child(_main)
	await process_frame
	Idioma.aplicar("en" if _modo == "en" else "es")  # Main aplica el idioma de Ajustes al arrancar
	var datos: Dictionary = _main.datos
	var mio := AlmacenEscenarios.copia(_del_juego("dos_bloques"))
	mio["titulo"] = "Mi Chile de dos bloques"
	mio["autor"] = "Equipo de prueba"
	AlmacenEscenarios.guardar(mio, "mios")
	AlmacenEscenarios.guardar(AlmacenEscenarios.copia(_del_juego("regiones_primero")), "importados")
	FlujoEscenarios.elegir(_del_juego("congreso_fragmentado"), datos)
	_main.mostrar_afiliacion()
	await _guardar("01_afiliacion")
	FlujoEscenarios.elegir(null)
	FlujoEscenarios.abrir(_main)
	await process_frame
	var pe := _main._pantalla as PantallaEscenarios
	var n := 2
	for p in ["juego", "epocas", "mios", "importados"]:
		pe._ir(p)
		await _guardar("%02d_lista_%s" % [n, p])
		n += 1
	pe._ir("epocas")
	await process_frame
	var ep := _boton(pe, "Epoca_transicion_1990_hoy")
	if ep != null:
		ep.pressed.emit()
		await _guardar("06_epoca_gobiernos")
		var jg := _boton(pe, "Jugar")  # el primer gobierno (1990): la hoja con los modos de la época
		if jg != null:
			jg.pressed.emit()
			await _guardar("06b_hoja_modos")
			var hm: Node = pe.find_child("HojaInicio", false, false)
			if hm != null:
				hm.free()
	pe._ir("juego")
	await process_frame
	var jugar := _boton(pe, "Jugar")
	if jugar != null:
		jugar.pressed.emit()
		await _guardar("07_hoja_jugar")
	var hoja: Node = pe.find_child("HojaInicio", false, false)
	if hoja != null:
		hoja.queue_free()
	var esc := AlmacenEscenarios.copia(_del_juego("chile_2025"))
	esc["inicio"] = "gobierno"
	esc["bancada_propia"] = {"senadores": 4, "diputados": 5}
	FlujoEscenarios.abrir_editor(_main, esc, "nuevo")
	await process_frame
	var ed := _main._pantalla as PantallaEditorEscenario
	EditorPartidos.agregar(ed, "sociedad_abierta")
	ed.poner_partido("liga_laica", "color", "#8E44AD")
	EditorPartidos.quitar(ed, "concilio_familia")
	ed.partido_abierto = ""
	n = 8
	for p in ["general", "partidos", "congreso", "gabinete", "revisar"]:
		ed.ir(p)
		await _guardar("%02d_editor_%s" % [n, p])
		n += 1
	await _nuevas(ed)
	ed.ir("general")
	await _al_fondo(ed)
	await _guardar("13_editor_general_bancada")
	ed.partido_abierto = "liga_laica"
	ed.ir("partidos")
	await _guardar("14_editor_partido")
	ed.partido_abierto = ""
	ed.ir("congreso")
	await process_frame
	_boton(ed, "Modo_region").pressed.emit()
	await _guardar("15_editor_congreso_region")
	_boton(ed, "Modo_fijo").pressed.emit()
	ed.poner_partido("liga_laica", "escanos_senado", 20)
	ed.ir("partidos")
	await _guardar("16_editor_partidos_desborde")
	ed.ir("revisar")
	await _guardar("17_editor_revisar_desborde")
	await _al_fondo(ed)
	await _guardar("18_editor_revisar_desborde_fondo")
	ed.sucio = false
	await _lista_r2()
	_main.mostrar_menu()
	await process_frame
	for r in [_main.RUTA_GUARDADO, _main.RUTA_RESPALDO, _main.RUTA_CACHE, _main.RUTA_ULTIMA]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(r))
	Idioma.aplicar("es")
	quit(0)


func _nuevas(ed: PantallaEditorEscenario) -> void:
	## R2-editor: pestañas nuevas con un elemento abierto.
	ed.ir("epoca")
	await _guardar("20_editor_epoca")
	await _al_fondo(ed)
	await _guardar("21_editor_epoca_fondo")
	ed.ir("eventos")
	await process_frame
	_boton(ed, "AgregarEvento").pressed.emit()
	await _guardar("22_editor_evento")
	await _al_fondo(ed)
	await _guardar("23_editor_evento_fondo")
	ed.ir("cartas")
	await process_frame
	_boton(ed, "AgregarCarta").pressed.emit()
	await _guardar("24_editor_carta")
	ed.ir("gabinete")
	await process_frame
	var b := ed.find_children("BuscarMinisterio", "LineEdit", true, false)
	if not b.is_empty():
		(b[0] as LineEdit).text = "hacienda"
		(b[0] as LineEdit).text_changed.emit("hacienda")
	await _guardar("25_editor_gabinete_buscar")
	ed.ir("general")


func _lista_r2() -> void:
	## R2-editor: hoja Compartir, hoja Importar, búsqueda y filtro por década.
	FlujoEscenarios.abrir(_main)
	await process_frame
	var pe := _main._pantalla as PantallaEscenarios
	pe._ir("juego")
	await process_frame
	var cm := _boton(pe, "Compartir")
	if cm != null:
		cm.pressed.emit()
		await _guardar("26_hoja_compartir")
		var h: Node = pe.find_child("HojaCompartir", false, false)
		if h != null:
			h.free()
	PantallaEscenarios.busqueda = "bloque"
	pe._ir("juego")
	await _guardar("27_lista_buscar")
	PantallaEscenarios.busqueda = ""
	var imp := pe.find_children("Importar", "Button", true, false)
	if not imp.is_empty():
		(imp[0] as Button).pressed.emit()
		await _guardar("28_hoja_importar")
		var hi: Node = pe.find_child("HojaImportar", true, false)
		if hi != null:
			hi.free()
	ListaEpocas.abierta = ""
	ListaEpocas.decada = "1970"
	pe._ir("epocas")
	await _guardar("29_epocas_decada_1970")
	ListaEpocas.decada = ""
