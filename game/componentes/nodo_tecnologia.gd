class_name NodoTecnologia
extends Button
## Un nodo del árbol de tecnologías: su medalla (MarcaTecnologia), el nombre y el estado en palabras. Tocarlo solo abre el detalle: nunca
## inicia ni cancela. En curso, un halo leve respira alrededor de la medalla, solo mientras se ve en pantalla.

const RADIO := 18.0
const ARRIBA := 8.0
const LADOS := 2.0
const CORTE := TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND  # las líneas se cortan solo entre palabras
const PERIODO := 2.6  # segundos de una respiración

var tec: String = ""
var estado: String = "disponible"
var rama: String = ""
var avance: float = 0.0
var entradas: Dictionary = {}  # rama -> ¿listo?: requisitos que vienen de otra rama (marca en el borde de arriba)
var salidas: Dictionary = {}  # rama -> ¿listo?: ramas a las que ayuda (marca en el borde de abajo)
var _nombre := ""  # los dos textos los dibuja el propio nodo: con 34 nodos, 68 etiquetas eran lo más caro de abrir la hoja
var _linea := ""
var _color_nombre := Tema.TEXTO
var _color_linea := Tema.TEXTO_SUAVE
var _tam := 11  # letra del nombre
var _caja_nombre := Rect2()
var _caja_linea := Rect2()
var en_espera := false
var _halo: Control
var _t := 0.0
static var _estilos: Dictionary = {}  # "rama|estado" -> los tres fondos del botón, compartidos por los nodos iguales
static var _anchos: Dictionary = {}  # [fuente, tamaño, texto] -> ancho de su palabra más larga: se pide por cada letra que se prueba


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
	n._nombre = Idioma.t(String(t["nombre"]))
	n._linea = linea(mt, t)
	if n.estado == "bloqueada":
		n._color_nombre = Tema.TEXTO_SUAVE
	elif n.estado in ["activa", "completa"]:
		n._color_linea = MarcaTecnologia.color_rama(n.rama).lightened(0.25)
	n.accessibility_name = "%s. %s" % [n._nombre, dicho(mt, t)]
	n.accessibility_description = Idioma.t("Abre el detalle.")
	if n.estado == "activa":
		n._halo = Control.new()
		n._halo.show_behind_parent = false
		n._halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		n._halo.draw.connect(n._pintar_halo)
		n.add_child(n._halo)
		ProcesoVisible.atar(n, null, func() -> bool: return Movimiento.intenso())
	return n


func _ready() -> void:
	if _halo == null:  # solo late lo que está en curso
		set_process(false)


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


func _estilo() -> void:
	var k := rama + "|" + estado
	if not _estilos.has(k):
		_estilos[k] = _fondos(MarcaTecnologia.color_rama(rama), estado)
	for s in _estilos[k]:
		add_theme_stylebox_override(s, _estilos[k][s])
	add_theme_stylebox_override("focus", Tema.foco())


static func _fondos(color: Color, p_estado: String) -> Dictionary:
	var fondo := FilasUI.HONDO
	var borde := Color(MarcaTecnologia.APAGADO, 0.35)
	var grosor := 1
	match p_estado:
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
	return {
		"normal": Tema.caja(fondo, 14, borde, grosor),
		"hover": Tema.caja(fondo.lightened(0.08), 14, borde.lightened(0.25), maxi(2, grosor)),
		"pressed": Tema.caja(fondo.darkened(0.15), 14, color, 2),
	}


func ancho_minimo(tam: int) -> float:
	## Lo que mide su palabra más larga con la letra `tam`: el nodo nunca es más angosto (ninguna palabra se parte ni se corta).
	var w := maxf(_larga(_nombre, Tema.fuente_titulo(), tam), _larga(_linea, Tema.fuente_texto(), maxi(10, tam - 1)))
	return ceilf(w) + LADOS * 2.0 + 1.0


static func _larga(texto: String, f: Font, tam: int) -> float:
	var k := [f.get_instance_id(), tam, texto]
	if not _anchos.has(k):
		if _anchos.size() > 600:
			_anchos.clear()
		var w := 0.0
		for p in texto.split(" ", false):
			w = maxf(w, f.get_string_size(p, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x)
		_anchos[k] = w
	return _anchos[k]


func letra(tam: int) -> void:
	## Tamaño final del nombre (la línea de estado va un punto más chica, sin bajar de 10).
	_tam = tam


func alto_para(ancho: float) -> float:
	var w := ancho - LADOS * 2.0
	return ARRIBA + RADIO * 2.0 + 6.0 + _alto(_nombre, Tema.fuente_titulo(), _tam, w) + 2.0 + _alto(_linea, Tema.fuente_texto(), maxi(10, _tam - 1), w) + 7.0


static func alto_texto(l: Label, ancho: float) -> float:
	## Alto que ocupa el texto de una etiqueta en `ancho`, cortando solo entre palabras.
	return _alto(l.text, l.get_theme_font("font"), l.get_theme_font_size("font_size"), ancho)


static func _alto(texto: String, f: Font, tam: int, ancho: float) -> float:
	return ceilf(f.get_multiline_string_size(texto, HORIZONTAL_ALIGNMENT_CENTER, ancho - 1.0, tam, -1, CORTE).y)


func colocar(r: Rect2, esperar: bool = false) -> void:
	## `esperar`: está más abajo de lo que se ve; se dibuja cuando lo despierte el árbol.
	en_espera = esperar
	position = r.position
	size = r.size
	var y := ARRIBA + RADIO * 2.0 + 6.0
	var w := r.size.x - LADOS * 2.0
	_caja_nombre = Rect2(LADOS, y, w, _alto(_nombre, Tema.fuente_titulo(), _tam, w))
	_caja_linea = Rect2(LADOS, _caja_nombre.end.y + 2.0, w, _alto(_linea, Tema.fuente_texto(), maxi(10, _tam - 1), w))
	if _halo != null:
		_halo.size = r.size
	queue_redraw()


func despertar() -> void:
	en_espera = false
	queue_redraw()


func centro() -> Vector2:
	return Vector2(size.x * 0.5, ARRIBA + RADIO)


func _draw() -> void:
	if en_espera:
		return
	MarcaTecnologia.dibujar(self, centro(), RADIO, rama, estado, avance)
	_texto(_nombre, Tema.fuente_titulo(), _tam, _caja_nombre, _color_nombre)
	_texto(_linea, Tema.fuente_texto(), maxi(10, _tam - 1), _caja_linea, _color_linea)
	var i := 0
	for r in entradas:  # de izquierda a derecha, sobre el borde de arriba
		_cruce(Vector2(TrazadoTecnologias.marca_x(size.x, i, true), 0.0), r, entradas[r])
		i += 1
	i = 0
	for r in salidas:  # de derecha a izquierda, sobre el borde de abajo
		_cruce(Vector2(TrazadoTecnologias.marca_x(size.x, i, false), size.y), r, salidas[r])
		i += 1


func _texto(t: String, f: Font, tam: int, caja: Rect2, color: Color) -> void:
	## Con el mismo ancho y los mismos cortes con que se midió: la fuente ya lo tiene armado en su caché.
	draw_multiline_string(f, caja.position + Vector2(0.5, f.get_ascent(tam)), t, HORIZONTAL_ALIGNMENT_CENTER, caja.size.x - 1.0, tam, -1, color, CORTE)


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
