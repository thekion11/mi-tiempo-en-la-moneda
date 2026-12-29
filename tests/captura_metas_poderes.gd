extends SceneTree
## Screenshots for week items 19 and 20 (29-dec-2026): the internal-moves panel with the real number of cards each goal unlocks, and the
## day screen with a character power ready (its notice and, after a tap, the powers it opens). Presentation only, not a test. Usage:
##   xvfb-run -a -s "-screen 0 1400x1800x24" godot --path . --rendering-method gl_compatibility --resolution 390x844 \
##       -s tests/captura_metas_poderes.gd -- /tmp/out vertical
##   (landscape: --resolution 1280x720 and «horizontal»)

var _dir: String = "/tmp"
var _modo: String = "vertical"


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_dir = a[0]
	if a.size() > 1:
		_modo = a[1]
	_correr.call_deferred()


func _correr() -> void:
	var horiz := _modo == "horizontal"
	var tam := Vector2i(1280, 720) if horiz else Vector2i(390, 844)
	Disposicion.escritorio = horiz
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.content_scale_size = Disposicion.base(tam) if horiz else tam
	var datos := Datos.cargar_todo()
	var m := AyudaV2.gobierno(datos, 1919)
	for _i in range(3):  # past the first-day government help
		m.terminar_turno()
	# 1. Internal moves: the goal list.
	var fondo := ColorRect.new()
	fondo.color = Tema.OCEANO
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(fondo)
	var margen := MarginContainer.new()
	margen.set_anchors_preset(Control.PRESET_FULL_RECT)
	for k in ["margin_left", "margin_right"]:
		margen.add_theme_constant_override(k, 40 if horiz else 16)
	margen.add_theme_constant_override("margin_top", 16)
	fondo.add_child(margen)
	var panel: Control = PanelInternos.crear(m, func(_t: String) -> void: pass, func() -> void: pass)
	margen.add_child(panel)
	await _cuadros(4)
	var sc := panel as ScrollContainer if panel is ScrollContainer else panel.find_children("*", "ScrollContainer", true, false)[0] as ScrollContainer
	var titulo: Control = null
	for l: Label in panel.find_children("*", "Label", true, false):
		if l.text == Idioma.t("Buscar metas") or l.text == Idioma.t("Buscar metas").to_upper():
			titulo = l
			break
	if titulo != null and sc != null:
		sc.scroll_vertical = int(titulo.global_position.y - sc.global_position.y) - 8
	await _guardar("metas_%s" % _modo)
	fondo.queue_free()
	await _cuadros(2)
	# 2. Day screen with a mastery power ready (without the weekly assistant, which would cover it in the shot).
	Ajustes.asistente = false
	m.estado.extra["habilidad"] = {"nodos": ["ges_1", "ges_2", "ges_3", "ges_4", "ges_5"], "hitos": {}}
	m.mod.habilidad.fijar_externos("captura", 30)  # points that paid for those nodes (only so the header does not show a debt)
	var d := PantallaDia.new()
	d.reabrir = true
	d.motor = m
	d.datos = datos
	d.geo = Datos.leer_json("res://data/geo/regiones_mapa.json")
	root.add_child(d)
	d.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await _cuadros(6)
	await _guardar("poderes_dia_%s" % _modo, 0.3)
	var t := d._toast
	if t.visible and t.mouse_filter == Control.MOUSE_FILTER_STOP:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = false
		t._gui_input(ev)
		await _guardar("poderes_abiertos_%s" % _modo)
	quit()


func _cuadros(n: int) -> void:
	for i in range(n):
		await process_frame


func _guardar(nombre: String, espera: float = Movimiento.ENFASIS + 0.6) -> void:
	await _cuadros(4)
	await create_timer(espera).timeout
	root.get_texture().get_image().save_png("%s/%s.png" % [_dir, nombre])
