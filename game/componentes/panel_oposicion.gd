class_name PanelOposicion
extends RefCounted
## Oposición activa (docs/DECISIONES.md §CS): tu postura, cuánto dura el periodo, las comisiones que presides, la mesa con el gobierno, la
## crítica de la semana, tu bancada y (§R11) fiscalizar, acusar, leyes alternativas y la alianza para la próxima elección. Va al comienzo de la pestaña «Congreso» mientras estás en la oposición. Solo presentación.
## §R13: ordenado en pestañas (Postura · Fiscalizar · Leyes · Alianza) bajo las primarias de tu partido, con los efectos en palabras (antes,
## «Gobierno ×1,40 · Capital ×0,70» y una pared de tarjetas).

const NOMBRES_IND := {"aprobacion": "Aprobación", "capital": "Capital", "cohesion": "Cohesión", "fiscal": "Fiscal", "rival": "Gobierno"}


const PESTANAS := [["postura", "Postura"], ["fiscalizar", "Fiscalizar"], ["leyes", "Leyes"], ["alianza", "Alianza"]]
static var pestana: String = "postura"


static func texto_efectos(efectos: Array) -> String:
	## «Capital +3 · el gobierno se desgasta 1 · Cohesión −1»: el indicador del gobierno rival va en palabras.
	var partes: Array[String] = []
	for ef in efectos:
		var d := float(ef["delta"])
		if String(ef["ind"]) == "rival":
			partes.append((Idioma.t("el gobierno se desgasta %s") if d < 0.0 else Idioma.t("el gobierno se fortalece %s")) % Tema.dec(absf(d)))
		else:
			partes.append("%s %s%s" % [Idioma.t(String(NOMBRES_IND.get(ef["ind"], ef["ind"]))), "+" if d >= 0.0 else "−", Tema.dec(absf(d))])
	return " · ".join(partes)


static func texto_resultado(accion: String, r: Dictionary) -> String:
	if not bool(r.get("ok", false)):
		return Razones.texto(r)
	if OposicionOfensiva.ACCIONES.has(accion):
		return PanelOposicionOfensiva.texto_resultado(accion, r)
	var hecho := {"postura": Idioma.t("Postura definida."), "duracion": Idioma.t("Duración definida."), "bancada": Idioma.t("Hecho.")}
	if hecho.has(accion):
		var ef: Array = r["efectos"]
		return String(hecho[accion]) + ((" " + texto_efectos(ef) + ".") if not ef.is_empty() else "")
	if accion == "comision":
		return Idioma.t("Conseguiste la presidencia de la comisión.") if bool(r["exito"]) else Idioma.t("La negociación fracasó: no conseguiste la comisión.")
	var cab := {"mesa": [Idioma.t("Hubo acuerdo:"), Idioma.t("La mesa fracasó:")], "criticar": [Idioma.t("La crítica caló:"), Idioma.t("La crítica se devolvió:")]}
	return "%s %s." % [String(cab[accion][0 if bool(r["exito"]) else 1]), texto_efectos(r["efectos"])]


static func crear(motor: MotorTurno, al_cambiar: Callable) -> Control:
	var col := FilasUI.col(8)
	col.name = "PanelOposicion"
	var cfg: Dictionary = motor.catalogo_leyes["oposicion_activa"]
	var v := motor.oposicion.vista()
	var hacer := func(accion: String, id: String) -> void:
		var r := motor.oposicion.actuar(accion, id)
		Feedback.sonar("decision")
		if al_cambiar.is_valid():
			al_cambiar.call(texto_resultado(accion, r))
	var boton := func(titulo: String, detalle: String, accion: String, id: String, marcado: bool = false) -> Button:
		var ver := motor.oposicion.verificar(accion, id)
		var ok := bool(ver["ok"])
		var b := Tema.boton("%s\n%s" % [titulo, detalle], Tema.ORO if marcado else FilasUI.HONDO, Tema.TINTA if marcado else Tema.TEXTO, 12, 52)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.disabled = not ok and not marcado
		b.accessibility_name = titulo  # §R11: el lector de pantalla dice la acción y, si no se puede, por qué
		b.accessibility_description = detalle if ok or marcado else "%s %s" % [detalle, Razones.texto(ver)]
		if b.disabled:
			b.tooltip_text = Razones.texto(ver)
		b.set_meta("accion", accion + ":" + id)
		b.set_meta("marcado", marcado)
		if ok:
			b.pressed.connect(hacer.bind(accion, id))
		return b
	col.add_child(FilasUI.titulo("Tu oposición"))
	col.add_child(FilasUI.nota(Idioma.t("Quedan %s de oposición. Probabilidad de que una negociación resulte: %s.") % [Tema.cuantos(int(v["semanas_restantes"]), "semana", "semanas"), Tema.pct(100.0 * float(v["prob_negociar"]))]))
	var pri := TarjetaPrimarias.crear(motor)  # §R13: lo que está en juego al final de la oposición, siempre a la vista
	if pri != null:
		col.add_child(pri)
	var secciones := {}
	for t in PESTANAS:
		var sc := FilasUI.col(8)
		sc.name = "Pestana_" + String(t[0])
		secciones[t[0]] = sc
	var ofe := PanelOposicionOfensiva.tarjetas(motor, boton)  # §R11: fiscalizar, acusar, leyes alternativas y alianza
	var sin := motor.legal.sin_congreso()  # época sin Congreso (§FD): sin comisiones, bancada, fiscalización ni leyes
	_postura(secciones["postura"], motor, cfg, v, boton, sin)
	for k in ["fiscalizar", "leyes"]:
		if ofe.has(k):
			secciones[k].add_child(ofe[k])
	if not sin:
		secciones["fiscalizar"].add_child(_comisiones(cfg, v, boton))
		secciones["leyes"].add_child(_mesa(cfg, v, boton))
	for k in ["legado", "alianza"]:
		if ofe.has(k):
			secciones["alianza"].add_child(ofe[k])
	var activas: Array = PESTANAS.filter(func(t: Array) -> bool: return (secciones[t[0]] as Control).get_child_count() > 0)
	if not activas.any(func(t: Array) -> bool: return t[0] == pestana):
		pestana = String(activas[0][0]) if not activas.is_empty() else "postura"
	var fila := HBoxContainer.new()
	fila.name = "PestanasOposicion"
	fila.add_theme_constant_override("separation", 6)
	var botones: Array[Button] = []
	for t in activas:
		var b := Tema.boton(Idioma.t(String(t[1])), Tema.ORO if pestana == t[0] else Tema.PANEL, Tema.TINTA if pestana == t[0] else Tema.TEXTO, 12, 44)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		b.set_meta("pestana", String(t[0]))
		botones.append(b)
		fila.add_child(b)
	var marcar := func() -> void:
		for b in botones:
			var es := String(b.get_meta("pestana")) == pestana
			b.add_theme_stylebox_override("normal", Tema.caja(Tema.ORO if es else Tema.PANEL, 12))
			b.add_theme_color_override("font_color", Tema.TINTA if es else Tema.TEXTO)
		for k in secciones:
			(secciones[k] as Control).visible = String(k) == pestana
	for b in botones:
		b.pressed.connect(func() -> void:
			pestana = String(b.get_meta("pestana"))
			marcar.call())
	if activas.size() > 1:
		col.add_child(fila)
	else:
		fila.free()
	for t in PESTANAS:
		col.add_child(secciones[t[0]])
	marcar.call()
	return col


static func _postura(sc: VBoxContainer, motor: MotorTurno, cfg: Dictionary, v: Dictionary, boton: Callable, sin: bool) -> void:
	## Pestaña Postura: tu postura (en palabras), la duración (solo al principio), la crítica de la semana y tu bancada.
	var c_post := FilasUI.col(6)
	c_post.add_child(Tema.etiqueta_corta(Idioma.t("POSTURA"), 10, Tema.ORO, true))
	for p in cfg["posturas"]:
		var es := String(p["id"]) == String(v["postura"])
		var costo := "" if String(v["postura"]) == "" or es else Idioma.t(" · cambiar cuesta %s de capital") % Tema.dec(float(cfg["costo_cambio_postura"]), 0)
		c_post.add_child(boton.call(Idioma.t(String(p["nombre"])) + (Idioma.t(" (la tuya)") if es else ""), "%s%s" % [Idioma.t(String(p["descripcion"])), costo], "postura", String(p["id"]), es))
	sc.add_child(FilasUI.tarjeta(c_post))
	if motor.estado.turno_actual <= int(cfg["semanas_para_elegir_duracion"]):
		var c_dur := FilasUI.col(6)
		c_dur.add_child(Tema.etiqueta_corta(Idioma.t("DURACIÓN"), 10, Tema.ORO, true))
		for id in cfg["duraciones"]:
			var d: Dictionary = cfg["duraciones"][id]
			var s := int(d["semanas"])
			var jugadas := PreviaCiclos.semanas_oposicion(motor, s)  # sin salto de calendario, las últimas pasan a la etapa previa corta
			var det := Idioma.t("%d semanas antes de la próxima campaña") % s if jugadas >= s else Idioma.t("%d semanas de oposición + %d de etapa previa antes de la próxima campaña") % [jugadas, s - jugadas]
			c_dur.add_child(boton.call(Idioma.t(String(d["nombre"])), det, "duracion", String(id), s == motor.oposicion.semanas()))  # la elegida (o la de por omisión)
		sc.add_child(FilasUI.tarjeta(c_dur))
	var c_cri := FilasUI.col(6)
	c_cri.add_child(Tema.etiqueta_corta(Idioma.t("CRITICAR AL GOBIERNO (UNA VEZ POR SEMANA)"), 10, Tema.ORO, true))
	for t in cfg["criticar"]["temas"]:
		c_cri.add_child(boton.call(Idioma.t(String(t["nombre"])), Idioma.t("%s · %d %% de riesgo") % [texto_efectos(t["efectos"]), roundi(100.0 * float(t["riesgo"]))], "criticar", String(t["id"])))
	if motor.estado.ind("rival") >= float(cfg["criticar"]["rival_fuerte"]):
		c_cri.add_child(FilasUI.nota(Idioma.t("El gobierno está fuerte: criticar ahora tiene el doble de riesgo.")))
	sc.add_child(FilasUI.tarjeta(c_cri))
	if sin:
		return
	var c_ban := FilasUI.col(6)
	c_ban.add_child(Tema.etiqueta_corta(Idioma.t("TU BANCADA (UNA VEZ POR SEMANA)"), 10, Tema.ORO, true))
	for b in cfg["bancada"]:
		var costo_b := float(b["costo_capital"])
		c_ban.add_child(boton.call(Idioma.t(String(b["nombre"])), "%s%s" % [texto_efectos(b["efectos"]), (Idioma.t(" · cuesta %s de capital") % Tema.dec(costo_b, 0)) if costo_b > 0.0 else ""], "bancada", String(b["id"])))
	sc.add_child(FilasUI.tarjeta(c_ban))


static func _comisiones(cfg: Dictionary, v: Dictionary, boton: Callable) -> Control:
	var c_com := FilasUI.col(6)
	c_com.add_child(Tema.etiqueta_corta(Idioma.t("COMISIONES (%d DE %d)") % [(v["comisiones"] as Array).size(), int(cfg["max_comisiones"])], 10, Tema.ORO, true))
	for c in cfg["comisiones"]:
		var tuya := (v["comisiones"] as Array).has(String(c["id"]))
		c_com.add_child(boton.call(Idioma.t(String(c["nombre"])) + (Idioma.t(" (la presides)") if tuya else ""), "%s%s" % [Idioma.t(String(c["descripcion"])), "" if tuya else Idioma.t(" Negociarla cuesta %s de capital.") % Tema.dec(float(cfg["costo_comision"]), 0)], "comision", String(c["id"]), tuya))
	return FilasUI.tarjeta(c_com)


static func _mesa(cfg: Dictionary, v: Dictionary, boton: Callable) -> Control:
	var c_mesa := FilasUI.col(6)
	c_mesa.add_child(Tema.etiqueta_corta(Idioma.t("MESA CON EL GOBIERNO (QUEDAN %d)") % int(v["mesas_restantes"]), 10, Tema.ORO, true))
	for o in cfg["mesa"]["opciones"]:
		c_mesa.add_child(boton.call(Idioma.t(String(o["nombre"])), texto_efectos(o["efectos"]), "mesa", String(o["id"])))
	c_mesa.add_child(FilasUI.nota(Idioma.t("Si fracasa: %s.") % texto_efectos(cfg["mesa"]["mal"])))
	return FilasUI.tarjeta(c_mesa)
