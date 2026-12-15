class_name ConsolaTrucos
extends Control
## Consola de trucos escondida (P07-01; dueño, 7-dic-2026: «la consola de comando debe estar escondida, y debe poder abrirse de forma
## secreta»). No está en ningún menú: se abre con N toques seguidos sobre la cabecera «Semana N» (data/leyes.json › trucos). Cada «+» o «−»
## llama a motor.mod.trucos, que marca la partida «con trucos» para siempre.

var motor: MotorTurno
var _lista: VBoxContainer
var _aviso: Label


static func vigilar(cabecera: Label) -> void:
	## Deja la cabecera escuchando el gesto secreto. No cambia su aspecto.
	if not OS.is_debug_build() or ModoCaptura.activo:  # el modo captura del video (Fondo Audiovisual, punto 3) tampoco la ofrece
		return  # la consola es solo de pruebas: en el APK y el .exe de lanzamiento no existe (P07-01, «oculta en release»)
	cabecera.mouse_filter = Control.MOUSE_FILTER_STOP
	cabecera.set_meta("trucos_toques", [])
	cabecera.gui_input.connect(func(ev: InputEvent) -> void: _toque(cabecera, ev))


static func _toque(cabecera: Label, ev: InputEvent) -> void:
	var suelta: bool = (ev is InputEventMouseButton and not ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and not ev.pressed)
	if not suelta:
		return
	var host := cabecera.get_parent()
	while host != null and not ("motor" in host and host.get("motor") is MotorTurno):
		host = host.get_parent()
	if host == null:
		return
	var cfg: Dictionary = (host.get("motor") as MotorTurno).catalogo_leyes.get("trucos", {})
	if cfg.is_empty():
		return
	var ahora := Time.get_ticks_msec() / 1000.0
	var toques: Array = cabecera.get_meta("trucos_toques")
	toques.append(ahora)
	while not toques.is_empty() and ahora - float(toques[0]) > float(cfg["ventana_s"]):
		toques.pop_front()
	if toques.size() >= int(cfg["toques_para_abrir"]):
		toques.clear()
		abrir(host)


static func abrir(host: Node) -> ConsolaTrucos:
	var c := ConsolaTrucos.new()
	c.motor = host.get("motor")
	c.name = "ConsolaTrucos"
	host.add_child(c)
	return c


func _ready() -> void:
	set_meta("atras", _cerrar)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = 100  # por encima de las capas de la pantalla del día, que dibujaban encima del fondo
	var fondo := ColorRect.new()
	fondo.color = Color(0.03, 0.09, 0.15, 1.0)  # opaco: con 0,97 se leía la pantalla de abajo entre las filas
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fondo)
	var mc := MarginContainer.new()
	mc.set_anchors_preset(Control.PRESET_FULL_RECT)
	for lado in ["left", "right"]:
		mc.add_theme_constant_override("margin_" + lado, 16)
	mc.add_theme_constant_override("margin_top", roundi(maxf(48.0, Tema.margen_superior() + 8.0)))
	mc.add_theme_constant_override("margin_bottom", 24)
	add_child(mc)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	mc.add_child(col)
	col.add_child(Tema.etiqueta("Consola de trucos", 22, Tema.TEXTO, true))
	_aviso = Tema.etiqueta("", 12, Tema.ORO)
	_aviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_aviso)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(sc)
	_lista = VBoxContainer.new()
	_lista.add_theme_constant_override("separation", 6)
	_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_lista)
	var cerrar := Tema.boton("Cerrar", Tema.PANEL)
	cerrar.pressed.connect(_cerrar)
	col.add_child(cerrar)
	_pintar()


func _pintar() -> void:
	var tr := motor.mod.trucos
	_aviso.text = (tr("Partida con trucos (%d cambios): no cuenta para logros.") % tr.usos()) if tr.con_trucos() else tr("Solo para pruebas. Al primer cambio la partida queda marcada «con trucos».")
	for h in _lista.get_children():
		h.queue_free()
	for s in tr.estadisticas():
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 6)
		var nom := Tema.etiqueta("%s: %s" % [String(s["nombre"]), _num(float(s["valor"]))], 12, Tema.CREMA)
		nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nom.size_flags_vertical = Control.SIZE_FILL  # con clip_text el alto mínimo es 1 px y la fila lo dejaba invisible
		nom.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		nom.clip_text = true
		nom.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		fila.add_child(nom)
		for signo in [-1.0, 1.0]:
			var b := Tema.boton("−" if signo < 0.0 else "+", Tema.PANEL, Tema.TEXTO, 18, 44.0)
			b.custom_minimum_size.x = 48.0
			var clave := String(s["clave"])
			b.pressed.connect(func() -> void: _cambiar(clave, signo))
			fila.add_child(b)
		_lista.add_child(fila)


func _num(v: float) -> String:
	return str(snappedf(v, 0.01)).replace(".", ",")


func _cambiar(clave: String, signo: float) -> void:
	motor.mod.trucos.aplicar(clave, signo * motor.mod.trucos.paso(clave))
	_pintar()
	var host := get_parent()
	if host != null and host.has_method("_refrescar"):
		host.call("_refrescar")


func _cerrar() -> void:
	var host := get_parent()
	queue_free()
	if host != null and host.has_method("_refrescar"):
		host.call("_refrescar")
