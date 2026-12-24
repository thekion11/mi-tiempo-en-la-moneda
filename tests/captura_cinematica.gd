extends SceneTree
## Cuadros de la cinemática del legado y capturas del informe (dueño, 24-dic-2026), al cerrar un gobierno jugado por el bot «completo».
## Solo presentación: no es una prueba. Uso (cuadros a 15 por segundo en DIR/cuadros_MODO/, informe en DIR/informe_MODO_N.png):
##   xvfb-run -a -s "-screen 0 1400x1800x24" godot --path . --rendering-method gl_compatibility --resolution 780x1688 \
##       -s tests/captura_cinematica.gd -- /tmp/cine vertical [sobria]

const FPS := 15.0

var _dir: String = "/tmp"
var _modo: String = "vertical"
var _sobria: bool = false
var _video: bool = false  # con --write-movie: no guarda cuadros, solo espera a que termine


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_dir = a[0]
	if a.size() > 1:
		_modo = a[1]
	_sobria = a.size() > 2 and a[2] == "sobria"
	_video = a.has("video")
	_correr.call_deferred()


func _motor() -> MotorTurno:
	var datos := Datos.cargar_todo()
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var m := Partida.crear(datos, 104, GeneradorPartido.construir_partido("Renovación Ciudadana", "RC", "metropolitana", resp, datos["ideologia"]))
	var rng := RandomNumberGenerator.new()
	rng.seed = 104
	for _i in range(8):
		Bots.jugar_turno(m, "completo", rng)
		m.terminar_turno()
	Bots.elegir(m, datos, "completo", rng)
	var n := 0
	while m.estado.etapa == "gobierno" and n < 260:
		Bots.jugar_turno(m, "completo", rng)
		for ev in m.ultimos_eventos:
			if ev.has("opciones"):
				m.eventos.decidir(String(ev["id"]), n % 2)
		m.terminar_turno()
		n += 1
	return m


func _correr() -> void:
	var horiz := _modo == "horizontal"
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.content_scale_size = Vector2i(1280, 720) if horiz else Vector2i(390, 844)
	Movimiento.forzado = 1
	var m := _motor()
	print("captura_cinematica: etapa ", m.estado.etapa)
	var capa := Control.new()
	capa.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(capa)
	var c := CinematicaLegado.mostrar(capa, m, func() -> void: pass, 1 if OS.get_cmdline_user_args().has("despedida") else -1, 1 if _sobria else -1)
	if c == null:
		print("captura_cinematica: sin cinemática")
		quit(1)
		return
	if _video:
		while is_instance_valid(c):
			await process_frame
		quit()
		return
	var carpeta := "%s/cuadros_%s%s" % [_dir, _modo, "_sobria" if _sobria else ""]
	DirAccess.make_dir_recursive_absolute(carpeta)
	var i := 0
	while is_instance_valid(c) and i < int(FPS * 13.0):
		await create_timer(1.0 / FPS).timeout
		root.get_texture().get_image().save_png("%s/%04d.png" % [carpeta, i])
		i += 1
	print("captura_cinematica: %d cuadros" % i)
	if _sobria:
		quit()
		return
	var hoja := InformeLegado.crear(m, ActaLegado.armar(m), Callable())
	capa.add_child(hoja)
	var sc: ScrollContainer = hoja.find_children("*", "ScrollContainer", true, false)[0]
	for k in range(4):
		for _j in range(6):
			await process_frame
		await create_timer(0.8).timeout
		root.get_texture().get_image().save_png("%s/informe_%s_%d.png" % [_dir, _modo, k + 1])
		sc.scroll_vertical += int(sc.size.y * 0.9)
	quit()
