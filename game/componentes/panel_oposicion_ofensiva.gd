class_name PanelOposicionOfensiva
extends RefCounted
## §R11: la parte ofensiva de «Tu oposición» (OposicionOfensiva): fiscalizar y acusar, leyes alternativas y la alianza para la próxima
## elección. Cada botón dice qué cuesta, qué probabilidad tiene y qué arriesga. Solo presentación; las cifras vienen de
## data/leyes.json › oposicion_ofensiva. La usa PanelOposicion, que le pasa su fábrica de botones.


static func texto_resultado(accion: String, r: Dictionary) -> String:
	## Aviso tras actuar: qué pasó y con qué efectos («La interpelación golpeó al ministro: Gobierno −3 · Aprobación +1.»).
	var ef := PanelOposicion.texto_efectos(r["efectos"])
	var ok := bool(r["exito"])
	match accion:
		"fiscalizar":
			var cab := Idioma.t("Hallazgo: la respuesta del gobierno deja antecedentes.") if ok else Idioma.t("La respuesta no trajo nada nuevo.")
			return cab + ((" " + ef + ".") if ef != "" else "")
		"investigadora":
			return (Idioma.t("La comisión investigadora reunió antecedentes: %s.") if ok else Idioma.t("La comisión investigadora no llegó a nada: %s.")) % ef
		"interpelar":
			return (Idioma.t("La interpelación golpeó al ministro: %s.") if ok else Idioma.t("El ministro salió airoso de la interpelación: %s.")) % ef
		"acusar":
			var d: Dictionary = r.get("detalle", {})
			if ok:
				return Idioma.t("El Senado aprobó la acusación: el ministro queda destituido. %s.") % ef
			if bool(d.get("camara", false)):
				return Idioma.t("La Cámara aprobó la acusación, pero el Senado la rechazó: %s.") % ef
			return Idioma.t("La Cámara rechazó la acusación y el gobierno sale fortalecido: %s.") % ef
		"ley_alt":
			return (Idioma.t("Tu ley alternativa entró al debate: %s.") if ok else Idioma.t("Tu ley alternativa pasó sin pena ni gloria: %s.")) % ef
		"alianza":
			return (Idioma.t("Alianza sellada: %s.") if ok else Idioma.t("Primarias muy reñidas: ganaste, pero el partido quedó dividido. %s.")) % ef
	return ef


static func _costo(c: float) -> String:
	return Idioma.t("cuesta %s de capital") % Tema.num(c) if c > 0.0 else Idioma.t("sin costo")


static func tarjetas(motor: MotorTurno, boton: Callable) -> Dictionary:
	## Tarjetas de la oposición ofensiva por pestaña (§R13): {legado, fiscalizar, leyes, alianza}; sin fiscalizar ni leyes en una época sin
	## Congreso y vacío si los datos no traen la sección. boton(titulo, detalle, accion, id, marcado) -> Button.
	var res := {}
	var c := OposicionOfensiva.cfg(motor)
	if c.is_empty():
		return res
	var v: Dictionary = motor.oposicion.vista()["ofensiva"]
	var st := motor.oposicion.estado_periodo()
	var vt: Dictionary = v["votos"]
	var sin := motor.legal.sin_congreso()
	# Legado para la próxima campaña.
	var lg := float(v["legado"])
	var c_leg := FilasUI.col(4)
	c_leg.add_child(Tema.etiqueta_corta(Idioma.t("PARA LA PRÓXIMA CAMPAÑA"), 10, Tema.ORO, true))
	var t_leg := Tema.etiqueta(Idioma.t("Tu oposición deja %s puntos de voto para el primer día de la campaña (leyes alternativas y alianza; tope %s).") % [Tema.dec_signo(lg), Tema.num(float(c["legado_tope"]))] if absf(lg) >= 0.05 else Idioma.t("Todavía no dejas votos para la próxima campaña: las leyes alternativas y la alianza los dejan (tope %s).") % Tema.num(float(c["legado_tope"])), 12, Tema.TEXTO)
	t_leg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c_leg.add_child(t_leg)
	res["legado"] = FilasUI.tarjeta(c_leg)
	if not sin:
		# Fiscalizar, investigar, interpelar, acusar.
		var c_fis := FilasUI.col(6)
		c_fis.add_child(Tema.etiqueta_corta(Idioma.t("FISCALIZAR Y ACUSAR"), 10, Tema.ORO, true))
		var t_fis := Tema.etiqueta(Idioma.t("Antecedentes reunidos: %d de %d. Cuentas con %d diputados y %d senadores: tu bancada y el %s del resto de la oposición.") % [int(v["evidencia"]), int(c["evidencia_max"]), int(vt["dip"]), int(vt["sen"]), Tema.pct_frac(float(v["disposicion"]))], 12, Tema.TEXTO)
		t_fis.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		c_fis.add_child(t_fis)
		for t in c["fiscalizar"]["temas"]:
			var p := OposicionOfensiva.prob(motor, st, "fiscalizar", String(t["id"]))
			c_fis.add_child(boton.call(Idioma.t(String(t["nombre"])), Idioma.t("%s %s de hallazgo (+%d antecedentes) · %s · una vez por semana") % [Idioma.t(String(t["descripcion"])), Tema.pct_frac(p), int(t["evidencia"]), _costo(float(c["fiscalizar"]["costo"]))], "fiscalizar", String(t["id"])))
		var inv: Dictionary = c["investigadora"]
		c_fis.add_child(boton.call(Idioma.t(String(inv["nombre"])), Idioma.t("%s %s de éxito · %s · necesita dos quintos de la Cámara") % [Idioma.t(String(inv["descripcion"])), Tema.pct_frac(OposicionOfensiva.prob(motor, st, "investigadora", "")), _costo(float(inv["costo"]))], "investigadora", ""))
		var itp: Dictionary = c["interpelacion"]
		c_fis.add_child(boton.call(Idioma.t(String(itp["nombre"])), Idioma.t("%s %s de éxito con tus antecedentes · %s · necesita un tercio de la Cámara") % [Idioma.t(String(itp["descripcion"])), Tema.pct_frac(OposicionOfensiva.prob(motor, st, "interpelar", "")), _costo(float(itp["costo"]))], "interpelar", ""))
		var acu: Dictionary = c["acusacion"]
		var pc: Dictionary = v["prob_camaras"]
		c_fis.add_child(boton.call(Idioma.t(String(acu["nombre"])), Idioma.t("%s Cámara %s · Senado %s · %s · necesita %d antecedentes; una por periodo") % [Idioma.t(String(acu["descripcion"])), Tema.pct_frac(float(pc["camara"])), Tema.pct_frac(float(pc["senado"])), _costo(float(acu["costo"])), int(acu["evidencia_min"])], "acusar", ""))
		c_fis.add_child(FilasUI.nota(Idioma.t("Si la acusación cae en la Cámara: %s.") % PanelOposicion.texto_efectos(acu["camara_rechaza"])))
		res["fiscalizar"] = FilasUI.tarjeta(c_fis)
		# Leyes alternativas.
		var la: Dictionary = c["ley_alternativa"]
		var hechas: Array = v["leyes"]
		var c_ley := FilasUI.col(6)
		c_ley.add_child(Tema.etiqueta_corta(Idioma.t("LEYES ALTERNATIVAS (%d DE %d)") % [hechas.size(), int(la["max_por_periodo"])], 10, Tema.ORO, true))
		for t in la["temas"]:
			var tuya := hechas.has(String(t["id"]))
			var det := Idioma.t("%s %s de entrar al debate · deja +%s para la próxima campaña · %s") % [Idioma.t(String(t["descripcion"])), Tema.pct_frac(OposicionOfensiva.prob(motor, st, "ley_alt", String(t["id"]))), Tema.dec(float(t["programa"])), _costo(float(la["costo"]))]
			c_ley.add_child(boton.call(Idioma.t(String(t["nombre"])) + (Idioma.t(" (presentada)") if tuya else ""), det, "ley_alt", String(t["id"]), tuya))
		res["leyes"] = FilasUI.tarjeta(c_ley)
	# Alianza para la próxima elección.
	var al: Dictionary = c["alianza"]
	var c_ali := FilasUI.col(6)
	c_ali.add_child(Tema.etiqueta_corta(Idioma.t("ALIANZA PARA LA PRÓXIMA ELECCIÓN"), 10, Tema.ORO, true))
	if motor.estado.turno_actual < int(al["desde_semana"]):
		c_ali.add_child(FilasUI.nota(Idioma.t("Los pactos se conversan desde la semana %d.") % int(al["desde_semana"])))
	for o in al["opciones"]:
		var elegida := String(v["alianza"]) == String(o["id"])
		var riesgo := (Idioma.t(" · %s de salir bien; si no: %s de voto") % [Tema.pct_frac(OposicionOfensiva.prob(motor, st, "alianza", String(o["id"]))), Tema.dec_signo(float(o.get("mal_huella", 0.0)))]) if o.has("prob") else ""
		var det := Idioma.t("%s Voto en la próxima campaña %s · %s%s") % [Idioma.t(String(o["descripcion"])), Tema.dec_signo(float(o["huella"])), PanelOposicion.texto_efectos(o["efectos"]), riesgo]
		c_ali.add_child(boton.call(Idioma.t(String(o["nombre"])) + (Idioma.t(" (la tuya)") if elegida else ""), det, "alianza", String(o["id"]), elegida))
	res["alianza"] = FilasUI.tarjeta(c_ali)
	return res
