class_name ArbolTecnologias
extends Control
## El árbol de tecnologías (dueño, 24-dic-2026: «dejar de ser tan simplistas» y «me dejas ver el arbol de tecnologias»): un bloque por rama con
## sus nodos por profundidad y las conexiones dibujadas entre cada requisito y lo que abre. La línea se enciende (más gruesa y del color de la
## rama) cuando el requisito está completo. Las que cruzan de rama se ven en reposo como una marca en cada punta (el ícono de la otra rama) y
## su recorrido aparece al tocar, enfocar o apuntar uno de sus nodos: todas a la vez se amontonaban en el carril y no se distinguían. Solo lee el motor; tocar un nodo llama a `abrir`.
## La geometría es de TrazadoTecnologias y se rehace al cambiar el ancho.

signal acomodado

const ALTO_CABECERA := 48.0
const VISTAS := "_tec_vistas"  # metadato del estado (fuera del guardado y de la huella): completadas que el jugador ya vio

var trazado: TrazadoTecnologias
var nodos: Dictionary = {}  # id -> NodoTecnologia
var recientes: Array[String] = []  # completadas desde la última vez que se abrió el árbol
var _luz: Dictionary = {}  # id -> 0..1: cuánto se ha encendido lo que sale de ese nodo
var _realce := ""  # nodo marcado: con sus conexiones a la vista
var _tocado := ""  # el último que se tocó: queda marcado al cerrar su detalle
var _cabeceras: Dictionary = {}
var _ancho := 0.0


static func crear(motor: MotorTurno, abrir: Callable) -> ArbolTecnologias:
	var a := ArbolTecnologias.new()
	a.name = "ArbolTecnologias"
	a.mouse_filter = Control.MOUSE_FILTER_PASS
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cfg: Dictionary = motor.catalogo_leyes["tecnologias"]
	var mt := motor.mod.tecnologias
	a.trazado = TrazadoTecnologias.de_catalogo(cfg)
	for rama in a.trazado.ramas:
		var c := a._cabecera(mt, rama, Idioma.t(String((cfg["ramas"] as Dictionary).get(rama, rama.capitalize()))))
		a._cabeceras[rama] = c
		a.add_child(c)
	var defs: Dictionary = {}
	for t: Dictionary in cfg["catalogo"]:
		defs[String(t["id"])] = t
	for rama in a.trazado.ramas:  # en el orden de lectura (rama y profundidad): Tab y el lector de pantalla siguen el árbol
		var ids := a.trazado.orden.filter(func(id: String) -> bool: return a.trazado.tecs[id]["rama"] == rama)
		var puesto := func(id: String) -> int: return int(a.trazado.prof[id]) * 1000 + a.trazado.orden.find(id)
		ids.sort_custom(func(p: String, q: String) -> bool: return puesto.call(p) < puesto.call(q))
		for id in ids:
			var n := NodoTecnologia.crear(motor, defs[id])
			a.nodos[id] = n
			a._luz[id] = 1.0 if n.estado == "completa" else 0.0
			n.pressed.connect(func() -> void:
				a.marcar(id)
				abrir.call(id))
			n.mouse_entered.connect(a._realzar.bind(id))
			n.mouse_exited.connect(a._realzar.bind(""))
			n.focus_entered.connect(a._realzar.bind(id))
			n.focus_exited.connect(a._realzar.bind(""))
			a.add_child(n)
	for id in a.nodos:
		var n: NodoTecnologia = a.nodos[id]
		for rama in a.trazado.vecinas(id, true):
			n.entradas[rama] = (a.trazado.tecs[id]["req"] as Array).all(func(r: String) -> bool: return a.trazado.tecs[r]["rama"] != rama or mt.completas().has(r))
		for rama in a.trazado.vecinas(id, false):
			n.salidas[rama] = n.estado == "completa"
	var vistas: Array = motor.estado.get_meta(VISTAS, mt.completas())  # la primera vez solo anota
	for id in mt.completas():
		if not vistas.has(id) and a.nodos.has(String(id)):
			a.recientes.append(String(id))
	motor.estado.set_meta(VISTAS, mt.completas().duplicate())
	a.resized.connect(a._acomodar)
	return a


func _cabecera(mt: MotorTecnologias, rama: String, nombre: String) -> Control:
	## Ícono, nombre y avance de la rama.
	var suyas := trazado.orden.filter(func(id: String) -> bool: return trazado.tecs[id]["rama"] == rama)
	var listas := suyas.filter(func(id: String) -> bool: return mt.completas().has(id)).size()
	var color := MarcaTecnologia.color_rama(rama)
	var f := HBoxContainer.new()
	f.name = "Rama_" + rama
	f.set_meta("nombre", nombre)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.add_theme_constant_override("separation", 10)
	var ic := Control.new()
	ic.custom_minimum_size = Vector2(28, 28)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.draw.connect(func() -> void: MarcaTecnologia.icono(ic, rama, ic.size * 0.5, 24.0, color))
	f.add_child(ic)
	var col := FilasUI.col(3)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(Tema.etiqueta_corta(nombre.to_upper(), Tema.tam_corta(13), color, true))
	var barra := FilasUI.chip_barra(100.0 * float(listas) / maxf(1.0, float(suyas.size())), color)
	barra.custom_minimum_size.y = 5.0
	barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(barra)
	f.add_child(col)
	var cuenta := Tema.etiqueta_corta(Idioma.t("%d de %d") % [listas, suyas.size()], Tema.tam_corta(12), Tema.TEXTO_SUAVE)
	cuenta.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	f.add_child(cuenta)
	return f


func _acomodar() -> void:
	if size.x < 60.0 or is_equal_approx(size.x, _ancho):
		return
	_ancho = size.x
	_elegir_reparto()
	trazado.calcular(size.x, ALTO_CABECERA, func(id: String, w: float) -> float: return (nodos[id] as NodoTecnologia).alto_para(w))
	for id in nodos:
		(nodos[id] as NodoTecnologia).colocar(trazado.rects[id])
	for rama in _cabeceras:
		var c: Rect2 = trazado.cajas[rama]
		(_cabeceras[rama] as Control).position = c.position + Vector2(trazado.margen() + 4.0, 8.0)
		(_cabeceras[rama] as Control).size = Vector2(c.size.x - trazado.margen() - 16.0, ALTO_CABECERA - 12.0)
	custom_minimum_size.y = trazado.alto
	queue_redraw()
	acomodado.emit()


func _elegir_reparto() -> void:
	## Las más columnas que quepan sin partir palabras, y con ellas la letra más grande: antes de perder una columna, el nombre baja algún
	## punto (nunca de 10, ni de 12 con la letra grande de Ajustes). El detalle siempre usa la letra completa.
	var piso := roundi(10.0 * minf(Ajustes.escala_texto(), 1.2))
	for cols in range(TrazadoTecnologias.COLUMNAS, 0, -1):
		for tam in range(roundi(11.0 * Ajustes.escala_texto()), piso - 1, -1):
			var minimo := Tema.TACTIL
			for id in nodos:
				(nodos[id] as NodoTecnologia).letra(tam)
				minimo = maxf(minimo, (nodos[id] as NodoTecnologia).ancho_minimo())
			if trazado.cabe(size.x, minimo, cols):
				return


func marcar(id: String) -> void:
	## Deja marcado un nodo (el que se tocó) hasta que se toque otro.
	_tocado = id
	_realzar(id)


func _realzar(id: String) -> void:
	## Con el puntero o el foco en un nodo se marcan sus conexiones: de qué viene y a qué lleva. Al salir vuelve el último tocado.
	if id == "":
		id = _tocado
	if _realce != id:
		_realce = id
		queue_redraw()


func _draw() -> void:
	if trazado == null or trazado.rects.is_empty():
		return
	for rama in trazado.cajas:
		var color := MarcaTecnologia.color_rama(rama)
		draw_style_box(Tema.caja(Tema.PANEL.darkened(0.12), 16, Color(color, 0.45), 1), trazado.cajas[rama])
	for capa in range(3):  # apagadas, encendidas y, encima, las del nodo marcado
		for e in trazado.aristas:
			var luz: float = _luz[e["de"]]
			var marcada: bool = _realce != "" and (e["de"] == _realce or e["a"] == _realce)
			if e["cruza"] and not marcada and (luz <= 0.0 or luz >= 1.0):  # en reposo: solo las marcas de los nodos
				continue
			if (2 if marcada else (1 if luz > 0.0 else 0)) == capa:
				_linea(e, luz, marcada)


func _linea(e: Dictionary, luz: float, marcada: bool) -> void:
	var pts := TrazadoTecnologias.redondear(e["puntos"])
	var color := MarcaTecnologia.color_rama(nodos[e["de"]].rama)
	var tenue := color.lerp(Tema.CREMA, 0.35) if marcada else MarcaTecnologia.APAGADO
	draw_polyline(pts, Tema.PANEL.darkened(0.12), 5.0)  # separa las líneas que se cruzan
	draw_polyline(pts, tenue, 2.2 if marcada else 1.5, true)
	if luz > 0.0:
		draw_polyline(TrazadoTecnologias.hasta(pts, luz), color.lightened(0.3) if marcada else color, 3.0, true)
	var fin: Vector2 = pts[-1]  # punta: hacia dónde lleva
	draw_colored_polygon(PackedVector2Array([fin + Vector2(-4, -6), fin + Vector2(4, -6), fin]), color if luz >= 1.0 else tenue)


# ------------------------------------------------------------------ vida
func entrar() -> void:
	## Entrada escalonada de los nodos que se ven (los demás ya están en su sitio) y celebración de lo recién completado.
	if not Movimiento.activo():
		return
	var i := 0
	for id in nodos:
		if (nodos[id] as NodoTecnologia).a_la_vista():
			Movimiento.aparecer(nodos[id], Movimiento.PASO * float(mini(i, 14)))
			i += 1


func celebrar() -> void:
	for id in recientes:
		if Movimiento.activo():
			_celebrar(id)
	recientes.clear()


func _celebrar(id: String) -> void:
	## Una onda desde la medalla y las líneas que salen del nodo se encienden hacia lo que abre. Con «Reducir movimiento», solo un tinte.
	var n: NodoTecnologia = nodos[id]
	if not Movimiento.intenso():
		Movimiento.destello(n, MarcaTecnologia.color_rama(n.rama))
		return
	_luz[id] = 0.0
	var tw := create_tween()
	tw.tween_interval(Movimiento.BASE)
	tw.tween_callback(Movimiento.latido.bind(n, 1.1))
	tw.tween_method(func(v: float) -> void:
		_luz[id] = v
		queue_redraw(), 0.0, 1.0, Movimiento.ENFASIS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	var onda := Control.new()
	onda.name = "Onda"
	onda.mouse_filter = Control.MOUSE_FILTER_IGNORE
	onda.position = n.position + n.centro()
	onda.set_meta("t", 0.0)
	var color := MarcaTecnologia.color_rama(n.rama)
	onda.draw.connect(func() -> void:
		var t := float(onda.get_meta("t"))
		if t <= 0.0:
			return
		onda.draw_arc(Vector2.ZERO, lerpf(18.0, 58.0, t), 0.0, TAU, 48, Color(color, 1.0 - t), 3.0, true)
		for k in range(10):
			var d := Vector2.from_angle(float(k) * TAU / 10.0)
			onda.draw_line(d * lerpf(20.0, 50.0, t), d * lerpf(24.0, 62.0, t), Color(Tema.CREMA, 1.0 - t), 2.0, true))
	add_child(onda)
	var to := onda.create_tween()
	to.tween_interval(Movimiento.BASE)
	to.tween_method(func(v: float) -> void:
		onda.set_meta("t", v)
		onda.queue_redraw(), 0.0, 1.0, 0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	to.tween_callback(onda.queue_free)
