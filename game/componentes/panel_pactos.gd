class_name PanelPactos
extends RefCounted
## Pactos electorales de la etapa previa (docs/DECISIONES.md §EA; sim/etapa_previa.gd): lista común con hasta dos partidos ficticios
## afines de data/coalicion.json, firmada hasta el cierre de inscripción. Solo presentación: todo pasa por motor.mod.previa.


static func crear(motor: MotorTurno, al_cambiar: Callable) -> Control:
	var pv := motor.mod.previa
	var cfg: Dictionary = motor.catalogo_leyes.get("pactos_electorales", {})
	var col := FilasUI.col(6)
	col.name = "PanelPactos"
	if not bool(cfg.get("activo", false)):
		return col
	var pacto := pv.pacto()
	col.add_child(FilasUI.titulo("Pacto electoral"))
	col.add_child(Tema.etiqueta(Idioma.t("Lista común con hasta %d partidos afines: sus votos se suman a tu lista en cada región y el reparto interno sigue el D'Hondt. Sus electos votan con tu bancada.") % int(cfg["max_aliados"]), 11, Tema.TEXTO_SUAVE))
	col.add_child(FilasUI.nota("Aporte de los aliados: cifra ilustrativa"))  # #196
	var abierta := pv.inscripcion_abierta()
	var filas := FilasUI.col(6)
	var ids: Array = motor.coalicion.partidos.keys()
	ids.sort_custom(func(a, b) -> bool: return pv.distancia(String(a)) < pv.distancia(String(b)))
	for pid in ids:
		var id := String(pid)
		var en := pacto.has(id)
		var ok := pv.verificar_pacto(id, not en)
		if not en and String(ok.get("razon", "")) in ["pacto_lejano", "partido_invalido"]:
			continue
		var p: Dictionary = motor.coalicion.partidos[id]
		var fila := HBoxContainer.new()
		fila.name = "Pacto_" + id
		fila.add_theme_constant_override("separation", 6)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for et in [Tema.etiqueta_corta(String(p["nombre"]), 13, Tema.TEXTO, true),
				Tema.etiqueta_corta(Idioma.t("%d diputados · +%s de voto · %s") % [int(p["escanos_camara"]), Tema.pct(pv.aporte(id)), Idioma.t("en tu pacto") if en else Idioma.t("afín")], 11, Tema.TEXTO_SUAVE)]:
			et.clip_text = true
			et.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			info.add_child(et)
		fila.add_child(info)
		if abierta:
			var b := Tema.boton(Idioma.t("Dejar") if en else Idioma.t("Firmar"), Color("#0F3150") if en else Tema.ORO, Tema.TEXTO if en else Tema.TINTA, 12, 44)
			b.custom_minimum_size.x = 76
			b.disabled = not bool(ok.get("ok", false))
			b.pressed.connect(func() -> void:
				var r := pv.pactar(id, not en)
				Feedback.sonar("decision")
				if al_cambiar.is_valid():
					al_cambiar.call((Idioma.t("Firmaste un pacto con %s.") if not en else Idioma.t("Dejaste el pacto con %s.")) % String(p["nombre"]) if bool(r.get("ok", false)) else Razones.texto(r)))
			fila.add_child(b)
		filas.add_child(fila)
	if filas.get_child_count() == 0:
		col.add_child(FilasUI.nota("Ningún partido está lo bastante cerca de tu ideología para una lista común."))
	else:
		col.add_child(FilasUI.tarjeta(filas))
	return col
