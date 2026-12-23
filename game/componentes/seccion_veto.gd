class_name SeccionVeto
extends RefCounted
## Veto presidencial: tarjeta con el proyecto que el Congreso despachó a tu escritorio y las opciones Promulgar, Vetar del todo, Veto parcial
## y Veto aditivo (§R8). Va arriba de la pestaña «Congreso» en gobierno, solo cuando hay uno pendiente. Solo presentación: todo lo decide MotorVeto.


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
		"parcial":
			return Idioma.t("Tu veto parcial se sostuvo: se promulga la versión recortada.")
		"parcial_insistida":
			return Idioma.t("Las Cámaras insistieron en el texto completo: se promulga tal como venía.")
		"aditiva":
			return Idioma.t("El Congreso aprobó tu observación: se promulga tu versión.")
		"aditiva_insistida":
			return Idioma.t("El Congreso rechazó tu observación e insistió en el original: se promulga tal como venía.")
		"aditiva_cae":
			return Idioma.t("El Congreso rechazó tu observación y no insistió: el proyecto cae.")
	return Idioma.t("Listo.")


static func _autor(autor: String) -> String:
	match autor:
		"coalicion":
			return Idioma.t("La propuso tu coalición: vetarla molesta a tus aliados.")
		"oposicion":
			return Idioma.t("La propuso la oposición: promulgarla molesta a tus aliados.")
	return Idioma.t("La apoyan parlamentarios de todos los sectores.")


static func _boton(mv: MotorVeto, accion: String, titulo: String, linea: String, al_hecho: Callable) -> Button:
	var v := mv.verificar(accion)
	var ok := bool(v["ok"])
	var txt := "%s\n%s" % [titulo, linea if ok else Razones.texto(v)]
	var b := Tema.boton(txt, FilasUI.HONDO if ok else Tema.PANEL, Tema.TEXTO if ok else Tema.TEXTO_SUAVE, 12, 52)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.disabled = not ok
	b.set_meta("veto", accion)
	b.pressed.connect(func() -> void:
		Feedback.sonar("decision")
		al_hecho.call(texto_resultado(mv.decidir(accion))))
	return b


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
	v.add_child(Tema.etiqueta(_autor(String(mo.get("autor", ""))), 11, Tema.TEXTO_SUAVE))
	var linea_prom := Idioma.t("Si lo promulgas: %s.") % PanelRedes.texto_efectos(mo["efectos"])
	if mo.has("diferido"):
		linea_prom += " " + Idioma.t("Y más adelante: %s.") % PanelRedes.texto_efectos(mo["diferido"]["efectos"])
	v.add_child(Tema.etiqueta(linea_prom, 11, Tema.TEXTO))
	v.add_child(Tema.etiqueta(Idioma.t("Si no decides antes de la semana %d, se promulga solo.") % (int(p["vence"]) + 1), 11, Tema.TEXTO_SUAVE))
	var prom := Tema.boton("Promulgar", FilasUI.HONDO, Tema.TEXTO, 13, 48)
	prom.set_meta("veto", "promulgar")
	prom.pressed.connect(func() -> void:
		Feedback.sonar("decision")
		al_hecho.call(texto_resultado(mv.decidir("promulgar"))))
	v.add_child(prom)
	var pi := roundi(100.0 * float(p["prob_insistencia"]))
	var kv := mv.costo("vetar", mo)
	v.add_child(_boton(mv, "vetar", Idioma.t("Vetar del todo"), Idioma.t("Cuesta %s de capital (recuperas %s si el veto se sostiene) · %d %% de que insistan con dos tercios") % [Tema.dec(float(kv["capital"])), Tema.dec(float(cfg["capital_si_cae"])), pi], al_hecho))
	var kp := mv.costo("parcial", mo)
	v.add_child(_boton(mv, "parcial", Idioma.t("Veto parcial: %s") % Idioma.t(String(mo["parcial"]["texto"])), Idioma.t("Se promulga: %s · cuesta %s de capital · %d %% de que insistan") % [PanelRedes.texto_efectos(mo["parcial"]["efectos"]), Tema.dec(float(kp["capital"])), roundi(float(pi) * float(cfg["parcial_insistencia"]))], al_hecho))
	var ka := mv.costo("aditivo", mo)
	v.add_child(_boton(mv, "aditivo", Idioma.t("Veto aditivo: %s") % Idioma.t(String(mo["aditivo"]["texto"])), Idioma.t("Si lo aprueban: %s · %d movimiento y %s de capital · %d %% de que lo aprueben") % [PanelRedes.texto_efectos(mo["aditivo"]["efectos"]), int(ka["movimientos"]), Tema.dec(float(ka["capital"])), roundi(100.0 * mv.prob_aditivo())], al_hecho))
	if mv.tercio_oficialista():
		v.add_child(Tema.etiqueta(Idioma.t("Tu bancada y tu coalición tienen más de un tercio en las dos Cámaras: a la oposición sola no le alcanza para insistir."), 11, Tema.bien()))
	v.add_child(Plegable.con_fuente("Art. 73 y 75 de la Constitución: veto dentro de 30 días, con observaciones supresivas, sustitutivas o aditivas; las Cámaras insisten con dos tercios. Proyectos y cifras ilustrativos.", 10))  # R2: cita en «Fuente»
	return FilasUI.tarjeta(v)
