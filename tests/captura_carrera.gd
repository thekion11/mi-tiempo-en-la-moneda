extends SceneTree
## §R15: capturas del modo «Carrera desde cero» (afiliación, inicio, vida, hojas, evento, campaña, resultado, historia, presidencia).
## Uso: xvfb-run -a godot --path . --rendering-method gl_compatibility --resolution 390x844 -s tests/captura_carrera.gd -- /tmp/capturas [en]
## (con --resolution 1280x720 usa el formato horizontal). Herramienta de revisión visual, no una prueba.
var _dir := "/tmp/r15/cap"
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: _dir = args[0]
	DirAccess.make_dir_recursive_absolute(_dir)
	_correr.call_deferred()
func _g(n: String) -> void:
	for i in range(4): await process_frame
	await create_timer(1.2).timeout
	root.get_texture().get_image().save_png("%s/%s.png" % [_dir, n]); print("captura ", n)
func _correr() -> void:
	Tutorial.marcar_visto()
	if DisplayServer.window_get_size().x > DisplayServer.window_get_size().y:
		Disposicion.escritorio = true
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	Idioma.aplicar("en" if OS.get_cmdline_user_args().size() > 1 else "es")
	main.mostrar_afiliacion()
	await _g("01_afiliacion")
	FlujoCarrera.nueva(main)
	await process_frame
	var p: PantallaCarrera = main._pantalla
	p._nombre.text = "Camila Fuentes"
	await _g("02_inicio")
	p._al_pie()
	await _g("03_vida_18")
	p.abrir_hoja("estudios")
	await _g("04_estudios")
	p.abrir_hoja("pagos", "derecho", "universidad")
	await _g("05_pagos")
	p.hacer(func() -> Dictionary: return p.vida.estudiar("derecho", "universidad", "gratuidad"))
	p.hacer(func() -> Dictionary: return p.vida.afiliar(String(main.datos["coalicion"][0]["id"])))
	var v: CarreraVida = p.vida
	var guardia := 0
	while guardia < 200 and not (CarreraPolitica.en_campana(v)):
		guardia += 1
		if String(v.st["pendiente"]) != "":
			if guardia > 3 and not FileAccess.file_exists(_dir + "/06_evento.png"):
				p._redibujar()
				await _g("06_evento")
			v.decidir(String(v.st["pendiente"]), 0)
			continue
		if bool(CarreraPolitica.requisitos(v, "concejal")["ok"]) and v.edad() >= 26:
			p.abrir_hoja("candidaturas")
			await _g("07_candidaturas")
			p.hacer(func() -> Dictionary: return CarreraPolitica.postular(v, "concejal"))
			continue
		if String(v.st["trabajo"]) == "" and not v.estudiando():
			v.tomar_trabajo("profesional_publico")
		v.avanzar_semestre("estudiar" if v.estudiando() else ("descansar" if float(v.st["bienestar"]) < 35.0 else "militar"))
	p._redibujar()
	await _g("08_campana")
	for i in range(4):
		p.hacer(func() -> Dictionary: return CarreraPolitica.campana(v, "puerta"))
	await _g("09_resultado")
	p._pestana = "historia"
	p._redibujar()
	await _g("10_historia")
	p._pestana = "vida"
	while guardia < 400 and not v.terminada():
		guardia += 1
		if String(v.st["pendiente"]) != "":
			v.decidir(String(v.st["pendiente"]), 0)
			continue
		if CarreraPolitica.en_campana(v):
			CarreraPolitica.campana(v, "puerta")
			continue
		if bool(CarreraPolitica.requisitos(v, "presidente", "partido")["ok"]):
			CarreraPresidencia.ir_a_presidencia(v, "partido")
			break
		if bool(CarreraPolitica.requisitos(v, "presidente", "independiente")["ok"]):
			CarreraPresidencia.ir_a_presidencia(v, "independiente")
			break
		var fv := v.focos_validos()
		v.avanzar_semestre("militar" if fv.has("militar") else String(fv.keys()[0]))
	p._redibujar()
	await _g("11_presidencia")
	p._al_pie()
	await _g("12_partido")
	quit()
