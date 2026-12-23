class_name SeccionVeto
extends RefCounted
## Veto presidencial: tarjeta con el proyecto que el Congreso despachó a tu escritorio y las opciones Promulgar o Vetar.
## Va arriba de la pestaña «Congreso» en gobierno, solo cuando hay uno pendiente. Solo presentación: todo lo decide MotorVeto.


static func texto_resultado(r: Dictionary) -> String:
	if not bool(r.get("ok", false)):
		return Razones.texto(r)
	match String(r["resultado"]):
		"promulgada":
			return Idioma.t("Promulgaste la ley del Congreso.")
		"vetada":
			return Idioma.t("Vetaste el proyecto y el Congreso no reunió los dos tercios: el proyecto cae.")
		"insistida":
			return Idioma.t("Vetaste, pero las Cámaras insistieron con dos tercios: la ley se promulga igual y pierdes capital.")
	return Idioma.t("Listo.")


static func crear(motor: MotorTurno, al_hecho: Callable) -> Control:
	var mv := motor.mod.veto
	var p := mv.pendiente()
	if p.is_empty():
		return null
	var cfg: Dictionary = motor.catalogo_leyes["veto"]
	var mo: Dictionary = p["mocion"]
	var v := FilasUI.col(6)
	v.name = "SeccionVeto"
	v.add_child(Tema.etiqueta("PROYECTO DEL CONGRESO EN TU ESCRITORIO", 10, Tema.ORO, true))
	v.add_child(Tema.etiqueta(Idioma.t(String(mo["titulo"])), 14, Tema.TEXTO, true))
	v.add_child(Tema.etiqueta(Idioma.t(String(mo["detalle"])), 11, Tema.TEXTO_SUAVE))
	v.add_child(Tema.etiqueta(Idioma.t("Si lo promulgas: %s.") % PanelRedes.texto_efectos(mo["efectos"]), 11, Tema.TEXTO))
	v.add_child(Tema.etiqueta(Idioma.t("Si no decides antes de la semana %d, se promulga solo.") % (int(p["vence"]) + 1), 11, Tema.TEXTO_SUAVE))
	var prom := Tema.boton("Promulgar", FilasUI.HONDO, Tema.TEXTO, 13, 48)
	prom.set_meta("veto", "promulgar")
	prom.pressed.connect(func() -> void:
		Feedback.sonar("decision")
		al_hecho.call(texto_resultado(mv.decidir("promulgar"))))
	v.add_child(prom)
	var ok := bool(mv.verificar_veto()["ok"])
	var linea := Idioma.t("Cuesta %s de capital (recuperas %s si el veto se sostiene) · %d %% de que insistan con dos tercios") % [Tema.dec(float(cfg["costo_capital_veto"])), Tema.dec(float(cfg["capital_si_cae"])), roundi(100.0 * float(p["prob_insistencia"]))] if ok else Razones.texto(mv.verificar_veto())
	var vet := Tema.boton(Idioma.t("Vetar\n%s") % linea, FilasUI.HONDO if ok else Tema.PANEL, Tema.TEXTO if ok else Tema.TEXTO_SUAVE, 12, 52)
	vet.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vet.disabled = not ok
	vet.set_meta("veto", "vetar")
	vet.pressed.connect(func() -> void:
		Feedback.sonar("decision")
		al_hecho.call(texto_resultado(mv.decidir("vetar"))))
	v.add_child(vet)
	if mv.tercio_oficialista():
		v.add_child(Tema.etiqueta(Idioma.t("Tu bancada y tu coalición tienen más de un tercio en las dos Cámaras: a la oposición sola no le alcanza para insistir."), 11, Tema.bien()))
	v.add_child(Plegable.con_fuente("Art. 73 y 75 de la Constitución: veto dentro de 30 días; las Cámaras insisten con dos tercios. Proyectos y cifras ilustrativos.", 10))  # R2: cita en «Fuente»
	return FilasUI.tarjeta(v)
