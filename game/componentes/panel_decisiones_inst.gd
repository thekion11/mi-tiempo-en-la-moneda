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
	if pend.is_empty():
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
				tx += "\n" + PanelRedes.texto_efectos(o["efectos"])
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
	return col
