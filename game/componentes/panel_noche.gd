class_name PanelNoche
extends Control
## La Moneda de noche (ronda 18, 23-dic-2026; idea 4 del dueño: «escenas cortas con tu familia, tu asesor o un ministro que duda, que
## cambian su lealtad»). Hoja breve sobre la pantalla del día, en tono nocturno: el retrato de quien te busca, lo que dice, 2 o 3
## respuestas con lo que anticipa cada una y, al responder, lo que contesta y lo que cambió. Abajo, «Tu gente»: tu familia (la que existe) con su
## cercanía, tu jefe de gabinete con su confianza, tu desvelo y lo que dejaron las últimas noches. Se abre desde la pastilla «Noche» del
## mapa (solo las semanas con escena) y desde el Despacho. Opcional: cerrar sin responder no cuesta nada. Todo lo decide NocheMoneda.

const ESCALA := 3  # px por pixel del retrato grande (96 × 108)

var motor: MotorTurno
var al_cambio := Callable()
var _col: VBoxContainer
var _res: Dictionary = {}  # resultado de la respuesta de esta noche (solo mientras la hoja está abierta)


static func crear(p_motor: MotorTurno, p_al_cambio: Callable) -> PanelNoche:
	var p := PanelNoche.new()
	p.name = "PanelNoche"
	p.motor = p_motor
	p.al_cambio = p_al_cambio
	p.set_meta("atras", p.queue_free)  # botón Atrás de Android
	return p


static func estado_corto(m: MotorTurno) -> String:
	## Una frase para el Despacho: quién te busca esta noche, o cómo está tu casa.
	var n := m.mod.noche
	var of := n.oferta()
	if not of.is_empty():
		return Idioma.t("Esta noche te busca %s. Es opcional.") % NocheTextos.persona(m, String(of["pj"]))["nombre"]
	return Idioma.t("Desvelo %d de 100 · tu jefe de gabinete confía %d de 100.") % [roundi(n.desvelo()), roundi(n.confianza())]


static func pastilla(d: PantallaDia) -> Button:
	## Pastilla «Noche» sobre el mapa: visible la semana que alguien te busca (y después de responder, para ver «Tu gente»).
	var b := BotonPastilla.crear("luna", Idioma.t("Noche"))
	b.name = "AccesoNoche"
	b.tooltip_text = Idioma.t("La Moneda de noche: una escena corta y opcional")
	var refrescar := func() -> void:
		if not is_instance_valid(b) or d.motor == null:
			return
		var n := d.motor.mod.noche
		var pend := not n.oferta().is_empty()
		b.visible = pend or n.respondida()
		BotonPastilla.aviso(b, 1 if pend else 0)
	refrescar.call()
	d.accion_hecha.connect(refrescar)
	b.pressed.connect(func() -> void: d._capa.add_child(crear(d.motor, func(t: String) -> void: PanelGira.tras_gira(d, t))))
	return b


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var velo := ColorRect.new()
	velo.color = Color(0.01, 0.03, 0.07, 0.86)
	velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	velo.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed:
			queue_free())
	add_child(velo)
	_col = FilasUI.col(10)
	_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sc := ScrollContainer.new()
	sc.name = "Scroll"
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.add_child(_col)
	var tarjeta := FilasUI.tarjeta(sc, Tema.OCEANO, Tema.ORO.darkened(0.45))
	tarjeta.name = "Tarjeta"
	HojaCentrada.ubicar(tarjeta)
	add_child(tarjeta)
	_armar()


func _armar() -> void:
	for h in _col.get_children():
		_col.remove_child(h)
		h.queue_free()
	var n := motor.mod.noche
	_col.add_child(_cabecera())
	var of := n.oferta()
	if not _res.is_empty():
		_resultado()
	elif not of.is_empty():
		_escena(String(of["esc"]), String(of["pj"]))
	else:
		var t := Idioma.t("Esta noche ya hablaste. Mañana sigue el país.") if n.respondida() else Idioma.t("Nadie te busca esta noche. Cada pocas semanas alguien de tu familia, tu jefe de gabinete o un ministro pide unos minutos.")
		_col.add_child(Tema.etiqueta(t, 13, Tema.TEXTO_SUAVE))
	_col.add_child(HSeparator.new())
	_tu_gente()
	_col.add_child(FilasUI.nota("Personajes ficticios; cifras ilustrativas."))
	var b := Tema.boton(Idioma.t("Buenas noches") if not _res.is_empty() else Idioma.t("Cerrar"), Tema.PANEL, Tema.TEXTO, 13, 48)
	b.name = "Cerrar"
	b.pressed.connect(queue_free)
	_col.add_child(b)


func _cabecera() -> Control:
	var f := HBoxContainer.new()
	f.add_theme_constant_override("separation", 6)
	f.add_child(Icono.crear("luna", Tema.ORO, 16.0))
	var t := Tema.etiqueta_corta(Idioma.t("LA MONEDA DE NOCHE"), 10, Tema.ORO, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f.add_child(t)
	var sem := motor.eventos.semana_abs()
	var h := 22 + Huella.fnv32("hora:%d" % sem) % 5  # 22:00 a 02:59, solo ambiente
	f.add_child(Tema.etiqueta_corta(Idioma.t("Semana %d") % motor.estado.turno_actual + " · %02d:%02d" % [h % 24, Huella.fnv32("min:%d" % sem) % 60], 10, Tema.TEXTO_SUAVE))
	return f


func _retrato(pj: String, valor: String) -> HBoxContainer:
	## Retrato grande con nombre, papel y su número (cercanía, confianza o lealtad).
	var p := NocheTextos.persona(motor, pj)
	var fila := HBoxContainer.new()
	fila.name = "Retrato"
	fila.add_theme_constant_override("separation", 12)
	var c := NocheTextos.cara(motor, pj, ESCALA, "busto")
	c.name = "Cara"
	fila.add_child(c)
	var v := FilasUI.col(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(Tema.etiqueta(String(p["nombre"]), 15, Tema.CREMA, true))
	v.add_child(Tema.etiqueta(String(p["cargo"]), 11, Tema.TEXTO_SUAVE))
	if valor != "":
		v.add_child(Tema.etiqueta(valor, 11, Tema.ORO))
	fila.add_child(v)
	return fila


func _valor(pj: String) -> String:
	var n := motor.mod.noche
	if NocheFamilia.ORDEN.has(pj):
		return Idioma.t("Cercanía %d de 100") % roundi(n.cercania(pj))
	if pj == "asesor":
		return Idioma.t("Confianza %d de 100") % roundi(n.confianza())
	return Idioma.t("Lealtad %d de 100") % roundi(float(motor.mod.profundidad.estado_de(pj).get("lealtad", 0.0)))


func _burbuja(texto: String) -> PanelContainer:
	var p := PanelContainer.new()
	p.name = "Burbuja"
	var sb := Tema.caja(Tema.CREMA, 12)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	p.add_theme_stylebox_override("panel", sb)
	p.add_child(Tema.etiqueta(texto, 13, Tema.TINTA))
	return p


func _escena(esc: String, pj: String) -> void:
	var t := NocheTextos.escena(motor, esc, pj)
	_col.add_child(Tema.etiqueta(String(t["titulo"]), 18, Tema.CREMA, true))
	_col.add_child(_retrato(pj, _valor(pj)))
	_col.add_child(_burbuja(String(t["texto"])))
	var ops: Array = t["ops"]
	for i in range(ops.size()):
		var v := FilasUI.col(2)
		var b := Tema.boton(String(ops[i]), FilasUI.HONDO, Tema.CREMA, 13, 48)
		b.name = "Opcion_%d" % i
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_stylebox_override("normal", Tema.caja(FilasUI.HONDO, 14, Tema.ORO.darkened(0.5), 1))
		b.pressed.connect(_elegir.bind(i))
		v.add_child(b)
		var pista := String(t["pistas"][i]) if i < (t["pistas"] as Array).size() else ""
		if pista != "":
			var l := Tema.etiqueta(pista, 11, Tema.TEXTO_SUAVE)
			l.name = "Pista_%d" % i
			v.add_child(l)
		_col.add_child(v)


func _elegir(i: int) -> void:
	var r := motor.mod.noche.elegir(i)
	Feedback.sonar("decision")
	if not bool(r.get("ok", false)):
		if al_cambio.is_valid():
			al_cambio.call(Razones.texto(r))
		queue_free()
		return
	_res = r
	_armar()
	if al_cambio.is_valid():
		al_cambio.call(Idioma.t("La noche quedó atrás."))


func _resultado() -> void:
	var pj := String(_res["pj"])
	var esc := String(_res["esc"])
	var t := NocheTextos.escena(motor, esc, pj)
	_col.add_child(Tema.etiqueta(String(t["titulo"]), 18, Tema.CREMA, true))
	_col.add_child(_retrato(pj, _valor(pj)))
	var info: Dictionary = _res.get("info", {})
	_col.add_child(_burbuja(NocheTextos.respuesta(motor, esc, int(_res["op"]), pj, info)))
	var ops: Array = t["ops"]
	var dijiste := Tema.etiqueta(Idioma.t("Elegiste: %s") % String(ops[int(_res["op"])]), 11, Tema.TEXTO_SUAVE)
	dijiste.name = "Elegiste"
	_col.add_child(dijiste)
	var pista := String((t["pistas"] as Array)[int(_res["op"])])
	if pista != "":
		var l := Tema.etiqueta(pista, 12, Tema.ORO)
		l.name = "Efectos"
		_col.add_child(l)
	if bool(_res.get("secuela", false)):
		_col.add_child(Tema.etiqueta(Idioma.t("Esta decisión volverá en unas semanas."), 12, Tema.CREMA, false, 600))
	if not (_res.get("sale", {}) as Dictionary).is_empty():
		_col.add_child(Tema.etiqueta(Idioma.t("Asume otra persona en su cargo."), 12, Tema.mal()))


func _tu_gente() -> void:
	var n := motor.mod.noche
	var u := n.cfg()
	_col.add_child(Tema.etiqueta(Idioma.t("Tu gente"), 14, Tema.CREMA, true))
	for rol in NocheFamilia.roles(motor):
		var x := n.cercania(rol)
		var col := Tema.bien() if x >= float(u["familia"]["cerca"]) else (Tema.mal() if x <= float(u["familia"]["lejos"]) else Tema.ORO)
		_col.add_child(_fila_gente(rol, NocheTextos.papel(motor, rol), Idioma.t("Cercanía %d") % roundi(x), x, col))
	var fuera := n.asesor_fuera()
	var conf := n.confianza()
	var txt := Idioma.t("Vuelve en %s") % Tema.cuantos(fuera, "semana", "semanas") if fuera > 0 else Idioma.t("Confianza %d") % roundi(conf)
	_col.add_child(_fila_gente("asesor", NocheTextos.papel(motor, "asesor"), txt, 0.0 if fuera > 0 else conf, Tema.mal() if conf <= float(u["asesor"]["bajo"]) else Tema.ORO))
	var d := n.desvelo()
	var fd := FilasUI.col(2)
	fd.name = "Desvelo"
	fd.add_child(Tema.etiqueta(Idioma.t("Tu desvelo: %d de 100") % roundi(d) + (Idioma.t(" · necesitas dormir") if d >= float(u["desvelo"]["alto"]) else ""), 12, Tema.TEXTO))
	fd.add_child(FilasUI.chip_barra(d, Tema.mal() if d >= float(u["desvelo"]["alto"]) else Tema.TEXTO_SUAVE))
	_col.add_child(fd)
	var dia := n.diario()
	if dia.is_empty():
		return
	_col.add_child(Tema.etiqueta(Idioma.t("Las últimas noches"), 12, Tema.CREMA, true))
	for i in range(dia.size() - 1, maxi(-1, dia.size() - 5), -1):
		_col.add_child(Tema.etiqueta(_linea_diario(dia[i]), 11, Tema.TEXTO_SUAVE))


func _linea_diario(x: Dictionary) -> String:
	var sem := Idioma.t("Semana %d") % maxi(1, int(x["s"]) - (motor.eventos.semana_abs() - motor.estado.turno_actual))
	if x.has("sec"):
		return sem + " · " + NocheTextos.secuela(motor, {"k": x["sec"], "pj": x["pj"]})
	var t := NocheTextos.escena(motor, String(x["esc"]), String(x["pj"]))
	var p := NocheTextos.persona(motor, String(x["pj"]))
	var s := "%s · %s: %s" % [sem, String(p["nombre"]), String((t["ops"] as Array)[int(x["o"])])]
	var info := NocheTextos.info_texto(motor, x.get("info", {}))
	return s + (". " + info if info != "" else "")


func _fila_gente(pj: String, papel: String, valor: String, x: float, color: Color) -> HBoxContainer:
	var fila := HBoxContainer.new()
	fila.name = "Gente_" + pj
	fila.add_theme_constant_override("separation", 10)
	fila.add_child(NocheTextos.cara(motor, pj, 2, "cara"))
	var v := FilasUI.col(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var arriba := HBoxContainer.new()
	var nom := Tema.etiqueta_corta("%s · %s" % [NocheTextos.nombre_rol(motor, pj), papel], 12, Tema.TEXTO, true)
	nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nom.clip_text = true
	nom.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	arriba.add_child(nom)
	arriba.add_child(Tema.etiqueta_corta(valor, 11, color))
	v.add_child(arriba)
	v.add_child(FilasUI.chip_barra(x, color))
	fila.add_child(v)
	return fila
