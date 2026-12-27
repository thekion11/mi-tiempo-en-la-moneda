extends SceneTree
## Capturas de «Tu red»: el mapa urbano con su botón, la pantalla en tres momentos y la imagen para compartir.
## Uso: xvfb-run -a godot --path . --rendering-method gl_compatibility --resolution 390x844 -s tests/captura_red.gd -- <carpeta> 390x844 es
var _dir := "/tmp"
var _pref := ""


func _init() -> void:
	_correr.call_deferred()


func _guardar(n: String) -> void:
	for i in range(5): await process_frame
	await create_timer(0.3).timeout
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [_dir, _pref, n])


func _correr() -> void:
	var a := OS.get_cmdline_user_args()
	_dir = a[0]
	_pref = "%s_%s" % [a[1], a[2]]
	var p := a[1].split("x")
	var tam := Vector2i(int(p[0]), int(p[1]))
	Tutorial.marcar_visto()
	Idioma.aplicar(a[2])
	var horizontal := tam.x > tam.y
	Disposicion.escritorio = horizontal
	root.size = tam
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND if horizontal else Window.CONTENT_SCALE_ASPECT_KEEP_WIDTH
	root.content_scale_size = Disposicion.base(Vector2i(1280, 720)) if horizontal else tam
	var d := Datos.cargar_todo()
	var m := AyudaRed.con_lineas(d, 20261226, int(a[3]) if a.size() > 3 else 2, 60)
	var urb := PantallaUrbano.crear(m, UrbanoBase.datos(), func() -> void: pass, func(_o: Dictionary) -> void: pass)
	root.add_child(urb)
	await _guardar("urbano")
	urb.queue_free()
	await process_frame
	var red := PantallaRed.crear(m)
	root.add_child(red)
	await _guardar("hoy")
	var ver: Button = red.find_child("VerP1", true, false)
	if ver != null:
		ver.pressed.emit()
		await _guardar("linea")
		var pl := red.find_child("PanelLinea", true, false)
		((pl.find_child("Frecuencias", true, false) as Control).get_child(1) as Button).pressed.emit()
		var sc: ScrollContainer = pl.find_children("*", "ScrollContainer", true, false)[0]
		await process_frame
		sc.scroll_vertical = 9999
		await _guardar("linea_abajo")
		pl.queue_free()
		await process_frame
	var barra: HSlider = red.find_child("Tiempo", true, false)
	for h in RedCrecimiento.hitos(m):
		print(">> ", h["iso"], " ", RedCrecimiento.texto(h))
	for v in [-1, 1, 2]:
		barra.value = v
		await _guardar("paso%d" % v)
	var img: Image = await ImagenFinal.pintar(root, PantallaRed.lienzo(m), 2.0)
	img.save_png("%s/%s_imagen.png" % [_dir, _pref])
	quit(0)
