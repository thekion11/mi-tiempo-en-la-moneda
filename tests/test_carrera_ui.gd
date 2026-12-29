extends SceneTree
## §R15: interfaz del modo «Carrera desde cero». Desde la afiliación se abre la carrera; el inicio guarda; cada semestre se juega con
## el botón de pie y queda guardado; las hojas se abren y Atrás las cierra; «Continuar» del menú reproduce la vida exacta; todo cabe a 390 px
## con zonas táctiles de 44 px; y al inscribir la candidatura presidencial se pasa al partido y a la partida de siempre con la vida.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO CARRERA UI: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _cuadros(n: int) -> void:
	for i in range(n):
		await process_frame


func _tactil_y_dentro(raiz: Node, ctx: String) -> void:
	var lienzo := Rect2(Vector2.ZERO, Vector2(390, 844))
	for b in raiz.find_children("*", "Button", true, false):
		var btn := b as Button
		if not btn.is_visible_in_tree():
			continue
		var r := btn.get_global_rect()
		_check(r.size.y >= 44.0 - 0.5 and r.size.x >= 44.0 - 0.5, "%s: «%s» mide al menos 44 px (%s)" % [ctx, btn.name, r.size])
		_check(r.position.x >= -0.5 and r.end.x <= lienzo.end.x + 0.5, "%s: «%s» cabe en 390 px de ancho (%s)" % [ctx, btn.name, r])


func _correr() -> void:
	Movimiento.forzado = 0
	Tutorial.marcar_visto()
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await _cuadros(2)
	Idioma.aplicar("es")
	FlujoCarrera.borrar(Ajustes.ranura)
	var ruta := FlujoCarrera.ruta(Ajustes.ranura)
	# 1) La afiliación ofrece el modo carrera, aparte de las tres opciones de siempre.
	main.mostrar_afiliacion()
	await _cuadros(3)
	var modo: Button = main._pantalla.find_child("ModoCarrera", true, false)
	_check(modo != null, "la afiliación ofrece «Modo carrera: desde los 18 años»")
	if modo == null:
		quit(1)
		return
	modo.pressed.emit()
	await _cuadros(3)
	_check(main._pantalla is PantallaCarrera, "el botón abre la carrera")
	var p: PantallaCarrera = main._pantalla
	_check(p.vida == null and p._nombre != null, "empieza con el formulario de inicio")
	_tactil_y_dentro(p, "inicio")
	p._nombre.text = "Ignacio Morales"
	(p.find_child("Origen_bajos", true, false) as Button).pressed.emit()
	await _cuadros(2)
	p._pie.pressed.emit()
	await _cuadros(3)
	_check(p.vida != null and p.vida.edad() == 18 and String(p.vida.inicio["origen"]) == "bajos", "«Empezar» crea la vida a los 18 con el origen elegido")
	_check(FileAccess.file_exists(ruta), "la carrera queda guardada al empezar")
	_tactil_y_dentro(p, "vida")
	# 2) Hojas: estudios y financiamiento; Atrás cierra la hoja.
	p.abrir_hoja("estudios")
	await _cuadros(2)
	_check(p.find_child("HojaCarrera", true, false) != null, "se abre la hoja de estudios")
	_tactil_y_dentro(p._hoja, "estudios")
	main.atras()
	await _cuadros(2)
	_check(p._hoja == null and main._pantalla == p, "Atrás cierra la hoja y deja la carrera")
	p.abrir_hoja("pagos", "trabajo_social", "instituto")
	await _cuadros(2)
	_tactil_y_dentro(p._hoja, "pagos")
	p.hacer(func() -> Dictionary: return p.vida.estudiar("trabajo_social", "instituto", "gratuidad"))
	await _cuadros(2)
	_check(p.vida.estudiando() and p._hoja == null, "matricularse cierra la hoja")
	for h in ["trabajo", "partido", "candidaturas"]:
		p.abrir_hoja(h)
		await _cuadros(2)
		_tactil_y_dentro(p._hoja, h)
	p.cerrar_hoja()
	# 3) Semestres con el botón de pie; las decisiones bloquean el pie hasta resolverlas.
	for i in range(6):
		if String(p.vida.st["pendiente"]) != "":
			_check(p._pie.disabled, "con un evento pendiente el pie no avanza")
			(p.find_child("Opcion_0", true, false) as Button).pressed.emit()
			await _cuadros(2)
		p._pie.pressed.emit()
		await _cuadros(2)
	_check(int(p.vida.st["t"]) >= 5, "seis toques avanzan los semestres (t = %d)" % int(p.vida.st["t"]))
	var g: Variant = JSON.parse_string(FileAccess.get_file_as_string(ruta))
	_check(g is Dictionary and (g["entradas"] as Array).size() == p.vida.entradas.size(), "cada acción queda guardada")
	p._pestana = "historia"
	p._redibujar()
	await _cuadros(2)
	var hechos := p._cuerpo.get_children().filter(func(n: Node) -> bool: return n is Label and not String(n.name).begins_with("Capitulo"))
	_check(hechos.size() == (p.vida.st["historia"] as Array).size(), "la pestaña Historia muestra cada hecho (%d de %d)" % [hechos.size(), (p.vida.st["historia"] as Array).size()])
	_check(p._cuerpo.find_children("Capitulo*", "Label", false, false).size() >= 1, "la historia se ordena por capítulos")
	_tactil_y_dentro(p, "historia")
	# 3b) Fase 2: hojas de red, región y candidaturas; votación en sala, mandato y campaña por listas o con segunda vuelta.
	p._pestana = "vida"
	for h in ["red", "region", "candidaturas"]:
		p.abrir_hoja(h)
		await _cuadros(2)
		_tactil_y_dentro(p._hoja, h)
	p.cerrar_hoja()
	var fase2: GDScript = load("res://tests/test_carrera_fase2.gd")
	var vida_orig := p.vida
	for obj in [["diputado", "metropolitana", 101], ["gobernador", "biobio", 303]]:
		var vv := CarreraVida.crear(main.datos["carrera_vida"], main.datos["coalicion"], int(obj[2]), {"nombre": "Bot", "region": String(obj[1]), "origen": "medios"})
		fase2.bot(vv, String(obj[0]))
		var guardia := 0
		while vv.bloqueo() != "" and guardia < 20:
			guardia += 1
			if String(vv.st["pendiente"]) != "":
				vv.decidir(String(vv.st["pendiente"]), 0)
			elif String(vv.st["votacion"]) != "":
				break
		if String(obj[0]) == "diputado" and String(vv.st["votacion"]) == "":
			vv.avanzar_semestre("bancada")
			while String(vv.st["pendiente"]) != "":
				vv.decidir(String(vv.st["pendiente"]), 0)
		p.vida = vv
		p._redibujar()
		await _cuadros(2)
		_tactil_y_dentro(p, obj[0])
		if String(obj[0]) == "diputado":
			var bv: Button = p.find_child("Voto_a_favor", true, false)
			_check(bv != null and p._pie.disabled, "el diputado ve la votación en sala y el pie espera su voto")
			if bv != null:
				bv.pressed.emit()
				await _cuadros(2)
				_check(String(vv.st["votacion"]) == "" and (vv.st["votos"] as Array).size() >= 1, "votar en sala deja el voto anotado")
			p.abrir_hoja("comision")
		else:
			_check(p.find_child("Hoja_proyecto", true, false) != null, "el gobernador ve su proyecto regional y el consejo")
			p.abrir_hoja("proyecto")
		await _cuadros(2)
		_tactil_y_dentro(p._hoja, "mandato " + String(obj[0]))
		p.cerrar_hoja()
	# 3c) Fase 3 (§R15c): oferta del gobierno, interpelación, ministerio, ADP, partido propio, distrito, retiro y epílogo.
	var f3 := CarreraVida.crear(main.datos["carrera_vida"], main.datos["coalicion"], 31, {"nombre": "Fase Tres", "region": "metropolitana", "origen": "medios"})
	f3.estudiar("derecho", "universidad", "gratuidad")
	f3.st["t"] = CarreraGobierno.inicio(f3, 1)
	f3.st["oferta"] = {"cargo": "ministro", "cartera": "salud", "k": 1}
	p.vida = f3
	p._redibujar()
	await _cuadros(2)
	var acepta: Button = p.find_child("Oferta_aceptar", true, false)
	_check(acepta != null and p._pie.disabled, "la oferta del gobierno aparece como tarjeta y el pie espera la respuesta")
	_tactil_y_dentro(p, "oferta")
	if acepta != null:
		acepta.pressed.emit()
		await _cuadros(2)
	_check(String(f3.st["cargo"]) == "ministro", "aceptar la oferta te hace ministro")
	f3.st["interpelacion"] = "salud"
	p._redibujar()
	await _cuadros(2)
	var ip: Button = p.find_child("Interpelacion_datos", true, false)
	_check(ip != null and p._pie.disabled, "la interpelación aparece y bloquea el pie")
	_tactil_y_dentro(p, "interpelación")
	if ip != null:
		ip.pressed.emit()
		await _cuadros(2)
	_check(String(f3.st["interpelacion"]) == "" and p.find_child("Foco_agenda", true, false) != null, "tras responder, el ministro elige su foco (agenda del ministerio)")
	_tactil_y_dentro(p, "ministro")
	for h in ["gobierno", "retiro", "partido", "trabajo", "region", "candidaturas"]:
		p.abrir_hoja(h)
		await _cuadros(2)
		_tactil_y_dentro(p._hoja, "hoja " + h)
	p.cerrar_hoja()
	CarreraGobierno.salir(f3, "crisis")
	f3.st["red"] = 80.0
	f3.st["reputacion"] = 70.0
	f3.st["ahorros"] = 20.0
	f3.st["t"] = int(f3.st["t"]) + 2
	p.abrir_hoja("fundar")
	await _cuadros(2)
	_tactil_y_dentro(p._hoja, "fundar")
	(p._hoja.find_child("NombrePartido", true, false) as LineEdit).text = "Movimiento Austral"
	(p._hoja.find_child("SiglaPartido", true, false) as LineEdit).text = "mau"
	(p._hoja.find_child("Orientacion_centro", true, false) as Button).pressed.emit()
	await _cuadros(2)
	_check(CarreraPartido.fundando(f3) and String(f3.st["partido_propio"]["sigla"]) == "MAU" and p.vida.focos_validos().has("firmas"), "fundar desde la hoja empieza a juntar firmas (con su foco)")
	p.abrir_hoja("distritos", "valparaiso")
	await _cuadros(2)
	_tactil_y_dentro(p._hoja, "distritos")
	var dis: Button = p._hoja.find_child("Distrito_7", true, false)
	_check(dis != null, "al mudarte a Valparaíso eliges entre sus distritos")
	if dis != null:
		dis.pressed.emit()
		await _cuadros(2)
	_check(f3.region() == "valparaiso" and int(CarreraListas.distrito(f3)[0]) == 7, "la mudanza deja el distrito elegido")
	p.abrir_hoja("retiro")
	await _cuadros(2)
	(p._hoja.find_child("Retirarme", true, false) as Button).pressed.emit()
	await _cuadros(2)
	_check(f3.terminada() and p._cuerpo.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == "EPÍLOGO DE TU VIDA"), "al retirarte ves el epílogo de tu vida")
	_check(Coleccion.cargar()["logros"].has("vida_ministro"), "el logro «Al gabinete» queda en la colección")
	var gal := GaleriaFinales.crear(main.datos["leyes"], main.datos["carrera_vida"]["logros"])
	root.add_child(gal)
	await _cuadros(2)
	_check(gal.find_child("Ficha_vida_ministro", true, false) != null, "la galería muestra los logros de tu vida")
	gal.queue_free()
	var sec := CarreraTarjetasVida.seccion_fin({"vida": CarreraEpilogo.resumen(f3)}, main.datos["carrera_vida"], "fin_mandato", false)
	_check(sec != null and sec.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == "Un retrato en La Moneda"), "al terminar el mandato presidencial, el epílogo de la vida dice «Un retrato en La Moneda»")
	sec.free()
	p.vida = vida_orig
	p.guardar.emit()  # votar guardó la vida del bot: se vuelve a guardar la original
	p._redibujar()
	var sha := Huella.sha(p.vida.st)
	# 4) «Continuar» del menú reproduce la misma vida.
	main.mostrar_menu()
	await _cuadros(3)
	_check((main._pantalla as PantallaMenu).hay_guardado, "el menú ofrece continuar la carrera")
	main.continuar_guardado()
	await _cuadros(3)
	_check(main._pantalla is PantallaCarrera and Huella.sha((main._pantalla as PantallaCarrera).vida.st) == sha, "continuar reproduce la misma vida")
	# 5) Un guardado dañado no se reproduce: se descarta con aviso.
	var f := FileAccess.open(ruta, FileAccess.WRITE)
	f.store_string("{\"version\": 1, \"semilla\": 3, \"inicio\": {}, \"entradas\": []}")
	f.close()
	main.continuar_guardado()
	await _cuadros(3)
	_check(main._pantalla is PantallaMenu and not FileAccess.file_exists(ruta), "un guardado de carrera dañado vuelve al menú y se aparta")
	# 6) Salto a la presidencia: pantalla del partido y partida de siempre, con la vida en el partido.
	FlujoCarrera.nueva(main)
	await _cuadros(2)
	p = main._pantalla
	p._nombre.text = "Ignacio Morales"
	p._pie.pressed.emit()
	await _cuadros(2)
	var bot: GDScript = load("res://tests/test_carrera_vida.gd")
	bot.jugar_bot(p.vida, String(main.datos["coalicion"][0]["id"]), true)
	p.guardar.emit()
	p._redibujar()
	await _cuadros(2)
	_check(p.vida.terminada() and p._pie.text == "Ir a la campaña presidencial", "al inscribir la candidatura el pie lleva a la campaña presidencial")
	p._pie.pressed.emit()
	await _cuadros(3)
	_check(main._pantalla is PantallaPartido and (main._pantalla as PantallaPartido).afiliacion == "existente" and not (main._pantalla as PantallaPartido).personaje.is_empty(), "se pasa al partido como militante, con el personaje de la carrera")
	var pp: PantallaPartido = main._pantalla
	var resp: Array[Dictionary] = []
	for q in main.datos["ideologia"]["preguntas"]:
		resp.append(q["opciones"][1])
	var partido := GeneradorPartido.construir_partido_afiliado("existente", pp.base, "X", "X", "metropolitana", resp, main.datos["ideologia"], main.datos["leyes"]["afiliacion"])
	MotorPersonaje.crear(partido, pp.personaje, main.datos["leyes"])
	pp.fundado.emit(partido)
	await _cuadros(3)
	_check(main.motor != null and main.motor.estado.partido.has("vida") and not FileAccess.file_exists(ruta), "la partida presidencial empieza con la vida y la carrera se cierra")
	main.mostrar_menu()
	await _cuadros(2)
	print("CARRERA UI: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)
