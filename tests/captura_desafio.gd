extends SceneTree
## Capturas del desafío de la semana v2 (pantalla, tabla con amigos, hoja para pegar un código, fin de un desafío y la pantalla en inglés).
## Uso: XDG_DATA_HOME=$(mktemp -d) xvfb-run -a godot --path . --rendering-method gl_compatibility --resolution 390x844 -s tests/captura_desafio.gd -- /tmp/capturas
## (en horizontal: --resolution 1280x720 y «horizontal» después de la carpeta). Herramienta de revisión visual, no una prueba: usa archivos de prueba en user://.

var _dir := "/tmp"


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_dir = a[0]
	Disposicion.escritorio = a.size() > 1 and a[1] == "horizontal"
	_correr.call_deferred()


func _guardar(nombre: String) -> void:
	for i in range(4):
		await process_frame
	await create_timer(Movimiento.ENFASIS + 0.6).timeout
	root.get_texture().get_image().save_png("%s/%s.png" % [_dir, nombre])
	print("captura ", nombre)


func _correr() -> void:
	var main: Node = load("res://game/main.tscn").instantiate()  # arma el lienzo (vertical u horizontal) como en el juego
	root.add_child(main)
	await process_frame
	var datos: Dictionary = main.datos
	await _guardar("desafio_00_menu")
	var hora: Dictionary = datos["leyes"]["desafio_semanal"]["hora_chile"]
	var sem := DesafioSemanal.semana_de_hoy(hora)
	var clave := String(sem["clave"])
	TablaDesafio.ruta = "user://captura_tabla.json"
	RankingDesafio.ruta = "user://captura_ranking.json"
	var ranking := []
	for d in [3, 2, 1]:
		ranking.append({"semana": DesafioSemanal.semana_vecina(clave, -d), "modificador": "cobre_baja", "puntaje": 900 + d * 40, "resultado": "fin_mandato", "aprobacion": 44.0, "huella": "h%d" % d, "fecha": "2026-12-01"})
	_escribir(RankingDesafio.ruta, ranking)
	_escribir(TablaDesafio.ruta, [{"semana": clave, "huella": "a1", "alias": "Cami", "puntaje": 1312, "final": "fin_mandato", "aprobacion": 51.2, "crisis": "bueno"},
		{"semana": clave, "huella": "a2", "alias": "Nico del sur", "puntaje": 744, "final": "crisis", "aprobacion": 18.4, "crisis": "malo"}])
	# una partida del desafío jugada por el bot, para el fin y para tener un intento propio en la tabla
	var cond := DesafioSemanal.condiciones(clave, datos["leyes"], datos["regiones"], datos["ideologia"])
	var m := Partida.crear(datos, int(cond["semilla"]), Partida.partido_nuevo(DesafioSemanal.partido(cond, datos), datos["leyes"]))
	m.elegir_gabinete(m.estado.gabinete.duplicate())
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	while m.estado.etapa in MotorTurno.ETAPAS_JUEGO:
		Bots.jugar_turno(m, "experto", rng)
		m.terminar_turno()
	var fin := PantallaFin.new()
	fin.motor = m
	fin.datos = datos
	root.add_child(fin)
	fin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await _guardar("desafio_04_fin")
	var sc := fin.find_children("*", "ScrollContainer", true, false)
	var boton := fin.find_child("CopiarCodigo", true, false) as Control
	if not sc.is_empty() and boton != null:
		(sc[0] as ScrollContainer).ensure_control_visible(boton)
	await _guardar("desafio_05_fin_compartir")
	fin.queue_free()
	var pd := _pantalla(datos)
	await _guardar("desafio_01_pantalla")
	var lista := pd.find_children("*", "ScrollContainer", true, false)
	if not lista.is_empty():
		(lista[0] as ScrollContainer).ensure_control_visible(pd.find_child("AgregarCodigo", true, false) as Control)
	await _guardar("desafio_02_tabla")
	(pd.find_child("AgregarCodigo", true, false) as Button).pressed.emit()
	await process_frame
	var hoja := pd.find_child("HojaTablaDesafio", true, false) as HojaTablaDesafio
	(hoja.find_child("TextoCodigo", true, false) as TextEdit).text = "MAM1:eJwrSS0usUrOz00tSSxJTVGyUkrLzEnRLkktLlGqBQBXxQfO."
	(hoja.find_child("AliasAmigo", true, false) as LineEdit).text = "Fran"
	await hoja.comprobar()
	await _guardar("desafio_03_hoja_rechazo")
	pd.queue_free()
	Idioma.aplicar("en")
	var pe := _pantalla(datos)
	await _guardar("desafio_06_ingles")
	pe.queue_free()
	Idioma.aplicar("es")
	m.cerrar()
	quit(0)


func _pantalla(datos: Dictionary) -> PantallaDesafio:
	var pd := PantallaDesafio.new()
	pd.datos = datos
	root.add_child(pd)
	return pd


func _escribir(ruta: String, v: Variant) -> void:
	var f := FileAccess.open(ruta, FileAccess.WRITE)
	f.store_string(JSON.stringify(v))
	f.close()
