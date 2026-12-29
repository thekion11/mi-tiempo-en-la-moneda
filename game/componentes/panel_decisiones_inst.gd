class_name PanelDecisionesInst
extends RefCounted
## Lo que las instituciones esperan que respondas (§IN, ritmo): el decreto que devolvió la Contraloría, la terna de una Corte de
## Apelaciones, el informe del Consejo Fiscal Autónomo y, si no lo respondiste en su pantalla, el reclamo ambiental o el fallo del
## TDLC. Para no sumar pantallas a la semana (ritmo de eventos), los tres primeros llegan como aviso breve y se responden aquí, con
## plazo; si vence, la institución sigue sin ti. Solo presentación: todo lo decide Nombramientos (TomaRazon, InstitucionesNuevas).


static func crear(motor: MotorTurno, al_cambiar: Callable, rearmar: Callable) -> Control:
	var col := FilasUI.col(8)
	col.name = "PanelDecisionesInst"
	var pend := motor.mod.nom.pendientes()
	var jz := _jueces(motor)
	if pend.is_empty():
		if jz != null:
			col.add_child(jz)
		return col
	col.add_child(Tema.etiqueta_corta(Idioma.t("TE TOCA RESPONDER"), 10, Tema.ORO, true))
	var ahora := motor.eventos.semana_abs()
	for e in pend:
		var v := FilasUI.col(6)
		v.add_child(Tema.etiqueta(Idioma.t(String(e["titulo"])), 14, Tema.TEXTO, true))
		var d := Tema.etiqueta(Idioma.t(String(e["descripcion"])), 12, Tema.TEXTO_SUAVE)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(d)
		var quedan := maxi(1, int(e["vence"]) - ahora + 1)
		v.add_child(Tema.etiqueta_corta(Idioma.t("Quedan %s para responder.") % Tema.cuantos(quedan, "semana", "semanas"), 11, Tema.ORO))
		var id := String(e["id"])
		var ops: Array = e["opciones"]
		for i in range(ops.size()):
			var o: Dictionary = ops[i]
			var tx := Idioma.t(String(o["texto"]))
			if not (o["efectos"] as Array).is_empty():
				tx += "\n" + PanelRedes.texto_efectos(o["efectos"], Bancadas.nombre_region(motor, String(e["region"])) if e.has("region") else "")
			var b := Tema.boton(tx, Tema.PANEL, Tema.TEXTO, 12, 52)
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.set_meta("decision_inst", "%s:%d" % [id, i])
			var idx := i
			b.pressed.connect(func() -> void:
				var r := motor.mod.nom.decidir(id, idx)
				Feedback.sonar("decision")
				if al_cambiar.is_valid():
					al_cambiar.call(Idioma.t("Respondiste.") if bool(r.get("ok", false)) else Razones.texto(r))
				rearmar.call())
			v.add_child(b)
		var t := FilasUI.tarjeta(v)
		col.add_child(t)
	if jz != null:
		col.add_child(jz)
	return col


static func _jueces(motor: MotorTurno) -> Control:
	## «Tus nombres en las Cortes»: a quién nombraste, dónde y cómo le fue (null si a nadie todavía). Los cuatro últimos.
	var l := InstitucionesNuevas.jueces(motor.mod.nom)
	if l.is_empty():
		return null
	var ev := InstitucionesNuevas.evento_def(motor, "terna_apelaciones")
	var v := FilasUI.col(4)
	v.add_child(Tema.etiqueta(Idioma.t("Tus nombres en las Cortes"), 14, Tema.TEXTO, true))
	for j in l.slice(-4):
		var nombre := InstitucionesNuevas.ternados(motor, ev, int(j["k"]))[int(j["op"])]
		v.add_child(Tema.etiqueta("%s · %s" % [nombre, Bancadas.nombre_region(motor, String(j["region"]))], 12, Tema.TEXTO, false, 600))
		if j.has("bien"):
			var f: Dictionary = ev["fallos"][int(j["op"])]["bien" if bool(j["bien"]) else "mal"]
			var tx := "%s: %s" % [Idioma.t(String(f["titulo"])), PanelRedes.texto_efectos(f["efectos"], Bancadas.nombre_region(motor, String(j["region"])))]
			v.add_child(Tema.etiqueta(tx, 11, Tema.bien() if bool(j["bien"]) else Tema.mal()))
		else:
			var faltan := maxi(1, int(j["sem"]) - motor.eventos.semana_abs())
			v.add_child(Tema.etiqueta(Idioma.t("Su primer fallo importante llega en %s.") % Tema.cuantos(faltan, "semana", "semanas"), 11, Tema.TEXTO_SUAVE))
	var t := FilasUI.tarjeta(v)
	t.name = "JuecesNombrados"
	return t
