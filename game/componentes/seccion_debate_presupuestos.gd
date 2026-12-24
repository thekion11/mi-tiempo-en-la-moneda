class_name SeccionDebatePresupuestos
extends RefCounted
## Debate de la Ley de Presupuestos dentro de la tarjeta de Gestión › Hacienda (docs/DISENO_SISTEMAS_V3.md §G, V3-26 y V3-27; dueño, 4-dic-2026:
## «por temas y ministerios … recomendaciones o simplemente relleno automático o manual … todo un debate que haga vivo el juego»).
## Reparto por partidas con «+» y «−», la demanda de la semana (ministro, oposición o comisión mixta) con Ceder o Mantener, el titular de prensa,
## la probabilidad de despacho y «Pedir la votación». Solo lee y llama a motor.mod.debate_lp.


static func llenar(col: VBoxContainer, motor: MotorTurno, avisar: Callable, al_cambio: Callable, semanas: int) -> void:
	var dlp := motor.mod.debate_lp
	var leyes := motor.catalogo_leyes
	var c: Dictionary = leyes["ley_presupuestos"]["debate"]
	var r := dlp.actual()
	var hacer := func(accion: String, a: String, b: String, ok_txt: String) -> void:
		var res: Dictionary = dlp.decidir(accion, a, b)
		avisar.call(Razones.texto(res) if not bool(res.get("ok", false)) else ok_txt)
		al_cambio.call()
	var nombre_o := String(leyes["ley_presupuestos"]["orientaciones"][String(r["orientacion"])]["nombre"])
	col.add_child(Tema.etiqueta(Idioma.t("En debate en el Congreso · orientación %s. %s: en la última se vota sola.") % [nombre_o.to_lower(), (Idioma.t("Queda 1 semana") if semanas == 1 else Idioma.t("Quedan %d semanas") % semanas)], 12, Tema.ORO))
	for id in c["orden"]:
		var fila := HBoxContainer.new()
		fila.name = "Partida_" + String(id)
		var pct := int(r["reparto"][id])
		var base := int(c["partidas"][id]["base"])
		var et := Tema.etiqueta("%s  %d %%%s" % [String(c["partidas"][id]["nombre"]), pct, "" if pct == base else " (%s%d)" % ["+" if pct > base else "−", absi(pct - base)]], 12, Tema.TEXTO)
		et.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		et.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		fila.add_child(et)
		var pid := String(id)
		if pid != "resto":
			var menos := Tema.boton("−", Tema.PANEL.lightened(0.1), Tema.TEXTO, 15, 44)
			menos.name = "Menos"
			menos.pressed.connect(func() -> void: hacer.call("mover", "resto", pid, Idioma.t("Fondos de %s pasan al resto del Estado.") % String(c["partidas"][pid]["nombre"]).to_lower()))
			fila.add_child(menos)
		var mas := Tema.boton("+", Tema.PANEL.lightened(0.1), Tema.TEXTO, 15, 44)
		mas.name = "Mas"
		mas.pressed.connect(func() -> void: hacer.call("mover", pid, _mayor(r, c, pid), Idioma.t("Más fondos para %s.") % String(c["partidas"][pid]["nombre"]).to_lower()))
		fila.add_child(mas)
		col.add_child(fila)
	var d := dlp.demanda_pendiente()
	if not d.is_empty():
		col.add_child(Tema.etiqueta(Idioma.t("Prensa: «%s»") % Idioma.t(String(d["titular"])), 11, Tema.TEXTO_SUAVE))
		col.add_child(Tema.etiqueta(Idioma.t(String(d["texto"])), 12, Tema.TEXTO))
		var fila_d := HBoxContainer.new()
		for acc in [["ceder", Idioma.t("Ceder")], ["mantener", Idioma.t("Mantener")]]:
			var b := Tema.boton(String(acc[1]), Tema.PANEL.lightened(0.12), Tema.TEXTO, 13, 48)
			b.name = "Demanda_" + String(acc[0])
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var ac := String(acc[0])
			b.pressed.connect(func() -> void: hacer.call(ac, "", "", Idioma.t("Cediste ante la demanda.") if ac == "ceder" else Idioma.t("Mantuviste tu proyecto.")))
			fila_d.add_child(b)
		col.add_child(fila_d)
	else:
		col.add_child(Tema.etiqueta("Ya respondiste la demanda de esta semana: la próxima llega en la siguiente.", 11, Tema.TEXTO_SUAVE))
	SeccionGlosas.llenar(col, motor, avisar, al_cambio)  # r17: glosas que piden las bancadas a cambio de votos
	col.add_child(Tema.etiqueta(Idioma.t("Despacho probable %s") % Tema.pct(dlp.prob_aprobacion() * 100.0), 12, Tema.TEXTO))
	var bv := Tema.boton("Pedir la votación", Tema.ORO, Tema.OCEANO, 14, 52)
	bv.name = "PedirVotacion"
	bv.pressed.connect(func() -> void:
		var res := dlp.decidir("votar")
		if not bool(res.get("ok", false)):
			avisar.call(Razones.texto(res))
		else:
			avisar.call(Idioma.t("Ley de Presupuestos %d: %s.") % [int(res["anio"]) + 1, Idioma.t("despachada") if bool(res["aprobada"]) else Idioma.t("rechazada, rige la del Ejecutivo con costo de capital")])
		al_cambio.call())
	col.add_child(bv)
	col.add_child(FilasUI.nota("Porcentajes del gasto del año entre paréntesis respecto de la base; cifras ilustrativas. Cada punto sobre la base mueve los indicadores de su sector al votarse."))


static func _mayor(r: Dictionary, c: Dictionary, salvo: String) -> String:
	var mejor := ""
	for id in c["orden"]:
		if String(id) != salvo and (mejor == "" or int(r["reparto"][id]) > int(r["reparto"][mejor])):
			mejor = String(id)
	return mejor
