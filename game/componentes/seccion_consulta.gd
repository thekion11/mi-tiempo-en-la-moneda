class_name SeccionConsulta
extends RefCounted
## Consulta de un ministro (P07-05): tarjeta con el ministro, su cartera y tres respuestas. Va arriba de los movimientos internos
## en gobierno. Solo presentación: todo lo decide MotorConsultas.


static func crear(motor: MotorTurno, ejecutar: Callable) -> Control:
	var mc := motor.mod.consultas
	var p := mc.pendiente()
	var v := FilasUI.col(6)
	v.name = "SeccionConsulta"
	v.add_child(Tema.etiqueta("CONSULTA DE TU GABINETE", 10, Tema.ORO, true))
	if p.is_empty():
		v.add_child(Tema.etiqueta("Ningún ministro te espera ahora. Cada pocas semanas uno te consulta algo de su cartera.", 12, Tema.TEXTO_SUAVE))
		return FilasUI.tarjeta(v)
	var mi: Dictionary = motor.catalogo_ministros.get(String(p["ministro"]), {})
	v.add_child(Tema.etiqueta(String(mi.get("alias", p["ministro"])), 14, Tema.TEXTO, true))
	var dicho := LineasPersonajes.texto(motor, String(p["ministro"]), "consulta")  # lo dice según su ánimo con tu gobierno
	if dicho != "":
		v.add_child(Tema.etiqueta("«%s»" % dicho, 12, Tema.TEXTO, true))
	v.add_child(Tema.etiqueta(Idioma.t("%s pide tu decisión sobre un proyecto de su cartera. Si no respondes antes de la semana %d, se da por pospuesto.") % [String(mi.get("cartera", "")), int(p["vence"]) + 1], 11, Tema.TEXTO_SUAVE))
	for o in motor.catalogo_leyes["consultas_ministros"]["opciones"]:
		var id := String(o["id"])
		var b := Tema.boton("%s\n%s" % [String(o["texto"]), String(o["detalle"])], Color("#0F3150"), Tema.TEXTO, 12, 52)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.set_meta("consulta", id)
		b.pressed.connect(func() -> void:
			Feedback.sonar("decision")
			ejecutar.call(mc.responder(id), Idioma.t("Respondiste: %s.") % String(o["texto"]).to_lower()))
		v.add_child(b)
	return FilasUI.tarjeta(v)
