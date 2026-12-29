extends SceneTree
## Idioma (inglés): el selector de Ajustes cambia los textos visibles, lo que no está traducido se ve en español, en
## inglés ninguna pantalla principal saca textos fuera de los 390x844 que no salieran ya en español, y el idioma no
## cambia ni la huella de los datos ni la simulación (misma semilla y jugadas: misma huella de partida).

var _fallos: int = 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_fallos += 1
		print("FALLO I18N: ", msg)


func _init() -> void:
	Movimiento.forzado = 0
	_correr.call_deferred()


func _correr() -> void:
	Tutorial.ruta = "user://preferencias_i18n.json"
	Tutorial.marcar_visto()
	root.content_scale_size = Vector2i(390, 844)
	var datos := Datos.cargar_todo()
	IdiomaDatos.al_cargar_datos(datos)
	_check(Idioma.actual == "es", "las pruebas arrancan en español (locale/test y locale/fallback = es)")
	_catalogos()
	_plantillas_y_voces()
	_respaldo(datos)
	await _selector()
	_huella_datos(datos)
	_simulacion(datos)
	await _desbordes()
	Idioma.aplicar("es")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.ruta))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Ajustes.RUTA))
	if _fallos == 0:
		print("I18N OK")
	quit(1 if _fallos > 0 else 0)


func _catalogos() -> void:
	## La interfaz (en.po) y los datos (data/i18n/en) se traducen al cambiar el idioma, y vuelven al español.
	Idioma.aplicar("en")
	_check(Idioma.t("Nueva partida") == "New game", "interfaz: «Nueva partida» en inglés (es «%s»)" % Idioma.t("Nueva partida"))
	_check(Idioma.t("Semana %d") % 5 == "Week 5", "interfaz: textos con formato se traducen antes de llenarse")
	_check(Idioma.t("Hacienda pide un ajuste") == "Finance asks for an adjustment", "datos: el título de un evento se traduce")
	_check(Tema.miles(1234567) == "1,234,567" and Tema.dec(2.5, 1) == "2.5", "números con separadores ingleses (%s, %s)" % [Tema.miles(1234567), Tema.dec(2.5, 1)])
	_check(Tema.cuantos(3, "semana", "semanas") == "3 weeks", "plurales traducidos (%s)" % Tema.cuantos(3, "semana", "semanas"))
	_check(not TextosPrensa._datos.is_empty() and String(TextosPrensa._datos["tonos"]["hostil"]) == "Against", "la prensa usa sus plantillas en inglés")
	_check(Idioma.ref("seguridad") == "security", "la «ref» en minúscula del estado (tema del foco) se traduce (%s)" % Idioma.ref("seguridad"))
	Idioma.aplicar("es")
	_check(Idioma.t("Nueva partida") == "Nueva partida", "de vuelta en español, la interfaz queda en español")
	_check(Idioma.t("Hacienda pide un ajuste") == "Hacienda pide un ajuste", "de vuelta en español, los datos quedan en español")
	_check(Tema.miles(1234567) == "1.234.567", "de vuelta en español, los miles llevan punto")


func _plantillas_y_voces() -> void:
	## Textos que sim/ arma llenando marcas (TraduccionPlantillas) y la voz escrita con sus piezas en inglés; al volver, todo en español.
	Idioma.aplicar("en")
	_check(Idioma.t("Paro regional en el Maule") == "Regional strike in Maule", "plantilla con marca: «%s»" % Idioma.t("Paro regional en el Maule"))
	_check(Idioma.t("Gobernador regional del Biobío") == "Regional Governor of Biobío", "plantilla con contracción: «%s»" % Idioma.t("Gobernador regional del Biobío"))
	_check(Idioma.t("Balance de las primeras horas de el terremoto") == "Review of the first hours of the earthquake", "plantilla con %%s y valor traducido")
	_check(Idioma.t("Ninguna plantilla calza con esto") == "Ninguna plantilla calza con esto", "un texto sin plantilla queda igual")
	VozEscrita.olvidar()
	var ctx := {"aprobacion": 37, "fiscal": 25, "semanas": 2, "sin_caja": true, "region": "Maule", "region_aprob": 28}
	var en := ""
	for id in ["min_hacienda", "min_obras", "elenco:asistente", "fuentealba", "gob_arica_t"]:
		for sit in ["saludo", "consulta", "crisis", "sin_caja", "resp_escuchar"]:
			en += VozEscrita.componer(id, sit, "neutral", ctx, "i18n") + "\n"
	var espanol := RegEx.create_from_string("\\b(usted|Presidente|semana|caja|que|los|las|con)\\b")
	_check(en.length() > 400 and espanol.search(en) == null, "la voz escrita en inglés no deja piezas en español: %s" % en.left(160))
	_check(String(VozPerfiles.perfil("elenco:hacienda")["resumen"]).begins_with("Sober economist"), "el perfil a mano trae su resumen en inglés")
	Idioma.aplicar("es")
	VozEscrita.olvidar()
	var es := VozEscrita.componer("min_obras", "saludo", "neutral", ctx, "i18n")
	_check(espanol.search(es) != null or es.contains("¿") or es.contains("ñ"), "de vuelta en español, la voz escrita habla español: %s" % es)
	VozEscrita.olvidar()


func _respaldo(datos: Dictionary) -> void:
	## Lo que no tiene traducción se ve tal cual, en español, en inglés también.
	Idioma.aplicar("en")
	var sin := "Un texto que ningún catálogo tiene, todavía en español"
	_check(Idioma.t(sin) == sin, "un texto sin traducción se ve en español")
	var titulo_real := "Adquisición de 8 locomotoras de mantenimiento"  # título de proyecto real: nombre propio, no se traduce
	_check(Idioma.t(titulo_real) == titulo_real, "los títulos de proyectos reales quedan en español")
	var generada := ""
	for c in datos["cartas"]:
		if String(c["titulo"]).begins_with("Inaugurar: "):
			generada = String(c["titulo"])
			break
	_check(generada != "" and Idioma.t(generada) == "Inaugurate: " + generada.trim_prefix("Inaugurar: "), "las cartas generadas traducen el prefijo de su plantilla («%s»)" % Idioma.t(generada))
	Idioma.aplicar("es")


func _selector() -> void:
	## La fila de Ajustes cambia el idioma, lo guarda y la interfaz muestra el otro texto.
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.mostrar_menu()
	await process_frame
	var nueva: Button = _boton(main._pantalla, "Nueva partida")
	_check(nueva != null, "el menú tiene «Nueva partida»")
	var aj := PantallaAjustes.new()
	main._pantalla.add_child(aj)
	await process_frame
	var fila: Node = aj.find_child("FilaIdioma", true, false)
	_check(fila != null, "Ajustes muestra la fila de idioma")
	if fila != null:
		var ingles: Button = _boton(fila, "English")
		_check(ingles != null, "la fila ofrece English")
		if ingles != null:
			ingles.pressed.emit()
			await process_frame
	_check(Idioma.actual == "en" and Ajustes.idioma == "en", "tocar English cambia el idioma")
	if nueva != null and is_instance_valid(nueva):
		_check(nueva.atr(nueva.text) == "New game", "el botón del menú se ve en inglés («%s»)" % nueva.atr(nueva.text))
	Ajustes.idioma = ""
	Ajustes.cargar()
	_check(Ajustes.idioma == "en" and Idioma.actual == "en", "el idioma elegido queda guardado en los ajustes")
	_check(Idioma.por_defecto("pt", false) == "es" and Idioma.por_defecto("de", false) == "en" and Idioma.por_defecto("en", true) == "es", "idioma por defecto según el sistema (y español sin pantalla)")
	main.queue_free()
	await process_frame
	Ajustes.idioma = "es"
	Ajustes.guardar()
	Idioma.aplicar("es")


func _boton(raiz: Node, texto: String) -> Button:
	for b in raiz.find_children("*", "Button", true, false):
		if (b as Button).text == texto:
			return b
	return null


func _huella_datos(datos: Dictionary) -> void:
	## Traducir no toca los datos cargados: la misma huella en los dos idiomas.
	var h_es := Datos.huella(datos)
	Idioma.aplicar("en")
	_check(Datos.huella(datos) == h_es, "la huella de los datos cargados no cambia al pasar a inglés")
	_check(Datos.huella(Datos.cargar_todo()) == h_es, "cargar los datos con el juego en inglés da la misma huella")
	_check(String((datos["eventos"] as Array)[0]["titulo"]).begins_with("Senado"), "los datos siguen en español por dentro")
	Idioma.aplicar("es")


func _jugar(datos: Dictionary, semilla: int, semanas: int) -> String:
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][semilla % 3])
	var m := Partida.crear(datos, semilla, GeneradorPartido.construir_partido("D", "DDD", "metropolitana", resp, datos["ideologia"]))
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	for t in range(semanas):
		if not MotorTurno.ETAPAS_JUEGO.has(m.estado.etapa):
			break
		if m.estado.eleccion_pendiente(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			m.resolver_eleccion_presidencial()
			m.iniciar_turno()
			continue
		Bots.jugar_turno(m, "completo", rng)
		for ev in m.ultimos_eventos:
			if ev.has("opciones"):
				m.eventos.decidir(String(ev["id"]), t % 3)
		m.terminar_turno()
	return m.estado.calcular_huella()


func _simulacion(datos: Dictionary) -> void:
	## La misma partida en español y en inglés llega a la misma huella (titulares y finales incluidos en el estado).
	for sem in [7, 31337]:
		Idioma.aplicar("es")
		var a := _jugar(datos, sem, 70)
		Idioma.aplicar("en")
		var b := _jugar(datos, sem, 70)
		_check(a == b, "semilla %d: la partida cambia con el idioma (%s / %s)" % [sem, a.substr(0, 12), b.substr(0, 12)])
	Idioma.aplicar("es")


func _desplazable(ctl: Control) -> ScrollContainer:
	var n := ctl.get_parent()
	while n != null:
		if n is ScrollContainer:
			return n
		n = n.get_parent()
	return null


func _fuera(raiz: Node, tag: String, res: Dictionary) -> void:
	## Etiquetas y botones visibles con texto que se salen de 390x844 (lo que va dentro de un panel que se desplaza
	## cuenta con el panel). Clave: pantalla + orden del nodo, igual en los dos idiomas.
	var i := 0
	for n in raiz.find_children("*", "Control", true, false):
		i += 1
		var ctl := n as Control
		if not ((ctl is Label or ctl is Button) and ctl.is_visible_in_tree() and String(ctl.get("text")).strip_edges() != ""):
			continue
		var r := ctl.get_global_rect()
		var desliz := _desplazable(ctl)
		if desliz != null:
			var d := desliz.get_global_rect()
			r = Rect2(r.position.x if desliz.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED else d.position.x, d.position.y,
					r.size.x if desliz.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED else d.size.x, d.size.y)
		if r.position.x < -0.5 or r.end.x > Tema.ANCHO + 0.5 or r.end.y > 844.5:
			res["%s#%d" % [tag, i]] = "%s «%s» %s" % [tag, ctl.atr(String(ctl.get("text"))).left(40), r]


func _esperar() -> void:
	for _k in range(3):
		await process_frame


func _armado() -> void:
	## Congreso arma lo de abajo en los cuadros siguientes (ArmadoPorPartes, FPS 29-dic-2026): se espera a que termine, más los dos
	## cuadros de lo que va con Diferido (la agenda), antes de mirarlo entero.
	for i in range(600):
		if not ArmadoPorPartes.ocupado():
			break
		await process_frame
	_check(not ArmadoPorPartes.ocupado(), "el armado por partes no terminó en 600 cuadros")
	for _k in range(2):
		await process_frame


func _limpiar(dia: PantallaDia) -> void:
	for h in dia._capa.get_children():
		if h != dia._toast:
			h.free()
	await process_frame


func _recorrer(idioma: String, datos: Dictionary) -> Dictionary:
	## Las pantallas principales en un idioma; devuelve lo que se sale de la pantalla.
	Idioma.aplicar(idioma)
	var res := {}
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.mostrar_menu()
	await _esperar()
	_fuera(main._pantalla, "menú", res)
	var aj := PantallaAjustes.new()
	main._pantalla.add_child(aj)
	await _esperar()
	_fuera(aj, "ajustes", res)
	main.mostrar_afiliacion()
	await _esperar()
	_fuera(main._pantalla, "afiliación", res)
	main.mostrar_partido("propio")
	await _esperar()
	_fuera(main._pantalla, "partido", res)
	var m := AyudaV2.gobierno(datos, 7)
	for _i in range(4):
		m.terminar_turno()
	m.ultimos_eventos = []
	main.motor = m
	main.mostrar_dia()
	await _esperar()
	var dia: PantallaDia = main._pantalla
	await _limpiar(dia)
	_fuera(dia, "día", res)
	for panel in ["congreso", "gabinete", "nacion", "mapa"]:
		dia._abrir_panel(panel)
		await _limpiar(dia)
		await _esperar()
		await _armado()
		_fuera(dia, panel, res)
	for e in m.catalogo_eventos:
		if String(e["id"]) in ["evt_min_hacienda", "evt_acusacion_interior", "evt_cri_apagon"]:
			var ev := m.eventos.aplicar_evento(e)
			ev["opciones"] = e.get("opciones", [])
			EventoDia.abrir(dia, ev)
			await _esperar()
			_fuera(dia._capa, "evento " + String(e["id"]), res)
			await _limpiar(dia)
	var dsp := Despacho.abrir(dia)
	dsp.saltar()
	await _esperar()
	_fuera(dia._capa, "despacho", res)
	await _limpiar(dia)
	m.estado.etapa = "fin_mandato"
	main.mostrar_fin()
	await _esperar()
	_fuera(main._pantalla, "fin", res)
	main.queue_free()
	await process_frame
	return res


func _desbordes() -> void:
	## En inglés no aparece nada fuera de la pantalla que no estuviera ya fuera en español (p. ej. tiras que se deslizan).
	var datos := Datos.cargar_todo()
	var es: Dictionary = await _recorrer("es", datos)
	var en: Dictionary = await _recorrer("en", datos)
	var nuevos := 0
	for k in en.keys():
		if not es.has(k):
			nuevos += 1
			_check(false, "en inglés se sale de la pantalla: " + String(en[k]))
	print("fuera de 390x844: %d en español, %d en inglés (%d nuevos)" % [es.size(), en.size(), nuevos])
	Idioma.aplicar("es")
