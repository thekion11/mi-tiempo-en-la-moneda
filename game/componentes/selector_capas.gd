class_name SelectorCapas
extends Control
## «¿Qué quieres ver en el mapa?»: una carta por capa, cada una con Chile ya pintado y su cifra, así que las cuatro se comparan de un vistazo
## antes de elegir. Tocar una la pone en el mapa y cierra. Solo presentación (CapasPintura).

const QUE_ES := {
	"aprobacion": "Cuánto te apoya cada región.",
	"obras": "Dónde construyes y dónde falta.",
	"alcaldes": "Con qué alcaldías cuentas.",
	"gobernadores": "Cómo se llevan contigo: acelera o frena sus obras.",
}

var motor: MotorTurno
var mapa: MapaChile
var al_elegir := Callable()


static func abrir(d: PantallaDia) -> void:
	## Sobre la pantalla del día; con teclado, un segundo Enter no abre otra encima.
	if d._capa.get_node_or_null("SelectorCapas") == null:
		d._capa.add_child(crear(d.motor, d._mapa, d._actualizar_region))


static func crear(p_motor: MotorTurno, p_mapa: MapaChile, p_al_elegir: Callable) -> SelectorCapas:
	var s := SelectorCapas.new()
	s.name = "SelectorCapas"
	s.motor = p_motor
	s.mapa = p_mapa
	s.al_elegir = p_al_elegir
	s.set_meta("atras", s.queue_free)
	return s


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var velo := ColorRect.new()
	velo.color = Color(0.02, 0.07, 0.12, 0.86)
	velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	velo.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			queue_free())
	add_child(velo)
	var col := FilasUI.col(10)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var t := FilasUI.col(0)
	t.add_child(Tema.etiqueta("EL MAPA", 10, Tema.ORO, true))
	t.add_child(Tema.etiqueta("¿Qué quieres ver?", 19, Tema.TEXTO, true))
	col.add_child(t)
	var capas := CapasPintura.disponibles(motor)
	var rejilla := GridContainer.new()
	rejilla.columns = capas.size() if Disposicion.lienzo().x >= 700.0 else 2
	rejilla.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rejilla.add_theme_constant_override("h_separation", 10)
	rejilla.add_theme_constant_override("v_separation", 10)
	col.add_child(rejilla)
	for c in capas:
		rejilla.add_child(_carta(c))
	var volver := Tema.boton("Volver al mapa", Color("#0E2B45"), Tema.TEXTO, 14, 48)
	volver.name = "Volver"
	volver.pressed.connect(queue_free)
	col.add_child(volver)
	var tarjeta := FilasUI.tarjeta(FilasUI.scroll(col))
	tarjeta.name = "Tarjeta"
	HojaCentrada.ubicar(tarjeta)
	add_child(tarjeta)
	HojaCentrada.ajustar_alto(tarjeta, col)
	var antes := get_viewport().gui_get_focus_owner()  # el teclado entra a la carta puesta y al cerrar vuelve a donde estaba
	(rejilla.find_child("Capa_" + CapasPintura.actual(motor), true, false) as Button).grab_focus(true)
	tree_exiting.connect(func() -> void:
		if is_instance_valid(antes) and antes.is_inside_tree():
			antes.grab_focus.call_deferred(true))


func _carta(cual: String) -> Button:
	var puesta := cual == CapasPintura.actual(motor)
	var b := Button.new()
	b.name = "Capa_" + cual
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.toggle_mode = true
	b.button_pressed = puesta
	var caja := Tema.caja(Color("#0E2B45"), 14, Tema.ORO if puesta else Color("#2B5D86"), 3 if puesta else 1)
	for e in ["normal", "hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(e, caja)
	b.add_theme_stylebox_override("focus", Tema.foco())
	var v := FilasUI.col(2)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var chile := Control.new()
	chile.custom_minimum_size = Vector2(0.0, 108.0 if Tema.pantalla_baja() else 150.0)
	chile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var colores: Dictionary = CapasPintura.datos(motor, cual).get("colores", {})
	chile.draw.connect(func() -> void: _mini(chile, colores))
	v.add_child(chile)
	var titulo := Tema.etiqueta(String(CapasPintura.TITULOS[cual]), 14, Tema.ORO if puesta else Tema.TEXTO, true)
	v.add_child(titulo)
	v.add_child(Tema.etiqueta(CapasPintura.resumen(motor, cual), 12, Tema.TEXTO, false, 600))
	v.add_child(Tema.etiqueta(String(QUE_ES[cual]), 11, Tema.TEXTO_SUAVE))
	for h in v.get_children():
		(h as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var alto := func() -> void: b.custom_minimum_size.y = v.get_combined_minimum_size().y + 20.0  # el texto puede ocupar dos líneas
	v.minimum_size_changed.connect(alto, CONNECT_DEFERRED)  # fuera del reparto en curso: dentro, la hoja se queda con el alto de antes
	alto.call()
	b.accessibility_name = "%s: %s" % [Idioma.t(String(CapasPintura.TITULOS[cual])), CapasPintura.resumen(motor, cual)]
	b.pressed.connect(func() -> void:
		CapasPintura.capa = cual
		if al_elegir.is_valid():
			al_elegir.call()
		queue_free())
	return b


func color_mini(colores: Dictionary, id: String) -> Color:
	if mapa.atenuadas.has(id):  # fuera del territorio de la época
		return Color("#16405F")
	return colores.get(id, Tema.color_aprobacion(float(mapa.valores.get(id, 50.0))))


func _mini(ci: Control, colores: Dictionary) -> void:
	## Chile chico con los mismos polígonos del mapa: el dibujo de la carta es la capa de verdad, no un ícono.
	var h := ci.size.y - 4.0
	var ancho := mapa._ancho_rel * h * mapa.estirar_x
	var en := Transform2D(0.0, Vector2(h * mapa.estirar_x, h), 0.0, Vector2((ci.size.x - ancho) * 0.5, 2.0))
	for paso in 2:  # primero la sombra de todas, para que ninguna caiga sobre su vecina
		for id: String in mapa._mallas:
			var color := color_mini(colores, id)
			ci.draw_set_transform_matrix(en.translated(Vector2(2.0, 2.5)) if paso == 0 else en)
			ci.draw_mesh(mapa._mallas[id], null, Transform2D.IDENTITY, Color(0, 0, 0, 0.35) if paso == 0 else color)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)
