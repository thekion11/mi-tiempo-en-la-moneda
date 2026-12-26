extends SceneTree
## §R24: capturas de la «Carrera desde el liceo» (inicio con las dos puertas, infancia, semestre con libreta, situación y pregunta,
## explicación, centro de estudiantes, PAES y su resultado, graduación, anuario, 18 años e historia «Antes de los 18»).
## Uso: xvfb-run -a godot --path . --rendering-method gl_compatibility --resolution 390x844 -s tests/captura_carrera_liceo.gd -- /tmp/capturas [en] [grande]
## (con --resolution 1280x720 usa el formato horizontal). Herramienta de revisión visual, no una prueba.
var _dir := "/tmp/r24/cap"
var _p: PantallaCarrera


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_dir = args[0]
	DirAccess.make_dir_recursive_absolute(_dir)
	_correr.call_deferred()


func _g(n: String) -> void:
	for i in range(4):
		await process_frame
	await create_timer(1.0).timeout
	root.get_texture().get_image().save_png("%s/%s.png" % [_dir, n])
	print("captura ", n)


func _t(n: String) -> void:
	var b := _p.find_child(n, true, false) as Button
	if b != null and not b.disabled:
		b.pressed.emit()
	for i in range(2):
		await process_frame


func _correr() -> void:
	Tutorial.marcar_visto()
	var args := OS.get_cmdline_user_args()
	if DisplayServer.window_get_size().x > DisplayServer.window_get_size().y:
		Disposicion.escritorio = true
	Ajustes.texto_grande = args.has("grande")
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	Idioma.aplicar("en" if args.has("en") else "es")
	FlujoCarrera.nueva(main)
	await process_frame
	_p = main._pantalla
	_p.semilla = 2412
	await _t("Desde_liceo")
	_p._nombre.text = "Javiera Contreras"
	await _g("01_inicio")
	_p._al_pie()
	await _g("02_infancia")
	var v := _p.vida
	var vistas := {}
	var g := 0
	while CarreraLiceo.en_liceo(v) and g < 200:
		g += 1
		var pend := CarreraLiceo.pendiente(v)
		match pend:
			"infancia":
				await _t("Opcion_1")
			"evento":
				if not vistas.has("evento"):
					vistas["evento"] = true
					await _g("03_semestre")
				await _t("Opcion_%d" % (g % 3))
			"pregunta":
				if not vistas.has("pregunta"):
					vistas["pregunta"] = true
					await _g("04_pregunta")
				await _t("Respuesta_%d" % (g % 4))
				if not vistas.has("explicacion"):
					vistas["explicacion"] = true
					await _g("05_explicacion")
			"ceal":
				await _t("Ceal_postular")
				await _t("Propuesta_goteras")
				await _t("Gesto_debate")
				await _g("06_ceal")
				await _t("CealVotar")
				await _g("07_ceal_resultado")
			"paes":
				if (v.st["liceo"]["paes"] as Dictionary).has("preguntas"):
					if not vistas.has("paes"):
						vistas["paes"] = true
						await _g("08_paes_pregunta")
					await _t("Respuesta_%d" % (g % 4))
				else:
					await _t("Electiva_historia")
			"graduacion":
				await _g("10_graduacion")
				await _t("Graduacion_1")
				await _g("11_anuario")
			_:
				if int(v.st["liceo"]["sem"]) == 7 and not vistas.has("resultado"):
					vistas["resultado"] = true
					await _g("09_paes_resultado")
				await _t("Foco_estudiar" if g % 2 == 0 else "Foco_barrio")
				_p._al_pie()
				for i in range(2):
					await process_frame
	_p._al_pie()
	await _g("12_dieciocho")
	_p._pestana = "historia"
	_p.redibujar()
	await _g("13_historia")
	FlujoCarrera.borrar(Ajustes.ranura)
	quit(0)
