class_name PanelCiudadanos
extends Control
## Cartas a La Moneda (24-dic-2026; docs/DECISIONES.md §VC): lo que los vecinos exigen, los lugares que piden nombre, las cartas que no cuentan
## toda la historia y lo que los medios te preguntan. Tres vistas en la misma hoja: la bandeja (lo que espera, tus compromisos, lo que
## dijiste, los nombres que pusiste y lo que pasó), una carta abierta con sus respuestas y el resultado. Se abre desde la pastilla «Correo» del
## mapa y desde el Despacho. Solo presentación: todo lo decide VozCiudadana; las frases están en TextosCiudadanos.

const COLOR_GRUPO := {"concretas": "EXIGENCIA", "ambiguas": "CARTA", "nombres": "UN LUGAR SIN NOMBRE", "contingencias": "TE PREGUNTAN"}

var motor: MotorTurno
var al_cambio := Callable()
var al_mano := Callable()  # elige en la mano una carta del área prometida
var _col: VBoxContainer
var _carta := {}
var _res := {}
var _hubo := false


static func crear(p_motor: MotorTurno, p_al_cambio: Callable) -> PanelCiudadanos:
	var p := PanelCiudadanos.new()
	p.name = "PanelCiudadanos"
	p.motor = p_motor
	p.al_cambio = p_al_cambio
	p.set_meta("atras", p._atras)  # botón Atrás de Android: de la carta vuelve a la bandeja
	return p


static func visible_en(m: MotorTurno) -> bool:
	## ¿Hay algo que mostrar? (alguna carta abierta o ya respondida)
	return m.mod.ciudadanos.activo() and (not (m.mod.ciudadanos.estado()["ab"] as Array).is_empty() or not (m.mod.ciudadanos.estado()["h"] as Array).is_empty())


static func estado_corto(m: MotorTurno) -> String:
	## Una frase para el Despacho y la asistente.
	var a := m.mod.ciudadanos.abiertas()
	if a.is_empty():
		return Idioma.t("Sin cartas por responder. Tu palabra: %d de 100.") % roundi(m.mod.ciudadanos.palabra())
	return Idioma.t("%s. Tu palabra: %d de 100.") % [Tema.cuantos(a.size(), "carta por responder", "cartas por responder"), roundi(m.mod.ciudadanos.palabra())]


static func linea(m: MotorTurno) -> Dictionary:
	## Línea de la asistente cuando algo vence esta semana, llega una carta o pasó algo con lo que dijiste ({} si no hay novedad).
	var c := m.mod.ciudadanos
	if not c.activo():
		return {}
	var n := c.noticias()
	if not n.is_empty():
		return Elenco.linea("vocera", TextosCiudadanos.resumen(m, n[0]))
	for x in c.abiertas():
		if int(x["sem"]) == m.eventos.semana_abs() or int(x["quedan"]) <= 1:
			return Elenco.linea("vocera", TextosCiudadanos.aviso(x) + Idioma.t(" Toca «Correo» en el mapa."))
	return {}


static func pastilla(d: PantallaDia) -> Button:
	## Pastilla «Correo» sobre el mapa: solo mientras hay algo por responder o una noticia sin leer.
	var b := BotonPastilla.crear("card", Idioma.t("Correo"))
	b.name = "AccesoCiudadanos"
	b.tooltip_text = Idioma.t("Cartas a La Moneda: los vecinos esperan respuesta")
	var refrescar := func() -> void:
		if not is_instance_valid(b) or d.motor == null:
			return
		var n := d.motor.mod.ciudadanos.abiertas().size() + d.motor.mod.ciudadanos.noticias().size()
		b.visible = n > 0
		BotonPastilla.aviso(b, n)
	refrescar.call()
	d.accion_hecha.connect(refrescar)
	b.pressed.connect(func() -> void: abrir(d))
	return b


static func abrir(d: PantallaDia) -> void:
	## Abre las cartas sobre la pantalla del día.
	var p := crear(d.motor, func(t: String) -> void: PanelGira.tras_gira(d, t))
	p.al_mano = func(i: int) -> void: d._on_carta(i)
	d._capa.add_child(p)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var velo := ColorRect.new()
	velo.color = Color(0.02, 0.07, 0.12, 0.86)
	velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(velo)
	_col = FilasUI.col(10)
	_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var tarjeta := FilasUI.tarjeta(_col)
	tarjeta.name = "Tarjeta"
	HojaCentrada.ubicar(tarjeta)
	add_child(tarjeta)
	_armar()


func _armar() -> void:
	for h in _col.get_children():
		_col.remove_child(h)
		h.queue_free()
	if not _res.is_empty():
		_resultado()
	elif not _carta.is_empty():
		_lectura()
	else:
		_bandeja()


func _atras() -> void:
	if _carta.is_empty():
		_cerrar()
	else:
		_carta = {}
		_res = {}
		_armar()


func _cerrar() -> void:
	if al_cambio.is_valid():
		al_cambio.call(Idioma.t("Tu palabra: %d de 100.") % roundi(motor.mod.ciudadanos.palabra()) if _hubo else "")
	queue_free()


# ---------------------------------------------------------------- bandeja
func _cabeza(rotulo: String, titulo: String) -> void:
	_col.add_child(Tema.etiqueta(rotulo, 10, Tema.ORO, true))
	if titulo != "":
		_col.add_child(Tema.etiqueta(titulo, 18, Tema.TEXTO, true))


func _bandeja() -> void:
	var c := motor.mod.ciudadanos
	_cabeza(Idioma.t("CARTAS A LA MONEDA"), Idioma.t("Lo que te escriben"))
	_palabra()
	var v := FilasUI.col(10)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sc := FilasUI.scroll(v)
	sc.name = "Scroll"
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_col.add_child(sc)
	var ab := c.abiertas()
	if ab.is_empty():
		v.add_child(FilasUI.vacio(Idioma.t("No hay cartas por responder. Pronto llegará otra.")))
	for x in ab:
		v.add_child(_sobre(x))
	_compromisos(v)
	_opiniones(v)
	_lista(v, Idioma.t("Lugares con nombre"), (c.estado().get("nom", []) as Array).map(func(x: Dictionary) -> String: return TextosCiudadanos.lugar(motor, x)))
	var h: Array = (c.estado().get("h", []) as Array).duplicate()
	h.reverse()
	_lista(v, Idioma.t("Lo último que pasó"), h.slice(0, 8).map(func(x: Dictionary) -> String: return TextosCiudadanos.resumen(motor, x)))
	c.leer()
	v.add_child(FilasUI.nota("Vecinos, cartas y casos ficticios. Las comunas son reales."))
	var b := Tema.boton(Idioma.t("Cerrar"), Tema.PANEL.lightened(0.12), Tema.TEXTO, 13, 48)
	b.name = "Cerrar"
	b.pressed.connect(_cerrar)
	_col.add_child(b)


func _palabra() -> void:
	var c := motor.mod.ciudadanos
	var n := c.palabra()
	var fila := HBoxContainer.new()
	var l := Tema.etiqueta(Idioma.t("Tu palabra") + ". " + Idioma.t(String(TextosCiudadanos.PALABRA[c.tramo()])), 12, Tema.TEXTO_SUAVE)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(l)
	fila.add_child(Tema.etiqueta_corta("%d" % roundi(n), 18, Tema.ORO, true))
	_col.add_child(fila)
	_col.add_child(FilasUI.chip_barra(n, Tema.bien() if c.tramo() == "alta" else (Tema.mal() if c.tramo() == "baja" else Tema.ORO)))


func _lista(v: VBoxContainer, titulo: String, filas: Array) -> void:
	if filas.is_empty():
		return
	v.add_child(FilasUI.titulo(titulo))
	for t in filas:
		v.add_child(Tema.etiqueta(String(t), 13, Tema.TEXTO))


func _compromisos(v: VBoxContainer) -> void:
	## Lo que prometiste, con lo que falta y, si en la mano hay una carta que sirva, el botón que te lleva a ella.
	var comp := motor.mod.ciudadanos.compromisos()
	if comp.is_empty():
		return
	v.add_child(FilasUI.titulo(Idioma.t("Lo que prometiste")))
	for x in comp:
		var d: Dictionary = x["datos"]
		v.add_child(Tema.etiqueta(Idioma.t("%s, %s: juega una carta de %s, nacional o dirigida a esa región. Quedan %d semanas.") % [d["comuna"], Idioma.t(String(d["firma"])), TextosCiudadanos.categoria(String(d["categoria"])), int(x["quedan"])], 13, Tema.TEXTO))
		var i := motor.estado.mano.map(func(ca: Dictionary) -> String: return String(ca.get("categoria", ""))).find(String(d["categoria"]))
		if i < 0 or not al_mano.is_valid():
			continue
		var b := Tema.boton_secundario(Idioma.t("Ver la carta que sirve"), Tema.CREMA, 44)
		b.name = "Mano_" + String(x["id"])
		b.pressed.connect(func() -> void:
			_cerrar()
			al_mano.call(i))
		v.add_child(b)


func _opiniones(v: VBoxContainer) -> void:
	var ops := motor.mod.ciudadanos.opiniones()
	if ops.is_empty():
		return
	v.add_child(FilasUI.titulo(Idioma.t("Lo que dijiste")))
	for o in ops:
		v.add_child(Tema.etiqueta("%s: %s" % [Idioma.t(String(o["datos"]["titulo"])), Idioma.t(String(o["datos"]["posturas"][o["p"]]["texto"]))], 13, Tema.TEXTO))
		if bool(o["cam"]):
			continue
		var b := Tema.boton_secundario(Idioma.t("Reconocer que cambié (1 movimiento)"), Tema.CREMA, 44)
		b.name = "Cambiar_" + String(o["id"])
		b.disabled = not bool(motor.mod.ciudadanos.revisar("cambiar", String(o["id"]))["ok"])
		b.pressed.connect(_hacer.bind("cambiar", String(o["id"]), ""))
		v.add_child(b)


func _sobre(x: Dictionary) -> Control:
	## Una carta por abrir: el sobre con quién escribe, de dónde y cuánto queda.
	var d: Dictionary = x["datos"]
	var cont := String(x["t"]) == "contingencias"
	var v := FilasUI.col(3)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hacer := func(t: String, tam: int, color: Color, fuerte: bool) -> void:
		var l := Tema.etiqueta(t, tam, color, fuerte)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)
	hacer.call(Idioma.t(String(COLOR_GRUPO[x["t"]])) + " · " + (TextosCiudadanos.medio(d) if cont else String(d["comuna"])), 10, Tema.GRIS_CLARO, true)
	hacer.call(Idioma.t(String(d["titulo" if cont else "firma"])), 15, Tema.TINTA, true)
	hacer.call(TextosCiudadanos.quedan(int(x["quedan"])), 12, Tema.mal_tinta() if int(x["quedan"]) <= 1 else Tema.GRIS_CLARO, false)
	var m := MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_theme_constant_override("margin_left", 16)
	m.add_theme_constant_override("margin_right", 12)
	m.add_theme_constant_override("margin_top", 14)
	m.add_theme_constant_override("margin_bottom", 14)
	var fila := HBoxContainer.new()
	fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fila.add_child(v)
	if not cont:
		fila.add_child(DibujoCarta.estampilla(String(d["comuna"]), Huella.fnv32(String(x["id"]))))
	m.add_child(fila)
	var p := _crema(cont, TextosCiudadanos.color_medio(motor, d))
	p.custom_minimum_size = Vector2(0, 84)
	p.add_child(m)
	var b := Button.new()
	b.name = "Carta_" + String(x["id"])
	b.flat = true
	b.accessibility_name = Idioma.t(String(d["titulo" if cont else "firma"]))
	b.tooltip_text = b.accessibility_name
	for e in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(e, StyleBoxEmpty.new())
	b.add_theme_stylebox_override("focus", Tema.foco())
	b.pressed.connect(func() -> void:
		Feedback.sonar("carta")
		_carta = x
		_armar())
	p.add_child(b)
	return p


static func _crema(placa: bool, medio: Color = DibujoCarta.ROJO) -> PanelContainer:
	## El papel: crema, con el borde del sobre o la placa del medio, en su color.
	var p := PanelContainer.new()
	p.clip_contents = true
	var sb := Tema.caja(Tema.CREMA, 4)
	for lado in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		sb.set_content_margin(lado, 0.0)
	p.add_theme_stylebox_override("panel", sb)
	p.add_child(DibujoCarta.crear("placa" if placa else "sobre", medio))
	return p


# ---------------------------------------------------------------- carta abierta
func _hoja() -> VBoxContainer:
	var v := FilasUI.col(12)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var dentro := MarginContainer.new()  # deja libre el ancho de la barra de desplazamiento
	dentro.add_theme_constant_override("margin_right", 10)
	dentro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dentro.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dentro.add_child(v)
	var sc := ScrollContainer.new()
	sc.name = "Scroll"
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.add_child(dentro)
	var m := MarginContainer.new()
	for lado in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + lado, 18)
	m.add_child(sc)
	var p := _crema(String(_carta["t"]) == "contingencias", TextosCiudadanos.color_medio(motor, _carta["datos"]))
	p.name = "Papel"
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p.add_child(m)
	_col.add_child(p)
	Movimiento.aparecer(p)
	return v


func _texto(v: VBoxContainer, t: String, tam: int = 15, fuerte: bool = false, color: Color = Tema.TINTA) -> Label:
	var l := Tema.etiqueta(t, tam, color, fuerte)
	l.add_theme_constant_override("line_spacing", 5 if tam >= 15 else 2)
	v.add_child(l)
	return l


func _lectura() -> void:
	var d: Dictionary = _carta["datos"]
	var t := String(_carta["t"])
	_cabeza(Idioma.t(String(COLOR_GRUPO[t])), "")
	var v := _hoja()
	var fila := HBoxContainer.new()
	var sup := FilasUI.col(2)
	sup.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(sup)
	if t != "contingencias":
		fila.add_child(DibujoCarta.estampilla(String(d["comuna"]), Huella.fnv32(String(_carta["id"]))))
	v.add_child(fila)
	if t == "contingencias":
		_texto(sup, TextosCiudadanos.medio(d).to_upper(), 11, true, Tema.mal_tinta())
		_texto(sup, Idioma.t(String(d["titulo"])), 20, true)
		_texto(v, Idioma.t(String(d["pregunta"])), 18)
		_antes(v)
	else:
		_texto(sup, "%s, %s" % [d["comuna"], TextosCiudadanos.region(motor, String(d["region"]))], 12, true, Tema.GRIS_CLARO)
		_texto(sup, TextosCiudadanos.quedan(int(_carta["quedan"])), 12, false, Tema.mal_tinta() if int(_carta["quedan"]) <= 1 else Tema.GRIS_CLARO)
		_texto(v, Idioma.t(String(d["texto"])), 18)
		var f := _texto(v, Idioma.t(String(d["firma"])), 13, true)
		f.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if t == "ambiguas" and bool(_carta["av"]):
		_texto(v, Idioma.t("LO QUE LA CARTA NO DICE"), 11, true, Tema.GRIS_CLARO)
		_texto(v, Idioma.t(String(d["fondo"])), 15)
	if t == "nombres":
		_texto(v, Idioma.t(String(TextosCiudadanos.DECIDE[d["decide"]])), 13, false, Tema.GRIS_CLARO)
	for o in TextosCiudadanos.opciones(motor, _carta):
		_opcion(v, o)
	if t == "nombres" and motor.mod.ciudadanos.escribe_nombre():
		_propio(v)
	var b := Tema.boton(Idioma.t("Dejar para después"), Tema.PANEL.lightened(0.12), Tema.TEXTO, 13, 48)
	b.name = "Atras"
	b.pressed.connect(_atras)
	_col.add_child(b)


func _antes(v: VBoxContainer) -> void:
	## Si ya te lo habían preguntado, te lo recuerdan.
	var o: Dictionary = (motor.mod.ciudadanos.estado()["op"] as Dictionary).get(String(_carta["id"]), {})
	if not o.is_empty():
		_texto(v, Idioma.t("La última vez respondiste: %s ¿Lo mantienes?") % Idioma.t(String(_carta["datos"]["posturas"][o["p"]]["texto"])), 13, false, Tema.GRIS_CLARO)


func _opcion(v: VBoxContainer, o: Dictionary) -> void:
	var rev := motor.mod.ciudadanos.revisar(String(o["accion"]), String(_carta["id"]), String(o["b"]))
	if not bool(rev["ok"]):
		o["nota"] = Razones.texto(rev)
	var carta := CartaOpcion.crear(o, v.find_children("CartaOpcion*", "", true, false).size())
	carta.set_meta("accion", "%s:%s" % [o["accion"], o["b"]])
	if bool(rev["ok"]):
		carta.pressed.connect(_hacer.bind(String(o["accion"]), String(_carta["id"]), String(o["b"])))
	else:
		carta.modulate.a = 0.55
	var aire := MarginContainer.new()  # espacio para la sombra de la carta dentro de la hoja
	for lado in ["left", "right"]:
		aire.add_theme_constant_override("margin_" + lado, 7)
	aire.add_child(carta)
	v.add_child(aire)


func _propio(v: VBoxContainer) -> void:
	_texto(v, Idioma.t("O escribe otro nombre"), 13, true)
	var le := Tema.campo(Idioma.t("Hasta 24 letras"), int(motor.mod.ciudadanos.cfg()["reglas"]["nombres"]["largo_max"]))
	le.name = "Nombre"
	v.add_child(le)
	var b := Tema.boton(Idioma.t("Proponer este nombre"), Tema.ORO, Tema.TINTA, 14, 48)
	b.name = "Proponer"
	b.disabled = true
	var ver := func(t: String) -> void: b.disabled = not bool(motor.mod.ciudadanos.revisar("nombrar", String(_carta["id"]), "=" + t)["ok"])
	le.text_changed.connect(ver)
	b.pressed.connect(func() -> void: _hacer("nombrar", String(_carta["id"]), "=" + le.text))
	v.add_child(b)


func _hacer(accion: String, id: String, b: String) -> void:
	var r := motor.mod.ciudadanos.actuar(accion, id, b)
	if not bool(r["ok"]):
		_col.add_child(Tema.etiqueta(Razones.texto(r), 12, Tema.mal()))
		return
	_hubo = true
	Feedback.sonar("decision")
	if accion == "averiguar":  # la carta sigue abierta, ahora con lo que faltaba
		_carta["av"] = true
		_armar()
		return
	if accion == "cambiar":
		_armar()
		return
	_res = r
	_armar()


# ---------------------------------------------------------------- resultado
func _resultado() -> void:
	var d: Dictionary = _carta["datos"]
	_cabeza(Idioma.t("RESPONDIDA"), Idioma.t(String(d["titulo" if d.has("titulo") else "firma"])))
	var v := _hoja()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var cierre := TimbreCarta.timbre(String(_res["r"]))
	if String(_carta["t"]) == "nombres" and String(_res["r"]) != "rechazado":
		cierre = TimbreCarta.cartel(TextosCiudadanos.nombre_puesto(motor, String(_carta["id"]), int(_res["k"]), String(_res["nombre"])))
	if cierre != null:
		v.add_child(cierre)
	for t in TextosCiudadanos.resultado(motor, _carta, _res):
		_texto(v, String(t), 18)
	var dp := roundi(float(_res["pal"]))
	if dp != 0:
		_texto(v, (Idioma.t("Tu palabra sube a %d.") if dp > 0 else Idioma.t("Tu palabra baja a %d.")) % roundi(motor.mod.ciudadanos.palabra()), 14, true, Tema.bien_tinta() if dp > 0 else Tema.mal_tinta())
	var b := Tema.boton(Idioma.t("Seguir") if not motor.mod.ciudadanos.abiertas().is_empty() else Idioma.t("Listo"), Tema.ORO, Tema.TINTA, 14, 48)
	b.name = "Seguir"
	b.pressed.connect(func() -> void:
		if motor.mod.ciudadanos.abiertas().is_empty():
			_cerrar()
		else:
			_atras())
	_col.add_child(b)
	b.grab_focus()
