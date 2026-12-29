class_name AvisosTabla
extends RefCounted
## Una línea para la asistente de la semana (ronda 17): lo que pasó esta semana en las comisiones (un proyecto congelado o archivado), las
## glosas que piden las bancadas en el presupuesto, el reclamo por abuso de urgencias y el foco de la semana. Solo lectura.


static func linea(motor: MotorTurno) -> Dictionary:
	## {} si no hay nada que contar; si no, la línea con su personaje (Elenco.linea).
	var e := motor.estado
	if e.etapa != "gobierno":
		return {}
	var reg := e.registro_acciones
	var txt := ""
	for i in range(reg.size() - 1, -1, -1):
		var a: Dictionary = reg[i]
		if int(a["turno"]) < e.turno_actual - 1:
			break
		if String(a["tipo"]) != "tabla":
			continue
		var d: Dictionary = a["detalle"]
		var titulo := Idioma.t(String(motor._cartas_por_id.get(String(d.get("carta", "")), {}).get("titulo", "")))
		var com := Idioma.t(String(_comision(motor, String(d.get("comision", ""))).get("nombre", "")))
		if String(d["accion"]) == "archivo":
			return Elenco.linea("jefe_gabinete", Idioma.t("La comisión de %s archivó «%s»: podrás presentarlo de nuevo después de la espera.") % [com, titulo])
		if String(d["accion"]) == "congelado" and txt == "":
			txt = Idioma.t("La comisión de %s congeló «%s». Acepta sus indicaciones o ponle urgencia en Congreso › Tabla y comisiones.") % [com, titulo]
	if txt == "":
		txt = _va_a_perder(motor)
	if txt == "":
		var gl := motor.mod.glosas.ofertas().filter(func(o: Dictionary) -> bool: return String(o["estado"]) == "")
		if not gl.is_empty():
			txt = Idioma.t("%s piden glosas en el presupuesto a cambio de votos: revísalas en el debate de la Ley de Presupuestos.") % Tema.cuantos(gl.size(), "bancada", "bancadas")
	if txt == "" and motor.mod.tabla.abuso() > 0.0:
		txt = Idioma.t("El Congreso reclama por el abuso de urgencias: tus proyectos pierden apoyo mientras sigas usándolas tanto.")
	if txt == "" and motor.mod.foco.ofrecido():
		return Elenco.linea("vocera", PanelFoco.estado_corto(motor) + " " + Idioma.t("Toca la pastilla «Foco» del mapa."))
	return {} if txt == "" else Elenco.linea("jefe_gabinete", txt)


static func _va_a_perder(motor: MotorTurno) -> String:
	## El proyecto que la sala vota esta semana y casi seguro pierde: todavía se puede retirar (RetiroLey).
	var c := RetiroLey.cfg(motor.mod.tabla)
	if c.is_empty():
		return ""
	for x in motor.mod.tabla.sala():
		var pr := RetiroLey.prob(motor, String(x["carta_id"])) if bool(x["entra"]) else 1.0
		if pr >= 0.0 and pr < float(c["aviso_prob"]):
			return Idioma.t("«%s» se vota esta semana y tiene %s de aprobarse. Todavía puedes retirarlo en Congreso › Tabla y comisiones.") % [Idioma.t(String(x["titulo"])), Tema.pct(pr * 100.0)]
	return ""


static func _comision(motor: MotorTurno, id: String) -> Dictionary:
	for k in motor.mod.tabla.cfg().get("comisiones", []):
		if String(k["id"]) == id:
			return k
	return {}
