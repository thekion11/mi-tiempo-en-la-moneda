extends SceneTree
## Graba cuadro a cuadro la inauguración de una línea hecha por el jugador (herramienta, no una prueba) y mide la cámara.
## Arma la línea igual que LineasJugador.registrar (variante del Comité o trazado propio, estaciones del grafo, nombres propios)
## y la muestra con RecorridoObra3D y RecorridoCapa. Uso:
##   xvfb-run -a -s "-screen 0 1400x1800x24" godot --path . --rendering-method gl_compatibility --resolution 780x1688 \
##     -s tools/muestra_recorrido.gd -- norte_a /tmp/recorrido 600 [390|1280] [liviana] [guardado]
## 390: pantalla de teléfono (390×844 lógicos); 1280: horizontal (1280×720). Sin tamaño, la ventana tal cual (1080×1920 para el video).
## Imprime por escena: distancia de cada estación al trazado dibujado y giro máximo de la cámara (grados por segundo).
## Luego: ffmpeg -framerate 25 -i /tmp/recorrido/%04d.png -pix_fmt yuv420p muestra.mp4

const NOMBRES_LARGOS := ["Hospital Clínico Universidad de Chile", "Plaza de la Ciudadanía y Barrio Cívico", "Parque Bicentenario de la Infancia",
	"Estación Intermodal Lo Valledor Norte", "Universidad Metropolitana de Ciencias de la Educación"]
const ESCENAS := {
	"norte_a": {"prop": "prop_metro_norte", "var": "A", "linea": "Línea Independencia", "banos": 0, "color": 0, "fecha": "2027-09-01"},
	"norte_b": {"prop": "prop_metro_norte", "var": "B", "linea": "Viaducto Recoleta", "banos": 1, "color": 0, "fecha": "2027-09-01"},
	"norte_propio": {"prop": "prop_metro_norte", "var": "A", "linea": "Línea Bellavista", "banos": 2, "color": 0, "fecha": "2027-09-01",
		"propias": [[0.5340, 0.2810], [0.5180, 0.2150], [0.5030, 0.1500], [0.4920, 0.0900], [0.4800, 0.0350]],
		"estaciones": ["Baquedano", "Bellavista", "Dominica", "Santa María", "Vespucio Norte"]},
	"sur_a": {"prop": "prop_metro_suroriente", "var": "A", "linea": "Línea Suroriente", "banos": 2, "color": 2, "fecha": "2028-03-01"},
	"sur_b": {"prop": "prop_metro_suroriente", "var": "B", "linea": "Viaducto Vicuña Mackenna", "banos": 0, "color": 2, "fecha": "2028-03-01"},
	"sur_c": {"prop": "prop_metro_suroriente", "var": "C", "linea": "Sur", "banos": 1, "color": 2, "fecha": "2028-03-01",
		"estaciones": ["A", "B", "C", "D", "E"]},
	"sur_propio": {"prop": "prop_metro_suroriente", "var": "A", "linea": "Línea Libertador Bernardo O'Higgins del Bicentenario", "banos": 2,
		"color": 3, "fecha": "2029-12-20", "propias": [[0.5340, 0.2810], [0.5700, 0.3600], [0.6100, 0.4700], [0.6600, 0.5900], [0.7200, 0.7500]],
		"estaciones": NOMBRES_LARGOS},
	"tren": {"prop": "prop_tren_valparaiso", "var": "A", "linea": "Tren Santiago–Valparaíso", "banos": 2, "color": 4, "fecha": "2029-01-01"},
	"tren_bus": {"prop": "prop_tren_valparaiso", "var": "C", "linea": "Bus rápido a Valparaíso", "banos": 0, "color": 4, "fecha": "2029-01-01"},
	"buses": {"prop": "prop_buses_maipu", "var": "A", "linea": "Corredor Pajaritos", "banos": 0, "color": 5, "fecha": "2027-06-01"},
	"segunda": {"prop": "prop_tranvia_oriente", "var": "A", "linea": "Tranvía Oriente", "banos": 0, "color": 1, "fecha": "2029-06-01",
		"previas": ["norte_a"]},
	"tercera": {"prop": "prop_metro_suroriente", "var": "A", "linea": "Línea Suroriente", "banos": 2, "color": 2, "fecha": "2030-02-01",
		"previas": ["norte_a", "segunda"]},
}


func _init() -> void:
	_correr.call_deferred()


func _linea(esc: Dictionary, grafo: GrafoTrazado, props: Array) -> Dictionary:
	var prop: Dictionary = {}
	for p in props:
		if p["id"] == esc["prop"]:
			prop = p
	var variante: Dictionary = {}
	for v in prop["variantes"]:
		if v["id"] == esc["var"]:
			variante = v
	var ids: Array = grafo.estaciones_base(variante)
	if esc.has("propias"):  # trazado propio: estaciones movidas por el jugador, como en el Comité
		ids = []
		for q in esc["propias"]:
			ids.append(grafo.nodo_cercano(Vector2(q[0], q[1])))
		variante = grafo.variante_modificada(variante, ids, 0.5, 0.5)
	var estaciones: Array = []
	for id in ids:
		if grafo.pos.has(id):
			estaciones.append([snappedf(grafo.pos[id].x, 0.0001), snappedf(grafo.pos[id].y, 0.0001)])
	var fuente: Array = variante["trazado"]
	if not OS.get_cmdline_user_args().has("guardado"):  # por defecto, el trazado limpio propuesto; «guardado» muestra el del juego
		fuente = RecorridoTrazado.ruta_limpia(grafo, ids)["puntos"]
	var trazado: Array = []
	for q in fuente:
		trazado.append([snappedf(float(q[0]), 0.0001), snappedf(float(q[1]), 0.0001)])
	var nombres: Array = []  # sin «estaciones» en la escena: los que sugiere el juego (NombresEstacion), como si el jugador los aceptara
	var sugeridos := NombresEstacion.sugerir(estaciones)
	for i in range(estaciones.size()):
		var propios: Array = esc.get("estaciones", [])
		nombres.append(propios[i] if i < propios.size() else sugeridos[i])
	var tipo := RecorridoVehiculo.tipo_de(String(prop["id"]), String(variante["nombre"]))
	var elevada := bool(variante.get("elevada", false))
	var texto: String = {"tranvia": "Tranvía a nivel", "tren": "Tren en viaducto" if elevada else "Tren", "bus": "Corredor de buses"}.get(tipo,
			"Metro en viaducto" if elevada else "Metro subterráneo")
	return {"nombre": esc["linea"], "trazado": trazado, "estaciones": estaciones, "nombres_estaciones": nombres, "elevada": elevada, "tipo": tipo,
		"ficha": RecorridoTrazado.ficha(estaciones.size(), texto, float(variante["costo_musd"]), _anios_reales(prop, variante), int(esc["banos"]),
				String(prop["id"])),
		"subtitulo": "Variante %s · %s" % [variante["id"], variante["nombre"]]}


func _anios_reales(prop: Dictionary, variante: Dictionary) -> float:
	## Lo que la obra dura de verdad en la partida (MotorCartas: plazo del Comité × la parte que cabe en la capacidad fiscal), no
	## el plazo que muestra el Comité. En el juego, la inauguración usa los días de la obra terminada (con sus retrasos).
	var leyes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/leyes.json"))
	var costo := float(variante["costo_musd"])
	var ratio := 1.0 if costo <= 0.0 else clampf(float(prop["capacidad_musd"]) / costo, float(leyes["dinamica"]["ratio_obra_min"]), 1.0)
	return float(roundi(float(variante["plazo_anios"]) * 365.0 * ratio)) / 365.0


func _correr() -> void:
	var a := OS.get_cmdline_user_args()
	var cual := a[0] if a.size() > 0 else "norte_a"
	var dir := a[1] if a.size() > 1 else "/tmp/recorrido"
	var n := int(a[2]) if a.size() > 2 else 300
	if a.has("390") or a.has("1280"):
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
		root.content_scale_size = Vector2i(390, 844) if a.has("390") else Vector2i(1280, 720)
	DirAccess.make_dir_recursive_absolute(dir)
	var props: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/propuestas.json"))
	var grafo := GrafoTrazado.new()
	grafo.cargar(JSON.parse_string(FileAccess.get_file_as_string("res://data/geo/grafo_urbano.json")))
	var esc: Dictionary = ESCENAS[cual]
	UrbanoBase.fecha_iso = String(esc["fecha"])
	var linea := _linea(esc, grafo, props)
	var previas: Array = []
	for p in esc.get("previas", []):
		previas.append({"linea": _linea(ESCENAS[p], grafo, props), "color": RecorridoTrazado.color_de(int(ESCENAS[p]["color"]))})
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
	await process_frame
	mapa.poner_linea(linea, RecorridoTrazado.color_de(int(esc["color"])), linea["elevada"], previas,
			{"subtitulo": linea["subtitulo"], "ficha": linea["ficha"], "banos": int(esc["banos"]), "tipo": linea["tipo"]})
	_medir(mapa, linea, cual)
	for i in range(8):
		await process_frame
	for i in range(n):
		mapa.ir_a(float(i) / float(n - 1))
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
