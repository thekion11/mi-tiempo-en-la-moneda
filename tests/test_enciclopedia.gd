extends SceneTree
## Enciclopedia y colección de cartas (dueño, 22-dic-2026): datos, descubrimiento, archivo dañado, trucos, muestra, época inyectada solo con
## datos, búsqueda con y sin tildes, volver atrás, 360x640 con letra ×1,5, horizontal, tiempos y animaciones apagadas o reducidas.

var _fallos := 0
var _datos: Dictionary


func _check(ok: bool, msg: String) -> void:
	if not ok:
		_fallos += 1
		print("FALLO: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _borrar() -> void:
	for r in [EnciclopediaColeccion.ruta(), EnciclopediaColeccion.ruta() + ".tmp"]:
		if FileAccess.file_exists(r):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(r))
	EnciclopediaColeccion.olvidar()


func _escribir(t: String) -> void:
	var f := FileAccess.open(EnciclopediaColeccion.ruta(), FileAccess.WRITE)
	f.store_string(t)
	f.close()
	EnciclopediaColeccion.olvidar()


func _cuadros(n: int) -> void:
	for _i in range(n):
		await process_frame


func _correr() -> void:
	EnciclopediaColeccion.prefijo = "user://prueba_enc_"
	Coleccion.prefijo = "user://prueba_enc_"
	_borrar()
	_datos = Datos.cargar_todo()
	_catalogo()
	_epoca_inyectada()
	_archivo()
	_partidas()
	await _pantalla()
	await _tamanos()
	await _movimiento()
	await _accesos()
	_borrar()
	print("test_enciclopedia: ", "OK" if _fallos == 0 else "FALLOS %d" % _fallos)
	quit(1 if _fallos > 0 else 0)


func _catalogo() -> void:
	var cat := EnciclopediaCatalogo.comun(_datos)
	var propias: Array = Epoca.indice()["escenario"]["propias"]["cartas"]
	var suma := 0
	var vistos := {}
	for c in cat.conjuntos():
		suma += (c["cartas"] as Array).size()
		for k in c["cartas"]:
			_check(not vistos.has(k["id"]), "la carta %s está en un solo conjunto" % k["id"])
			vistos[k["id"]] = true
	_check(suma == (_datos["cartas"] as Array).size() + propias.size(), "todas las cartas tienen conjunto (%d)" % suma)
	_check(cat.conjuntos().size() == 1 + (Epoca.indice()["epocas"] as Array).size(), "un conjunto por época, más el actual")
	_check(cat.paginas("instituciones").size() == (Datos.leer_json("res://data/instituciones.json") as Array).size(), "todas las instituciones")
	_check(cat.paginas("paises").size() == cat.mundo()["paises"].size() + cat.mundo()["organismos"].size(), "todos los países y organismos")
	_check(cat.paginas("conceptos").size() == Glosario.TERMINOS.size(), "los conceptos son los del Glosario")
	for c in ["epocas", "instituciones", "paises", "conceptos"]:
		for p in cat.paginas(c):
			_check(cat.pagina(p["id"]) == p and String(p["titulo"]) != "", "página %s con título e id único" % p["id"])
			var f := FichaEnciclopedia.crear(p, cat, Callable(), Callable())
			_check(f.get_child_count() >= 2 and (_textos(f).contains("Fuente: ") or _textos(f).contains("Término del juego")), "la página %s trae contenido y fuente" % p["id"])
			f.free()
	# Personas: solo figuras de la lista revisada, todas fallecidas antes del corte
	var corte := String(EpocaFiguras.todo()["corte"])
	for f in EpocaFiguras.todo()["figuras"]:
		_check(String(f["fallecimiento"]) != "" and String(f["fallecimiento"]) <= corte, "figura fallecida antes del corte: %s" % f["id"])
	# Búsqueda con y sin tildes
	var con := cat.buscar("instituciones", "contraloría")
	_check(con.size() == 1 and cat.buscar("instituciones", "CONTRALORIA") == con, "busca con y sin tildes")
	_check(cat.buscar("paises", "peru").size() >= 1 and cat.buscar("", "quorum").size() >= 1, "busca países y en toda la enciclopedia")
	_check(cat.buscar("", "zzzz").is_empty(), "sin coincidencias")
	for t in ["  CONTRALORÍA  ", "contralori\u0301a"]:  # espacios; la tilde suelta que mandan algunos teclados
		_check(cat.buscar("instituciones", t) == con, "busca «%s»" % t)
	for par in [["Ñuñoa", "nunoa"], ["Körner", "korner"], ["GÜIÑEZ", "guinez"], ["Çà", "ca"]]:
		_check(EnciclopediaCatalogo.plano(par[0]) == par[1], "sin marcas: %s" % par[0])
	# Una carta sin descubrir no revela su título ni en la búsqueda, y da pistas de época y tema
	var p: Dictionary = cat.paginas("cartas")[0]
	_check(not (p in cat.buscar("cartas", String(p["titulo"]))), "la búsqueda no revela una carta sin descubrir")
	_check(p in cat.buscar("cartas", EnciclopediaCatalogo.nombre_tema(p["tema"])), "se encuentra por su tema")
	var ft := FichaEnciclopedia.crear(p, cat, Callable(), Callable())
	_check(not _textos(ft).contains(String(p["titulo"])) and _textos(ft).contains("Época: 2025 en adelante") and _textos(ft).contains("Tema: "), "silueta con pistas")
	ft.free()
	_check(EnciclopediaColeccion.descubrir([p["cid"], p["cid"], ""]) == 1, "se descubre una vez")
	_check(cat.buscar("cartas", String(p["titulo"])).has(p) and cat.buscar("cartas", "")[0] == p, "descubierta: se busca por título y va primero")
	_check(cat.avance().x == 1 and cat.avance("colonia").x == 0, "cuenta por conjunto")
	for i in range(0, cat.paginas("cartas").size(), 25):  # muestra de fichas de todas las fuentes
		var q: Dictionary = cat.paginas("cartas")[i]
		EnciclopediaColeccion.descubrir([q["cid"]])
		var f2 := FichaEnciclopedia.crear(q, cat, Callable(), Callable())
		_check(_textos(f2).contains("cifras ilustrativas"), "la carta %s rotula sus cifras" % q["cid"])
		f2.free()
	_borrar()


func _textos(n: Node) -> String:
	var t := ""
	for l in n.find_children("*", "Label", true, false):
		t += (l as Label).text + "\n"
	return t


func _epoca_inyectada() -> void:
	## Una época futura con sus cartas entra solo agregando datos al índice, sin tocar código.
	var ind: Dictionary = Epoca.indice().duplicate(true)
	(ind["epocas"] as Array).append({"id": "epoca_ficticia", "titulo": "Época ficticia", "periodo": {"desde": "2200-01-01", "hasta": "2250-01-01"}, "archivo": "x", "gobiernos": []})
	(ind["epocas"] as Array).append({"id": "epoca_vacia", "titulo": "Época vacía", "periodo": {"desde": "2300-01-01", "hasta": "2310-01-01"}, "archivo": "y", "gobiernos": []})
	var carta := {"id": "esc_c_fic_uno", "categoria": "salud", "costo_pa": 1, "titulo": "Carta del futuro", "sabor": "Prueba.", "efectos": [{"ind": "aprobacion", "delta": 1}]}
	var dos: Dictionary = carta.duplicate(true)
	dos["id"] = "esc_c_fic_dos"
	ind["escenario"]["propias"]["cartas"].append({"desde": 2190, "hasta": 2210, "carta": carta})  # por años
	ind["escenario"]["propias"]["cartas"].append({"desde": 1600, "hasta": 1650, "epoca": "epoca_ficticia", "carta": dos})  # por su campo «epoca»
	for caso in [["lejos", 2900, 2950, ""], ["sin_epoca", 2900, 2950, "epoca_que_no_existe"]]:  # sin años en común o con una época mal escrita: no se pierde
		var otra: Dictionary = carta.duplicate(true)
		otra["id"] = "esc_c_" + caso[0]
		ind["escenario"]["propias"]["cartas"].append({"desde": caso[1], "hasta": caso[2], "epoca": caso[3], "carta": otra})
	var cat := EnciclopediaCatalogo.new(_datos["cartas"], _datos["leyes"], ind)
	_check(cat.avance("epoca_vacia") == Vector2i(0, 2), "una carta de años sin época va a la más cercana")
	ind["escenario"]["propias"]["cartas"] = (ind["escenario"]["propias"]["cartas"] as Array).slice(0, -2)
	cat = EnciclopediaCatalogo.new(_datos["cartas"], _datos["leyes"], ind)
	_check(cat.avance("epoca_ficticia") == Vector2i(0, 2), "la época inyectada tiene sus 2 cartas")
	EnciclopediaColeccion.descubrir(["esc_c_fic_uno", "esc_c_fic_dos"])
	_check(FichaEnciclopedia.texto_avance(cat.avance("epoca_ficticia")).contains("conjunto completo"), "conjunto completo")
	_check(cat.buscar("cartas", "futuro", {"conj": "epoca_ficticia"}).size() == 2, "sus cartas se filtran por época")
	var f := FichaEnciclopedia.crear(cat.pagina("epoca:epoca_vacia"), cat, Callable(), Callable())
	_check(f.find_child("Proximamente", true, false) != null, "una época sin cartas propias dice «próximamente»")
	f.free()
	_borrar()


func _archivo() -> void:
	EnciclopediaColeccion.descubrir(["a1", "a2"], "2026-12-22")
	EnciclopediaColeccion.leida("a1")
	EnciclopediaColeccion.volcar()
	EnciclopediaColeccion.olvidar()
	_check(EnciclopediaColeccion.fecha("a1") == "2026-12-22" and not EnciclopediaColeccion.es_nueva("a1") and EnciclopediaColeccion.es_nueva("a2"), "guarda la fecha y lo que falta por leer")
	for malo in ["", "{", "[]", "{\"cartas\": 5, \"nuevas\": [1]}", "{\"cartas\": {\"x\": 3}, \"nuevas\": {\"z\": true}}"]:
		_escribir(malo)
		_check((EnciclopediaColeccion.datos()["cartas"] as Dictionary).is_empty() and (EnciclopediaColeccion.datos()["nuevas"] as Dictionary).is_empty(), "archivo dañado parte de cero: %s" % malo)
	_escribir("{\"cartas\": {\"bien\": \"2026-01-01\", \"mal\": []}}")
	_check(EnciclopediaColeccion.descubierta("bien") and not EnciclopediaColeccion.descubierta("mal"), "de un archivo a medias se conserva lo sano")
	_escribir("{\"cartas\": {\"a\": \"ab-cd-efgh\", \"b\": \"%s\", \"c\": \"2026-13-40\"}}" % "x".repeat(50000))
	for id in ["a", "b", "c"]:
		_check(EnciclopediaColeccion.descubierta(id) and EnciclopediaColeccion.fecha(id) == "", "una fecha dañada no se muestra (%s)" % id)
	# Un archivo ajeno (enorme, o con más ids que el tope) no se lee ni deja la colección llena de basura
	var basura := {}
	for i in range(EnciclopediaColeccion.MAX_CARTAS + 1):
		basura["basura_%d" % i] = "2026-01-01"
	for t in [JSON.stringify({"cartas": basura}), "{\"cartas\": {\"x\": \"2026-01-01\"}}" + " ".repeat(EnciclopediaColeccion.MAX_BYTES)]:
		_escribir(t)
		_check((EnciclopediaColeccion.datos()["cartas"] as Dictionary).is_empty() and EnciclopediaColeccion.descubrir(["real"]) == 1, "archivo ajeno de %d bytes: se parte de cero" % t.length())
	# Ids que ya no existen (carta retirada o de un escenario propio): se guardan, pero no cuentan como nuevas ni como descubiertas
	_borrar()
	var cat := EnciclopediaCatalogo.comun(_datos)
	EnciclopediaColeccion.descubrir(["carta_retirada", String(_datos["cartas"][0]["id"])])
	_check(cat.nuevas() == 1 and cat.avance().x == 1 and cat.buscar("cartas", "", {"nuevas": true}).size() == 1, "un id sin carta no cuenta")
	_borrar()


func _motor(semilla: int) -> MotorTurno:
	var resp: Array[Dictionary] = []
	for p in _datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	return Partida.crear(_datos, semilla, GeneradorPartido.construir_partido("R", "R", "metropolitana", resp, _datos["ideologia"]))


func _partidas() -> void:
	var m := _motor(5)
	var gemelo := _motor(5)
	var antes := EnciclopediaColeccion.escrituras
	EnciclopediaColeccion.ver(m)
	_check(EnciclopediaColeccion.descubierta(String(m.estado.mano[0]["id"])), "la mano se descubre")
	for _i in range(20):
		EnciclopediaColeccion.ver(m)
	_check(EnciclopediaColeccion.escrituras == antes, "ver cartas no escribe a disco")
	m.estado.cartas_ejecutadas["ley_de_prueba"] = true
	EnciclopediaColeccion.ver(m)
	_check(EnciclopediaColeccion.descubierta("ley_de_prueba"), "lo jugado o presentado también cuenta")
	m.estado.cartas_ejecutadas.erase("ley_de_prueba")
	m.terminar_turno()
	gemelo.terminar_turno()
	EnciclopediaColeccion.ver(m)
	_check(EnciclopediaColeccion.escrituras == antes + 1, "una escritura por semana")
	_check(JSON.stringify(m.estado.indicadores) == JSON.stringify(gemelo.estado.indicadores) and str(m.estado.mano.map(func(c: Dictionary) -> String: return c["id"])) == str(gemelo.estado.mano.map(func(c: Dictionary) -> String: return c["id"])), "la partida sigue igual con la enciclopedia")
	_borrar()
	m.mod.trucos.aplicar("capital", 5.0)
	_check(m.mod.trucos.con_trucos(), "la partida quedó marcada con trucos")
	EnciclopediaColeccion.ver(m)
	_check((EnciclopediaColeccion.datos()["cartas"] as Dictionary).is_empty(), "una partida con trucos no suma")
	_borrar()
	var guion := GDScript.new()
	guion.source_code = "extends Node\nvar RUTA_GUARDADO := \"%s\"\n" % PartidaMuestra.RUTA
	guion.reload()
	var falso: Node = guion.new()
	root.add_child(falso)
	EnciclopediaColeccion.ver(gemelo)
	_check((EnciclopediaColeccion.datos()["cartas"] as Dictionary).is_empty(), "la partida de muestra no suma")
	falso.free()
	_borrar()


func _abrir(padre: Node) -> PantallaEnciclopedia:
	var p := PantallaEnciclopedia.abrir(padre, _datos)
	return p


func _pantalla() -> void:
	var base := Control.new()
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(base)
	EnciclopediaCatalogo._comun = null
	EnciclopediaCatalogo.comun(_datos)
	var t0 := Time.get_ticks_usec()
	var e := _abrir(base)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	t0 = Time.get_ticks_usec()
	e.ir_a("cartas")
	var ms2 := (Time.get_ticks_usec() - t0) / 1000.0
	print("enciclopedia: abre en %.1f ms; lista de cartas por primera vez en %.1f ms" % [ms, ms2])
	_check(ms < 100.0, "abre en menos de 100 ms (%.1f)" % ms)
	_check(ms2 < 200.0, "la primera lista de cartas en menos de 200 ms (%.1f)" % ms2)
	await _cuadros(3)
	_check(e._lista.datos().size() > 2000 and e._lista._filas.size() < 40, "lista virtual: %d filas para %d cartas" % [e._lista._filas.size(), e._lista.datos().size()])
	# Desplazar hasta el final: las filas a la vista muestran su dato
	e._lista.scroll_vertical = int(e._lista._lienzo.size.y)
	await _cuadros(2)
	var ultima := false
	for f in e._lista.filas_visibles():
		var i := int(f.get_meta("indice"))
		_check(is_equal_approx(f.position.y, float(i) * (e._lista.alto + ListaVirtual.SEP)) and f.accessibility_name.contains(String(e._lista.datos()[i]["sub"])), "fila %d en su lugar y legible para el lector" % i)
		ultima = ultima or i == e._lista.datos().size() - 1
	_check(ultima, "al final se ve la última carta")
	# Página, enlace y vuelta atrás paso a paso
	e.ir_a("epocas")
	_check(e._lista.datos()[0]["id"] == "epoca:colonia", "épocas en orden")
	e._lista.filas_visibles()[0].pressed.emit()
	await _cuadros(2)
	_check(e._ficha.visible and not e._lista.visible, "vertical: la página reemplaza a la lista")
	var rel := e._ficha.find_children("Rel_*", "Button", true, false)
	_check(rel.size() > 3, "la época enlaza a sus gobiernos")
	(rel[0] as Button).pressed.emit()
	await _cuadros(2)
	var pasos := [2, 1, 0]
	for n in pasos:
		_check(e._historia.size() == n, "historial de páginas %d" % n)
		if n > 0:
			(e.get_meta("atras") as Callable).call()
	_check(e._lista.visible and e.categoria == "epocas", "atrás vuelve a la lista")
	e.atras()
	_check(e.categoria == "" and e._portada.visible, "atrás vuelve a la portada")
	e._busca.text = "tribunal"
	e._filtrar()
	_check(e._lista.visible and not e._lista.datos().is_empty(), "búsqueda general desde la portada")
	e.atras()
	_check(e._portada.visible and e._busca.text == "", "atrás limpia la búsqueda")
	# Filtro de una época y «Ver sus cartas»
	e.abrir_pagina(e.cat.pagina("epoca:colonia"))
	(e._ficha.find_child("VerCartas", true, false) as Button).pressed.emit()
	_check(e.categoria == "cartas" and e._lista.datos().size() == e.cat.avance("colonia").y, "«Ver sus cartas» filtra por la época")
	e.atras()
	_check(e._historia.size() == 1 and String(e._historia[0]["id"]) == "epoca:colonia", "atrás desde las cartas de una época vuelve a su página")
	e.atras()
	for c in e.cat.conjuntos():
		if (c["cartas"] as Array).is_empty():
			e.ir_a("cartas", {"conj": c["id"]})
			_check(not e._lista.visible and _textos(e._vacio).contains("próximamente"), "conjunto vacío: próximamente (%s)" % c["id"])
	# Finales y logros abre la galería de siempre
	e.ir_a("")
	(e._portada.find_child("Cat_finales", true, false) as Button).pressed.emit()
	_check(e.find_children("*", "GaleriaFinales", true, false).size() == 1 or e.find_child("GaleriaFinales", true, false) != null, "abre la galería existente")
	e.find_child("GaleriaFinales", true, false).free()
	e.atras()
	await _cuadros(2)
	_check(not is_instance_valid(e), "atrás en la portada cierra")
	base.free()


func _dentro(e: Control, donde: String) -> void:
	var lienzo := root.get_visible_rect().size
	for b: Control in e.find_children("*", "Button", true, false):
		if not b.is_visible_in_tree() or b.get_global_rect().end.y < 0.0 or b.get_global_rect().position.y > lienzo.y:
			continue
		_check(b.size.y >= 43.9, "%s: «%s» mide %.0f px de alto" % [donde, b.name, b.size.y])
		if b.get_parent().get_parent() is ScrollContainer and String(b.name).begins_with("Chip_"):
			continue  # la fila de filtros se desliza hacia el lado
		var r := b.get_global_rect()
		_check(r.position.x >= -0.5 and r.end.x <= lienzo.x + 0.5, "%s: «%s» cabe a lo ancho (%s)" % [donde, b.name, r])
	for sc: Control in e._chips.get_children():
		_check(sc.size.y <= 56.0, "%s: la fila de filtros no crece en alto (%.0f)" % [donde, sc.size.y])
	for m: Control in e.find_children("Cat_*", "Button", true, false):
		var col := m.get_child(0).get_child(1) as Control
		_check(m.size.y >= col.get_combined_minimum_size().y and (col.get_child(1) as Label).get_line_count() * 10 <= (col.get_child(1) as Control).size.y, "%s: «%s» muestra su segunda línea" % [donde, m.name])
	for l: Label in e.find_children("*", "Label", true, false):
		_check(l.get_theme_font_size("font_size") >= 10, "%s: texto de 10 pt o más" % donde)
	var v := (e.find_child("VolverEnciclopedia", true, false) as Control).get_global_rect()
	_check(v.end.y <= lienzo.y + 0.5 and v.position.y > lienzo.y * 0.5, "%s: «Volver» a la vista (%s)" % [donde, v])


func _tamanos() -> void:
	var tam0 := root.size
	var lienzo0 := root.content_scale_size
	for caso in [[Vector2i(390, 844), 1.0, false], [Vector2i(360, 640), 1.5, false], [Vector2i(1280, 720), 1.0, true], [Vector2i(1280, 720), 1.5, true]]:
		Disposicion.escritorio = caso[2]
		Ajustes.escala_prueba = caso[1]
		root.size = caso[0]
		root.content_scale_size = Disposicion.base(caso[0]) if caso[2] else Vector2i(390, roundi(390.0 * float(caso[0].y) / float(caso[0].x)))
		var donde := "%s ×%.1f" % [caso[0], caso[1]]
		var base := Control.new()
		base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		root.add_child(base)
		var e := _abrir(base)
		await _cuadros(3)
		_dentro(e, donde + " portada")
		for c in ["cartas", "epocas", "paises", "instituciones", "conceptos"]:
			e.ir_a(c)
			await _cuadros(2)
			_dentro(e, donde + " " + c)
			e.abrir_pagina(e._lista.datos()[0])
			await _cuadros(2)
			_dentro(e, donde + " página de " + c)
			if caso[2]:
				_check(e._lista.is_visible_in_tree() and e._ficha.get_global_rect().position.x > e._lista.get_global_rect().end.x, donde + ": lista y página lado a lado")
		if caso[2]:
			e.atras()
			_check(e.categoria == "", "horizontal: con una página abierta, atrás vuelve a la portada")
		base.free()
	Disposicion.escritorio = false
	Ajustes.escala_prueba = 0.0
	root.size = tam0
	root.content_scale_size = lienzo0
	await _cuadros(2)


func _movimiento() -> void:
	## Sin animaciones todo queda puesto al instante; con ellas, el final es el mismo.
	EnciclopediaColeccion.descubrir([String(_datos["cartas"][0]["id"])])
	var final := []
	for modo in [0, 1]:
		Movimiento.forzado = modo
		var base := Control.new()
		root.add_child(base)
		var e := _abrir(base)
		if modo == 0:
			_check(e.get_child(1).modulate.a == 1.0 and e.get_child(1).scale == Vector2.ONE, "sin animaciones aparece de inmediato")
		else:
			await create_timer(1.2).timeout
		var barra := e._portada.find_children("*", "ProgressBar", true, false)[0] as ProgressBar
		final.append([snappedf(barra.value, 0.001), e.get_child(1).modulate.a, e.get_child(1).scale])
		_check(_textos(e._portada).contains("1 de "), "el avance está escrito aunque la barra se anime")
		base.free()
	_check(str(final[0]) == str(final[1]), "mismo final con y sin animaciones (%s)" % str(final))
	Movimiento.forzado = -1
	_borrar()


func _accesos() -> void:
	var m := PantallaMenu.new()
	m.datos = _datos
	m.hay_guardado = true
	m.hay_ultima = true
	root.add_child(m)
	await _cuadros(2)
	var b := m.find_child("Enciclopedia", true, false) as Button
	_check(b != null, "botón en el menú")
	b.pressed.emit()
	await _cuadros(1)
	_check(m.get_child(m.get_child_count() - 1) is PantallaEnciclopedia, "el menú la abre")
	m.free()
	var pausa := PanelPausa.crear(func(_r: Control) -> void: pass, func(_r: Control) -> void: pass, func() -> void: pass, func() -> void: pass, null)
	root.add_child(pausa)
	await _cuadros(2)
	var bp := pausa.find_child("AbrirEnciclopedia", true, false) as Button
	var bg := pausa.find_child("PausaGlosario", true, false) as Button
	_check(bp != null and bg != null and is_equal_approx(bp.global_position.y, bg.global_position.y) and is_equal_approx(bp.size.x, bg.size.x), "en Pausa va junto al Glosario, en la misma fila")
	bp.pressed.emit()
	await _cuadros(1)
	_check(pausa.get_child(pausa.get_child_count() - 1) is PantallaEnciclopedia, "la pausa la abre")
	pausa.free()
