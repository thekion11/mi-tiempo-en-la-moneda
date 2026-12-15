class_name PanelPartido
extends RefCounted
## Partido estructurado de la etapa previa (docs/DECISIONES.md §EB; sim/partido_estructura.gd): estilo de la directiva central, militancia
## y cabeza de lista por región. Solo presentación: todo pasa por motor.mod.partido.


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
			var b := Tema.boton("%s · %s" % [String(dirs[k]["nombre"]), String(dirs[k]["detalle"])], Color("#0F3150"), Tema.TEXTO, 12, 48)
			b.name = "Directiva_" + String(k)
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.pressed.connect(func() -> void: hacer.call("directiva", "", String(k), Idioma.t("Elegiste la %s.") % String(dirs[k]["nombre"]).to_lower()))
			col.add_child(b)
	var figs: Dictionary = cfg["figuras"]
	var nombres := {}
	for r in motor.regiones.catalogo:
		nombres[String(r["id"])] = NombreRegion.largo(String(r["nombre"]))
	var filas := FilasUI.col(6)
	for rid in motor.mod.previa.regiones():
		var id := String(rid)
		if motor.mod.previa.lista(id).is_empty():
			continue
		var actual := po.figura(id)
		var fila := HBoxContainer.new()
		fila.name = "Figura_" + id
		fila.add_theme_constant_override("separation", 4)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for et in [Tema.etiqueta_corta(String(nombres.get(id, id)), 13, Tema.TEXTO, true), Tema.etiqueta_corta(String(figs[actual]["nombre"]) if actual != "" else Idioma.t("sin cabeza de lista"), 11, Tema.TEXTO_SUAVE)]:
			et.clip_text = true
			et.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			info.add_child(et)
		fila.add_child(info)
		if abierta:
			for par in [["local", Idioma.t("Local")], ["nacional", Idioma.t("Rostro")], ["dirigente", Idioma.t("Dirig.")]]:
				var tipo := String(par[0])
				var b := Tema.boton(String(par[1]), Tema.ORO if actual == tipo else Color("#0F3150"), Tema.TINTA if actual == tipo else Tema.TEXTO, 12, 44)
				b.custom_minimum_size.x = 62
				b.disabled = actual == tipo
				b.pressed.connect(func() -> void: hacer.call("figura", id, tipo, Idioma.t("%s encabeza la lista de %s.") % [String(figs[tipo]["nombre"]), String(nombres.get(id, id))]))
				fila.add_child(b)
		filas.add_child(fila)
	if filas.get_child_count() > 0:
		col.add_child(Tema.etiqueta(Idioma.t("Cabeza de lista por región (rostros nacionales: hasta %d, cuestan capital):") % int(cfg["max_rostros_nacionales"]), 12, Tema.TEXTO))
		col.add_child(FilasUI.tarjeta(filas))
	return col
