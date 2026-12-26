extends SceneTree
## Árbol de tecnologías (dueño, 24-dic-2026): están todas las del catálogo, cada conexión es un requisito, ningún nodo se monta sobre otro ni
## se sale (360 y 390 px, horizontal, letra ×1 y ×1,5, y con más tecnologías en los datos), ninguna línea pasa sobre un nodo ajeno, un toque solo
## abre el detalle, investigar y cancelar llegan al motor, Atrás cierra, y «Reducir movimiento» y animaciones apagadas dejan todo en su sitio.

var _fallos := 0
var _abiertos: Array[String] = []


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _cuadros(n: int) -> void:
	for i in range(n):
		await process_frame


func _motor(datos: Dictionary) -> MotorTurno:
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var m := Partida.crear(datos, 77, GeneradorPartido.construir_partido("Arb", "ARB", "metropolitana", resp, datos["ideologia"]))
	m.estado.etapa = "gobierno"
	return m


func _arbol(m: MotorTurno, ancho: float) -> ArbolTecnologias:
	var a := ArbolTecnologias.crear(m, func(id: String) -> void: _abiertos.append(id))
	root.add_child(a)
	a.size = Vector2(ancho, 100.0)
	await _cuadros(2)
	return a


func _contraste(a: Color, b: Color) -> float:
	var x := a.srgb_to_linear().get_luminance()
	var y := b.srgb_to_linear().get_luminance()
	return (maxf(x, y) + 0.05) / (minf(x, y) + 0.05)


func _revisar(a: ArbolTecnologias, cat: Array, donde: String) -> void:
	_check(a.find_children("Tec_*", "Button", true, false).size() == cat.size(), "%s: un nodo por tecnología" % donde)
	var esperadas: Dictionary = {}
	for t in cat:
		for r in t.get("requisitos", []):
			esperadas["%s>%s" % [r, t["id"]]] = true
	var vistas: Dictionary = {}
	for e in a.trazado.aristas:
		vistas["%s>%s" % [e["de"], e["a"]]] = true
		var de: Control = a.nodos[e["de"]]
		var al: Control = a.nodos[e["a"]]
		var pts: PackedVector2Array = e["puntos"]
		_check(absf(pts[0].y - de.get_rect().end.y) < 1.0 and pts[0].x > de.position.x and pts[0].x < de.get_rect().end.x, "%s: la línea sale de %s" % [donde, e["de"]])
		_check(absf(pts[-1].y - al.position.y) < 1.0 and pts[-1].x > al.position.x and pts[-1].x < al.get_rect().end.x, "%s: la línea llega a %s" % [donde, e["a"]])
		for i in range(1, pts.size()):
			var tramo := Rect2(pts[i - 1], Vector2.ZERO).expand(pts[i])
			for id in a.nodos:
				_check(not (a.nodos[id] as Control).get_rect().grow(-1.0).intersects(tramo, true), "%s: la línea %s→%s pasa sobre %s" % [donde, e["de"], e["a"], id])
	_check(vistas.size() == a.trazado.aristas.size() and vistas.size() == esperadas.size() and vistas.has_all(esperadas.keys()), "%s: las conexiones son los requisitos (%d de %d)" % [donde, vistas.size(), esperadas.size()])
	var entran: Dictionary = {}  # las que cruzan de rama se anuncian con una marca en cada punta
	var salen: Dictionary = {}
	for e in a.trazado.aristas:
		_check(e["cruza"] == (a.nodos[e["de"]].rama != a.nodos[e["a"]].rama), "%s: %s→%s sabe si cruza" % [donde, e["de"], e["a"]])
		if e["cruza"]:
			entran.get_or_add(e["a"], {})[a.nodos[e["de"]].rama] = true
			salen.get_or_add(e["de"], {})[a.nodos[e["a"]].rama] = true
	for id in a.nodos:
		_check(a.nodos[id].entradas.size() == entran.get(id, {}).size() and a.nodos[id].entradas.has_all(entran.get(id, {}).keys()), "%s: marcas de llegada de %s" % [donde, id])
		_check(a.nodos[id].salidas.size() == salen.get(id, {}).size() and a.nodos[id].salidas.has_all(salen.get(id, {}).keys()), "%s: marcas de salida de %s" % [donde, id])
		_check(13.0 + 18.0 * a.nodos[id].entradas.size() < a.nodos[id].size.x and 13.0 + 18.0 * a.nodos[id].salidas.size() < a.nodos[id].size.x, "%s: las marcas de %s caben" % [donde, id])
		a.marcar(id)  # con un nodo marcado, sus recorridos no se pisan en vertical
		_check(a._realce == id, "%s queda marcado" % id)
		_sin_pisarse(a.trazado.aristas.filter(func(e: Dictionary) -> bool: return e["de"] == id or e["a"] == id), "%s con %s marcado" % [donde, id])
	_sin_pisarse(a.trazado.aristas.filter(func(e: Dictionary) -> bool: return not e["cruza"]), donde + " en reposo")
	var ids := a.nodos.keys()
	var marco := Rect2(Vector2.ZERO, a.size).grow(0.5)
	for i in range(ids.size()):
		var n: NodoTecnologia = a.nodos[ids[i]]
		_check(marco.encloses(n.get_rect()), "%s: %s se sale (%s)" % [donde, ids[i], n.get_rect()])
		_check((a.trazado.cajas[n.rama] as Rect2).encloses(n.get_rect()), "%s: %s está en el bloque de su rama" % [donde, ids[i]])
		_check(n.size.x >= Tema.TACTIL and n.size.y >= Tema.TACTIL, "%s: %s mide 44 px o más" % [donde, ids[i]])
		_check(n.ancho_minimo(n._tam) <= n.size.x + 0.5, "%s: ninguna palabra de %s se parte" % [donde, ids[i]])
		_check(n._caja_linea.end.y <= n.size.y + 0.5 and n._caja_nombre.end.y <= n._caja_linea.position.y + 0.5, "%s: el texto de %s cabe" % [donde, ids[i]])
		for t in [[n._nombre, Tema.fuente_titulo(), n._tam, n._caja_nombre], [n._linea, Tema.fuente_texto(), maxi(10, n._tam - 1), n._caja_linea]]:
			_check(t[0] != "" and t[1].get_multiline_string_size(t[0], HORIZONTAL_ALIGNMENT_CENTER, t[3].size.x - 1.0, t[2], -1, NodoTecnologia.CORTE).y <= t[3].size.y + 0.5, "%s: se ven todas las líneas de %s" % [donde, ids[i]])
		var fondo := (n.get_theme_stylebox("normal") as StyleBoxFlat).bg_color
		for l in [[n._color_nombre, n._nombre], [n._color_linea, n._linea]]:
			_check(_contraste(l[0], fondo) >= 4.5, "%s: contraste de %s (%s)" % [donde, ids[i], l[1]])
		_check(n._tam >= 10, "%s: letra de 10 o más" % donde)
		_check(n.accessibility_name.contains(n._nombre) and n.accessibility_name.length() > n._nombre.length() + 6, "%s: %s dice su nombre y estado" % [donde, ids[i]])
		for j in range(i + 1, ids.size()):
			_check(not n.get_rect().intersects((a.nodos[ids[j]] as Control).get_rect()), "%s: %s y %s se montan" % [donde, ids[i], ids[j]])
	for t in cat:  # un requisito siempre queda más arriba dentro de su rama
		for r in t.get("requisitos", []):
			if a.nodos[r].rama == a.nodos[t["id"]].rama:
				_check(a.nodos[r].get_rect().end.y < a.nodos[t["id"]].position.y, "%s: %s va sobre %s" % [donde, r, t["id"]])


func _sin_pisarse(aristas: Array, donde: String) -> void:
	## Dos conexiones de distinto origen que se ven a la vez no comparten un tramo vertical.
	for i in range(aristas.size()):
		for j in range(i + 1, aristas.size()):
			if aristas[i]["de"] == aristas[j]["de"]:
				continue
			if aristas[i]["cruza"] and aristas[j]["cruza"] and aristas[i]["a"] == aristas[j]["a"] and absf(aristas[i]["puntos"][-1].x - aristas[j]["puntos"][-1].x) < 0.5:
				continue  # las dos vienen de la misma rama: llegan a la misma marca
			for p in _verticales(aristas[i]["puntos"]):
				for q in _verticales(aristas[j]["puntos"]):
					_check(absf(p[0] - q[0]) > 2.0 or minf(p[2], q[2]) - maxf(p[1], q[1]) < 1.0, "%s: %s→%s y %s→%s se pisan" % [donde, aristas[i]["de"], aristas[i]["a"], aristas[j]["de"], aristas[j]["a"]])


func _verticales(pts: PackedVector2Array) -> Array:
	var r: Array = []
	for i in range(1, pts.size()):
		if absf(pts[i].x - pts[i - 1].x) < 0.5:
			r.append([pts[i].x, minf(pts[i].y, pts[i - 1].y), maxf(pts[i].y, pts[i - 1].y)])
	return r


func _programas(m: MotorTurno, donde: String, ancho: float, cuantos: int) -> void:
	## Los programas en curso muestran su nombre entero, sin partir palabras.
	var ids: Array = m.catalogo_leyes["tecnologias"]["catalogo"].map(func(t: Dictionary) -> String: return t["id"])
	for i in range(0, ids.size(), cuantos):
		var fila := HBoxContainer.new()
		fila.size = Vector2(ancho, 48.0)
		for id in ids.slice(i, i + cuantos):
			fila.add_child(FichaPrograma.crear(m.mod.tecnologias, id))
		while fila.get_child_count() < cuantos:
			fila.add_child(FichaPrograma.crear(m.mod.tecnologias, ids[0]))
		root.add_child(fila)
		await _cuadros(3)
		var lados: Dictionary = {}
		for f: FichaPrograma in fila.get_children():
			lados[[f._nombre.horizontal_alignment, f._nombre.get_theme_font_size("font_size")]] = true
			var marco := Rect2(Vector2.ZERO, f.size).grow(0.5)
			for l in [f._nombre, f._semanas]:
				_check(l.get_visible_line_count() == l.get_line_count() and marco.encloses(l.get_rect()), "%s: «%s» se lee entero (%s en %s)" % [donde, l.text, l.get_rect(), f.size])
				_check(l.get_theme_font_size("font_size") >= 10, "%s: letra de 10 o más" % donde)
			_check(f._palabra(f._nombre.get_theme_font_size("font_size")) <= f._nombre.size.x + 0.5, "%s: ninguna palabra de «%s» se parte" % [donde, f._nombre.text])
			_check(marco.encloses(f._marca.get_rect()) and f.size.y >= Tema.TACTIL, "%s: medalla dentro y 44 px" % donde)
		_check(lados.size() == 1, "%s: todos los programas con el mismo arreglo (%s, %s)" % [donde, lados.keys(), fila.get_children().map(func(f: Control) -> float: return f.size.x)])
		fila.free()


func _correr() -> void:
	Tutorial.ruta = "user://preferencias_arbol.json"
	Tutorial.marcar_visto()
	Movimiento.forzado = 0
	var datos := Datos.cargar_todo()
	var m := _motor(datos)
	for id in ["clave_unica", "almacenamiento", "fundicion_limpia", "desalacion"]:  # los cuatro estados a la vez
		m.mod.tecnologias._completar(m.mod.tecnologias.definicion(id))
	m.mod.tecnologias.iniciar("red_inteligente")
	var cat: Array = datos["leyes"]["tecnologias"]["catalogo"]
	for escala in [1.0, 1.5]:
		Ajustes.escala_prueba = escala
		for ancho in [296.0, 326.0, 366.0, 968.0, 1230.0]:  # el panel en 360 y 390 px, con y sin márgenes, y en horizontal
			var a: ArbolTecnologias = await _arbol(m, ancho)
			_revisar(a, cat, "ancho %d letra ×%s" % [int(ancho), escala])
			a.free()
		for cupos in [1, 2, 3]:
			await _programas(m, "%d programas, letra ×%s" % [cupos, escala], 310.0, cupos)
	Ajustes.escala_prueba = 0.0
	await _mas_datos(datos)
	await _pantalla(datos)
	await _movimiento(datos)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.ruta))
	if _fallos == 0:
		print("ÁRBOL DE TECNOLOGÍAS OK")
	quit(1 if _fallos > 0 else 0)


func _mas_datos(datos: Dictionary) -> void:
	## Más tecnologías solo con datos: un nivel de cinco, una rama nueva y un requisito que cruza hacia atrás.
	var m := _motor(datos)
	m.catalogo_leyes = m.catalogo_leyes.duplicate(true)
	var cfg: Dictionary = m.catalogo_leyes["tecnologias"]
	m.mod.tecnologias._cfg_c = {}
	for i in range(5):
		cfg["catalogo"].append({"id": "nueva_%d" % i, "rama": "espacio", "nombre": "Nueva %d" % i, "texto": "x", "semanas": 10, "costo_fiscal_semanal": 0.05, "requisitos": ["gemelo_digital"] if i < 3 else [], "desbloquea": [], "bono": {}})
	cfg["catalogo"].append({"id": "extra", "rama": "energia", "nombre": "Extra", "texto": "x", "semanas": 10, "costo_fiscal_semanal": 0.05, "requisitos": ["nueva_4", "almacenamiento"], "desbloquea": [], "bono": {}})
	var a: ArbolTecnologias = await _arbol(m, 366.0)
	_revisar(a, cfg["catalogo"], "con más datos")
	a.free()


func _pantalla(datos: Dictionary) -> void:
	## En la pantalla del día: tocar abre, los botones del detalle llegan al motor y Atrás cierra.
	root.content_scale_size = Vector2i(390, 844)
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	Ajustes.mostrar_todo = true
	var m := _motor(datos)
	main.motor = m
	PanelGestion.pestana = "ciencia"
	main.mostrar_dia()
	await _cuadros(3)
	var dia: PantallaDia = main._pantalla
	for h in dia._capa.get_children():
		if h != dia._toast:
			h.queue_free()
	dia._abrir_panel("gabinete")
	await _cuadros(4)
	for h in dia._capa.get_children():
		if h != dia._toast:
			h.queue_free()
	await _cuadros(2)
	var mt := m.mod.tecnologias
	var entradas := m.estado.entradas.size()
	for id in ["ciberseguridad", "salto_tecnologico"]:  # disponible y bloqueada: las dos se pueden mirar
		_boton("Tec_" + id).pressed.emit()
		await _cuadros(2)
		_check(root.find_child("DetalleTecnologia", true, false) != null, "tocar %s abre el detalle" % id)
		_check(mt.activos().is_empty() and m.estado.entradas.size() == entradas, "tocar %s no inicia nada" % id)
		_check((_boton("InvestigarTec") != null) == (id == "ciberseguridad"), "solo lo disponible se puede investigar (%s)" % id)
		main.atras()
		await _cuadros(2)
		_check(root.find_child("DetalleTecnologia", true, false) == null, "Atrás cierra el detalle")
		_check(dia._zona_panel.visible, "y no cierra el panel")
	var sc: ScrollContainer = root.find_child("DeslizarCiencia", true, false)
	var arbol: ArbolTecnologias = root.find_child("ArbolTecnologias", true, false)
	_check(arbol.nodos.values().any(func(n: NodoTecnologia) -> bool: return n.en_espera), "al abrir, lo que está muy abajo no se dibuja")
	for paso in range(0, 4000, 250):  # al deslizar, nunca se ve un nodo vacío
		sc.scroll_vertical = paso
		await _cuadros(1)
		for id in arbol.nodos:
			_check(not (arbol.nodos[id].en_espera and arbol.nodos[id].a_la_vista()), "%s está dibujado cuando se ve (a %d px)" % [id, paso])
	_check(not arbol.nodos.values().any(func(n: NodoTecnologia) -> bool: return n.en_espera), "al llegar al final están todos")
	sc.scroll_vertical = 300
	await _cuadros(2)
	var y := sc.scroll_vertical
	_check(y > 0, "el árbol se desliza")
	_boton("Tec_ciberseguridad").pressed.emit()
	await _cuadros(2)
	_boton("InvestigarTec").pressed.emit()
	await _cuadros(5)
	_check(mt.activos().has("ciberseguridad"), "«Investigar» llega al motor")
	_check(root.find_child("DetalleTecnologia", true, false) == null, "y cierra el detalle")
	sc = root.find_child("DeslizarCiencia", true, false)
	_check(sc.scroll_vertical == y, "la lista queda donde estaba (%d, era %d)" % [sc.scroll_vertical, y])
	_check(_boton("EnCurso_ciberseguridad") != null, "arriba aparece el programa en curso")
	_check((root.find_child("CuposCiencia", true, false) as Label).text == "En curso: 1 de 1 programa", "y el cupo en uso")
	_boton("Tec_fibra_austral").pressed.emit()
	await _cuadros(2)
	_check(_boton("InvestigarTec").disabled, "sin cupo no se puede investigar y el detalle dice por qué")
	_boton("CerrarTec").pressed.emit()
	await _cuadros(2)
	_boton("Tec_ciberseguridad").pressed.emit()
	await _cuadros(2)
	_boton("Ir_estado_digital_total").pressed.emit()  # lo que abre lleva a su detalle, y su requisito trae de vuelta
	await _cuadros(2)
	_check((root.find_child("DetalleTecnologia", true, false) as DetalleTecnologia).tec == "estado_digital_total", "un enlace pasa a la otra tecnología")
	_boton("Ir_ciberseguridad").pressed.emit()
	await _cuadros(2)
	_boton("CancelarTec").pressed.emit()
	await _cuadros(2)
	_check(mt.activos().has("ciberseguridad"), "el primer toque en cancelar solo pide confirmar")
	_check(root.find_child("DetalleTecnologia", true, false).find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text.contains("no devuelve")), "avisa que no devuelve lo gastado")
	_boton("CancelarTec").pressed.emit()
	await _cuadros(5)
	_check(not mt.activos().has("ciberseguridad"), "el segundo cancela en el motor")
	main.queue_free()
	await _cuadros(2)
	PanelGestion.pestana = "gabinete"


func _boton(nombre: String) -> Button:
	for b in root.find_children(nombre, "Button", true, false):
		if TransicionVista.vivo(b):
			return b
	return null


func _movimiento(datos: Dictionary) -> void:
	var m := _motor(datos)
	var mt := m.mod.tecnologias
	mt.iniciar("riego_tecnificado")
	var a: ArbolTecnologias = await _arbol(m, 366.0)
	_check(a.recientes.is_empty() and not a.nodos["riego_tecnificado"].is_processing(), "animaciones apagadas: nada late")
	a.free()
	mt._completar(mt.definicion("clave_unica"))
	Movimiento.forzado = 1
	a = await _arbol(m, 366.0)
	_check(a.recientes == (["clave_unica"] as Array[String]), "lo completado desde la última visita se celebra una vez")
	_check(a.nodos["riego_tecnificado"].is_processing() and not a.nodos["desalacion"].is_processing(), "solo late lo que está en curso")
	a.visible = false
	_check(not a.nodos["riego_tecnificado"].is_processing(), "oculto no gasta")
	a.visible = true
	a.entrar()
	a.celebrar()
	_check(a.find_child("Onda", true, false) != null, "la celebración lanza una onda")
	await create_timer(1.8).timeout
	_check(a.find_child("Onda", true, false) == null and is_equal_approx(a._luz["clave_unica"], 1.0), "y termina con la línea encendida")
	_check(a.nodos.values().all(func(n: Control) -> bool: return is_equal_approx(n.modulate.a, 1.0) and n.scale.is_equal_approx(Vector2.ONE)), "la entrada deja todo en su estado final")
	a.free()
	a = await _arbol(m, 366.0)
	_check(a.recientes.is_empty(), "la segunda vez ya no se celebra")
	a.free()
	mt._completar(mt.definicion("fibra_austral"))
	Ajustes.reducir = true
	a = await _arbol(m, 366.0)
	var n: Control = a.nodos["fibra_austral"]
	var sitio := n.position
	a.entrar()
	a.celebrar()
	_check(a.find_child("Onda", true, false) == null and not a.nodos["riego_tecnificado"].is_processing(), "«Reducir movimiento»: sin onda ni pulso")
	for i in range(5):
		await process_frame
		_check(n.scale == Vector2.ONE and n.position == sitio, "«Reducir movimiento»: solo fundidos y color")
	Ajustes.reducir = false
	a.free()
	Movimiento.forzado = 0
