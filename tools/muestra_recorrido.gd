extends SceneTree
## Graba cuadro a cuadro la inauguración de una línea hecha por el jugador (herramienta, no una prueba).
## Arma la línea igual que LineasJugador.registrar (variante del Comité, estaciones del grafo, nombres propios) y la muestra con
## RecorridoObra3D. Uso:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-method gl_compatibility --resolution 720x1280 \
##     -s tools/muestra_recorrido.gd -- escena1 /tmp/recorrido 300
## Luego: ffmpeg -framerate 30 -i /tmp/recorrido/%04d.png -pix_fmt yuv420p muestra.mp4

const ESCENAS := {
	"escena1": {"prop": "prop_metro_suroriente", "var": "A", "linea": "Línea Suroriente", "banos": 0, "color": 0,
		"estaciones": ["Plaza Ñuñoa", "Villa Olímpica", "La Florida Norte", "Trinidad", "Plaza Puente Alto"]},
	"escena2": {"prop": "prop_metro_norte", "var": "A", "linea": "Línea Norte", "banos": 0, "color": 1, "previas": ["escena1"],
		"estaciones": ["Mapocho", "Recoleta", "Huechuraba", "Los Libertadores"]},
	"escena3": {"prop": "prop_metro_suroriente", "var": "B", "linea": "Viaducto del Pueblo", "banos": 1, "color": 2,
		"estaciones": ["Irarrázaval", "Quilín", "Las Perdices", "Las Vizcachas", "Cordillera"]},
}
const BANOS := ["Baños universales en todas las estaciones", "Baños tradicionales por sexo", "Baños postergados"]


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
	var estaciones: Array = []
	for id in grafo.estaciones_base(variante):
		if grafo.pos.has(id):
			estaciones.append([grafo.pos[id].x, grafo.pos[id].y])
	var nombres: Array = []
	for i in range(estaciones.size()):
		nombres.append(esc["estaciones"][i] if i < esc["estaciones"].size() else "Estación %d" % (i + 1))
	return {"nombre": esc["linea"], "trazado": variante["trazado"], "estaciones": estaciones, "nombres_estaciones": nombres,
		"elevada": bool(variante.get("elevada", false)), "costo": float(variante.get("costo_musd", 0)), "plazo": variante.get("plazo_anios", 0)}


func _rotulo(texto: String, tam: int, pos: Vector2, color: Color) -> Label:
	var r := Label.new()
	r.text = texto
	r.add_theme_font_size_override("font_size", tam)
	r.add_theme_color_override("font_color", Tema.TINTA)
	r.add_theme_color_override("font_outline_color", Tema.CREMA)
	r.add_theme_constant_override("outline_size", 8)
	r.position = pos
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.size.x = root.get_visible_rect().size.x - pos.x - 24
	var barra := ColorRect.new()
	barra.color = color
	barra.size = Vector2(6, tam * 1.35 * (texto.count("\n") + 1))
	barra.position = Vector2(-16, 3)
	r.add_child(barra)
	return r


func _correr() -> void:
	var a := OS.get_cmdline_user_args()
	var cual := a[0] if a.size() > 0 else "escena1"
	var dir := a[1] if a.size() > 1 else "/tmp/recorrido"
	var n := int(a[2]) if a.size() > 2 else 300
	DirAccess.make_dir_recursive_absolute(dir)
	var crudo: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/propuestas.json"))
	var props: Array = crudo if crudo is Array else (crudo as Dictionary).get("propuestas", [])
	var grafo := GrafoTrazado.new()
	grafo.cargar(JSON.parse_string(FileAccess.get_file_as_string("res://data/geo/grafo_urbano.json")))
	var esc: Dictionary = ESCENAS[cual]
	var linea := _linea(esc, grafo, props)
	var color := RecorridoObra3D.color_de(int(esc["color"]))
	var previas: Array = []
	for p in esc.get("previas", []):
		previas.append({"linea": _linea(ESCENAS[p], grafo, props), "color": RecorridoObra3D.color_de(int(ESCENAS[p]["color"]))})
	var lienzo := Control.new()
	lienzo.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(lienzo)
	var mapa := RecorridoObra3D.new()
	mapa.set_anchors_preset(Control.PRESET_FULL_RECT)
	lienzo.add_child(mapa)
	var nombres: Array = linea["nombres_estaciones"]
	var titulo := _rotulo("%s\n%s – %s" % [linea["nombre"], nombres[0], nombres[-1]], 22, Vector2(32, 28), color)
	lienzo.add_child(titulo)
	var ficha := _rotulo("%d estaciones · %s\nUS$ %d millones · %s años\n%s" % [nombres.size(), "en viaducto" if linea["elevada"] else "subterránea",
			int(linea["costo"]), str(linea["plazo"]), BANOS[int(esc["banos"])]], 15, Vector2(32, 0), color)
	ficha.visible = false
	lienzo.add_child(ficha)
	await process_frame
	mapa.poner_linea(linea, color, linea["elevada"], previas)
	for i in range(8):
		await process_frame
	ficha.position.y = root.get_visible_rect().size.y - 110
	for i in range(n):
		var t := float(i) / float(n - 1)
		mapa.ir_a(t)
		ficha.visible = t >= RecorridoObra3D.T_SALIDA + 0.04
		await process_frame
		await process_frame
		root.get_texture().get_image().save_png("%s/%04d.png" % [dir, i])
	print("listo ", n, " cuadros en ", dir)
	quit()
