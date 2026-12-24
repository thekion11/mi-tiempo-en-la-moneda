extends SceneTree
## §R15c fase 3: capturas del modo carrera (oferta del gobierno, ministro, interpelación, hoja Gobierno con ADP,
## partido con elección interna, partido propio, empresa, distritos, retiro, epílogo, galería e historia).
## Uso: xvfb-run -a godot --path . --rendering-method gl_compatibility --resolution 390x844 -s tests/captura_carrera_fase3.gd -- /tmp/cap [en]
## (con --resolution 1280x720 usa el formato horizontal). Herramienta de revisión visual, no una prueba.
var _dir := "/tmp/r15/cap3"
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


func _vida(main: Node, semilla: int, region: String, origen: String = "medios") -> CarreraVida:
	return CarreraVida.crear(main.datos["carrera_vida"], main.datos["coalicion"], semilla, {"nombre": "Camila Fuentes", "region": region, "origen": origen})


func _limpiar(v: CarreraVida) -> void:
	while String(v.st["pendiente"]) != "":
		v.decidir(String(v.st["pendiente"]), 0)


func _mostrar(p: PantallaCarrera, v: CarreraVida, nombre: String) -> void:
	_limpiar(v)
	p.vida = v
	p.cerrar_hoja()
	p._pestana = "vida"
	p._redibujar()
	await _g(nombre)


func _hoja(p: PantallaCarrera, h: String, nombre: String, arg: Variant = null) -> void:
	if arg == null:
		p.abrir_hoja(h)
	else:
		p.abrir_hoja(h, arg)
	await _g(nombre)


func _correr() -> void:
	Tutorial.marcar_visto()
	if DisplayServer.window_get_size().x > DisplayServer.window_get_size().y:
		Disposicion.escritorio = true
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	Idioma.aplicar("en" if OS.get_cmdline_user_args().size() > 1 else "es")
	_bot = load("res://tests/test_carrera_fase3.gd")
	FlujoCarrera.nueva(main)
	await process_frame
	var p: PantallaCarrera = main._pantalla
	p._nombre.text = "Camila Fuentes"
	p._al_pie()
	var coal: Array = main.datos["coalicion"]
	var grande := ""
	for x in coal:
		if String(x["alias_bloque"]) == "Bloque de la Aurora" and (grande == "" or int(x["escanos_camara"]) > int(coal.filter(func(y: Dictionary) -> bool: return String(y["id"]) == grande)[0]["escanos_camara"])):
			grande = String(x["id"])
	# 1) Militante del bloque de gobierno: oferta, ministerio, interpelación y hoja Gobierno.
	var vg := _vida(main, 7000, "metropolitana")
	var plan := {"partido": grande, "acepta": false, "magister": true, "max_edad": 30, "focos": ["militar", "contactos", "militar", "voluntariado"]}
	_bot.bot(vg, plan)
	while (vg.st["oferta"] as Dictionary).is_empty() and vg.edad() < 60 and not vg.terminada():
		_limpiar(vg)
		if String(vg.st["votacion"]) != "":
			CarreraMandato.votar(vg, String(vg.st["votacion"]), "a_favor")
		elif CarreraPolitica.en_campana(vg):
			CarreraPolitica.campana(vg, "puerta")
		else:
			vg.avanzar_semestre(_bot._foco(vg, plan))
	if String(vg.st["oferta"].get("cargo", "")) == "subsecretario":
		CarreraGobierno.responder(vg, "aceptar")
		while (vg.st["oferta"] as Dictionary).is_empty() and vg.edad() < 60 and String(vg.st["cargo"]) != "" and not vg.terminada():
			_limpiar(vg)
			if String(vg.st["interpelacion"]) != "":
				CarreraGobierno.interpelar(vg, "datos")
			else:
				vg.avanzar_semestre(_bot._foco(vg, plan))
	print("oferta a los %d: %s" % [vg.edad(), vg.st["oferta"]])
	await _mostrar(p, vg, "01_oferta_ministerio")
	CarreraGobierno.responder(vg, "aceptar")
	await _mostrar(p, vg, "02_ministro")
	if String(vg.st["interpelacion"]) == "":
		vg.st["interpelacion"] = String(vg.st["mandato"].get("cartera", "salud"))  # solo para la captura
	await _mostrar(p, vg, "03_interpelacion")
	CarreraGobierno.interpelar(vg, "datos")
	await _hoja(p, "gobierno", "04_hoja_gobierno")
	# 2) Alta Dirección Pública, sin militancia.
	var va := _vida(main, 8001, "valparaiso")
	_bot.bot(va, {"carrera": "ing_comercial", "adp": true, "magister": true, "max_edad": 45, "trabajos": ["profesional_publico", "profesional_privado"], "focos": ["contactos", "voluntariado", "ahorrar"]})
	if String(va.st["cargo"]) == "jefe_servicio":
		await _mostrar(p, va, "05_jefe_servicio")
	_limpiar(va)
	p.vida = va
	await _hoja(p, "gobierno", "06_hoja_adp")
	# 3) Dentro del partido: elección interna.
	var vp := _vida(main, 9700, "metropolitana")
	_bot.bot(vp, {"partido": String(coal[0]["id"]), "interna": false, "max_edad": 29})
	_limpiar(vp)
	p.vida = vp
	p.cerrar_hoja()
	p._redibujar()
	await _hoja(p, "partido", "07_hoja_partido")
	# 4) Emprendimiento: la empresa crece o se vende.
	var ve := _vida(main, 9500, "metropolitana", "altos")
	_bot.bot(ve, {"carrera": "ing_comercial", "max_edad": 40, "empresa": true, "trabajos": ["emprender"], "focos": ["ahorrar", "contactos"]})
	await _mostrar(p, ve, "08_empresa_vida")
	await _hoja(p, "trabajo", "09_hoja_empleo_empresa")
	# 5) Partido propio: fundar y juntar firmas.
	var vf := _vida(main, 9800, "araucania", "altos")
	_bot.bot(vf, {"max_edad": 30, "trabajos": ["profesional_privado"], "focos": ["contactos", "voluntariado", "redes"]})
	_limpiar(vf)
	p.vida = vf
	p.cerrar_hoja()
	p._redibujar()
	await _hoja(p, "fundar", "10_fundar_partido")
	vf.st["red"] = 80.0  # solo para la captura: que alcance para fundar
	vf.st["reputacion"] = 70.0
	vf.st["ahorros"] = maxf(float(vf.st["ahorros"]), 20.0)
	CarreraPartido.fundar(vf, "Movimiento Austral", "mau", "centro")
	for i in range(3):
		_limpiar(vf)
		vf.avanzar_semestre("firmas")
	_limpiar(vf)
	await _hoja(p, "partido", "11_partido_propio_firmas")
	# 6) Distritos al mudarte.
	await _hoja(p, "distritos", "12_distritos", "valparaiso")
	# 7) Retiro y epílogo.
	var vr := _vida(main, 9900, "coquimbo")
	_bot.bot(vr, {"partido": grande, "acepta": true, "max_edad": 54, "escalera": ["concejal", "alcalde"]})
	_limpiar(vr)
	p.vida = vr
	p.cerrar_hoja()
	p._redibujar()
	await _hoja(p, "retiro", "13_hoja_retiro")
	(p._hoja.find_child("Retirarme", true, false) as Button).pressed.emit()
	await _g("14_epilogo")
	p._pestana = "historia"
	p._redibujar()
	await _g("15_historia")
	# 8) Galería con los logros de tu vida.
	var gal := GaleriaFinales.crear(main.datos["leyes"], main.datos["carrera_vida"]["logros"])
	root.add_child(gal)
	await process_frame
	var vida_sec: Control = gal.find_child("Ficha_vida_titulo", true, false)
	if vida_sec != null:
		var sc := vida_sec.get_parent()
		while sc != null and not (sc is ScrollContainer):
			sc = sc.get_parent()
		if sc != null:
			await process_frame
			var scc := sc as ScrollContainer
			scc.scroll_vertical = int(vida_sec.global_position.y - scc.global_position.y) + scc.scroll_vertical - 60
	await _g("16_galeria_logros_vida")
	gal.queue_free()
	quit()
