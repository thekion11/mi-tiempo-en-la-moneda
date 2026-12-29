extends SceneTree
## Graba cuadro a cuadro la inauguración de una línea hecha por el jugador (herramienta, no una prueba) y mide la cámara.
## Arma la línea igual que LineasJugador.registrar (variante del Comité o trazado propio, estaciones del grafo, nombres propios)
## y la muestra con RecorridoObra3D y RecorridoCapa. Uso:
##   xvfb-run -a -s "-screen 0 1400x1800x24" godot --path . --rendering-method gl_compatibility --resolution 780x1688 \
##     -s tools/muestra_recorrido.gd -- norte_a /tmp/recorrido 600 [390|1280] [liviana] [guardado]
## 390: pantalla de teléfono (390×844 lógicos); 432: video vertical (432×768, 9:16); 1280: horizontal (1280×720). Sin tamaño, la ventana tal cual (1080×1920 para el video).
## Imprime por escena: distancia de cada estación al trazado dibujado y giro máximo de la cámara (grados por segundo).
## Luego: ffmpeg -framerate 25 -i /tmp/recorrido/%04d.png -pix_fmt yuv420p muestra.mp4

func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	var a := OS.get_cmdline_user_args()
	var cual := a[0] if a.size() > 0 else "norte_a"
	var dir := a[1] if a.size() > 1 else "/tmp/recorrido"
	var n := int(a[2]) if a.size() > 2 else 300
	if a.has("390") or a.has("1280") or a.has("432"):  # 432: video vertical 9:16 (1080×1920 a 2,5 veces)
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
		root.content_scale_size = Vector2i(390, 844) if a.has("390") else (Vector2i(432, 768) if a.has("432") else Vector2i(1280, 720))
	DirAccess.make_dir_recursive_absolute(dir)
	var e := EscenasRecorrido.armar(cual)
	UrbanoBase.fecha_iso = String(e["fecha"])
	var linea: Dictionary = e["linea"]
	var previas: Array = e["previas"]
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
	if not a.has("liviana"):
		mapa.alta_calidad()
	else:
		mapa.detalle_tren = false  # calidad liviana: el vehículo sin puertas, equipos ni bogies
	await process_frame
	mapa.poner_linea(linea, e["color"], linea["elevada"], previas,
			{"subtitulo": linea["subtitulo"], "ficha": linea["ficha"], "banos": int(e["banos"]), "tipo": linea["tipo"]})
	_medir(mapa, linea, cual)
	for i in range(8):
		await process_frame
	var solo := -1.0  # «t=0.85»: un solo cuadro en ese instante (para revisar una vista sin grabar toda la animación)
	for x in a:
		if x.begins_with("t="):
			solo = float(x.trim_prefix("t="))
	for i in range(n):
		mapa.ir_a(solo if solo >= 0.0 else float(i) / float(n - 1))
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png("%s/%04d.png" % [dir, i])
	print("listo ", n, " cuadros en ", dir)
	quit()


func _medir(mapa: RecorridoObra3D, linea: Dictionary, cual: String) -> void:
	## Estaciones contra el trazado dibujado y giro de la cámara a 25 cuadros por segundo (37 s).
	var camino: Array = mapa.get("_camino")
	var peor := 0.0
	var cada: Array[String] = []
	for e in linea["estaciones"]:
		var p := mapa._pos(e, 0.0)
		var d := INF
		for q in camino:
			d = minf(d, Vector2(p.x - q.x, p.z - q.z).length())
		peor = maxf(peor, d)
		cada.append("%.0f" % (d * 100.0))
	print("estaciones al trazado (m): ", ", ".join(cada))
	var cam: Camera3D = mapa.get("_cam")
	var cuadros := 925
	var giros: Array[float] = []
	var previo := Vector3.ZERO
	for i in range(cuadros):
		mapa.ir_a(float(i) / float(cuadros - 1))
		var fwd := -cam.global_transform.basis.z
		if i > 0:
			giros.append(rad_to_deg(previo.angle_to(fwd)) * 25.0)
		previo = fwd
	for fase in [["entrada", 0.0, RecorridoObra3D.T_ENTRADA], ["seguimiento", RecorridoObra3D.T_ENTRADA, RecorridoObra3D.T_SALIDA], ["salida", RecorridoObra3D.T_SALIDA, 1.0]]:
		var parte: Array[float] = []
		for i in range(giros.size()):
			var t := float(i + 1) / float(cuadros - 1)
			if t >= float(fase[1]) and t < float(fase[2]):
				parte.append(giros[i])
		var orden := parte.duplicate()
		orden.sort()
		var tirones := 0.0  # cambio de la velocidad de giro entre cuadros seguidos
		var donde := 0.0
		for i in range(1, parte.size()):
			if absf(parte[i] - parte[i - 1]) > tirones:
				tirones = absf(parte[i] - parte[i - 1])
				donde = float(fase[1]) + (float(fase[2]) - float(fase[1])) * float(i) / parte.size()
		print("MEDIDA %s %s (%s): giro máx %.1f °/s, p95 %.1f °/s; tirón máx %.1f °/s en t=%.2f; estación más lejos %.0f m" % [
			cual, fase[0], linea["tipo"], orden[-1], orden[int(orden.size() * 0.95)], tirones, donde, peor * 100.0])
	mapa.ir_a(0.0)
