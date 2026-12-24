class_name MenuExtras
extends Control
## Submenú «Extras» del menú principal (R1-pantallas, 22-dic-2026; evaluación de interfaz, menú): saca de la portada lo que no es
## jugar: la partida de muestra del año 3, la cartera de proyectos y el informe de prueba. El informe solo se ofrece en una versión
## de depuración (OS.is_debug_build) y nunca en el modo captura del video. Capa sobre el menú; Atrás o «Volver» la cierra.

var acciones: Array = []  # [[texto ya traducido, color, Callable, nombre del botón]]


## Lo que va en Extras: [texto, color, acción, nombre]. `muestra`: hay partida de muestra; `depuracion`: se ofrece el informe de prueba.
static func opciones(menu: Control, datos: Dictionary, muestra: bool, depuracion: bool) -> Array:
	var r: Array = []
	if muestra:
		r.append([TranslationServer.translate("Muestra: año 3"), Tema.CREMA, func() -> void: menu.emit_signal("muestra"), "PartidaMuestra"])
	r.append([TranslationServer.translate("Cartera de proyectos"), Tema.CREMA, func() -> void: menu.add_child(PantallaCartera.crear(datos)), "Cartera"])
	if depuracion:
		r.append([TranslationServer.translate("Informe de prueba"), Tema.TEXTO_SUAVE, func() -> void: menu.add_child(PantallaInforme.crear()), "InformePrueba"])
	return r


static func crear(p_acciones: Array) -> MenuExtras:
	var m := MenuExtras.new()
	m.name = "MenuExtras"
	m.acciones = p_acciones
	m.set_meta("atras", m.queue_free)  # botón Atrás de Android
	return m


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var velo := ColorRect.new()
	velo.color = Color(0.02, 0.07, 0.12, 0.86)
	velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	velo.gui_input.connect(func(ev: InputEvent) -> void:  # tocar fuera del recuadro también cierra
		if ev is InputEventMouseButton and not ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			queue_free())
	add_child(velo)
	var caja := PanelContainer.new()
	caja.add_theme_stylebox_override("panel", Tema.caja(Tema.PANEL, 18, Tema.ORO, 2))
	caja.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	caja.grow_horizontal = Control.GROW_DIRECTION_BOTH
	caja.grow_vertical = Control.GROW_DIRECTION_BOTH
	caja.custom_minimum_size = Vector2(minf(330.0, get_viewport_rect().size.x - 32.0), 0)
	add_child(caja)
	var m := MarginContainer.new()
	for lado in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + lado, 16)
	caja.add_child(m)
	var col := FilasUI.col(10)
	m.add_child(col)
	col.add_child(Tema.etiqueta("EXTRAS", 10, Tema.ORO, true))
	col.add_child(Tema.etiqueta("Lo que no es jugar una partida.", 12, Tema.TEXTO_SUAVE))
	for a in acciones:
		var b := Tema.boton_secundario(String(a[0]), a[1])
		b.name = String(a[3])
		EstiloBoton.con_icono(b, String({"PartidaMuestra": "play", "Cartera": "card"}.get(String(b.name), "bars")), a[1])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var accion: Callable = a[2]
		b.pressed.connect(func() -> void:
			queue_free()
			accion.call())
		col.add_child(b)
	var volver := Tema.boton("Volver", Tema.OCEANO.lightened(0.14), Tema.TEXTO, 14, 48)
	volver.name = "VolverExtras"
	volver.pressed.connect(queue_free)
	col.add_child(volver)
	TransicionVista.entrar(velo, Vector2.ZERO)  # el velo se funde y el recuadro llega con él (antes aparecía de golpe)
	Movimiento.aparecer(caja)
