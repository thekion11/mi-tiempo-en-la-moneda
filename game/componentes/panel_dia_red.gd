class_name PanelDiaRed
extends PanelRespuesta
## Un día difícil en una de tus líneas (dueño, 26-dic-2026: «Prepara las cinco», idea 5): qué pasó, cómo está la línea y tres salidas, cada
## una con lo que cuesta, lo que necesita y su riesgo. Después cuenta cómo salió. Solo presentación: todo lo decide DiasRed.

static func crear(p_motor: MotorTurno, p_al_cambio: Callable) -> PanelDiaRed:
	var p := PanelDiaRed.new()
	p._preparar("PanelDiaRed", p_motor, p_al_cambio)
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
	## Pastilla «Tu línea» sobre el mapa: solo mientras una de tus líneas espera tu respuesta, por un día difícil o por un imprevisto en su
	## obra (nunca llegan juntos).
	var b := BotonPastilla.crear("train", Idioma.t("Tu línea"))
	b.name = "AccesoDiaRed"
	var refrescar := func() -> void:
		if not is_instance_valid(b) or d.motor == null:
			return
		var obra := not d.motor.mod.imprevistos.abierto().is_empty()
		b.visible = obra or not d.motor.mod.dias_red.abierto().is_empty()
		b.tooltip_text = Idioma.t("La obra de una de tus líneas está detenida") if obra else Idioma.t("Una de tus líneas tiene un día difícil")
		BotonPastilla.aviso(b, 1 if b.visible else 0)
	refrescar.call()
	d.accion_hecha.connect(refrescar)
	b.pressed.connect(func() -> void:
		if d.motor.mod.dias_red.abierto().is_empty():
			PanelImprevisto.abrir(d)
		else:
			abrir(d))
	return b


func _abierto() -> Dictionary:
	return motor.mod.dias_red.abierto()


func _antetitulo() -> String:
	return Idioma.t("DÍA DIFÍCIL · LÍNEA %s") % _dia["lin"]


func _escena() -> Control:
	return EscenaDia.crear(String(_dia["id"]), String(motor.mod.metro.de_linea(String(_dia["lin"]))["vehiculo"]), RedVista.color_de(_dia["linea"]), String(_dia["lin"]))


func _estado_hoy() -> String:
	var hoy := motor.mod.dias_red.como_llego()
	return Idioma.t("Hoy va al %s de ocupación en hora punta y tiene %s de reserva.") % [Tema.pct_frac(float(hoy["ocupacion"])), PanelLinea.vehiculos(motor, _dia["linea"], motor.mod.metro.reserva(String(_dia["lin"]), int(_dia["i"])))]


func _prever(k: int) -> Dictionary:
	return motor.mod.dias_red.prever(k)


func _dibujo(k: int) -> Callable:
	var motivo := String((ArteSalida.DE_DIA.get(String(_dia["id"]), []) as Array)[k])
	return ArteSalida.dibujar.bind(motivo, RedVista.color_de(_dia["linea"]), String(motor.mod.metro.de_linea(String(_dia["lin"]))["vehiculo"]))


func _fichas(p: Dictionary) -> Array:
	var f := []
	if float(p["caja"]) <= -0.05:
		f.append([Idioma.t("Caja −%s") % Tema.dec(-float(p["caja"])), -1])
	if int(p["reserva"]) > 0:
		f.append([Idioma.t("Usa %d de reserva") % int(p["reserva"]) if int(p["libres"]) >= int(p["reserva"]) else Idioma.t("Falta reserva"), 0 if int(p["libres"]) >= int(p["reserva"]) else -1])
	var ap := float(p["ap"] if float(p["aguanta"]) <= 0.0 or float(p["ocupacion"]) <= float(p["aguanta"]) else p["ap_mal"])
	if absf(ap) >= 0.05:
		f.append([Idioma.t("Aprob. %s") % Tema.dec_signo(ap, 1), int(signf(ap))])
	if float(p["prob_mal"]) > 0.0:
		f.append([Idioma.t("Riesgo %s") % Tema.pct_frac(float(p["prob_mal"])), -1])
	return f


func _si_no_respondes() -> String:
	return Idioma.t("Si no respondes esta semana, sale mal solo (%s).") % Tema.dec_signo(motor.mod.dias_red.sin_respuesta(), 1)


func _responder(k: int) -> Dictionary:
	return motor.mod.dias_red.decidir(k)


func _consejo() -> String:
	return Idioma.t("Los vehículos de reserva, una línea que no va llena y el horario nocturno te dan más salidas la próxima vez.")


func _marcas() -> Dictionary:
	## Lo que reemplaza a cada marca de los textos: «la línea P1» (y con mayúscula para empezar una frase), la estación más concurrida, cuánta gente y cómo se llaman sus vehículos.
	var cs := PanelLinea.cargas(motor, _dia["linea"])
	cs.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(x["v"]) > int(y["v"]))
	var v := String(motor.mod.metro.de_linea(String(_dia["lin"]))["vehiculo"])
	var anden := Idioma.t(String({"tren": "los andenes", "tranvia": "las paradas", "bus": "los paraderos"}[v]))
	var linea_txt := Idioma.t("la línea %s") % _dia["lin"]
	return {"linea": linea_txt, "Linea": linea_txt.left(1).to_upper() + linea_txt.substr(1), "estacion": String(cs[0]["n"]), "personas": Tema.miles(motor.mod.dias_red.personas()), "andenes": anden, "Andenes": anden.left(1).to_upper() + anden.substr(1), "vehiculos": Idioma.t(String(PanelLinea.VEHICULOS[v][1]))}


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
