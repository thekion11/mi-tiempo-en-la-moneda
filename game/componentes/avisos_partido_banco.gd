class_name AvisosPartidoBanco
extends RefCounted
## Una línea para la asistente de la semana (ronda 16): lo que pasó esta semana con las facciones de tu partido y el Banco Central
## (quiebre, demanda nueva, díscolos con leyes por votar, decisión de tasa, cupo del Consejo). Solo lectura del registro de la semana.


static func linea(motor: MotorTurno) -> Dictionary:
	## {} si no hay nada que contar; si no, la línea con su personaje (Elenco.linea).
	var e := motor.estado
	if e.etapa != "gobierno":
		return {}
	var reg := e.registro_acciones
	var txt := ""
	var rol := "vocera"
	for i in range(reg.size() - 1, -1, -1):
		var a: Dictionary = reg[i]
		if int(a["turno"]) != e.turno_actual:
			break
		var d: Dictionary = a["detalle"]
		var fase := String(d.get("fase", ""))
		if String(a["tipo"]) == "faccion":
			var nom := Idioma.t(motor.mod.facc.nombre(FaccionesPartido.IDS.find(String(d.get("f", "")))))
			if fase == "quiebre":
				return Elenco.linea("vocera", Idioma.t("%s rompió con La Moneda: sus parlamentarios votan libres. Reconcíliate en Congreso › Facciones.") % nom)
			if fase == "demanda" and txt == "":
				for f in motor.mod.facc.lista():
					if String(f["id"]) == String(d["f"]):
						txt = "%s %s." % [nom, PanelFacciones.texto_demanda(motor, f["dem"]).to_lower()]
		elif String(a["tipo"]) == "banco_central":
			if fase == "rpm" and not is_zero_approx(float(d.get("paso", 0.0))):
				return Elenco.linea("hacienda", Idioma.t("El Banco Central decidió %s: la tasa queda en %s %%.") % [PanelBancoCentral.paso_texto(float(d["paso"])), Tema.dec(motor.economia.valor("tasa"), 2)], Despacho.nombre_ministro(motor, "hacienda"))
			if fase == "vacante" and txt == "":
				txt = Idioma.t("Vence un cupo del Consejo del Banco Central: propón a alguien antes de que lo llene un técnico.")
				rol = "hacienda"
			if fase == "ancla_rota":
				return Elenco.linea("hacienda", Idioma.t("Rompiste el ancla fiscal: el Banco y los mercados lo notaron."), Despacho.nombre_ministro(motor, "hacienda"))
	if txt == "":
		var dsc := motor.mod.facc.total_discolos()
		if dsc[0] + dsc[1] > 0 and not motor.mod.bancadas.negociables().is_empty():
			txt = Idioma.t("Ojo con la votación: %s de tu bancada no te siguen hoy.") % Tema.cuantos(dsc[0] + dsc[1], "parlamentario", "parlamentarios")
	if txt == "":
		return {}
	return Elenco.linea(rol, txt, Despacho.nombre_ministro(motor, "hacienda") if rol == "hacienda" else "")
