extends SceneTree
## La pantalla del día deja Chile a la vista: ningún botón ni la lista de regiones cae sobre tierra en teléfonos y en horizontal, en español y en
## inglés, con las pastillas de siempre y con todas a la vez; las fichas miden 44 px o más, no se salen del mapa y su nombre y su globo se leen.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO DÍA DESPEJADO: ", msg)


func _init() -> void:
	_ir.call_deferred()


func _ir() -> void:
	var datos := Datos.cargar_todo()
	var geo: Dictionary = Datos.leer_json("res://data/geo/regiones_mapa.json")
	var m := AyudaV2.gobierno(datos, 7)
	for i in range(30):
		m.terminar_turno()
	for tam: Vector2i in [Vector2i(390, 844), Vector2i(390, 693), Vector2i(430, 932), Vector2i(1024, 768), Vector2i(1280, 720), Vector2i(1920, 1080)]:
		for idioma in ["es", "en"]:
			Idioma.aplicar(idioma)
			Disposicion.escritorio = tam.x > 700
			root.content_scale_size = Disposicion.base(tam) if tam.x > tam.y else tam
			root.size = tam
			var d := PantallaDia.new()
			d.reabrir = true
			d.motor = m
			d.datos = datos
			d.geo = geo
			root.add_child(d)
			d.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			await _cuadros(4)
			_mirar(d, "%s %s" % [tam, idioma], 0)
			_ciudades(d, "%s %s" % [tam, idioma])
			if idioma == "es":
				await _linea(d, "%s" % tam)
			for b: Button in d._mapa.find_children("Acceso*", "Button", true, false):
				if b.name != "AccesoDespacho":
					BotonPastilla.aviso(b, 12)
				b.visible = true
			BotonPastilla.nombrar(d._mapa.find_child("AccesoRuta", true, false), Idioma.t("%d sem" if BotonPastilla.compacta else "Ruta · %d sem") % 88)
			await _cuadros(4)
			_mirar(d, "%s %s, con todas" % [tam, idioma], 40 if tam.x > 1100 else 0)
			d.queue_free()
			await _cuadros(2)
	Idioma.aplicar("es")
	Disposicion.escritorio = false
	BotonPastilla.compacta = false
	print("PRUEBA DEL DÍA DESPEJADO SUPERADA" if _fallos == 0 else "PRUEBA DEL DÍA DESPEJADO: %d fallos" % _fallos)
	quit(1 if _fallos > 0 else 0)


func _cuadros(n: int) -> void:
	for i in range(n):
		await process_frame


func _mirar(d: PantallaDia, donde: String, tolera: int) -> void:
	## `tolera`: puntos de la costa que pueden quedar tapados (en horizontal, con las nueve pastillas a la vez).
	var mapa := d._mapa
	var marco := mapa.get_global_rect()
	var cajas: Array[Rect2] = [d._riel.get_global_rect()]
	for b: Button in mapa.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not d._riel.is_ancestor_of(b):
			var r := b.get_global_rect()
			cajas.append(r)
			_check(r.size.x >= 44.0 and r.size.y >= 44.0, "%s: «%s» mide %s" % [donde, b.name, r.size])
			_check(marco.grow(1.0).encloses(r), "%s: «%s» se sale del mapa (%s en %s)" % [donde, b.name, r, marco])
			_nombre(b, donde)
	for i in range(1, cajas.size()):
		for j in range(i + 1, cajas.size()):
			_check(not cajas[i].grow(-1.0).intersects(cajas[j].grow(-1.0)), "%s: dos botones se pisan (%s y %s)" % [donde, cajas[i], cajas[j]])
	var tapados := 0
	var total := 0
	for id: String in mapa._banda_y.keys():
		for pts: PackedVector2Array in mapa._contornos(id):
			for q in pts:
				total += 1
				var g := mapa.get_global_transform() * q
				_check(marco.grow(2.0).has_point(g), "%s: Chile se sale del mapa en %s" % [donde, g])
				if cajas.any(func(c: Rect2) -> bool: return c.grow(-3.0).has_point(g)):
					tapados += 1
	_check(total > 200 and tapados <= tolera, "%s: %d de %d puntos de la costa y los límites quedan tapados" % [donde, tapados, total])
	_check(d._riel.size.y >= 70.0, "%s: a la lista le quedan %.0f px" % [donde, d._riel.size.y])


func _nombre(b: Button, donde: String) -> void:
	var l := b.find_child("Nombre", true, false) as Label
	var g := b.find_child("Pendientes", true, false) as Label
	if l == null:
		return
	var ancho := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
	_check(l.get_theme_font_size("font_size") >= 10, "%s: «%s» va con letra bajo 10" % [donde, l.text])
	_check(ancho <= b.size.x + 0.5 and l.text != "", "%s: el nombre «%s» no cabe en su ficha (%.0f de %.0f)" % [donde, l.text, ancho, b.size.x])
	if g != null and g.visible:
		_check(b.get_global_rect().grow(3.0).encloses(g.get_global_rect()) and not g.get_global_rect().intersects(l.get_global_rect()), "%s: el globo de «%s» tapa el nombre o se sale" % [donde, l.text])
		for i: Icono in b.find_children("*", "Icono", true, false):
			_check(not g.get_global_rect().grow(-2.0).intersects(i.get_global_rect()), "%s: el globo de «%s» tapa el ícono" % [donde, l.text])


func _ciudades(d: PantallaDia, donde: String) -> void:
	## Las dos columnas están avisadas al mapa: ningún nombre de ciudad cae bajo un botón, bajo la lista ni fuera del mapa.
	var m := d._mapa
	for c: Control in [d._riel] + m.find_children("Acceso*", "Button", true, false):
		if c.is_visible_in_tree():
			var r := m.get_global_transform().affine_inverse() * c.get_global_rect()
			_check(m.zonas_rotulos.any(func(z: Rect2) -> bool: return z.grow(1.0).encloses(r)), "%s: el mapa no sabe que «%s» tapa sus nombres" % [donde, c.name])
	_check(MapaDecor._tapado(m, Vector2(m.size.x * 0.5, m.size.y + 5.0), 20.0), "%s: un nombre puede quedar bajo el borde del mapa" % donde)


func _linea(d: PantallaDia, donde: String) -> void:
	## La línea punteada se vuelve a dibujar cuando la lista se desplaza: no apunta a donde la fila estaba antes.
	var barra := d._riel.get_v_scroll_bar()
	if barra.max_value <= barra.page:
		return
	await _cuadros(2)
	var veces := [0]
	d._mapa.draw.connect(func() -> void: veces[0] += 1)
	var antes := d._riel.scroll_vertical
	d._mapa.set_process(false)
	await _cuadros(3)
	veces[0] = 0
	await _cuadros(3)
	var quieto: int = veces[0]
	d._riel.scroll_vertical = 40
	await _cuadros(3)
	_check(quieto > 0 or veces[0] > 0, "%s: al mover la lista, la línea punteada no se vuelve a dibujar" % donde)
	d._riel.scroll_vertical = antes
	d._mapa.set_process(true)
