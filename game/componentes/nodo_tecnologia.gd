class_name NodoTecnologia
extends Button
## Un nodo del árbol de tecnologías: su medalla (MarcaTecnologia), el nombre y el estado en palabras. Tocarlo solo abre el detalle: nunca
## inicia ni cancela. En curso, un halo leve respira alrededor de la medalla, solo mientras se ve en pantalla.

const RADIO := 18.0
const ARRIBA := 8.0
const LADOS := 2.0
const PERIODO := 2.6  # segundos de una respiración

var tec: String = ""
var estado: String = "disponible"
var rama: String = ""
var avance: float = 0.0
var entradas: Dictionary = {}  # rama -> ¿listo?: requisitos que vienen de otra rama (marca en el borde de arriba)
var salidas: Dictionary = {}  # rama -> ¿listo?: ramas a las que ayuda (marca en el borde de abajo)
var _nombre: Label
var _linea: Label
var _halo: Control
var _t := 0.0


static func crear(motor: MotorTurno, t: Dictionary) -> NodoTecnologia:
	var mt := motor.mod.tecnologias
	var n := NodoTecnologia.new()
	n.tec = String(t["id"])
	n.name = "Tec_" + n.tec
	n.set_meta("tec", n.tec)
	n.rama = String(t["rama"])
	n.estado = mt.estado_de(n.tec)
	n.avance = float(mt.activos().get(n.tec, 0)) / maxf(1.0, float(t["semanas"]))
	n.custom_minimum_size = Vector2(Tema.TACTIL, 72.0)
	n._estilo()
	n._nombre = n._etiqueta(Idioma.t(String(t["nombre"])), 11, Tema.TEXTO_SUAVE if n.estado == "bloqueada" else Tema.TEXTO, true)
	n._linea = n._etiqueta(linea(mt, t), 10, MarcaTecnologia.color_rama(n.rama).lightened(0.25) if n.estado in ["activa", "completa"] else Tema.TEXTO_SUAVE, false)
	n.accessibility_name = "%s. %s" % [Idioma.t(String(t["nombre"])), dicho(mt, t)]
	n.accessibility_description = Idioma.t("Abre el detalle.")
	if n.estado == "activa":
		n._halo = Control.new()
		n._halo.show_behind_parent = false
		n._halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		n._halo.draw.connect(n._pintar_halo)
		n.add_child(n._halo)
	ProcesoVisible.atar(n, null, func() -> bool: return n._halo != null and Movimiento.intenso())
	return n


static func linea(mt: MotorTecnologias, t: Dictionary) -> String:
	## Lo que dice bajo el nombre.
	var id := String(t["id"])
	match mt.estado_de(id):
		"completa":
			return Idioma.t("Completada")
		"activa":
			return Idioma.t("Faltan %s") % Tema.cuantos(mt.semanas_restantes(id), "semana", "semanas")
		"bloqueada":
			return Idioma.t("Bloqueada")
	return Tema.cuantos(int(t["semanas"]), "semana", "semanas")


static func dicho(mt: MotorTecnologias, t: Dictionary) -> String:
	## Estado completo para el lector de pantalla y la cabecera del detalle.
	match mt.estado_de(String(t["id"])):
		"completa":
			return Idioma.t("Completada")
		"activa":
			return Idioma.t("En curso: faltan %s") % Tema.cuantos(mt.semanas_restantes(String(t["id"])), "semana", "semanas")
		"bloqueada":
			return Idioma.t("Bloqueada: toma %s") % Tema.cuantos(int(t["semanas"]), "semana", "semanas")
	return Idioma.t("Disponible: toma %s") % Tema.cuantos(int(t["semanas"]), "semana", "semanas")


func _etiqueta(texto: String, tam: int, color: Color, titulo: bool) -> Label:
	var l := Tema.etiqueta(texto, tam, color, titulo)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_constant_override("line_spacing", 0)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.clip_text = true  # sin alto mínimo propio (iría un cuadro atrasado al cambiar el ancho): el alto lo pone `colocar`, ya medido
	add_child(l)
	return l


func _estilo() -> void:
	var color := MarcaTecnologia.color_rama(rama)
	var fondo := FilasUI.HONDO
	var borde := Color(MarcaTecnologia.APAGADO, 0.35)
	var grosor := 1
	match estado:
		"completa":
			fondo = color.darkened(0.66)
			borde = color.darkened(0.25)
		"activa":
			fondo = Tema.PANEL.lightened(0.1)
			borde = color
			grosor = 2
		"disponible":
			fondo = Tema.PANEL.lightened(0.05)
			borde = Color(color, 0.7)
	add_theme_stylebox_override("normal", Tema.caja(fondo, 14, borde, grosor))
	add_theme_stylebox_override("hover", Tema.caja(fondo.lightened(0.08), 14, borde.lightened(0.25), maxi(2, grosor)))
	add_theme_stylebox_override("pressed", Tema.caja(fondo.darkened(0.15), 14, color, 2))
	add_theme_stylebox_override("focus", Tema.foco())


func ancho_minimo() -> float:
	## Lo que mide su palabra más larga: el nodo nunca es más angosto (ninguna palabra se parte ni se corta).
	var w := 0.0
	for l in [_nombre, _linea]:
		for p in l.text.split(" ", false):
			w = maxf(w, l.get_theme_font("font").get_string_size(p, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x)
	return ceilf(w) + LADOS * 2.0 + 1.0


func letra(tam: int) -> void:
	## Tamaño final del nombre (la línea de estado va un punto más chica, sin bajar de 10).
	_nombre.add_theme_font_size_override("font_size", tam)
	_linea.add_theme_font_size_override("font_size", maxi(10, tam - 1))


func alto_para(ancho: float) -> float:
	return ARRIBA + RADIO * 2.0 + 6.0 + alto_texto(_nombre, ancho - LADOS * 2.0) + 2.0 + alto_texto(_linea, ancho - LADOS * 2.0) + 7.0


static func alto_texto(l: Label, ancho: float) -> float:
	## Alto que ocupa el texto en `ancho` (el de la etiqueta), cortando solo entre palabras.
	var f := l.get_theme_font("font")
	var tam := l.get_theme_font_size("font_size")
	return ceilf(f.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_CENTER, ancho - 1.0, tam, -1, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND).y)


func colocar(r: Rect2) -> void:
	position = r.position
	size = r.size
	var y := ARRIBA + RADIO * 2.0 + 6.0
	for l in [_nombre, _linea]:
		var h := alto_texto(l, r.size.x - LADOS * 2.0)
		l.position = Vector2(LADOS, y)
		l.size = Vector2(r.size.x - LADOS * 2.0, h)
		y += h + 2.0
	if _halo != null:
		_halo.size = r.size
	queue_redraw()


func centro() -> Vector2:
	return Vector2(size.x * 0.5, ARRIBA + RADIO)


func _draw() -> void:
	MarcaTecnologia.dibujar(self, centro(), RADIO, rama, estado, avance)
	var i := 0
	for r in entradas:  # de izquierda a derecha, sobre el borde de arriba
		_cruce(Vector2(TrazadoTecnologias.marca_x(size.x, i, true), 0.0), r, entradas[r])
		i += 1
	i = 0
	for r in salidas:  # de derecha a izquierda, sobre el borde de abajo
		_cruce(Vector2(TrazadoTecnologias.marca_x(size.x, i, false), size.y), r, salidas[r])
		i += 1


func _cruce(c: Vector2, otra: String, listo: bool) -> void:
	## Marca de una conexión con otra rama: el ícono de esa rama en un disco, lleno si el requisito ya está completo.
	var color := MarcaTecnologia.color_rama(otra)
	draw_circle(c, 9.0, Tema.PANEL.darkened(0.12), true, -1.0, true)
	draw_circle(c, 7.5, color if listo else Tema.OCEANO, true, -1.0, true)
	if not listo:
		draw_arc(c, 7.5, 0.0, TAU, 24, color, 1.2, true)
	MarcaTecnologia.icono(self, otra, c, 10.0, Tema.TINTA if listo else color)


func _process(delta: float) -> void:
	if not Movimiento.intenso():  # se apagó con el árbol abierto: queda quieto
		set_process(false)
		_t = 0.0
		_halo.queue_redraw()
		return
	_t = fmod(_t + delta, PERIODO)
	if Movimiento.toca_redibujar(self, delta, 20.0) and a_la_vista():
		_halo.queue_redraw()


func a_la_vista() -> bool:
	## ¿Se ve ahora mismo? (dentro de la parte visible de su lista).
	if not is_visible_in_tree():
		return false
	var p := get_parent()
	while p is Control:
		if p is ScrollContainer and not (p as Control).get_global_rect().intersects(get_global_rect()):
			return false
		p = p.get_parent()
	return true


func _pintar_halo() -> void:
	if not Movimiento.intenso():
		return
	var f := _t / PERIODO
	_halo.draw_arc(centro(), RADIO + 1.0 + 7.0 * f, 0.0, TAU, 40, Color(MarcaTecnologia.color_rama(rama), 0.55 * (1.0 - f) * minf(1.0, f * 6.0)), 2.0, true)
