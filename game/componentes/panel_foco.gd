class_name PanelFoco
extends Control
## Foco de la semana (ronda 17, 22-dic-2026; dueño: «profunidzar en mecanicas»). Hoja breve sobre la pantalla del día, solo en las semanas
## sin decisiones en pantalla: los temas de las encuestas con su aprobación de hoy, cuál preocupa más y qué pasa si lo eliges. Se abre
## desde la pastilla «Foco» del mapa y desde el Despacho. No es una pantalla de evento. Solo presentación: todo lo decide FocoSemana.

var motor: MotorTurno
var al_cambio := Callable()
var _col: VBoxContainer


static func crear(p_motor: MotorTurno, p_al_cambio: Callable) -> PanelFoco:
	var p := PanelFoco.new()
	p.name = "PanelFoco"
	p.motor = p_motor
	p.al_cambio = p_al_cambio
	p.set_meta("atras", p.queue_free)  # botón Atrás de Android
	return p


static func estado_corto(m: MotorTurno) -> String:
	## Una frase: el foco elegido o que la semana no trae decisiones y se puede elegir; y lo que más preocupa hoy.
	var fo := m.mod.foco
	if fo.elegido() != "":
		return Idioma.t("Foco de esta semana: %s.") % TextosPrensa.tema(fo.elegido())
	return Idioma.t("Semana sin decisiones urgentes: elige dónde pones la agenda. Lo que más preocupa hoy: %s.") % TextosPrensa.tema(fo.sugerido()).to_lower()


static func pastilla(d: PantallaDia) -> Button:
	## Pastilla «Foco» sobre el mapa: visible cuando la semana ofrece el foco o ya lo elegiste. Se refresca con cada acción.
	var b := BotonPastilla.crear("bolt", Idioma.t("Foco"))
	b.name = "AccesoFoco"
	b.tooltip_text = Idioma.t("Foco de la semana: el tema de tu agenda")
	var refrescar := func() -> void:
		if not is_instance_valid(b) or d.motor == null:
			return
		var fo := d.motor.mod.foco
		var el := fo.elegido()
		b.visible = fo.ofrecido() or el != ""
		BotonPastilla.aviso(b, 1 if el == "" and b.visible else 0)  # el globo avisa mientras falte elegir
	refrescar.call()
	d.accion_hecha.connect(refrescar)
	b.pressed.connect(func() -> void: d._capa.add_child(crear(d.motor, func(t: String) -> void: PanelGira.tras_gira(d, t))))
	return b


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
	_col = FilasUI.col(8)
	_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sc := ScrollContainer.new()
	sc.name = "Scroll"
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.add_child(_col)
	var tarjeta := FilasUI.tarjeta(sc)
	tarjeta.name = "Tarjeta"
	HojaCentrada.ubicar(tarjeta)
	add_child(tarjeta)
	_armar()
	HojaCentrada.ajustar_alto(tarjeta, _col)


func _armar() -> void:
	for h in _col.get_children():
		_col.remove_child(h)
		h.queue_free()
	var fo := motor.mod.foco
	var c := fo.cfg()
	_col.add_child(Tema.etiqueta(Idioma.t("AGENDA DE LA SEMANA"), 10, Tema.ORO, true))
	_col.add_child(Tema.etiqueta(Idioma.t("Foco de la semana"), 18, Tema.TEXTO, true))
	_col.add_child(FilasUI.separador())
	var el := fo.elegido()
	if el == "" and not fo.ofrecido():
		_col.add_child(Tema.etiqueta(Idioma.t("Esta semana ya tiene decisiones en pantalla: el foco se elige en las semanas sin ellas."), 12, Tema.TEXTO_SUAVE))
	elif el != "":
		_col.add_child(Tema.etiqueta(Idioma.t("Esta semana la agenda del gobierno está en %s. La prensa y las encuestas lo notan las próximas semanas.") % TextosPrensa.tema(el).to_lower(), 13, Tema.bien(), true))
	else:
		_col.add_child(Tema.etiqueta(Idioma.t("No hay decisiones urgentes. Elige en qué tema pones la agenda: la prensa lo mira y su aprobación en las encuestas sube unas semanas. Si eliges lo que más preocupa, ganas aprobación hoy."), 12, Tema.TEXTO_SUAVE))
		for t in fo.temas():
			_col.add_child(_boton(t))
	var desc := fo.descuido()
	if desc > 0:
		_col.add_child(Tema.etiqueta(Idioma.t("Llevas %s sin atender lo que más preocupa: a las %d, tu rival lo aprovecha.") % [Tema.cuantos(desc, "semana", "semanas"), int(c["semanas_descuido"])], 12, Tema.mal()))
	_col.add_child(FilasUI.nota("Temas de las encuestas ficticias; cifras ilustrativas."))
	var b := Tema.boton_secundario(Idioma.t("Cerrar"), Tema.TEXTO, 48.0)
	b.name = "Cerrar"
	b.pressed.connect(queue_free)
	_col.add_child(b)


func _boton(t: Dictionary) -> Button:
	var id := String(t["id"])
	var peor := bool(t["peor"])
	var txt := "%s · %s%s" % [TextosPrensa.tema(id), Tema.pct(float(t["valor"])), ("  " + Idioma.t("(lo que más preocupa)")) if peor else ""]
	var b := Tema.boton(txt, Tema.ORO if peor else Tema.PANEL.lightened(0.12), Tema.TINTA if peor else Tema.TEXTO, 13, 48)
	b.name = "Tema_" + id
	b.draw.connect(func() -> void:  # la aprobación del tema como barra al pie del botón: se comparan sin leer las cifras
		var r := Rect2(18.0, b.size.y - 11.0, b.size.x - 36.0, 3.0)
		b.draw_rect(r, Color(Tema.OCEANO, 0.35))
		b.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(float(t["valor"]) / 100.0, 0.0, 1.0), 3.0)), Tema.OCEANO if peor else Tema.color_aprobacion(float(t["valor"]))))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func() -> void:
		var r := motor.mod.foco.elegir(id)
		Feedback.sonar("decision")
		if al_cambio.is_valid():
			al_cambio.call(Razones.texto(r) if not bool(r.get("ok", false)) else (Idioma.t("Foco en %s: acertaste con lo que más preocupa.") % TextosPrensa.tema(id).to_lower() if bool(r["acierto"]) else Idioma.t("Foco en %s.") % TextosPrensa.tema(id).to_lower()))
		queue_free())
	return b
