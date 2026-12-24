class_name PanelJefaturas
extends RefCounted
## Nombramiento de jefes de instituciones (dueño, 8-dic-2026, docs/DECISIONES.md §EF punto 4): las vacantes abiertas con quién propone, el
## quórum del Senado y un botón por perfil con su probabilidad. Vive en la pestaña de instituciones. Solo presentación: todo lo decide Jefaturas.

const PROPONE := {"presidente": "Propone el Presidente", "quina_corte_suprema": "El Presidente elige de una quina de la Corte Suprema", "senado": "Lo designa el Senado"}


static func crear(motor: MotorTurno, al_cambiar: Callable, rearmar: Callable) -> Control:
	var cuerpo := FilasUI.col(6)
	cuerpo.name = "PanelJefaturas"
	cuerpo.add_child(Tema.etiqueta_corta("NOMBRAMIENTOS DE JEFES", 10, Tema.ORO, true))
	var filas := Jefaturas.panel(motor)
	var abiertas := filas.filter(func(f: Dictionary) -> bool: return bool(f["abierta"]))
	if abiertas.is_empty():
		var prox := filas.map(func(f: Dictionary) -> String: return Idioma.t(String(f["cargo"])))
		cuerpo.add_child(Tema.etiqueta(Idioma.t("Sin vacantes esta semana. Durante el mandato se abren: %s.") % ", ".join(prox), 11, Tema.TEXTO_SUAVE))
	for f in abiertas:
		var inst := motor.mod.instituciones.institucion(String(f["institucion"]))
		cuerpo.add_child(Tema.etiqueta("%s (%s)" % [Idioma.t(String(f["cargo"])), AvisoTextos.sin_parentesis(Idioma.t(String(inst.get("nombre", ""))))], 13, Tema.TEXTO, true))
		cuerpo.add_child(Tema.etiqueta(Idioma.t("%s; acuerdo del Senado (%s)%s. Quedan %s.") % [Idioma.t(String(PROPONE.get(f["propone"], f["propone"]))), String(f["cita"]), "" if bool(f["verificado"]) else Idioma.t(", regla sin verificar"), Tema.cuantos(int(f["quedan"]), "semana", "semanas")] if int(f["quedan"]) >= 0
			else Idioma.t("%s; acuerdo del Senado (%s). Vacante por remoción, sin plazo.") % [Idioma.t(String(PROPONE.get(f["propone"], f["propone"]))), String(f["cita"])], 11, Tema.TEXTO_SUAVE))  # §IN
		if bool(f["nombrado"]):
			cuerpo.add_child(Tema.etiqueta(Idioma.t("Nombrado: perfil %s.") % Idioma.t(String(Jefaturas.perfil(motor, String(f["perfil"])).get("nombre", ""))).to_lower(), 12, Tema.bien(), false, 600))
			var cr := motor.mod.nom.cara(String(f["institucion"]))  # §IN: con su nombre (ficticio)
			if not cr.is_empty():
				cuerpo.add_child(Tema.etiqueta(Idioma.t("Asume: %s") % String(cr["nombre"]), 12, Tema.TEXTO))
			continue
		for p in motor.catalogo_leyes["instituciones"]["jefaturas"]["perfiles"]:
			var pid := String(p["id"])
			var b := Tema.boton(Idioma.t("%s · Senado %s") % [Idioma.t(String(p["nombre"])), Tema.pct_frac(float(f["probs"][pid]))], FilasUI.HONDO, Tema.TEXTO, 12, 48)
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.set_meta("jefe", "%s:%s" % [String(f["id"]), pid])
			b.disabled = not bool(Jefaturas.verificar(motor, String(f["id"]), pid)["ok"])
			b.pressed.connect(func() -> void:
				var r := Jefaturas.proponer(motor, String(f["id"]), pid)
				Feedback.sonar("decision")
				if al_cambiar.is_valid():
					al_cambiar.call(texto(r))
				rearmar.call())
			cuerpo.add_child(b)
	return FilasUI.tarjeta(cuerpo)


static func texto(r: Dictionary) -> String:
	## «El Senado aprobó el nombramiento: 33 votos de 30 necesarios.»
	if not bool(r.get("ok", false)):
		return Razones.texto(r)
	var v: Dictionary = r["voto"]
	return Idioma.t("%s %d votos de %d necesarios.") % [Idioma.t("El Senado aprobó el nombramiento:") if bool(r["aprobada"]) else Idioma.t("El Senado rechazó a tu candidato:"), int(v["senado"]), int(v["min_senado"])]
