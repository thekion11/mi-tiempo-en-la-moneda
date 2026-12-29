extends SceneTree
## Capturas de la sede de juegos: la tarjeta de deporte con el botón, la carpeta (Continental y Universal) y el estado tras presentar.
## Uso: XDG_DATA_HOME=$(mktemp -d) xvfb-run -a godot --path . --rendering-method gl_compatibility --resolution 390x844 -s tests/captura_sede.gd -- /tmp/capturas [horizontal] [en]
## Herramienta de revisión visual, no una prueba.

var _dir := "/tmp"
var _suf := ""


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_dir = a[0]
	Disposicion.escritorio = a.has("horizontal")
	_suf = ("_h" if a.has("horizontal") else "_v") + ("_en" if a.has("en") else "")
	if a.has("en"):
		Idioma.aplicar("en")
	_correr.call_deferred()


func _guardar(nombre: String) -> void:
	for i in range(4):
		await process_frame
	await create_timer(Movimiento.ENFASIS + 0.6).timeout
	root.get_texture().get_image().save_png("%s/%s%s.png" % [_dir, nombre, _suf])
	print("captura ", nombre, _suf)


func _correr() -> void:
	if Disposicion.escritorio:
		root.content_scale_size = Disposicion.base(root.size)
		await process_frame
	var datos := Datos.cargar_todo()
	var esc: Dictionary = Datos.leer_json("res://data/escenarios/chile_2025.json")
	esc["inicio"] = "gobierno"
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", resp, datos["ideologia"])
	partido["escenario"] = esc
	var m := Partida.crear(datos, 41, partido)
	m.elegir_gabinete(m.estado.gabinete.duplicate())
	var fondo := ColorRect.new()
	fondo.color = Color(0.08, 0.09, 0.11)
	root.add_child(fondo)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var capa := HojasGestion.crear("vitrina", m, func(_t: String) -> void: pass, func() -> void: pass)
	root.add_child(capa)
	var b := capa.find_child("PostularSede", true, false) as Button
	var sc := capa.find_children("*", "ScrollContainer", true, false)
	if b != null and not sc.is_empty():
		await process_frame
		(sc[0] as ScrollContainer).ensure_control_visible(b)
	await _guardar("sede_01_panel")
	b.pressed.emit()
	await process_frame
	var h := capa.find_child("HojaSede", true, false) as HojaSede
	(h.find_child("Tipo_continental", true, false) as Button).pressed.emit()
	await _a_la_vista(h, "Opcion_recintos_nuevos")  # con el aviso del elefante blanco
	await _guardar("sede_02_carpeta_continental")
	(h.find_child("Tipo_universal", true, false) as Button).pressed.emit()
	await _a_la_vista(h, "Resumen")  # el costo total, lo de tu mandato y el resto
	await _guardar("sede_03_carpeta_universal")
	(h.find_child("Tipo_continental", true, false) as Button).pressed.emit()
	await process_frame
	(h.find_child("Presentar", true, false) as Button).pressed.emit()
	await process_frame
	var est := capa.find_child("EstadoSede", true, false) as Control
	if est != null and not sc.is_empty():
		(sc[0] as ScrollContainer).ensure_control_visible(est)
	await _guardar("sede_04_presentada")
	quit(0)


func _a_la_vista(h: Control, nombre: String) -> void:
	## Lleva a la vista de la carpeta el control `nombre` (la hoja se rearma al cambiar el tipo: se busca después de un cuadro).
	await process_frame
	await process_frame
	var c := h.find_child(nombre, true, false) as Control
	var sc := h.find_children("*", "ScrollContainer", true, false)
	if c != null and not sc.is_empty():
		(sc[0] as ScrollContainer).ensure_control_visible(c)
		await process_frame
