extends SceneTree
## §R15 fase 2: capturas del modo carrera (red, región, candidaturas con primarias, campaña por listas y con segunda vuelta,
## resultado, votación en sala, comisiones, gobierno regional, evento con nombres e historia por capítulos).
## Uso: xvfb-run -a godot --path . --rendering-method gl_compatibility --resolution 390x844 -s tests/captura_carrera_fase2.gd -- /tmp/cap [en]
## (con --resolution 1280x720 usa el formato horizontal). Herramienta de revisión visual, no una prueba.
var _dir := "/tmp/r15/cap2"
var _bot: GDScript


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


func _vida(main: Node, semilla: int, region: String) -> CarreraVida:
	return CarreraVida.crear(main.datos["carrera_vida"], main.datos["coalicion"], semilla, {"nombre": "Camila Fuentes", "region": region, "origen": "medios"})


func _mostrar(p: PantallaCarrera, v: CarreraVida, nombre: String) -> void:
	p.vida = v
	p.cerrar_hoja()
	p._pestana = "vida"
	p._redibujar()
	await _g(nombre)


func _correr() -> void:
	Tutorial.marcar_visto()
	if DisplayServer.window_get_size().x > DisplayServer.window_get_size().y:
		Disposicion.escritorio = true
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	Idioma.aplicar("en" if OS.get_cmdline_user_args().size() > 1 else "es")
	_bot = load("res://tests/test_carrera_fase2.gd")
	FlujoCarrera.nueva(main)
	await process_frame
	var p: PantallaCarrera = main._pantalla
	p._nombre.text = "Camila Fuentes"
	p._al_pie()
	# 1) Vida a los 25 con red, rival y región.
	var v := _vida(main, 101, "metropolitana")
	_bot.bot(v, "diputado", 64, 0, func(x: CarreraVida) -> bool: return x.edad() >= 25 and x.bloqueo() == "")
	await _mostrar(p, v, "01_vida")
	p.abrir_hoja("red")
	await _g("02_red")
	p.abrir_hoja("region")
	await _g("03_region")
	# 2) Evento con nombres.
	var ve := _vida(main, 77, "valparaiso")
	_bot.bot(ve, "diputado", 64, 0, func(x: CarreraVida) -> bool: return String(x.st["pendiente"]) != "" and String(x.evento(String(x.st["pendiente"]))["texto"]).contains("{"))
	if String(ve.st["pendiente"]) != "":
		await _mostrar(p, ve, "04_evento_nombres")
	# 3) Candidaturas con primarias y campaña por listas (diputado).
	var vd := _vida(main, 101, "metropolitana")
	_bot.bot(vd, "diputado", 64, 0, func(x: CarreraVida) -> bool: return x.bloqueo() == "en_campana" and String(x.st["candidatura"]["cargo"]) == "diputado")
	await _mostrar(p, vd, "05_campana_lista")
	for i in range(4):
		CarreraPolitica.campana(vd, ["propaganda", "puerta", "alianza", "debate"][i] if float(vd.st["ahorros"]) >= 1.5 or i > 0 else "puerta")
	await _mostrar(p, vd, "06_resultado_lista")
	var vc := _vida(main, 101, "metropolitana")
	_bot.bot(vc, "diputado", 64, 0, func(x: CarreraVida) -> bool: return CarreraPolitica.inscripcion_abierta(x, "presidencial") and not (x.st["cargos"] as Array).is_empty() and x.bloqueo() == "")
	vc.st["apoyo_partido"] = 35.0
	p.vida = vc
	p.abrir_hoja("candidaturas")
	await _g("07_candidaturas_primarias")
	# 4) En el Congreso: votación en sala y comisiones.
	var vs := _vida(main, 101, "metropolitana")
	_bot.bot(vs, "diputado", 64, 3, func(x: CarreraVida) -> bool: return String(x.st["votacion"]) != "" and String(x.st["pendiente"]) == "")
	await _mostrar(p, vs, "08_votacion")
	p.abrir_hoja("comision")
	await _g("09_comisiones")
	# 5) Gobernador: campaña con segunda vuelta y gobierno regional.
	var vg := _vida(main, 303, "biobio")
	_bot.bot(vg, "gobernador", 64, 0, func(x: CarreraVida) -> bool: return x.bloqueo() == "en_campana" and String(x.st["candidatura"]["cargo"]) == "gobernador")
	await _mostrar(p, vg, "10_campana_balotaje")
	var guardia := 0
	while CarreraPolitica.en_campana(vg) and int(vg.st["candidatura"].get("vuelta", 1)) == 1 and guardia < 10:
		guardia += 1
		CarreraPolitica.campana(vg, "puerta")
	if CarreraPolitica.en_campana(vg):
		await _mostrar(p, vg, "11_segunda_vuelta")
	var vr := _vida(main, 303, "biobio")
	_bot.bot(vr, "gobernador", 64, 5)
	await _mostrar(p, vr, "12_gobierno_regional")
	p.abrir_hoja("proyecto")
	await _g("13_proyectos")
	# 6) Historia por capítulos.
	p.cerrar_hoja()
	p._pestana = "historia"
	p._redibujar()
	await _g("14_historia")
	quit()
