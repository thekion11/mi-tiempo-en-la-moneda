class_name CerrarFuera
extends RefCounted
## Mejora #30 (dueño, 9-dic-2026): tocar fuera de la tarjeta de un overlay lo cierra. Si cerrar perdería una decisión a
## medio tomar (`pierde` devuelve true), el primer toque fuera solo avisa y pide confirmar; un segundo toque fuera
## dentro de unos segundos cierra. El botón Atrás y los botones propios del overlay siguen igual.

const VENTANA_MS := 3000  # tiempo para confirmar con el segundo toque


## Conecta el velo (fondo que rodea la tarjeta) para cerrar al tocarlo. `aviso` es el texto de la confirmación.
static func conectar(velo: Control, cerrar: Callable, pierde: Callable = Callable(), aviso: String = Idioma.t("Toca fuera otra vez para cerrar sin decidir.")) -> void:
	velo.mouse_filter = Control.MOUSE_FILTER_STOP
	velo.set_meta("cerrar_fuera", true)
	velo.gui_input.connect(func(ev: InputEvent) -> void:
		var toque: bool = (ev is InputEventMouseButton and not ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and not ev.pressed)
		if not toque:
			return
		velo.accept_event()
		tocar(velo, cerrar, pierde, aviso))


## Un toque fuera: cierra, o pide confirmar si se perdería una decisión. Devuelve true si cerró.
static func tocar(velo: Control, cerrar: Callable, pierde: Callable = Callable(), aviso: String = "") -> bool:
	var ahora := Time.get_ticks_msec()
	var confirmado := ahora - int(velo.get_meta("fuera_ms", -100000)) < VENTANA_MS
	if pierde.is_valid() and bool(pierde.call()) and not confirmado:
		velo.set_meta("fuera_ms", ahora)
		_avisar(velo, aviso)
		return false
	velo.remove_meta("fuera_ms")
	cerrar.call()
	return true


static func _avisar(velo: Control, aviso: String) -> void:
	var l := velo.get_node_or_null("AvisoFuera") as Label
	if l == null:
		l = Tema.etiqueta(aviso, 13, Tema.TINTA, true)
		l.name = "AvisoFuera"
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_stylebox_override("normal", Tema.caja(Tema.ORO, 12))
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.set_anchors_preset(Control.PRESET_CENTER_TOP)
		l.offset_left = -170.0
		l.offset_right = 170.0
		l.offset_top = Tema.margen_superior(16.0)
		l.grow_horizontal = Control.GROW_DIRECTION_BOTH
		velo.add_child(l)
	l.text = aviso
	l.visible = true
	var t := l.create_tween()
	t.tween_interval(float(VENTANA_MS) / 1000.0)
	t.tween_callback(func() -> void: l.visible = false)
