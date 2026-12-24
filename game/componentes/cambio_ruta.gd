class_name CambioRuta
extends Control
## Hoja «Cambiar de camino» de la hoja de ruta (§HR): una vez por gobierno, con su costo en capital y cohesión y unas semanas sin
## avanzar; los pasos del camino que dejas dejan de dar sus reglas. Pide confirmación: el primer toque arma el botón, el segundo cambia.

var motor: MotorTurno
var avisar: Callable
var al_cambio: Callable
var _armado := ""


static func abrir(desde: Node, p_motor: MotorTurno, p_avisar: Callable, p_al_cambio: Callable) -> CambioRuta:
	var c := CambioRuta.new()
	c.name = "CambioRuta"
	c.motor = p_motor
	c.avisar = p_avisar
	c.al_cambio = p_al_cambio
	var capa := PrimeraVez.capa_de(desde)
	(capa if capa != null else desde.get_tree().root).add_child(c)
	return c


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var velo := ColorRect.new()
	velo.color = Color(0.02, 0.07, 0.12, 0.78)
	velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	velo.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed:
			queue_free())
	add_child(velo)
	var col := FilasUI.col(8)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.add_child(col)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tarjeta := FilasUI.tarjeta(sc)
	tarjeta.name = "Tarjeta"
	HojaCentrada.ubicar(tarjeta)
	add_child(tarjeta)
	var hr := motor.mod.ruta
	var cc: Dictionary = motor.catalogo_leyes["hoja_de_ruta"]["cambio_de_camino"]
	col.add_child(Tema.etiqueta("Cambiar de camino", 16, Tema.TEXTO, true))
	col.add_child(Tema.etiqueta(Idioma.t("Se puede una vez por gobierno. Cuesta %s de capital y %s de cohesión, y son %s sin avanzar. Los pasos de «%s» dejan de dar sus reglas.") % [Tema.num(absf(float(cc["capital"]))), Tema.num(absf(float(cc["cohesion"]))), Tema.cuantos(int(cc["semanas_espera"]), "semana", "semanas"), TextosRuta.nombre_camino(motor, hr.camino())], 12, Tema.TEXTO_SUAVE))
	for c in hr.caminos("camino"):
		if c == hr.camino():
			continue
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 10)
		fila.add_child(EmblemaRuta.crear(c, 36.0))
		var b := Tema.boton(Idioma.t("Cambiar a %s") % TextosRuta.nombre_camino(motor, c), Tema.PANEL, Tema.TEXTO, 13, 48)
		b.name = "A_" + c
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.pressed.connect(func() -> void: _tocar(b, c))
		fila.add_child(b)
		col.add_child(fila)
	var cerrar := Tema.boton_secundario("Cerrar")
	cerrar.name = "Cerrar"
	cerrar.pressed.connect(queue_free)
	col.add_child(cerrar)
	Movimiento.aparecer(tarjeta)


func _tocar(b: Button, c: String) -> void:
	if _armado != c:  # primer toque: pide confirmar
		_armado = c
		b.text = Idioma.t("Toca otra vez para cambiar a %s") % TextosRuta.nombre_camino(motor, c)
		Tema.colorear(b, Tema.ORO, Tema.TINTA, 18)
		return
	var r := motor.mod.ruta.cambiar(c)
	if not bool(r.get("ok", false)):
		avisar.call(Razones.texto(r))
		return
	Feedback.sonar("decision")
	avisar.call(Idioma.t("Ahora tu camino es «%s».") % TextosRuta.nombre_camino(motor, c))
	al_cambio.call()
	queue_free()
