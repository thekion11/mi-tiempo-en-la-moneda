class_name PanelInscripcion
extends RefCounted
## Inscripción de candidaturas parlamentarias de la etapa previa (docs/DECISIONES.md §DZ; sim/etapa_previa.gd). Va al comienzo de la
## pestaña «Congreso» mientras dura la etapa previa: una fila por región con sus candidaturas (mujeres y hombres) y el tope legal,
## la cuota de género nacional (ningún sexo sobre el 60 %) y el cierre del Servel. Solo presentación: todo pasa por motor.mod.previa.


static func _nombres(motor: MotorTurno) -> Dictionary:
	var n := {}
	for r in motor.regiones.catalogo:
		n[String(r["id"])] = NombreRegion.largo(String(r["nombre"]))
	return n


static func texto_cuota(c: Dictionary, tope: float) -> String:
	## «Cuota de género: 20 mujeres y 18 hombres (53 % el sexo mayoritario; tope 60 %) · cumple».
	if int(c["total"]) == 0:
		return Idioma.t("Aún no inscribes candidaturas.")
	var mayor := 100.0 * float(maxi(int(c["mujeres"]), int(c["hombres"]))) / float(c["total"])
	return Idioma.t("Cuota de género: %d M y %d H, mayoría %s (tope %s) · %s") % [int(c["mujeres"]), int(c["hombres"]),
		Tema.pct(mayor), Tema.pct(100.0 * tope), Idioma.t("cumple") if bool(c["ok"]) else Idioma.t("NO CUMPLE: si cierra así, el Servel rechaza todas tus candidaturas")]


static func crear(motor: MotorTurno, al_cambiar: Callable) -> Control:
	var pv := motor.mod.previa
	var v := pv.vista()
	var col := FilasUI.col(8)
	col.name = "PanelInscripcion"
	var aviso := func(r: Dictionary, hecho: String) -> void:
		Feedback.sonar("decision")
		if al_cambiar.is_valid():
			al_cambiar.call(hecho if bool(r.get("ok", false)) else Razones.texto(r))
	col.add_child(FilasUI.titulo("Candidaturas parlamentarias"))
	var cierre := Idioma.t("La inscripción cierra el 18 de agosto (semana %d de %d de la etapa previa).") % [int(v["ultima_inscripcion"]), int(v["semanas"])]
	if not bool(v["abierta"]):
		cierre = Idioma.t("La inscripción ya cerró.") + (Idioma.t(" El Servel rechazó tus candidaturas por no cumplir la cuota de género: tu partido no tendrá escaños propios.") if bool(v["rechazada"]) else Idioma.t(" Tus listas quedaron inscritas."))
	col.add_child(Tema.etiqueta(Idioma.t("%s Por región puedes inscribir hasta los escaños a elegir más uno por distrito (Ley 18.700). Una región sin candidatos no te da escaños propios; una lista completa suma algo de voto.") % cierre, 11, Tema.TEXTO_SUAVE))
	col.add_child(FilasUI.nota("Cifras ilustrativas"))  # #196
	var cuota := Tema.etiqueta(texto_cuota(v["cuota"], float(pv.cfg()["cuota_max_sexo"])), 12, Tema.TEXTO if bool(v["cuota"]["ok"]) else Tema.mal())
	cuota.name = "Cuota"
	col.add_child(cuota)
	if bool(v["abierta"]) and not (v["sin_inscribir"] as Array).is_empty():
		var todas := Tema.boton(Idioma.t("Listas completas en %s") % Tema.cuantos((v["sin_inscribir"] as Array).size(), Idioma.t("región más"), Idioma.t("regiones más")), Tema.ORO, Tema.TINTA, 13, 48)
		todas.name = "InscribirTodas"
		todas.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		todas.pressed.connect(func() -> void:
			var n := pv.inscribir_todas()
			aviso.call({"ok": true}, Idioma.t("Inscribiste %s, con mitad de mujeres y mitad de hombres.") % Tema.cuantos(n, Idioma.t("lista completa"), Idioma.t("listas completas"))))
		col.add_child(todas)
	var nombres := _nombres(motor)
	var filas := FilasUI.col(6)
	for rid in pv.regiones():
		var id := String(rid)
		var l := pv.lista(id)
		var mu := int(l.get("m", 0))
		var ho := int(l.get("h", 0))
		var tope := pv.cupo_max(id)
		var fila := HBoxContainer.new()
		fila.name = "Region_" + id
		fila.add_theme_constant_override("separation", 6)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 0)
		var detalle := Idioma.t("sin lista") if mu + ho == 0 else "%d M · %d H" % [mu, ho]
		for et in [Tema.etiqueta_corta(String(nombres.get(id, id)), 13, Tema.TEXTO, true), Tema.etiqueta_corta(Idioma.t("%s · tope %d") % [detalle, tope], 11, Tema.TEXTO_SUAVE if mu + ho > 0 else Tema.mal())]:
			et.clip_text = true  # nombres largos («Metropolitana de Santiago») se cortan con puntos suspensivos y no ensanchan el panel
			et.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			info.add_child(et)
		fila.add_child(info)
		if bool(v["abierta"]):
			for par in [["+M", mu + 1, ho, Idioma.t("Sumaste una candidata")], ["+H", mu, ho + 1, Idioma.t("Sumaste un candidato")]]:
				var b := Tema.boton(String(par[0]), FilasUI.HONDO, Tema.TEXTO, 13, 44)
				b.custom_minimum_size.x = 46
				b.disabled = mu + ho >= tope
				b.pressed.connect(func() -> void: aviso.call(pv.inscribir(id, int(par[1]), int(par[2])), Idioma.t("%s en %s.") % [String(par[3]), String(nombres.get(id, id))]))
				fila.add_child(b)
			var completa := mu + ho == 0
			var bl := Tema.boton(Idioma.t("Completa") if completa else Idioma.t("Retirar"), Tema.ORO if completa else FilasUI.HONDO, Tema.TINTA if completa else Tema.TEXTO, 12, 44)
			bl.custom_minimum_size.x = 76
			var lc := pv.lista_completa(id)
			bl.pressed.connect(func() -> void:
				if completa:
					aviso.call(pv.inscribir(id, int(lc["m"]), int(lc["h"])), Idioma.t("Lista completa en %s.") % String(nombres.get(id, id)))
				else:
					aviso.call(pv.inscribir(id, 0, 0), Idioma.t("Retiraste la lista de %s.") % String(nombres.get(id, id))))
			fila.add_child(bl)
		filas.add_child(fila)
	col.add_child(FilasUI.tarjeta(filas))
	col.add_child(FilasUI.nota("Las cartas que juegues en la etapa previa preparan la lista de la región que elijas en el mapa (sin promesa de campaña): suben su voto hasta un tope y su aprobación, que se diluye cada semana si no sigues trabajando (ilustrativo)."))
	return col
