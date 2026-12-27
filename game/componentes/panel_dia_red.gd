class_name PanelDiaRed
extends Control
## Un día difícil en una de tus líneas (dueño, 26-dic-2026: «Prepara las cinco», idea 5): qué pasó, cómo está la línea y tres salidas, cada
## una con lo que cuesta, lo que necesita y su riesgo. Después cuenta cómo salió. Solo presentación: todo lo decide DiasRed.

var motor: MotorTurno
var al_cambio := Callable()
var _col: VBoxContainer
var _dia := {}
var _res := {}


static func crear(p_motor: MotorTurno, p_al_cambio: Callable) -> PanelDiaRed:
	var p := PanelDiaRed.new()
	p.name = "PanelDiaRed"
	p.motor = p_motor
	p.al_cambio = p_al_cambio
	p.set_meta("atras", p._salir)  # botón Atrás de Android: si ya respondiste, avisa igual que «Seguir»
	return p


static func abrir(d: PantallaDia) -> void:
	## Abre el día sobre la pantalla principal.
	d._capa.add_child(crear(d.motor, func(t: String) -> void: PanelGira.tras_gira(d, t)))


static func titulo(m: MotorTurno) -> String:
	## «Se cortó la energía en hora punta (P1)»; "" si no hay nada que responder.
	var a := m.mod.dias_red.abierto()
	return "" if a.is_empty() else "%s (%s)" % [Idioma.t(String(a["datos"]["titulo"])), a["lin"]]


static func linea(m: MotorTurno) -> Dictionary:
	## Línea de la asistente: la semana en que pasa o la siguiente, si nadie respondió ({} si no hay nada que contar).
	var mal := m.mod.dias_red.sin_responder()
	if not mal.is_empty():
		return Elenco.linea("jefe_gabinete", "%s (%s). %s %s" % [Idioma.t(String(mal["datos"]["titulo"])), mal["lin"], Idioma.t(String(m.catalogo_leyes["dias_red"]["reglas"]["sin_respuesta"]["mal"])),
				Idioma.t("Aprobación en su región: %s.") % Tema.dec_signo(float(mal["ap"]), 1)])
	return {} if titulo(m) == "" else Elenco.linea("jefe_gabinete", Idioma.t("%s. Hay que responder esta semana: toca «Tu línea» en el mapa.") % titulo(m))


static func pastilla(d: PantallaDia) -> Button:
	## Pastilla «Tu línea» sobre el mapa: solo la semana en que algo espera tu respuesta.
	var b := BotonPastilla.crear("train", Idioma.t("Tu línea"))
	b.name = "AccesoDiaRed"
	b.tooltip_text = Idioma.t("Una de tus líneas tiene un día difícil")
	var refrescar := func() -> void:
		if not is_instance_valid(b) or d.motor == null:
			return
		b.visible = not d.motor.mod.dias_red.abierto().is_empty()
		BotonPastilla.aviso(b, 1 if b.visible else 0)
	refrescar.call()
	d.accion_hecha.connect(refrescar)
	b.pressed.connect(func() -> void: abrir(d))
	return b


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
	var tarjeta := FilasUI.tarjeta(FilasUI.scroll(_col))
	tarjeta.name = "Tarjeta"
	HojaCentrada.ubicar(tarjeta)
	add_child(tarjeta)
	HojaCentrada.ajustar_alto(tarjeta, _col)
	_dia = motor.mod.dias_red.abierto()
	if _dia.is_empty():
		queue_free()
		return
	_dia["marcas"] = _marcas()
	_armar()


func _salir() -> void:
	if not _res.is_empty() and al_cambio.is_valid():
		al_cambio.call("%s: %s." % [Idioma.t(String(_dia["datos"]["titulo"])), _como_salio()[0].to_lower()])
	queue_free()


func _como_salio() -> Array:
	## [en palabras, color]: bien, mal, o «tuvo un costo» cuando salió como esperabas pero la gente lo pagó.
	if not bool(_res["bien"]):
		return [Idioma.t("Salió mal"), Tema.mal()]
	return [Idioma.t("Tuvo un costo"), Tema.ORO] if float(_res["ap"]) < 0.0 else [Idioma.t("Salió bien"), Tema.bien()]


func _marcas() -> Dictionary:
	## Lo que reemplaza a cada marca de los textos: «la línea P1» (y con mayúscula para empezar una frase), la estación más concurrida, cuánta gente y cómo se llaman sus vehículos.
	var cs := PanelLinea.cargas(motor, _dia["linea"])
	cs.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(x["v"]) > int(y["v"]))
	var v := String(motor.mod.metro.de_linea(String(_dia["lin"]))["vehiculo"])
	var anden := Idioma.t(String({"tren": "los andenes", "tranvia": "las paradas", "bus": "los paraderos"}[v]))
	var linea_txt := Idioma.t("la línea %s") % _dia["lin"]
	return {"linea": linea_txt, "Linea": linea_txt.left(1).to_upper() + linea_txt.substr(1), "estacion": String(cs[0]["n"]), "personas": Tema.miles(motor.mod.dias_red.personas()), "andenes": anden, "Andenes": anden.left(1).to_upper() + anden.substr(1), "vehiculos": Idioma.t(String(PanelLinea.VEHICULOS[v][1]))}


func _t(texto: String) -> String:
	return Idioma.t(texto).format(_dia["marcas"])


func _texto(padre: Control, texto: String, tam: int, color: Color, peso: int = 400) -> void:
	padre.add_child(Tema.etiqueta(texto, tam, color, false, peso))


func _armar() -> void:
	for h in _col.get_children():
		_col.remove_child(h)
		h.queue_free()
	var t := FilasUI.col(0)
	t.add_child(Tema.etiqueta(Idioma.t("DÍA DIFÍCIL · LÍNEA %s") % _dia["lin"], 10, Tema.ORO, true))
	t.add_child(Tema.etiqueta(Idioma.t(String(_dia["datos"]["titulo"])), 19, Tema.TEXTO, true))
	_col.add_child(t)
	_col.add_child(EscenaDia.crear(String(_dia["id"]), String(motor.mod.metro.de_linea(String(_dia["lin"]))["vehiculo"]), RedVista.color_de(_dia["linea"]), String(_dia["lin"])))
	_texto(_col, RedCrecimiento.nombre(_dia["linea"]), 12, Tema.TEXTO_SUAVE, 600)
	if not _res.is_empty():
		_final()
		return
	_texto(_col, _t(String(_dia["datos"]["texto"])), 14, Tema.TEXTO)
	var hoy := motor.mod.dias_red.como_llego()
	_texto(_col, Idioma.t("Hoy va al %s de ocupación en hora punta y tiene %s de reserva.") % [Tema.pct_frac(float(hoy["ocupacion"])), PanelLinea.vehiculos(motor, _dia["linea"], motor.mod.metro.reserva(String(_dia["lin"]), int(_dia["i"])))], 12, Tema.ORO, 600)
	var ops: Array = _dia["datos"]["opciones"]
	for k in range(ops.size()):
		var p := motor.mod.dias_red.prever(k)
		var op := {"texto": _t(String(ops[k]["texto"])), "nota": _nota(p)}
		if float(p["prob_mal"]) > 0.0:
			op["riesgo"] = {}
		var carta := CartaOpcion.crear(op, k)
		if bool(p["puede"]):
			carta.elegida.connect(_decidir.bind(k))  # al instante del toque: si cierras mientras se resalta, la decisión queda
			carta.pressed.connect(_armar)
		else:
			carta.modulate = Color(0.78, 0.78, 0.78)
			(carta.find_child("Opcion%d" % k, true, false) as Button).disabled = true
		_col.add_child(carta)
	_texto(_col, Idioma.t("Si no respondes esta semana, sale mal solo (%s).") % Tema.dec_signo(motor.mod.dias_red.sin_respuesta(), 1), 12, Tema.TEXTO)
	var luego := Tema.boton("Decidir después", Tema.OCEANO, Tema.TEXTO, 13, 44)
	luego.name = "Despues"
	luego.pressed.connect(queue_free)
	_col.add_child(luego)


func _nota(p: Dictionary) -> String:
	## Qué cuesta, qué necesita y qué riesgo tiene, en palabras.
	var n: Array[String] = []
	if float(p["caja"]) <= -0.05:
		n.append(Idioma.t("Cuesta %s de caja.") % Tema.dec(-float(p["caja"])))
	if int(p["reserva"]) > 0:
		n.append(Idioma.t("Necesita %d de reserva; tienes %d.") % [int(p["reserva"]), int(p["libres"])])
		if bool(p["puede"]):
			n.append(Idioma.t("Después pasan %d semanas en revisión.") % int(motor.catalogo_leyes["dias_red"]["reglas"]["taller_semanas"]))
	var aguanta: bool = float(p["aguanta"]) <= 0.0 or float(p["ocupacion"]) <= float(p["aguanta"])
	if float(p["aguanta"]) > 0.0:
		n.append((Idioma.t("La línea aguanta: sale bien hasta %s de ocupación.") if aguanta else Idioma.t("La línea no aguanta: solo sale bien hasta %s de ocupación.")) % Tema.pct_frac(float(p["aguanta"])))
	var ap := float(p["ap"] if aguanta else p["ap_mal"])
	if absf(ap) >= 0.05:
		n.append(Idioma.t("Aprobación en su región: %s.") % Tema.dec_signo(ap, 1))
	if float(p["prob_mal"]) > 0.0:
		n.append(Idioma.t("%s de que salga mal (%s).") % [Tema.pct_frac(float(p["prob_mal"])), Tema.dec_signo(float(p["ap_mal"]), 1)])
	if String(p["razon"]) == "dia_red_sin_reserva":
		n.append(Idioma.t("Se piden en la ficha de la línea y demoran unas semanas."))
	if String(p["razon"]) == "fiscal_insuficiente":
		n.append(Idioma.t("No alcanza la caja: tienes %s.") % Tema.dec(motor.estado.ind("fiscal")))
	return " ".join(n)


func _decidir(k: int) -> void:
	if not _res.is_empty():
		return
	var r := motor.mod.dias_red.decidir(k)
	if not bool(r["ok"]):
		if al_cambio.is_valid():
			al_cambio.call(Razones.texto(r))
		queue_free()
		return
	_res = r
	Feedback.sonar("decision")


func _final() -> void:
	_col.add_child(Tema.etiqueta(String(_como_salio()[0]), 15, _como_salio()[1], true))
	_texto(_col, _t(String(_res["texto"])), 16, Tema.TEXTO)
	var ef: Array[String] = []
	if absf(float(_res["ap"])) >= 0.05:
		ef.append(Idioma.t("Aprobación en su región: %s.") % Tema.dec_signo(float(_res["ap"]), 1))
	if absf(float(_res["caja"])) >= 0.05:
		ef.append(Idioma.t("Caja: %s.") % Tema.dec_signo(float(_res["caja"]), 1))
	if not ef.is_empty():
		_texto(_col, " ".join(ef), 12, Tema.ORO, 600)
	_texto(_col, Idioma.t("Los vehículos de reserva, una línea que no va llena y el horario nocturno te dan más salidas la próxima vez."), 12, Tema.TEXTO)
	var b := Tema.boton("Seguir", Tema.ORO, Tema.TINTA, 14, 48)
	b.name = "Cerrar"
	b.pressed.connect(_salir)
	_col.add_child(b)
	b.grab_focus()
