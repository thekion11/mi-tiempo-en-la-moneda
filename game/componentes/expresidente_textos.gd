class_name ExpresidenteTextos
extends RefCounted
## Textos de la etapa «Después de La Moneda» (§R21): nombres de los caminos, sus cierres, motivos de rechazo y el aporte al legado.


static func camino(k: String) -> String:
	return {"sucesor": Idioma.t("Apoyar a un sucesor"), "memorias": Idioma.t("Escribir tus memorias"),
			"investigacion": Idioma.t("Enfrentar la investigación"), "mirar": Idioma.t("Solo mirar")}.get(k, k)


static func descripcion(k: String, hechos: int, para_cierre: int) -> String:
	if k == "mirar":
		return Idioma.t("No opinas este trimestre: miras qué hace el nuevo gobierno con lo que dejaste. Pierdes algo de influencia.")
	var base := String({"sucesor": Idioma.t("Sumas influencia acompañando a quien quieres que siga tu proyecto."),
			"memorias": Idioma.t("Escribes un capítulo sobre tus leyes, tus obras y tus choques de gabinete."),
			"investigacion": Idioma.t("Te reúnes con abogados y das explicaciones: baja la presión judicial.")}.get(k, ""))
	return base + " " + Idioma.t("Llevas %d de %d trimestres para cerrar este camino.") % [mini(hechos, para_cierre), para_cierre]


static func pregunta_cierre(k: String) -> String:
	return {"sucesor": Idioma.t("Tu delfín busca la candidatura de tu sector a la próxima presidencial: ¿le das tu respaldo en público?"),
			"memorias": Idioma.t("Tus memorias están listas: ¿cómo las publicas?"),
			"investigacion": Idioma.t("La investigación pide una respuesta: ¿colaboras o te defiendes?")}.get(k, k)


static func opcion(o: String) -> String:
	return {"campana": Idioma.t("Darle tu respaldo en público"), "silencio": Idioma.t("Quedarte en silencio"),
			"todo": Idioma.t("Publicar con todo"), "prudencia": Idioma.t("Publicar con prudencia"),
			"colaborar": Idioma.t("Colaborar"), "defenderse": Idioma.t("Defenderte")}.get(o, o)


static func efecto_opcion(o: String) -> String:
	return {"campana": Idioma.t("Tu reputación se presta: si tu sector se inclina por tu delfín, sumas mucho; si no, cae contigo."),
			"silencio": Idioma.t("Ganas respeto y pierdes influencia."),
			"todo": Idioma.t("Venden y te dan eco, pero cada exministro dolido responde con su propio libro."),
			"prudencia": Idioma.t("Menos eco, nadie se ofende."),
			"colaborar": Idioma.t("Cuesta reputación hoy, pero el caso se cierra limpio."),
			"defenderse": Idioma.t("Puede salir bien o terminar en formalización: mientras más presión, peor.")}.get(o, "")


static func falta(f: String) -> String:
	return {"rep": Idioma.t("Te falta reputación."), "inf": Idioma.t("Te falta influencia."),
			"formalizado": Idioma.t("No, con una formalización encima.")}.get(f, "")


static func linea(cfg: Dictionary, resultado: String) -> String:
	return String((cfg.get("lineas", {}) as Dictionary).get(resultado, ""))


static func legado(bono: float) -> String:
	if is_zero_approx(bono):
		return Idioma.t("Tu paso como expresidente no mueve el legado de tu próxima campaña.")
	if bono > 0.0:
		return Idioma.t("Tu paso como expresidente suma %s puntos de aprobación a tu próxima campaña.") % Tema.dec(bono)
	return Idioma.t("Tu paso como expresidente resta %s puntos de aprobación a tu próxima campaña.") % Tema.dec(-bono)


static func gobierno(m: MotorTurno) -> String:
	## Quién te sucedió, en pocas palabras (tras una caída siempre gobierna el otro sector).
	if m.estado.etapa == "crisis":
		return Idioma.t("tu gobierno no llegó al final.")
	return Idioma.t("asumió el candidato de tu sector.") if SucesionCarrera.sector_propio(m) else Idioma.t("asumió con un programa distinto al tuyo.")
