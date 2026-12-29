class_name PanelImprevisto
extends PanelRespuesta
## Un imprevisto en la obra de una de tus líneas (dueño, 26-dic-2026: «Prepara las cinco», idea 4): vasijas bajo la estación, un barrio en
## contra. La obra espera y tú eliges entre plazo, costo y patrimonio; cada salida dice cuánto detiene la obra y si todavía alcanzas a
## inaugurarla en tu gobierno. Solo presentación: todo lo decide ImprevistosObra.

var _elegida := -1


static func crear(p_motor: MotorTurno, p_al_cambio: Callable) -> PanelImprevisto:
	var p := PanelImprevisto.new()
	p._preparar("PanelImprevisto", p_motor, p_al_cambio)
	return p


static func abrir(d: PantallaDia) -> void:
	## Abre el imprevisto sobre la pantalla principal.
	d._capa.add_child(crear(d.motor, func(t: String) -> void: PanelGira.tras_gira(d, t)))


static func titulo(m: MotorTurno) -> String:
	## «Aparecieron vasijas bajo la estación (P1)»; "" si no hay nada que responder.
	var a := m.mod.imprevistos.abierto()
	return "" if a.is_empty() else "%s (%s)" % [Idioma.t(String(a["datos"]["titulo"])), a["lin"]]


static func plazo(m: MotorTurno) -> String:
	## Cuánto espera la obra: «Tienes 3 semanas para responder.»
	var n := m.mod.imprevistos.faltan()
	return Idioma.t("Es la última semana para responder.") if n <= 1 else Idioma.t("Tienes %d semanas para responder.") % n


static func linea(m: MotorTurno) -> Dictionary:
	## Línea de la asistente: mientras espera tu respuesta o la semana en que el equipo lo resolvió solo ({} si no hay nada que contar).
	var solo := m.mod.imprevistos.resuelto_solo()
	if not solo.is_empty():
		return Elenco.linea("jefe_gabinete", "%s (%s). %s %s" % [Idioma.t(String(solo["datos"]["titulo"])), solo["lin"], Idioma.t(String(m.catalogo_leyes["imprevistos_obra"]["reglas"]["sin_respuesta"])),
				Idioma.t("Contando la espera, la obra se detiene %s.") % Tema.cuantos(int(solo["s"]), "semana", "semanas")])
	return {} if titulo(m) == "" else Elenco.linea("jefe_gabinete", Idioma.t("%s. La obra está detenida: toca «Tu línea» en el mapa. %s") % [titulo(m), plazo(m)])


func _abierto() -> Dictionary:
	return motor.mod.imprevistos.abierto()


func _antetitulo() -> String:
	return Idioma.t("IMPREVISTO EN LA OBRA · LÍNEA %s") % _dia["lin"]


func _marcas() -> Dictionary:
	var ln: Dictionary = _dia["linea"]
	return {"estacion": String(ln["nombres_estaciones"][int(_dia["est"])]), "linea": Idioma.t("la línea %s") % _dia["lin"]}


func _escena() -> Control:
	return EscenaObra.crear(String(_dia["id"]), RedVista.color_de(_dia["linea"]), String(_dia["lin"]), "" if _res.is_empty() else ("mal" if not bool(_res["bien"]) else ("marca" if String(_res["marca"]) != "" else "bien%d" % _elegida)))


func _abre(extra: int) -> int:
	## Semanas para lo próximo que abre esa obra (su primer tramo o la línea entera) si se detiene `extra` semanas.
	return int(ObrasVista.proxima_apertura(motor, _dia["obra"])["semanas"]) + extra


func _quedan() -> int:
	return motor.turnos_mandato() - motor.estado.turno_actual + 1  # la semana en curso también avanza


func _estado_hoy() -> String:
	var tramo := bool(ObrasVista.proxima_apertura(motor, _dia["obra"])["tramo"])
	var n := Tema.cuantos(_abre(0), "semana", "semanas")
	return (Idioma.t("Sin esto, su primer tramo abriría en unas %s.") if tramo else Idioma.t("Sin esto, se inauguraría en unas %s.")) % n + " " + Idioma.t("A tu gobierno le quedan %s.") % Tema.cuantos(_quedan(), "semana", "semanas")


func _prever(k: int) -> Dictionary:
	return motor.mod.imprevistos.prever(k)


func _nota(p: Dictionary) -> String:
	var n: Array[String] = []
	n.append(Idioma.t("La obra se detiene %s.") % Tema.cuantos(int(p["semanas"]), "semana", "semanas") if int(p["semanas"]) > 0 else Idioma.t("La obra sigue de inmediato."))
	if _abre(0) <= _quedan() and _abre(int(p["semanas"])) > _quedan():
		n.append(Idioma.t("Ya no alcanzarías a inaugurarla en tu gobierno."))
	if float(p["caja"]) <= -0.05:
		n.append(Idioma.t("Cuesta %s de caja.") % Tema.dec(-float(p["caja"])))
	if absf(float(p["ap"])) >= 0.05:
		n.append(Idioma.t("Aprobación en su región: %s.") % Tema.dec_signo(float(p["ap"]), 1))
	if float(p["marca"]) > 0.0:
		n.append(Idioma.t("Queda en la estación para siempre: %s más el día que abra.") % Tema.dec_signo(float(p["marca"]), 1))
	if float(p["prob_mal"]) > 0.0:
		n.append(Idioma.t("%s de que salga mal (aprobación %s y %s detenida).") % [Tema.pct_frac(float(p["prob_mal"])), Tema.dec_signo(float(p["ap_mal"]), 1), Tema.cuantos(int(p["semanas_mal"]), "semana", "semanas")])
		if _abre(int(p["semanas"])) <= _quedan() and _abre(int(p["semanas_mal"])) > _quedan():
			n.append(Idioma.t("Si sale mal, ya no alcanzarías a inaugurarla."))
	if String(p["razon"]) == "fiscal_insuficiente":
		n.append(Idioma.t("No alcanza la caja: tienes %s.") % Tema.dec(motor.estado.ind("fiscal")))
	return " ".join(n)


func _dibujo(k: int) -> Callable:
	return ArteObra.dibujar.bind(String((ArteObra.DE_CASO.get(String(_dia["id"]), []) as Array)[k]), RedVista.color_de(_dia["linea"]), String(motor.mod.metro.de_linea(String(_dia["lin"])).get("vehiculo", "tren")))


func _fichas(p: Dictionary) -> Array:
	var f := []
	var sem := int(p["semanas"])
	f.append(["+" + Tema.cuantos(sem, "semana", "semanas") if sem > 0 else Idioma.t("Sigue ya"), -1 if sem > 0 else 1])
	if float(p["caja"]) <= -0.05:
		f.append([Idioma.t("Caja −%s") % Tema.dec(-float(p["caja"])), -1])
	if absf(float(p["ap"])) >= 0.05:
		f.append([Idioma.t("Aprob. %s") % Tema.dec_signo(float(p["ap"]), 1), int(signf(float(p["ap"])))])
	if float(p["marca"]) > 0.0:
		f.append([Idioma.t("Se conserva"), 1])
	if float(p["prob_mal"]) > 0.0:
		f.append([Idioma.t("Riesgo %s") % Tema.pct_frac(float(p["prob_mal"])), -1])
	return f


func _si_no_respondes() -> String:
	return plazo(motor) + " " + Idioma.t("Si no, el equipo toma la salida más lenta (%s detenida), sin costo ni aplauso.") % Tema.cuantos(int(motor.mod.imprevistos.prever(int(_dia["datos"]["calma"]))["semanas"]), "semana", "semanas")


func _responder(k: int) -> Dictionary:
	_elegida = k
	return motor.mod.imprevistos.decidir(k)


func _lo_que_movio() -> Array[String]:
	var ef := super()
	ef.push_front(Idioma.t("La obra se detiene %s.") % Tema.cuantos(int(_res["semanas"]), "semana", "semanas") if int(_res["semanas"]) > 0 else Idioma.t("La obra sigue de inmediato."))
	return ef


func _consejo() -> String:
	if String(_res["marca"]) != "":
		return "%s: %s." % [_dia["marcas"]["estacion"], Idioma.t(String(_res["marca"]))]
	return Idioma.t("Las obras bajo tierra encuentran historia; las que van por la calle o en altura, vecinos.")
