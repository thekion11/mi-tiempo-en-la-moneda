class_name Migas
extends Label
## Mejora #17 de docs/MEJORAS_PRUEBA_03DIC.md: migas de pan («Nación › Continente › Perú») arriba de los paneles anidados.
## Un renglón corto y gris que dice dónde estás. Cada tramo tiene una clave: un panel interno cambia lo que va después de
## su propia clave sin saber qué hay antes (PanelMundo dice «después de Mundo: América › Perú» tanto dentro de Nación
## como en la hoja Mundo de Gestión). Solo presentación: no se toca ni lleva a ninguna parte.

const SEPARADOR := " › "
const TAM := 11

var _claves: Array[String] = []
var _textos: Array[String] = []
var _recuerdo: Dictionary = {}  # clave -> lo último que se dijo que va después: al volver a esa vista, sus tramos vuelven solos


static func crear(raiz: Array) -> Migas:
	## raiz: [[clave, texto], ...], los primeros tramos fijos (p. ej. [["nacion", "Nación"]]).
	var m := Migas.new()
	m.name = "Migas"
	m.add_theme_font_override("font", Tema.fuente_texto(600))
	m.add_theme_font_size_override("font_size", TAM)
	m.add_theme_color_override("font_color", Tema.TEXTO_SUAVE)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.clip_text = true
	m.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for t in raiz:
		m._claves.append(String(t[0]))
		m._textos.append(String(t[1]))
	m._pintar()
	return m


func despues_de(clave: String, partes: Array) -> void:
	## Deja los tramos hasta `clave` (incluida) y pone `partes` ([[clave, texto], ...]) a continuación. Si `clave` aún no está
	## (su vista está oculta), solo se recuerda: aparece cuando su vista vuelva. Un texto vacío o igual al anterior no se repite.
	_recuerdo[clave] = partes.duplicate()
	var i := _claves.find(clave)
	if i < 0:
		return
	_claves = _claves.slice(0, i + 1)
	_textos = _textos.slice(0, i + 1)
	_agregar(partes, 0)
	_pintar()


func _agregar(partes: Array, nivel: int) -> void:
	for p in partes:
		var t := String(p[1])
		if t == "" or t == _textos.back():
			continue
		_claves.append(String(p[0]))
		_textos.append(t)
		if nivel < 6 and _recuerdo.has(String(p[0])):  # lo que esa vista dijo la última vez (p. ej. Mundo › América › Perú)
			_agregar(_recuerdo[String(p[0])], nivel + 1)


func tramos() -> Array[String]:
	return _textos.duplicate()


func _pintar() -> void:
	var vistos := PackedStringArray()
	for t in _textos:
		vistos.append(Idioma.t(t))
	text = SEPARADOR.join(vistos)
	tooltip_text = text


static func de(nodo: Node) -> Migas:
	## Las migas del panel que contiene a `nodo` (el ancestro más cercano que las declara con la meta «migas»), o null.
	var n := nodo
	while n != null:
		if n.has_meta("migas"):
			var m: Variant = n.get_meta("migas")
			if m is Migas and is_instance_valid(m):
				return m
		n = n.get_parent()
	return null


static func avisar(nodo: Node, clave: String, partes: Array) -> void:
	## Desde un panel interno: «después de `clave` va esto». Si el panel aún no está en el árbol, espera a entrar.
	if nodo == null:
		return
	if not nodo.is_inside_tree():
		nodo.tree_entered.connect(avisar.bind(nodo, clave, partes), CONNECT_ONE_SHOT)
		return
	var m := de(nodo)
	if m != null:
		m.despues_de(clave, partes)
