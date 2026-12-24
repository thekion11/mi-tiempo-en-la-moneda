class_name DeslizarPestanas
extends Node
## Mejora #27 (dueño, 9-dic-2026): deslizar a izquierda o derecha cambia de pestaña en el teléfono. Para no chocar con el
## arrastre de cartas ni con el del mapa, solo cuenta un deslizamiento que EMPIEZA sobre la barra de pestañas o sobre la
## cabecera; empezado sobre el mapa, la mano o un panel, no hace nada. Mira los eventos sin consumirlos (los botones de la
## barra siguen funcionando igual). La decisión es una función pura (se prueba sin ventana).

const ORDEN := ["mapa", "comite", "congreso", "gabinete"]
const MINIMO := 70.0  # px horizontales para que cuente como deslizamiento (un toque nunca llega)

var dia: PantallaDia
var _inicio := Vector2.ZERO
var _activo := false
var _dedo := -1  # dedo que está sobre la pantalla (-1 ninguno): con dos no hay deslizamiento


static func crear(p_dia: PantallaDia) -> DeslizarPestanas:
	var d := DeslizarPestanas.new()
	d.name = "DeslizarPestanas"
	d.dia = p_dia
	return d


## Pestaña de destino tras deslizar `delta` desde `actual`, o "" si no hay cambio. Deslizar a la izquierda avanza a la
## pestaña siguiente (como pasar una página); el gesto debe ser sobre todo horizontal. Nación cuenta como el Mapa.
static func destino(actual: String, delta: Vector2) -> String:
	if absf(delta.x) < MINIMO or absf(delta.x) < 2.0 * absf(delta.y):
		return ""
	var i := ORDEN.find("mapa" if actual == "nacion" else actual)
	if i < 0:
		return ""
	var j := i + (1 if delta.x < 0.0 else -1)
	return ORDEN[j] if j >= 0 and j < ORDEN.size() else ""


## ¿Un gesto que empieza en `pos` (coordenadas globales) puede cambiar de pestaña? Solo sobre la barra o la cabecera.
func en_zona(pos: Vector2) -> bool:
	if dia == null or dia._nav == null or dia._raiz == null or dia._raiz.get_child_count() == 0:
		return false
	var cabecera := dia._raiz.get_child(0) as Control
	return dia._nav.get_global_rect().has_point(pos) or (cabecera != null and cabecera.get_global_rect().has_point(pos))


func _libre() -> bool:
	## Nada abierto encima (evento, votación, tutorial, hoja), igual que los atajos de teclado.
	return dia.motor != null and not TransicionVista.abiertos(dia._capa, dia._toast)


func _input(ev: InputEvent) -> void:
	var pulsado := false
	var suelto := false
	var pos := Vector2.ZERO
	if (ev is InputEventScreenTouch or ev is InputEventMouseButton) and ev.canceled:  # el sistema se quedó con el gesto (Atrás, cortina)
		_activo = false
		_dedo = -1
		return
	if ev is InputEventScreenTouch:
		if ev.pressed:
			var otro: bool = _dedo >= 0 and _dedo != ev.index
			_dedo = ev.index
			if otro:
				_activo = false
				return
		else:
			var suyo: bool = _dedo == ev.index
			_dedo = -1
			if not suyo:
				_activo = false
				return
		pulsado = ev.pressed
		suelto = not ev.pressed
		pos = ev.position
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		pulsado = ev.pressed
		suelto = not ev.pressed
		pos = ev.position
	else:
		return
	if pulsado:
		_activo = en_zona(pos) and _libre()
		_inicio = pos
	elif suelto and _activo:
		_activo = false
		var p := destino(dia._panel_actual, pos - _inicio)
		if p != "" and _libre():
			dia._abrir_panel(p)
