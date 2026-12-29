class_name ObrasLista
extends RefCounted
## «Obras del Estado» (ronda 12, dueño 16-dic-2026: «generalmente se ve poco los avances de la infrscatutura»): las obras en curso con
## su barra de avance, su etapa, lo que avanzaron esta semana y cuándo se inauguran al ritmo de hoy, más las ya inauguradas del
## gobierno. Va arriba del Comité de Planificación (la pestaña de la infraestructura) y en el Congreso, donde antes había solo
## botones de texto al fondo. Tocar una obra abre su ficha (PantallaHito). Solo presentación.

const ALTO_FILA := 86.0
const MAX_INAUGURADAS := 4


static func crear(motor: MotorTurno, al_abrir_obra: Callable = Callable(), titulo: bool = true, a: ArmadoPorPartes = null) -> Control:
	## Con `a`, cada obra es una pieza del armado por partes del Congreso (FPS 29-dic-2026).
	var e := motor.estado
	var col := FilasUI.col(8)
	col.name = "ObrasDelEstado"
	if titulo:
		col.add_child(Tema.etiqueta("OBRAS DEL ESTADO", 10, Tema.ORO, true))
	var hechas := e.obras_terminadas.size()
	col.add_child(Tema.etiqueta(Idioma.t("%s en curso · %s en este gobierno") % [Tema.cuantos(e.obras_en_curso.size(), "obra", "obras"),
			Tema.cuantos(hechas, "inaugurada", "inauguradas")], 12, Tema.TEXTO_SUAVE))
	var sem := ObrasVista.linea(motor)
	if sem != "":
		var ls := Tema.etiqueta(sem, 12, Tema.bien())
		ls.name = "ObrasSemana"
		col.add_child(ls)
	if e.obras_en_curso.is_empty():
		col.add_child(FilasUI.vacio(Idioma.t("Sin obras en curso. Las cartas de obras, vivienda y transporte y las propuestas del Comité abren una."), "building"))
	var lista: Array = e.obras_en_curso.duplicate()
	lista.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return ObrasVista.avance(a) > ObrasVista.avance(b))  # la próxima en inaugurarse arriba
	for o in lista:
		ArmadoPorPartes.en(a, col, func() -> Node: return fila(motor, o, al_abrir_obra))
	for p in LineasReales.pendientes(motor):  # Metro real impulsado: abre en su fecha (adelantada si la aceleraste), sin barra de obra
		ArmadoPorPartes.en(a, col, func() -> Node:
			var lp := Tema.etiqueta(Idioma.t("%s · abre el %s") % [Idioma.t(String(p["nombre"])), Hitos.fecha_corta(String(p["apertura"]))], 12, Tema.TEXTO)
			lp.name = "LineaReal_%s" % String(p["linea"])
			return lp)
	if hechas > 0:
		var nombres: Array[String] = []
		for o in e.obras_terminadas.slice(maxi(0, hechas - MAX_INAUGURADAS)):
			nombres.push_front(NombreCompuesto.de_obra(o, e.lineas_jugador))
		ArmadoPorPartes.en(a, col, func() -> Node:
			var li := Tema.etiqueta(Idioma.t("Inauguradas: %s%s") % [", ".join(nombres), Idioma.t(" y %d más") % (hechas - nombres.size()) if hechas > nombres.size() else ""], 11, Tema.TEXTO_SUAVE)
			li.name = "ObrasInauguradas"
			return li)
	return col


static func fila(motor: MotorTurno, o: Dictionary, al_abrir_obra: Callable) -> Button:
	## Una obra: ícono, nombre y porcentaje; barra (con lo avanzado esta semana en verde); etapa, región e inauguración estimada.
	var b := Button.new()
	b.name = "FilaObra_%s" % String(o.get("id", ""))
	b.custom_minimum_size = Vector2(0, ALTO_FILA)
	b.add_theme_stylebox_override("normal", Tema.caja(Tema.PANEL, 12))
	b.add_theme_stylebox_override("hover", Tema.caja(Tema.PANEL.lightened(0.08), 12))
	b.add_theme_stylebox_override("pressed", Tema.caja(Tema.PANEL.lightened(0.04), 12, Tema.ORO, 2))
	b.add_theme_stylebox_override("focus", Tema.caja(Color(0, 0, 0, 0), 12, Tema.ORO, 1))
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 12.0
	v.offset_right = -12.0
	v.offset_top = 8.0
	v.offset_bottom = -8.0
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var f1 := HBoxContainer.new()
	f1.add_theme_constant_override("separation", 8)
	f1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic := Icono.crear(CapasMapa.tipo_obra(o, motor), Tema.ORO, 18.0)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f1.add_child(ic)
	var nom := Tema.etiqueta_corta(NombreCompuesto.de_obra(o, motor.estado.lineas_jugador), 13, Tema.TEXTO, true)
	nom.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nom.custom_minimum_size = Vector2(10, 0)
	nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f1.add_child(nom)
	var av := ObrasVista.avance(o)
	f1.add_child(Tema.etiqueta_corta(Tema.pct_frac(av), 13, Tema.ORO, true))
	v.add_child(f1)
	v.add_child(barra(motor, o))
	var est := ObrasVista.estimacion(motor, o)
	var fase := MotorObras.fase_de(o)
	var reg := NombreRegion.de_id(motor.regiones.catalogo, String(o["region"]), true)
	var faltan := Tema.cuantos(int(est["semanas"]), "semana", "semanas")
	var txt3 := Idioma.t("Fase %d de 5: %s · faltan ~%s") % [fase, Idioma.t(ObrasVista.CORTAS[fase - 1]), faltan] if String(o["region"]) == "" \
			else Idioma.t("Fase %d de 5: %s · %s · faltan ~%s") % [fase, Idioma.t(ObrasVista.CORTAS[fase - 1]), reg, faltan]  # sin región no se nombra un lugar (repaso 29-dic)
	var l3 := Tema.etiqueta_corta(txt3, 11, Tema.TEXTO_SUAVE)
	l3.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l3.custom_minimum_size = Vector2(10, 0)
	v.add_child(l3)
	var p := ObrasVista.previa(o, motor)
	var f4 := HBoxContainer.new()
	f4.add_theme_constant_override("separation", 10)
	f4.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if int(o.get("pausa", 0)) > 0:
		var ld := Tema.etiqueta_corta(detenida(motor, o), 11, Tema.ORO, false, 600)
		ld.name = "Detenida"
		f4.add_child(ld)
	elif not p.is_empty() and int(o["dias_avanzados"]) > int(p["dias"]):
		var l4 := Tema.etiqueta_corta(Idioma.t("+%d días esta semana") % (int(o["dias_avanzados"]) - int(p["dias"])), 11, Tema.bien(), false, 600)
		l4.name = "AvanceSemana"
		f4.add_child(l4)
	elif not p.is_empty():
		f4.add_child(Tema.etiqueta_corta(Idioma.t("Esta semana no avanzó"), 11, Tema.mal(), false, 600))
	if int(o["retrasos"]) > 0:
		f4.add_child(Tema.etiqueta_corta(Tema.cuantos(int(o["retrasos"]), "semana de retraso", "semanas de retraso"), 11, Tema.mal()))
	if f4.get_child_count() > 0:
		v.add_child(f4)
	b.add_child(v)
	b.tooltip_text = ObrasVista.texto_estimado(est)
	if al_abrir_obra.is_valid():
		b.pressed.connect(func() -> void: al_abrir_obra.call(o))
	return b


static func espera_respuesta(motor: MotorTurno, o: Dictionary) -> bool:
	## ¿Esa obra está detenida porque un imprevisto espera tu respuesta?
	return String(motor.mod.imprevistos.abierto().get("ob", "")) == String(o.get("id", "-"))


static func detenida(motor: MotorTurno, o: Dictionary) -> String:
	## Por qué no avanza una obra con `pausa`: espera tu respuesta o cuánto le falta.
	return Idioma.t("Detenida: un imprevisto espera tu respuesta") if espera_respuesta(motor, o) else Idioma.t("Detenida por un imprevisto: %s") % Tema.cuantos(int(o["pausa"]), "semana más", "semanas más")


static func barra(motor: MotorTurno, o: Dictionary) -> Control:
	## Barra de avance: lo construido en oro y lo de esta semana en verde al final (si hay foto de la semana).
	var caja := Control.new()
	caja.custom_minimum_size = Vector2(0, 8)
	caja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var total := maxf(1.0, float(o["dias_totales"]))
	var p := ObrasVista.previa(o, motor)
	var antes := clampf(float(p.get("dias", o["dias_avanzados"])) / total, 0.0, 1.0)
	var ahora := ObrasVista.avance(o)
	caja.draw.connect(func() -> void:
		var w := caja.size.x
		var h := caja.size.y
		caja.draw_style_box(Tema.caja(Color("#274A66"), 4), Rect2(0, 0, w, h))
		if ahora > 0.0:
			caja.draw_style_box(Tema.caja(Tema.bien(), 4), Rect2(0, 0, maxf(h, w * ahora), h))
		if antes > 0.0:
			caja.draw_style_box(Tema.caja(Tema.ORO, 4), Rect2(0, 0, maxf(h, w * antes), h)))
	return caja
