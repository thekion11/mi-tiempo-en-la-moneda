extends SceneTree
## Herramienta (no una prueba): captura el mapa vivo con tres barcos cargados zarpando y un bus llegando a la Región Metropolitana.
## Uso: xvfb-run -a godot --path . --rendering-method gl_compatibility --resolution 390x844 -s tools/captura_mapa_carga.gd -- ARCHIVO.png


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	var salida := OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else "/tmp/mapa_carga.png"
	var datos := Datos.cargar_todo()
	var motor := AyudaV2.gobierno(datos, 7)
	var mapa := MapaChile.new()
	mapa.animar = true
	mapa.cargar_geo(Datos.leer_json("res://data/geo/regiones_mapa.json"))
	mapa.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(mapa)
	mapa.actualizar(motor.estado.aprobacion_regional)
	for _i in range(3):
		await process_frame
	var decor: MapaDecor = mapa._decor
	if decor == null:  # el mapa arma su capa animada al dibujarse la primera vez; aquí, a mano
		decor = MapaDecor.new()
		decor.mapa = mapa
		decor.set_anchors_preset(Control.PRESET_FULL_RECT)
		mapa.add_child(decor)
	decor.barcos = 3
	decor.llegadas = [["metropolitana", "bus"], ["biobio", "tren"]]
	for _i in range(90):
		await process_frame
	root.get_texture().get_image().save_png(salida)
	quit()
