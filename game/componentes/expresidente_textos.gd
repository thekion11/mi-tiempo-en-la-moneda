class_name ExpresidenteTextos
extends RefCounted
## Textos de la etapa «Después de La Moneda» (§R21): nombres de los caminos, sus cierres, motivos de rechazo y el aporte al legado.


static func camino(k: String) -> String:
	return {"sucesor": Idioma.t("Apoyar a un sucesor"), "memorias": Idioma.t("Escribir tus memorias"),
			"investigacion": Idioma.t("Enfrentar la investigación")}.get(k, k)


static func descripcion(k: String, hechos: int, para_cierre: int) -> String:
	var base := String({"sucesor": Idioma.t("Sumas influencia acompañando a quien quieres que te suceda."),
			"memorias": Idioma.t("Escribes un capítulo sobre tus leyes, tus obras y tus choques de gabinete."),
			"investigacion": Idioma.t("Te reúnes con abogados y das explicaciones: baja la presión judicial.")}.get(k, ""))
	return base + " " + Idioma.t("Llevas %d de %d trimestres para cerrar este camino.") % [mini(hechos, para_cierre), para_cierre]


static func pregunta_cierre(k: String) -> String:
	return {"sucesor": Idioma.t("Llega la campaña de tu sucesor: ¿bajas a la cancha?"),
			"memorias": Idioma.t("Tus memorias están listas: ¿cómo las publicas?"),
			"investigacion": Idioma.t("La investigación pide una respuesta: ¿colaboras o te defiendes?")}.get(k, k)


static func opcion(o: String) -> String:
	return {"campana": Idioma.t("Bajar a la campaña"), "silencio": Idioma.t("Quedarte en silencio"),
			"todo": Idioma.t("Publicar con todo"), "prudencia": Idioma.t("Publicar con prudencia"),
			"colaborar": Idioma.t("Colaborar"), "defenderse": Idioma.t("Defenderte")}.get(o, o)


static func efecto_opcion(o: String) -> String:
	return {"campana": Idioma.t("Tu reputación se presta: si ganan, sumas mucho; si pierden, cae contigo."),
			"silencio": Idioma.t("Ganas respeto y pierdes influencia."),
			"todo": Idioma.t("Venden y te dan eco, pero cada exministro dolido responde con su propio libro."),
			"prudencia": Idioma.t("Menos eco, nadie se ofende."),
			"colaborar": Idioma.t("Cuesta reputación hoy, pero el caso se cierra limpio."),
			"defenderse": Idioma.t("Puede salir bien o terminar en formalización: mientras más presión, peor.")}.get(o, "")


static func falta(f: String) -> String:
	return {"rep": Idioma.t("Te falta reputación."), "inf": Idioma.t("Te falta influencia."),
			"formalizado": Idioma.t("No, con una formalización encima.")}.get(f, "")


static func razon(r: String) -> String:
	return {"falta_cierre": Idioma.t("Primero decide cómo cierras ese camino."),
			"sin_sucesor": Idioma.t("Elige a quién apoyas."),
			"destino_cerrado": Idioma.t("Ese camino no está a tu alcance."),
			"camino_cerrado": Idioma.t("Ese camino ya se cerró.")}.get(r, Idioma.t("No se pudo."))


static func linea(cfg: Dictionary, resultado: String) -> String:
	return String((cfg.get("lineas", {}) as Dictionary).get(resultado, ""))


static func legado(bono: float) -> String:
	if is_zero_approx(bono):
		return Idioma.t("Tu paso como expresidente no mueve el legado de tu próxima campaña.")
	if bono > 0.0:
		return Idioma.t("Tu paso como expresidente suma %s puntos de aprobación a tu próxima campaña.") % Tema.dec(bono)
	return Idioma.t("Tu paso como expresidente resta %s puntos de aprobación a tu próxima campaña.") % Tema.dec(-bono)
