extends SceneTree
## Capturas del juego en formato de escritorio para la tienda de Steam (docs/STEAM.md). Herramienta, no una prueba.
## Uso (ventana 1920x1080: el lienzo horizontal de 1280x720 escalado 1,5, nítido):
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-method gl_compatibility --resolution 1920x1080 \
##       -s tools/steam/capturas_steam.gd -- /tmp/steam_capturas
## Luego tools/steam/generar_imagenes_steam.py elige las cinco y arma las cápsulas.

var _dir := "/tmp/steam_capturas"
var _main: Node


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_dir = a[0]
	DirAccess.make_dir_recursive_absolute(_dir)
	_correr.call_deferred()


func _guardar(nombre: String, espera := 0.5) -> void:
	for i in range(4):
		await process_frame
	await create_timer(espera + Movimiento.ENFASIS + 0.6).timeout
	root.get_texture().get_image().save_png("%s/%s.png" % [_dir, nombre])
	print("captura ", nombre, " ", root.get_texture().get_image().get_size())


func _limpiar(dia: PantallaDia) -> void:
	for i in range(2):
		for h in dia._capa.get_children():
			if h is Control and h != dia._toast:
				h.queue_free()
		await process_frame


func _partida(etapa: String, semilla := 20260415) -> MotorTurno:
	var d: Dictionary = _main.datos
	var resp: Array[Dictionary] = []
	for p in d["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Movimiento Cívico Austral", "MCA", "metropolitana", resp, d["ideologia"])
	var m := Partida.crear(d, semilla, partido)
	m.estado.etapa = etapa
	if etapa == "gobierno":
		m.estado.turno_actual = 6
		m.estado.dia_actual = 36
	m.ultimos_eventos = []
	return m


func _correr() -> void:
	Disposicion.escritorio = true
	Tutorial.marcar_visto()
	_main = load("res://game/main.tscn").instantiate()
	root.add_child(_main)
	await process_frame
	Idioma.aplicar("es")  # la ficha principal es en español
	_main.mostrar_menu()
	await _guardar("menu", 1.0)
	_main.motor = _partida("gobierno")
	_main.mostrar_dia()
	await process_frame
	var dia: PantallaDia = _main._pantalla
	await _limpiar(dia)
	await _guardar("dia", 1.5)
	var ev := {"titulo": "Ley de quórum calificado de energía", "hora": "16:00", "descripcion": "Requiere 26 votos de 50 senadores", "efectos": [{"ind": "capital", "delta": 4}, {"ind": "cohesion", "delta": 2}, {"ind": "fiscal", "delta": -2}],
		"votacion": {"origen": "senado", "voto": {"aprobada": true, "senado": 29, "camara": 96, "min_senado": 26, "min_camara": 78, "total_senado": 50, "total_camara": 155, "abst_senado": 7, "abst_camara": 21, "contra_senado": 14, "contra_camara": 38}, "tc": {"recurso": true, "cae": false}, "aprobada": true}}
	dia._capa.add_child(OverlaysDia.evento(ev, func() -> void: pass, _main.motor.catalogo_leyes["congreso"]["nombres"], 36))
	await _guardar("votacion", 3.0)
	await _limpiar(dia)
	var ev2 := {"titulo": "Terremoto en la zona centro", "hora": "03:12", "descripcion": "Un sismo de magnitud 7,8 golpea a tres regiones. Hay cortes de luz, rutas dañadas y familias damnificadas: el país espera que el gobierno se haga cargo.", "efectos": [{"ind": "aprobacion", "delta": -2}, {"ind": "fiscal", "delta": -3}], "familia": "naturaleza", "id": "evt_terremoto"}
	dia._capa.add_child(OverlaysDia.evento(ev2, func() -> void: pass, _main.motor.catalogo_leyes["congreso"]["nombres"], 36))
	await _guardar("crisis", 1.5)
	await _limpiar(dia)
	_main.motor.estado.propuestas_abiertas.append("prop_metro_suroriente")
	dia._refrescar()
	dia._abrir_panel("comite")
	await _guardar("comite", 2.0)
	_main.motor.aprobar_propuesta("prop_metro_suroriente", "A", "metropolitana")
	dia._abrir_panel("mapa")
	await _limpiar(dia)
	dia._abrir_urbano()
	await _guardar("urbano", 2.5)
	await _limpiar(dia)
	dia._abrir_cartera()
	await _guardar("cartera", 1.0)
	await _limpiar(dia)
	_main.motor = _partida("campana")
	_main.mostrar_dia()
	await process_frame
	dia = _main._pantalla
	await _limpiar(dia)
	await _guardar("campana", 1.5)
	Coleccion.prefijo = "user://steam_capturas_"  # la pantalla de fin registra la colección y el contador: en archivos aparte
	Estadisticas.ruta = "user://steam_capturas_estadisticas.json"
	var m := _partida("gobierno", 20260416)
	m.estado.etapa = "fin_mandato"
	m.estado.turno_actual = 209
	for id in m.estado.aprobacion_regional.keys():
		m.estado.aprobacion_regional[id] = 58.0 + float(id.length() % 9)
	m.estado.indicadores["aprobacion"] = 63.0
	m.estado.resultado_final = {"motivo": "fin_mandato", "puntaje": 6200, "aprobacion": 63.0}
	_main.motor = m
	var f := PantallaFin.new()
	f.motor = m
	f.datos = _main.datos
	_main._cambiar(f)
	await _guardar("fin", 2.5)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Coleccion.ruta()))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Estadisticas.ruta))
	quit(0)
