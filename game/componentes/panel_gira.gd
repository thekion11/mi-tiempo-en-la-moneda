class_name PanelGira
extends Control
## Giras regionales (dueño, 16-dic-2026, «Súmalas todas»: «visitar regiones sube el apoyo local pero cuesta semanas de gestión en
## Santiago»). Hoja sobre la pantalla del día: eliges hasta 3 regiones y de 1 a 3 semanas, ves lo que ganas en las regiones y lo que
## cuesta la ausencia en Santiago, y partes; de gira, dice dónde estás y cuánto falta, y deja volver antes. Se abre desde la ficha de una
## región y desde el Despacho. Solo presentación: todo lo decide GirasRegionales.

var motor: MotorTurno
var elegidas: Array[String] = []
var semanas := 1
var al_cambio := Callable()
var _col: VBoxContainer
var _pie: VBoxContainer


static func crear(p_motor: MotorTurno, region: String, p_al_cambio: Callable) -> PanelGira:
	var p := PanelGira.new()
	p.name = "PanelGira"
	p.motor = p_motor
	p.al_cambio = p_al_cambio
	var excl: Array = p_motor.mod.giras.cfg().get("excluidas", [])
	if region != "" and not excl.has(region):
		p.elegidas.append(region)
	p.set_meta("atras", p.queue_free)  # botón Atrás de Android
	return p


static func nombre_region(m: MotorTurno, id: String) -> String:
	for r in m.regiones.catalogo:
		if String(r["id"]) == id:
			return Idioma.t(NombreRegion.corto(String(r["nombre"])))
	return id


static func lista_regiones(m: MotorTurno, ids: Array) -> String:
	## «Maule, Biobío y Aysén».
	var n: Array[String] = []
	for id in ids:
		n.append(nombre_region(m, String(id)))
	if n.size() <= 1:
		return "".join(n)
	return Idioma.t("%s y %s") % [", ".join(n.slice(0, n.size() - 1)), n[-1]]


static func estado_corto(m: MotorTurno) -> String:
	## Una frase sobre la gira: dónde estás y cuánto falta, o cuándo puedes partir.
	var g := m.mod.giras
	var a := g.activa()
	if not a.is_empty():
		var faltan := int(a["semanas"]) - int(a["hechas"]) + 1
		return Idioma.t("De gira por %s: semana %d de %d. Vuelves en %s.") % [lista_regiones(m, a["regs"]), int(a["hechas"]), int(a["semanas"]), Tema.cuantos(faltan, "semana", "semanas")]
	var w := g.semanas_para_poder()
	if w > 0:
		return Idioma.t("Acabas de volver: podrás partir de nuevo en %s.") % Tema.cuantos(w, "semana", "semanas")
	return Idioma.t("Puedes salir de gira: elige hasta %d regiones y de 1 a %d semanas.") % [int(g.cfg()["max_regiones"]), int(g.cfg()["max_semanas"])]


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
	_pie = FilasUI.col(6)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.add_child(_col)
	var marco := FilasUI.col(8)
	marco.add_child(sc)
	marco.add_child(_pie)
	var tarjeta := FilasUI.tarjeta(marco)
	tarjeta.name = "Tarjeta"
	tarjeta.anchor_top = 0.0
	tarjeta.anchor_bottom = 1.0
	if Disposicion.activa():  # escritorio: una hoja centrada de ancho de lectura
		tarjeta.anchor_left = 0.5
		tarjeta.anchor_right = 0.5
		tarjeta.offset_left = -300.0
		tarjeta.offset_right = 300.0
		tarjeta.offset_top = 40.0
		tarjeta.offset_bottom = -40.0
	else:
		tarjeta.anchor_left = 0.0
		tarjeta.anchor_right = 1.0
		tarjeta.offset_left = 12.0
		tarjeta.offset_right = -12.0
		tarjeta.offset_top = 70.0
		tarjeta.offset_bottom = -70.0
	add_child(tarjeta)
	_armar()


func _armar() -> void:
	for h in _col.get_children() + _pie.get_children():
		h.get_parent().remove_child(h)
		h.queue_free()
	var g := motor.mod.giras
	var a := g.activa()
	_col.add_child(Tema.etiqueta(Idioma.t("GIRA REGIONAL"), 10, Tema.ORO, true))
	if not a.is_empty():
		_en_gira(a)
		return
	_col.add_child(Tema.etiqueta(Idioma.t("Planear una gira"), 18, Tema.TEXTO, true))
	_col.add_child(Tema.etiqueta(Idioma.t("Visitar regiones sube el apoyo local, pero cada semana fuera de Santiago se nota en La Moneda."), 12, Tema.TEXTO_SUAVE))
	var max_r := int(g.cfg()["max_regiones"])
	_col.add_child(Tema.etiqueta(Idioma.t("Regiones (hasta %d): %d elegidas") % [max_r, elegidas.size()], 13, Tema.TEXTO, true))
	var grilla := GridContainer.new()
	grilla.columns = 4 if Disposicion.activa() else 3
	grilla.add_theme_constant_override("h_separation", 6)
	grilla.add_theme_constant_override("v_separation", 6)
	var excl: Array = g.cfg()["excluidas"]
	for r in motor.regiones.catalogo:
		var rid := String(r["id"])
		if excl.has(rid):
			continue
		var si := elegidas.has(rid)
		var b := Tema.boton(nombre_region(motor, rid), Tema.ORO if si else FilasUI.HONDO, Tema.TINTA if si else Tema.TEXTO, 12, 44)
		b.name = "Region_" + rid
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		b.custom_minimum_size.x = 0.0
		b.pressed.connect(func() -> void:
			if elegidas.has(rid):
				elegidas.erase(rid)
			elif elegidas.size() < max_r:
				elegidas.append(rid)
			_armar())
		grilla.add_child(b)
	_col.add_child(grilla)
	_col.add_child(Tema.etiqueta(Idioma.t("Semanas fuera de Santiago"), 13, Tema.TEXTO, true))
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 6)
	for k in range(1, int(g.cfg()["max_semanas"]) + 1):
		var n := k
		var b := Tema.boton(Tema.cuantos(n, "semana", "semanas"), Tema.ORO if n == semanas else FilasUI.HONDO, Tema.TINTA if n == semanas else Tema.TEXTO, 12, 44)
		b.name = "Semanas_%d" % n
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			semanas = n
			_armar())
		fila.add_child(b)
	_col.add_child(fila)
	if not elegidas.is_empty():
		_balance()
	var v := g.verificar(elegidas, semanas)
	var partir := Tema.boton(Idioma.t("Partir de gira"), Tema.ORO, Tema.TINTA, 15, 52)
	partir.name = "Partir"
	partir.disabled = not bool(v["ok"])
	partir.pressed.connect(func() -> void:
		var r := g.iniciar(elegidas, semanas)
		Feedback.sonar("decision")
		_avisar(Idioma.t("Partiste de gira por %s.") % lista_regiones(motor, elegidas) if bool(r["ok"]) else Razones.texto(r))
		queue_free())
	if not bool(v["ok"]) and not elegidas.is_empty():
		_pie.add_child(Tema.etiqueta(Razones.texto(v), 11, Tema.TEXTO_SUAVE))
	_pie.add_child(partir)
	_pie.add_child(_cerrar())


func _balance() -> void:
	## Lo que ganas en las regiones y lo que cuesta la ausencia, con las cifras de leyes.json.
	var pv := motor.mod.giras.vista_previa(elegidas, semanas)
	var gana := FilasUI.col(2)
	gana.add_child(Tema.etiqueta(Idioma.t("Lo que ganas en %s") % lista_regiones(motor, elegidas), 12, Tema.bien(), false, 600))
	gana.add_child(Tema.etiqueta(Idioma.t("Aprobación %s en cada región (rinde menos si recorres varias)") % Tema.dec_signo(float(pv["aprob_region"])), 12, Tema.TEXTO))
	gana.add_child(Tema.etiqueta(Idioma.t("Relación %s con su gobernador y algo menos con sus alcaldes") % Tema.dec_signo(float(pv["relacion"]), 0), 12, Tema.TEXTO))
	_col.add_child(FilasUI.tarjeta(gana, FilasUI.HONDO, Tema.bien()))
	var cuesta := FilasUI.col(2)
	cuesta.add_child(Tema.etiqueta(Idioma.t("Lo que cuesta en Santiago"), 12, Tema.mal(), false, 600))
	cuesta.add_child(Tema.etiqueta(Idioma.t("%s menos (uno por semana)") % Tema.cuantos(int(pv["internos"]), "movimiento interno", "movimientos internos"), 12, Tema.TEXTO))
	cuesta.add_child(Tema.etiqueta(Idioma.t("Las cartas que van al Congreso cuestan %s más mientras estés fuera") % Tema.cuantos(int(pv["recargo"]), "movimiento", "movimientos"), 12, Tema.TEXTO))
	cuesta.add_child(Tema.etiqueta(Idioma.t("Pendientes acumulados: al volver, capital %s y cohesión %s") % [Tema.dec_signo(float(pv["capital"])), Tema.dec_signo(float(pv["cohesion"]))], 12, Tema.TEXTO))
	if motor.mod.nemesis.activo():
		cuesta.add_child(Tema.etiqueta(Idioma.t("%s aprovecha tu ausencia para ganar terreno") % String(motor.mod.nemesis.ficha()["nombre"]), 12, Tema.TEXTO))
	_col.add_child(FilasUI.tarjeta(cuesta, FilasUI.HONDO, Tema.mal()))
	_col.add_child(FilasUI.nota("Cifras ilustrativas."))


func _en_gira(a: Dictionary) -> void:
	_col.add_child(Tema.etiqueta(Idioma.t("Estás de gira"), 18, Tema.TEXTO, true))
	_col.add_child(Tema.etiqueta(estado_corto(motor), 13, Tema.ORO))
	_col.add_child(Tema.etiqueta(Idioma.t("Pendientes acumulados en Santiago: %s. Al volver se pagan en capital y cohesión.") % Tema.dec(float(a["pend"])), 12, Tema.TEXTO))
	_col.add_child(Tema.etiqueta(Idioma.t("Mientras estés fuera tienes un movimiento interno menos por semana y las cartas que van al Congreso cuestan más."), 12, Tema.TEXTO_SUAVE))
	var volver := Tema.boton(Idioma.t("Volver a Santiago"), Tema.ORO, Tema.TINTA, 15, 52)
	volver.name = "Volver"
	volver.pressed.connect(func() -> void:
		var r := motor.mod.giras.volver()
		Feedback.sonar("decision")
		_avisar(Idioma.t("Volviste a Santiago: capital %s y cohesión %s por los pendientes.") % [Tema.dec_signo(float(r["capital"])), Tema.dec_signo(float(r["cohesion"]))] if bool(r["ok"]) else Razones.texto(r))
		queue_free())
	_pie.add_child(volver)
	_pie.add_child(_cerrar())


func _cerrar() -> Button:
	var b := Tema.boton(Idioma.t("Cerrar"), Tema.PANEL, Tema.TEXTO, 13, 48)
	b.name = "Cerrar"
	b.pressed.connect(queue_free)
	return b


func _avisar(t: String) -> void:
	if al_cambio.is_valid():
		al_cambio.call(t)


static func tras_gira(d: PantallaDia, t: String) -> void:
	## Después de partir o volver: el aviso y la pantalla del día al día (movimientos, costos de las cartas y la píldora de la gira).
	d._avisar(t)
	d.accion_hecha.emit()
	d._refrescar()
