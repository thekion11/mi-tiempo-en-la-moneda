extends SceneTree
## Capturas de la guía de la Carrera (no es prueba). Uso: xvfb-run … --resolution 390x844 -s tests/captura_carrera_guia.gd -- <carpeta> [en]


func _init() -> void:
	_correr.call_deferred()


func _foto(ruta: String) -> void:
	for _i in range(4):
		await process_frame
	await create_timer(0.9).timeout
	root.get_texture().get_image().save_png(ruta)


func _correr() -> void:
	var a := OS.get_cmdline_user_args()
	Tutorial.ruta = "user://preferencias_captura_guia.json"
	Tutorial.marcar_visto("tutorial_visto")
	if DisplayServer.window_get_size().x > DisplayServer.window_get_size().y:
		Disposicion.escritorio = true
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	Idioma.aplicar("en" if a.size() > 1 else "es")
	var suf := "%d%s.png" % [DisplayServer.window_get_size().x, "_en" if a.size() > 1 else ""]
	FlujoCarrera.nueva(main)
	await process_frame
	var p: PantallaCarrera = main._pantalla
	p._nombre.text = "Camila Fuentes"
	p._al_pie()
	var v: CarreraVida = p.vida
	await _foto(a[0].path_join("1_empezar_" + suf))
	p.hacer(func() -> Dictionary: return v.estudiar("derecho", "universidad", "gratuidad"))
	await _foto(a[0].path_join("2_semestre_" + suf))
	var vistos := {"empezar": true, "semestre": true}
	for _i in range(120):
		var clave := CarreraGuia.momento(v)
		if clave == "" and v.bloqueo() == "":
			var h := CarreraGuia.hechos(v)
			clave = String(CarreraGuia.PASOS[h.find(false)][0]) if h.has(false) else ""
		if clave != "" and not vistos.has(clave):
			vistos[clave] = true
			p.redibujar()
			await _foto(a[0].path_join("%d_%s_%s" % [vistos.size(), clave, suf]))
		if vistos.size() > 7:
			break
		if String(v.st["pendiente"]) != "":
			v.decidir(String(v.st["pendiente"]), 0)
		elif String(v.st["votacion"]) != "":
			CarreraMandato.votar(v, String(v.st["votacion"]), "a_favor")
		elif not (v.st["oferta"] as Dictionary).is_empty():
			CarreraGobierno.responder(v, "aceptar")
		elif String(v.st["interpelacion"]) != "":
			CarreraGobierno.interpelar(v, "datos")
		elif CarreraPolitica.en_campana(v):
			CarreraPolitica.campana(v, "puerta")
		else:
			if vistos.has("partido") and String(v.st["partido"]) == "":
				v.afiliar(String(main.datos["coalicion"][0]["id"]))
			for c in ["concejal", "core"]:
				if vistos.has("candidatura") and v.bloqueo() == "" and CarreraPolitica.requisitos(v, c).get("ok", false):
					CarreraPolitica.postular(v, c)
			if v.bloqueo() == "":
				v.avanzar_semestre(String(v.focos_validos().keys()[1]))
	print("vistos ", vistos.keys())
	quit()
