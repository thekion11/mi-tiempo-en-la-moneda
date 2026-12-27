extends SceneTree
## Graba cuadro a cuadro la inauguración de una línea hecha por el jugador (herramienta, no una prueba).
## Arma la línea igual que LineasJugador.registrar (variante del Comité o trazado propio, estaciones del grafo, nombres propios)
## y la muestra con RecorridoObra3D y RecorridoCapa. Uso:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-method gl_compatibility --resolution 720x1280 \
##     -s tools/muestra_recorrido.gd -- norte_a /tmp/recorrido 600
## Luego: ffmpeg -framerate 25 -i /tmp/recorrido/%04d.png -pix_fmt yuv420p muestra.mp4

const ESCENAS := {
	"norte_a": {"prop": "prop_metro_norte", "var": "A", "linea": "Línea Independencia", "banos": 0, "color": 0, "fecha": "2027-09-01",
		"estaciones": ["Plaza Baquedano", "Mapocho", "Hospitales", "Zapadores"]},
	"norte_b": {"prop": "prop_metro_norte", "var": "B", "linea": "Viaducto Recoleta", "banos": 1, "color": 0, "fecha": "2027-09-01",
		"estaciones": ["Baquedano Norte", "Pío Nono", "Cerro Blanco", "El Salto"]},
	"norte_propio": {"prop": "prop_metro_norte", "var": "A", "linea": "Línea Bellavista", "banos": 2, "color": 0, "fecha": "2027-09-01",
		"propias": [[0.5340, 0.2810], [0.5180, 0.2150], [0.5030, 0.1500], [0.4920, 0.0900], [0.4800, 0.0350]],
		"estaciones": ["Baquedano", "Bellavista", "Dominica", "Santa María", "Vespucio Norte"]},
	"segunda": {"prop": "prop_tranvia_oriente", "var": "A", "linea": "Tranvía Oriente", "banos": 0, "color": 1, "fecha": "2029-06-01",
		"previas": ["norte_a"], "estaciones": ["Tobalaba", "El Golf", "Apoquindo", "Los Dominicos"]},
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
	var nombres: Array = []
	for i in range(estaciones.size()):
		nombres.append(esc["estaciones"][i] if i < esc["estaciones"].size() else "Estación %d" % (i + 1))
	var es_tranvia := String(prop["id"]).contains("tranvia")
	var elevada := bool(variante.get("elevada", false))
	var tipo := "Tranvía a nivel" if es_tranvia else ("Metro en viaducto" if elevada else "Metro subterráneo")
	return {"nombre": esc["linea"], "trazado": trazado, "estaciones": estaciones, "nombres_estaciones": nombres, "elevada": elevada,
		"ficha": RecorridoTrazado.ficha(estaciones.size(), tipo, float(variante["costo_musd"]), float(variante["plazo_anios"]), int(esc["banos"])),
		"subtitulo": "Variante %s · %s" % [variante["id"], variante["nombre"]]}


func _correr() -> void:
	var a := OS.get_cmdline_user_args()
	var cual := a[0] if a.size() > 0 else "norte_a"
	var dir := a[1] if a.size() > 1 else "/tmp/recorrido"
	var n := int(a[2]) if a.size() > 2 else 300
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
			{"subtitulo": linea["subtitulo"], "ficha": linea["ficha"], "banos": int(esc["banos"])})
	for i in range(8):
		await process_frame
	for i in range(n):
		mapa.ir_a(float(i) / float(n - 1))
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png("%s/%04d.png" % [dir, i])
	print("listo ", n, " cuadros en ", dir)
	quit()
