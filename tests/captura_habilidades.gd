extends SceneTree
## Capturas del árbol de habilidades (§R15) en vertical (390×844) y horizontal (1280×720), con un personaje a medio camino: algunas
## habilidades compradas, otras a la venta y otras bloqueadas. Solo presentación: no es una prueba. Uso:
##   xvfb-run -a -s "-screen 0 1400x1800x24" godot --path . --rendering-method gl_compatibility --resolution 780x1688 \
##       -s tests/captura_habilidades.gd -- /tmp/hab vertical
##   (horizontal: --resolution 1280x720 y «horizontal»)

var _dir: String = "/tmp"
var _modo: String = "vertical"


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_dir = a[0]
	if a.size() > 1:
		_modo = a[1]
	_correr.call_deferred()


func _motor() -> MotorTurno:
	var datos := Datos.cargar_todo()
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("R", "RRR", "metropolitana", resp, datos["ideologia"])
	var m := Partida.crear(datos, 101, partido)
	m.estado.etapa = "fin_mandato"
	var hab := m.mod.habilidad
	hab.fijar_externos("captura", 24)
	for id in ["neg_1", "neg_2", "neg_3", "com_1", "com_2", "ges_1", "ges_2", "ges_ciencia", "hac_1", "sin_neg_ges"]:
		hab.comprar(id)
	return m


func _correr() -> void:
	var horiz := _modo == "horizontal"
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.content_scale_size = Vector2i(1280, 720) if horiz else Vector2i(390, 844)
	var fondo := ColorRect.new()
	fondo.color = Tema.OCEANO
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(fondo)
	var margen := MarginContainer.new()
	margen.set_anchors_preset(Control.PRESET_FULL_RECT)
	var lado := 40 if horiz else 16
	for k in ["margin_left", "margin_right"]:
		margen.add_theme_constant_override(k, lado)
	margen.add_theme_constant_override("margin_top", 16)
	fondo.add_child(margen)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margen.add_child(sc)
	var sec := SeccionHabilidades.crear(_motor(), true)
	sec.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(sec)
	await _guardar("habilidades_%s_1" % _modo)
	sc.scroll_vertical = int(sc.get_v_scroll_bar().max_value * 0.45)
	await _guardar("habilidades_%s_2" % _modo)
	quit()


func _guardar(nombre: String) -> void:
	for i in range(4):
		await process_frame
	await create_timer(Movimiento.ENFASIS + 0.6).timeout
	root.get_texture().get_image().save_png("%s/%s.png" % [_dir, nombre])
