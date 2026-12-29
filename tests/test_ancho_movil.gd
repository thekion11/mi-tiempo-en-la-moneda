extends SceneTree
## Ancho mínimo en teléfono (27-dic-2026): en 390×844, gobierno semana 1, ninguna pestaña (Comité, Nación, Congreso, Gestión) pide más ancho
## que la pantalla (también las cinco vistas de Nación y cada hoja de Gestión), ni por fuera ni dentro de una zona desplazable (un ScrollContainer cuyo contenido es más ancho que él corta textos y
## botones por la derecha). En español y en inglés. Además, una partida jugada por un bot hasta después de la elección parlamentaria
## (la pestaña Congreso muestra el Congreso electo) y la pantalla completa del Congreso electo. Origen: la grilla de las diez sillas del Tribunal Constitucional (5 columnas, 443 px)
## ensanchaba la pestaña Congreso desde el 24-dic.
## Uso: godot --headless --path . -s tests/test_ancho_movil.gd

const ANCHO := 390
const PESTANAS := ["comite", "nacion", "congreso", "gabinete"]

var _fallos := 0
var _eleccion_vista := false


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO ANCHO MOVIL: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _cuadros(n: int) -> void:
	for _i in range(n):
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


func _ruta(n: Node) -> String:
	var partes: Array[String] = []
	var x := n
	while x != null and partes.size() < 6:
		partes.push_front(String(x.name))
		x = x.get_parent()
	return "/".join(partes)


func _carrusel(c: Node) -> bool:
	## Fila deslizable a propósito: un ScrollContainer con desplazamiento horizontal cuyo contenido es una fila (HBoxContainer).
	if not (c is ScrollContainer) or (c as ScrollContainer).horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED:
		return false
	for h in c.get_children():
		if h is HBoxContainer:
			return true
	return false


func _anchos(raiz: Control, donde: String) -> void:
	## Cada Control visible fuera de una fila deslizable no pide más ancho que la pantalla, también dentro de una zona desplazable
	## (el ScrollContainer recorta lo que sobra y lo deja fuera de la vista). Una fila deslizable puede ser más ancha que su zona.
	var malos: Array[String] = []
	var pendientes: Array[Node] = [raiz]
	while not pendientes.is_empty():
		var n: Node = pendientes.pop_back()
		var c := n as Control
		if c != null and c.is_visible_in_tree():
			var w := c.get_combined_minimum_size().x
			if w > ANCHO + 0.5:
				malos.append("%s (%s) pide %d px" % [_ruta(c), c.get_class(), roundi(w)])
			if _carrusel(c):
				continue  # lo de adentro se desliza: no se revisa
			if c is ScrollContainer and (c as ScrollContainer).horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED and c.size.x > 0.0:
				for h in c.get_children():  # zona que deja deslizar de lado algo que no es una fila: lo que sobra queda fuera de la vista
					if h is Control and not (h is ScrollBar) and (h as Control).get_combined_minimum_size().x > c.size.x + 0.5:
						malos.append("%s: contenido de %d px en una zona de %d px" % [_ruta(c), roundi((h as Control).get_combined_minimum_size().x), roundi(c.size.x)])
		elif c != null:
			continue
		for h in n.get_children():
			pendientes.append(h)
	malos.sort()
	_check(malos.is_empty(), "%s: %d controles más anchos que %d px; los primeros: %s" % [donde, malos.size(), ANCHO, malos.slice(0, 5)])


func _jugada(datos: Dictionary) -> MotorTurno:
	## Partida de bot: etapa previa, campaña y la elección presidencial con la parlamentaria conjunta (§DR). Gana o pierde, el Congreso queda
	## elegido en extra.congreso.
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Movimiento Cívico Austral", "MCA", "metropolitana", resp, datos["ideologia"])
	partido["previa"] = true
	var m := Partida.crear(datos, 20261227, partido)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261227
	Bots.jugar_previa(m)
	for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
		Bots.jugar_turno(m, "experto", rng)
		m.terminar_turno()
	Bots.elegir(m, datos, "experto", rng)
	if PanelGabinete.transicion_pendiente(m):  # recién ganada: se nombra el gabinete, como al tocar «Confirmar» en la pantalla del gabinete
		m.elegir_gabinete(Array(m.gabinete.rellenar([], "eficaz").map(func(n: Dictionary) -> String: return String(n["id"]))))
	return m


func _con_eleccion(main: Node) -> void:
	## Pestaña Congreso y pantalla completa del Congreso electo tras la elección parlamentaria, en español y en inglés.
	var m := _jugada(main.datos)
	_check(not (m.estado.extra.get("congreso", {}) as Dictionary).is_empty(), "la partida jugada no tiene Congreso electo (la prueba no lo estaría mirando)")
	for idioma in ["es", "en"]:
		Idioma.aplicar(idioma)
		main.motor = m
		main.mostrar_dia()
		await _cuadros(3)
		_check(main._pantalla is PantallaDia, "%s: tras la elección no se llegó a la pantalla del día (%s)" % [idioma, main._pantalla])
		if not (main._pantalla is PantallaDia):
			return
		var dia: PantallaDia = main._pantalla
		for h in dia._capa.get_children():
			if h is Control and h != dia._toast:
				h.queue_free()
		dia._abrir_panel("congreso")
		await _cuadros(4)
		await _armado()
		_check(dia.find_child("CongresoElecto", true, false) != null, "%s: la pestaña Congreso no muestra el Congreso electo" % idioma)
		_anchos(dia, "%s, Congreso tras la elección parlamentaria (%s)" % [idioma, m.estado.etapa])
		dia._abrir_panel("mapa")
		var pant := PantallaCongresoElecto.crear(m, func() -> void: pass)
		dia._capa.add_child(pant)
		await _cuadros(4)
		_anchos(pant, "%s, pantalla completa del Congreso electo" % idioma)
		pant.queue_free()
		await _cuadros(2)
	_eleccion_vista = true


func _correr() -> void:
	Movimiento.forzado = 0
	Tutorial.ruta = "user://preferencias_ancho_movil.json"
	Tutorial.marcar_visto()
	root.size = Vector2i(ANCHO, 844)
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await _cuadros(2)
	Ajustes.modo_simple = false  # los ajustes guardados de quien corre la prueba no esconden secciones (el modo simple oculta Instituciones)
	Ajustes.mostrar_todo = true  # todas las pestañas y secciones desde la semana 1
	Ajustes.tamano_letra = 0
	Ajustes.dislexia = false
	for pasada in [["es", 0.0], ["en", 0.0], ["es", 1.5], ["en", 1.5]]:  # también con la letra grande de Android (×1,5)
		var idioma := String(pasada[0])
		Ajustes.escala_prueba = float(pasada[1])
		Idioma.aplicar(idioma)
		main.motor = AyudaV2.gobierno(main.datos, 20261227)
		main.mostrar_dia()
		await _cuadros(3)
		var dia: PantallaDia = main._pantalla
		for h in dia._capa.get_children():
			if h is Control and h != dia._toast:
				h.queue_free()
		for p in PESTANAS:
			dia._abrir_panel(p)
			await _cuadros(4)
			await _armado()  # Congreso y Comité se arman por partes: medir con todo armado
			_anchos(dia, "%s ×%.1f, pestaña %s" % [idioma, maxf(1.0, float(pasada[1])), p])
			if p == "congreso":
				_check(dia.find_child("SillasTC", true, false) != null, "%s: falta la grilla de las sillas del Tribunal en Congreso (la prueba no la estaría mirando)" % idioma)
		for v in range(5):  # Nación: Chile, Continente, Redes, Campaña, Mundo
			dia.set_meta("vista_nacion", v)
			dia._abrir_panel("mapa")
			dia._abrir_panel("nacion")
			await _cuadros(4)
			_anchos(dia, "%s ×%.1f, Nación vista %d" % [idioma, maxf(1.0, float(pasada[1])), v])
		dia.remove_meta("vista_nacion")
		for t in PanelGestion.TABS:  # Gestión: cada hoja
			PanelGestion.pestana = String(t[0])
			dia._abrir_panel("mapa")
			dia._abrir_panel("gabinete")
			await _cuadros(4)
			_anchos(dia, "%s ×%.1f, Gestión › %s" % [idioma, maxf(1.0, float(pasada[1])), t[0]])
		PanelGestion.pestana = "gabinete"
		dia._abrir_panel("mapa")
		await _cuadros(2)
	Ajustes.escala_prueba = 0.0
	await _con_eleccion(main)
	_check(_eleccion_vista, "no se alcanzó a mirar el Congreso electo")
	print("test_ancho_movil: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(0 if _fallos == 0 else 1)
