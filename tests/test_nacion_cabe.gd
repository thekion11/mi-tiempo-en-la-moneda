extends SceneTree
## Panel Nación (29-dic-2026): en español y en inglés, en campaña y en gobierno, ninguna de sus vistas se sale por los lados ni empuja el
## renglón del evento fuera de la pantalla; los nombres de la fila se leen enteros; y «Mundo» abre con los países del continente elegido.

const TAMANOS := [Vector2i(390, 693), Vector2i(390, 844), Vector2i(1280, 720)]

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO NACIÓN CABE: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _cuadros(n: int) -> void:
	for i in range(n):
		await process_frame


func _correr() -> void:
	var d := Datos.cargar_todo()
	var geo: Dictionary = Datos.leer_json("res://data/geo/regiones_mapa.json")
	var gob := AyudaV2.gobierno(d, 7)
	for i in range(6):
		gob.terminar_turno()
	var resp: Array[Dictionary] = []
	for q in d["ideologia"]["preguntas"]:
		resp.append(q["opciones"][1])
	var camp := Partida.crear(d, 7, GeneradorPartido.construir_partido("Prueba", "PRB", "metropolitana", resp, d["ideologia"]))
	Bots.jugar_previa(camp)
	_check(camp.estado.etapa == "campana", "la segunda partida está en campaña")
	for tam: Vector2i in TAMANOS:
		Disposicion.escritorio = tam.x > 700
		root.content_scale_size = Disposicion.base(tam) if tam.x > tam.y else tam
		root.size = tam
		for idioma in ["es", "en"]:
			Idioma.aplicar(idioma)
			for letra in ([1.0, 1.5] if tam.y == 844 else [1.0]):
				Ajustes.escala_prueba = letra
				for m: MotorTurno in [camp, gob]:
					await _vistas(d, geo, m, tam, "%s %s, letra %s, %s" % [tam, idioma, letra, m.estado.etapa])
	Ajustes.escala_prueba = 0.0
	Disposicion.escritorio = false
	Idioma.aplicar("es")
	print("PRUEBA DE NACIÓN CABE SUPERADA" if _fallos == 0 else "PRUEBA DE NACIÓN CABE: %d fallos" % _fallos)
	quit(1 if _fallos > 0 else 0)


func _vistas(d: Dictionary, geo: Dictionary, m: MotorTurno, tam: Vector2i, donde: String) -> void:
	var s := PantallaDia.new()
	s.reabrir = true
	s.motor = m
	s.datos = d
	s.geo = geo
	root.add_child(s)
	s.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await _cuadros(3)
	s._abrir_panel("nacion")
	await _cuadros(3)
	var fila := (s._zona_panel.find_child("BotonMundo", true, false) as Control).get_parent()
	for b: Button in fila.get_children():
		if b.is_visible_in_tree():
			_nombre(b, donde)
	for b: Button in fila.get_children():
		if not b.is_visible_in_tree():
			continue
		b.pressed.emit()
		await _cuadros(4)
		var aqui := "%s, «%s»" % [donde, b.text]
		var ventana := s.get_viewport_rect()
		var fondo := (s._zona_panel.get_parent() as Control).get_global_rect().end.y  # donde empieza la barra de abajo: el panel puede crecer más allá
		for c: Control in s._zona_panel.find_children("*", "Control", true, false):
			if c.is_visible_in_tree() and c.size.x > 0.0 and not _en_fila_deslizable(c, s._zona_panel):
				var r := c.get_global_rect()
				if r.position.x < -1.0 or r.end.x > ventana.end.x + 1.0:
					_check(false, "%s: %s «%s» se sale por el lado (%.0f a %.0f de %.0f)" % [aqui, c.get_class(), c.get("text"), r.position.x, r.end.x, ventana.end.x])
					break
		var evento := s._zona_panel.find_child("EventoNacion", true, false) as Control
		_check(evento.get_global_rect().end.y <= fondo + 1.0, "%s: el renglón del evento queda cortado (%.0f de %.0f)" % [aqui, evento.get_global_rect().end.y, fondo])
		if b.name == "BotonMundo":
			await _mundo(s, m, aqui)
	s.queue_free()
	await _cuadros(2)


func _nombre(b: Button, donde: String) -> void:
	var f := b.get_theme_font("font")
	var libre := b.size.x - b.get_theme_stylebox("normal").get_minimum_size().x
	for w in Idioma.t(b.text).split(" "):
		_check(f.get_string_size(w, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x <= libre + 0.5, "%s: «%s» se corta en su botón" % [donde, w])
	_check(b.size.x >= 44.0 and b.size.y >= 44.0, "%s: «%s» mide %s" % [donde, b.text, b.size])


func _en_fila_deslizable(c: Control, tope: Node) -> bool:
	var n := c.get_parent()
	while n != null and n != tope:
		if n is ScrollContainer and (n as ScrollContainer).horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
			return true
		n = n.get_parent()
	return false


func _mundo(s: PantallaDia, m: MotorTurno, donde: String) -> void:
	for c: String in PanelMundo.CONTINENTES:
		for b: Button in s._zona_panel.find_children("*", "Button", true, false):
			if b.is_visible_in_tree() and b.has_meta("continente") and String(b.get_meta("continente")) == c:
				if c != PanelMundo.CONTINENTES[0]:  # el primero viene elegido al abrir
					b.pressed.emit()
				break
		await _cuadros(2)
		var n := 0
		for b: Button in s._zona_panel.find_children("*", "Button", true, false):
			if b.is_visible_in_tree() and b.has_meta("pais") and not b.is_queued_for_deletion():
				n += 1
		_check(n > 0 and n == m.mod.mundo.paises(c).size(), "%s: %s muestra %d países" % [donde, c, n])
	if Idioma.ingles():
		for t in m.catalogo_leyes["mundo"]["tramos_relacion"]:
			_check(Idioma.t(String(t["texto"])) != String(t["texto"]), "«%s» no tiene inglés" % t["texto"])
