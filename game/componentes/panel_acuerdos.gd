class_name PanelAcuerdos
extends RefCounted
## Acuerdos comerciales (V3-13, V3-14, P07-08): sección «Acuerdos» del panel del mundo. Propuesta abierta de un país (aceptar o rechazar),
## negociación en curso, acuerdos vigentes (con capítulos para modernizar) y acuerdos por negociar. Solo presentación: decide MotorAcuerdos.


static func texto_resultado(r: Dictionary, que: String) -> String:
	if not bool(r.get("ok", false)):
		return Razones.texto(r)
	if que == "rechazar":
		return Idioma.t("Rechazaste la propuesta: la relación con ese país baja un poco.")
	return Idioma.t("Negociación abierta: termina la semana %d y después la ratifica el Congreso.") % int(r["fin"]) if r.has("fin") else Idioma.t("Propuesta aceptada: empieza la negociación.")


static func crear(col: VBoxContainer, motor: MotorTurno, avisar: Callable) -> void:
	var ac := motor.mod.acuerdos
	var cfg: Dictionary = motor.catalogo_leyes["acuerdos"]
	var gob := motor.estado.etapa == "gobierno"
	col.add_child(Tema.etiqueta(Idioma.t("Negociar o modernizar cuesta %s y %s de capital. Los acuerdos nuevos y los capítulos modernizados empujan la inversión y el crecimiento.") % [Tema.cuantos(int(cfg["costo_movimientos"]), "movimiento", "movimientos"), Tema.dec(float(cfg["costo_capital"]))], 12, Tema.TEXTO_SUAVE, false, 600))
	var pr := ac.propuesta()
	if not pr.is_empty():
		var a := ac.acuerdo(String(pr["id"]))
		var cuerpo := FilasUI.col(6)
		var pp := motor.mod.mundo.pais(String(pr["iso"]))
		cuerpo.add_child(Tema.etiqueta(Idioma.t("Propuesta de %s") % String(pp.get("nombre_oficial", pp.get("nombre", ""))), 14, Tema.ORO, true))  # nombre oficial (§EF punto 9)
		cuerpo.add_child(Tema.etiqueta(Idioma.t("%s (acuerdo inventado) · %d %% de éxito si aceptas") % [String(a["nombre"]), roundi(100.0 * ac.prob_exito(String(pr["id"]), float(cfg["propuestas"]["bono_exito"])))], 12, Tema.TEXTO, false, 600))
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 6)
		for par in [[true, Idioma.t("Aceptar")], [false, Idioma.t("Rechazar")]]:
			var b := Tema.boton(String(par[1]), Tema.ORO if par[0] else Tema.PANEL, Tema.TINTA if par[0] else Tema.TEXTO, 12, 44)
			b.name = "Propuesta" + String(par[1])
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.pressed.connect(func() -> void: avisar.call(texto_resultado(ac.responder(bool(par[0])), "aceptar" if par[0] else "rechazar")))
			fila.add_child(b)
		cuerpo.add_child(fila)
		col.add_child(FilasUI.tarjeta(cuerpo))
	for id: String in ac._st().get("sus", {}):  # en tensión o suspendidos: primero lo que espera respuesta (n.º 38)
		var aviso := FilasUI.col(6)
		aviso.name = "Tension_" + id
		aviso.add_child(Tema.etiqueta(Idioma.t(String(ac.acuerdo(id)["nombre"])), 14, Tema.ORO, true))
		aviso.add_child(Tema.etiqueta(PanelTension.estado_corto(motor, id), 12, Tema.TEXTO, false, 600))
		var resp := PanelTension.boton(motor, id, avisar)
		if resp != null:
			aviso.add_child(resp)
		col.add_child(FilasUI.tarjeta(aviso))
	var neg := ac.negociacion()
	if not neg.is_empty():
		col.add_child(Tema.etiqueta(Idioma.t("En negociación: %s%s · termina la semana %d") % [String(ac.acuerdo(String(neg["id"]))["nombre"]), "" if String(neg["cap"]) == "" else Idioma.t(" (capítulo %s)") % String(neg["cap"]), int(neg["fin"])], 12, Tema.ORO, false, 600))
	col.add_child(FilasUI.titulo("Vigentes"))
	var por_negociar: Array[Dictionary] = []
	for a in ac.lista():
		if not bool(a["esta_vigente"]):
			por_negociar.append(a)
			continue
		var cuerpo := FilasUI.col(4)
		cuerpo.add_child(Tema.etiqueta(Idioma.t(String(a["nombre"])), 13, Tema.TEXTO, true, 600))
		cuerpo.add_child(Tema.etiqueta("%s · %s" % [Idioma.t(String(a["tipo"])), (Idioma.t("vigente desde %d") % int(a["vigor"])) if bool(a["real"]) else Idioma.t("ratificado en tu gobierno (acuerdo inventado)")], 11, Tema.TEXTO_SUAVE, false, 600))
		var gana := TextosMundo.linea_acuerdo(String(a["id"]))  # §R10: qué gana y qué cede Chile
		if gana != "":
			cuerpo.add_child(Tema.etiqueta(gana, 11, Tema.TEXTO_SUAVE, false, 600))
		var quienes := PanelTension.linea_regiones(motor, String(a["id"]))
		if quienes != "":
			cuerpo.add_child(Tema.etiqueta(quienes, 11, Tema.TEXTO_SUAVE))
		if gob:
			var chips := HFlowContainer.new()
			chips.add_theme_constant_override("h_separation", 6)
			chips.add_theme_constant_override("v_separation", 6)
			for c in cfg["capitulos"]:
				var hecho: bool = (a["capitulos"] as Array).has(String(c["id"]))
				var b := Tema.boton(Idioma.t(String(c["nombre"])), Tema.bien() if hecho else FilasUI.HONDO, Tema.TINTA if hecho else Tema.TEXTO, 11, 44)
				b.set_meta("capitulo", "%s:%s" % [String(a["id"]), String(c["id"])])
				b.disabled = hecho or not bool(ac.verificar("modernizar", String(a["id"]), String(c["id"]))["ok"])
				b.pressed.connect(func() -> void: avisar.call(texto_resultado(ac.modernizar(String(a["id"]), String(c["id"])), "modernizar")))
				chips.add_child(b)
			var dejar := PanelTension.boton(motor, String(a["id"]), avisar) if SuspensionAcuerdos.situacion(ac, String(a["id"])).is_empty() else null
			if dejar != null:
				chips.add_child(dejar)
			cuerpo.add_child(chips)
		col.add_child(FilasUI.tarjeta(cuerpo))
	col.add_child(FilasUI.titulo("Por negociar"))
	for a in por_negociar:
		var b := Tema.boton(Idioma.t("%s · %d %% de éxito\n%s (acuerdo inventado)") % [Idioma.t(String(a["nombre"])), roundi(100.0 * ac.prob_exito(String(a["id"]))), Idioma.t(String(a["tipo"]))], FilasUI.HONDO, Tema.TEXTO, 12, 64)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.set_meta("acuerdo", String(a["id"]))
		b.disabled = not gob or not bool(ac.verificar("negociar", String(a["id"]))["ok"])
		b.pressed.connect(func() -> void: avisar.call(texto_resultado(ac.negociar(String(a["id"])), "negociar")))
		col.add_child(b)
		var linea := TextosMundo.linea_acuerdo(String(a["id"]))  # §R10: qué ganaría y qué cedería Chile
		if linea != "":
			col.add_child(Tema.etiqueta(linea, 11, Tema.TEXTO_SUAVE, false, 600))
		var toca := PanelTension.linea_regiones(motor, String(a["id"]))
		if toca != "":
			col.add_child(Tema.etiqueta(toca, 11, Tema.TEXTO_SUAVE))
	if gob and not por_negociar.is_empty():
		var v := ac.verificar("negociar", String(por_negociar[0]["id"]))
		if not bool(v["ok"]):
			col.add_child(Tema.etiqueta(Razones.texto(v), 11, Tema.TEXTO_SUAVE, false, 600))
	col.add_child(FilasUI.nota("Acuerdos vigentes: lista oficial de SUBREI (corte 7-dic-2026). Los rotulados «acuerdo inventado» no existen. El efecto en la economía es ilustrativo."))
