extends SceneTree
## Mide los cuadros por segundo de la inauguración corriendo en tiempo real (herramienta, no una prueba). En xvfb el dibujo es
## por software: las cifras sirven para comparar calidad normal contra liviana y versiones entre sí, no valen para un teléfono.
## Uso: xvfb-run -a godot --path . --rendering-method gl_compatibility --resolution 390x844 -s tools/fps_recorrido.gd -- piloto [liviana] [a_mano]

var _ms: PackedFloat32Array = PackedFloat32Array()
var _antes := 0


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	var a := OS.get_cmdline_user_args()
	var cual := a[0] if a.size() > 0 else "piloto"
	var e := EscenasRecorrido.armar(cual)
	UrbanoBase.fecha_iso = String(e["fecha"])
	var lienzo := Control.new()
	lienzo.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(lienzo)
	var mapa := RecorridoObra3D.new()
	mapa.set_anchors_preset(Control.PRESET_FULL_RECT)
	lienzo.add_child(mapa)
	var capa := RecorridoCapa.new()
	capa.set_anchors_preset(Control.PRESET_FULL_RECT)
	capa.mapa = mapa
	lienzo.add_child(capa)
	RecorridoVehiculo.usar_modelo = not a.has("a_mano")
	if not a.has("liviana"):
		mapa.alta_calidad()
	else:
		mapa.detalle_tren = false  # calidad liviana: el vehículo sin puertas, equipos ni bogies
	await process_frame
	var linea: Dictionary = e["linea"]
	mapa.poner_linea(linea, e["color"], linea["elevada"], e["previas"],
			{"subtitulo": linea["subtitulo"], "ficha": linea["ficha"], "banos": int(e["banos"]), "tipo": linea["tipo"]})
	for i in range(10):
		await process_frame
	mapa.empezar()
	_antes = Time.get_ticks_usec()
	while mapa.get("_t") < 1.0:
		await process_frame
		capa.queue_redraw()
		var ahora := Time.get_ticks_usec()
		_ms.append((ahora - _antes) / 1000.0)
		_antes = ahora
	var orden := _ms.duplicate()
	orden.sort()
	var media := 0.0
	for x in _ms:
		media += x
	media /= maxf(_ms.size(), 1)
	var lentos := 0
	for x in _ms:
		if x > 1000.0 / 30.0:
			lentos += 1
	print("FPS %s %s%s: %d cuadros, promedio %.1f FPS, mediana %.1f, 1%% más lentos %.1f FPS, cuadros sobre 33 ms: %d" % [cual, "liviana" if a.has("liviana") else "normal", " a mano" if a.has("a_mano") else "",
			_ms.size(), 1000.0 / media, 1000.0 / orden[orden.size() / 2], 1000.0 / orden[int(orden.size() * 0.99)], lentos])
	quit()
