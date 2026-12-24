class_name PanelPartido
extends RefCounted
## Partido estructurado de la etapa previa (docs/DECISIONES.md §EB; sim/partido_estructura.gd): estilo de la directiva central y militancia
## (el cabeza de lista por región se elige en PanelInscripcion desde la ronda 12). Solo presentación: todo pasa por motor.mod.partido.


static func crear(motor: MotorTurno, al_cambiar: Callable) -> Control:
	var po := motor.mod.partido
	var col := FilasUI.col(6)
	col.name = "PanelPartido"
	if not po.activa():
		return col
	var cfg := po.cfg()
	var v := po.vista()
	var abierta := motor.mod.previa.inscripcion_abierta()
	var hacer := func(accion: String, region: String, valor: String, hecho: String) -> void:
		var r := po.actuar(accion, region, valor)
		Feedback.sonar("decision")
		if al_cambiar.is_valid():
			al_cambiar.call(hecho if bool(r.get("ok", false)) else Razones.texto(r))
	col.add_child(FilasUI.titulo("Tu partido"))
	var mil := Tema.etiqueta(Idioma.t("%s militantes; crecen cada semana con tu aprobación hasta la elección y suman algo de voto a tus listas. Tras la elección, el Estado aporta por cada voto (en capital).") % Tema.miles(int(v["militantes"])), 11, Tema.TEXTO_SUAVE)
	mil.name = "Militancia"
	col.add_child(mil)
	col.add_child(FilasUI.nota("Cifras ilustrativas"))  # #196
	var dirs: Dictionary = cfg["directivas"]
	if String(v["directiva"]) != "":
		col.add_child(Tema.etiqueta("%s: %s" % [String(dirs[v["directiva"]]["nombre"]), String(dirs[v["directiva"]]["detalle"])], 12, Tema.TEXTO))
	elif abierta:
		col.add_child(Tema.etiqueta("Elige el estilo de la directiva central (una vez):", 12, Tema.TEXTO))
		for k in dirs:
			var b := Tema.boton("%s · %s" % [String(dirs[k]["nombre"]), String(dirs[k]["detalle"])], FilasUI.HONDO, Tema.TEXTO, 12, 48)
			b.name = "Directiva_" + String(k)
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.pressed.connect(func() -> void: hacer.call("directiva", "", String(k), Idioma.t("Elegiste la %s.") % String(dirs[k]["nombre"]).to_lower()))
			col.add_child(b)
	if motor.mod.previa.hay_previa():  # R12: el cabeza de lista se elige en la fila de cada región de las candidaturas parlamentarias
		col.add_child(Tema.etiqueta(Idioma.t("Rostros nacionales en tus listas: %d de %d. El cabeza de lista se elige en cada región de las candidaturas parlamentarias.") % [int(v["rostros"]), int(cfg["max_rostros_nacionales"])], 11, Tema.TEXTO_SUAVE))
	return col
