class_name CarreraHistoria3
extends RefCounted
## «Tu historia» del modo «Carrera desde cero», fase 3 (§R15c): redacción de los hechos nuevos (nombramientos, interpelaciones,
## salidas del gobierno, concursos de la Alta Dirección Pública, ascensos, empresa, puerta giratoria, internas, partido propio,
## retiro) y sus líneas del resumen de la vida. Solo presentación: la simulación guarda ids.


static func cartera(v: CarreraVida, id: String) -> String:
	return Idioma.t(String(CarreraGobierno.ficha_cartera(v, id).get("nombre", id)))


static func servicio(v: CarreraVida, id: String) -> String:
	return Idioma.t(String(CarreraAdp.servicio(v, id).get("nombre", id)))


static func sector(v: CarreraVida, id: String) -> String:
	return Idioma.t(String(v.cat["sectores"].get(id, id)))


static func empresa(v: CarreraVida, nivel: int) -> String:
	var n: Array = v.cat["empresa"]["niveles"]
	return Idioma.t(String(n[clampi(nivel, 0, n.size() - 1)]["nombre"]))


static func cargo_gobierno(v: CarreraVida, cargo: String, cartera_id: String) -> String:
	## «ministro de Salud», «subsecretario de Hacienda».
	var nombre := Idioma.t("ministro") if cargo == "ministro" else CarreraTextos.nombre_cargo(v, cargo).to_lower()
	return CarreraTextos.tr_f("%s de %s", [nombre, cartera(v, cartera_id)])


static func linea(v: CarreraVida, k: String, a: String, b: String) -> String:
	## Hechos de la fase 3 (k = tipo del hecho; a y b, sus datos).
	match k:
		"nombramiento":
			return CarreraTextos.tr_f("La Moneda te nombró %s.", [cargo_gobierno(v, a, b)])
		"rechaza_nombramiento":
			return CarreraTextos.tr_f("Rechazaste ser %s.", [cargo_gobierno(v, a, b)])
		"salida_gobierno":
			var por := {"respaldo": "La Moneda te pidió la renuncia: perdiste su confianza.", "ajuste": "Saliste del gobierno en el ajuste de gabinete.",
				"crisis": "Saliste del gobierno en plena crisis política.", "convenio": "Te pidieron la renuncia por no cumplir tu convenio de desempeño.",
				"cambio_gobierno": "El nuevo gobierno te pidió la renuncia."}
			return Idioma.t(String(por.get(b, "Dejaste el gobierno.")))
		"interpelacion":
			var op := Idioma.t(String(v.cat["gobierno"]["interpelacion"]["opciones"].get(a, {}).get("nombre", a))).to_lower()
			return CarreraTextos.tr_f("Te interpelaron en la Cámara: elegiste %s y te fue bien." if b == "bien" else "Te interpelaron en la Cámara: elegiste %s y te fue mal.", [op])
		"ley_ministerio":
			return CarreraTextos.tr_f("El proyecto de tu ministerio (%s) se convirtió en ley.", [cartera(v, a)])
		"concurso":
			return CarreraTextos.tr_f("Postulaste al concurso de Alta Dirección Pública para dirigir el servicio %s.", [servicio(v, a)])
		"concurso_pierde":
			return CarreraTextos.tr_f("No quedaste en la nómina del concurso de %s.", [servicio(v, a)])
		"concurso_nomina":
			return CarreraTextos.tr_f("Quedaste en la nómina para %s, pero la autoridad eligió a otra persona.", [servicio(v, a)])
		"concurso_gana":
			return CarreraTextos.tr_f("Ganaste el concurso: diriges %s.", [servicio(v, a)])
		"adp_renueva":
			return CarreraTextos.tr_f("Te renovaron por cumplir tu convenio en %s.", [servicio(v, a)])
		"ascenso":
			var w := v.trabajo(a)
			var nombres: Array = v.cat["ascensos"]["nombres"].get(String(w.get("sector", "privado")), ["", "", ""])
			return CarreraTextos.tr_f("Te ascendieron: %s en %s.", [Idioma.t(String(nombres[clampi(int(b), 0, nombres.size() - 1)])).to_lower(), Idioma.t(String(w.get("nombre", a))).to_lower()])
		"empresa_crece":
			return CarreraTextos.tr_f("Invertiste y tu empresa creció: ahora es una %s.", [empresa(v, int(a)).to_lower()])
		"empresa_falla":
			return Idioma.t("Invertiste en tu empresa y no resultó: perdiste la inversión.")
		"empresa_vende":
			return CarreraTextos.tr_f("Vendiste tu empresa (%s).", [empresa(v, int(a)).to_lower()])
		"empresa_cierra":
			return Idioma.t("Cerraste tu emprendimiento para dedicarte a otra cosa.")
		"puerta":
			return CarreraTextos.tr_f("Dejaste el Estado y entraste al directorio de una empresa de %s, el sector que fiscalizabas.", [sector(v, a).to_lower()])
		"interna_gana", "interna_pierde":
			var c := Idioma.t(String(v.cat["partido_interno"]["cargos"].get(a, {}).get("nombre", a))).to_lower()
			return CarreraTextos.tr_f("Ganaste la elección interna: %s, con %s." if k == "interna_gana" else "Perdiste la elección interna por la %s, con %s.", [c, CarreraTextos.votos(float(b))])
		"fin_cargo_partido":
			return CarreraTextos.tr_f("Terminó tu periodo en la %s.", [Idioma.t(String(v.cat["partido_interno"]["cargos"].get(a, {}).get("nombre", a))).to_lower()])
		"fundando":
			return CarreraTextos.tr_f("Empezaste a juntar firmas para fundar tu partido: %s (%s).", [a, b])
		"partido_inscrito":
			return CarreraTextos.tr_f("El Servel inscribió tu partido, %s. Lo presides.", [a])
		"retiro_voluntario":
			return Idioma.t("Decidiste retirarte de la vida pública.")
		"cambio_distrito":
			return CarreraTextos.tr_f("Te cambiaste al distrito %s, dentro de tu región.", [a])
	return k


static func resumen(v: CarreraVida) -> Array[String]:
	## Líneas de la fase 3 para el resumen de la vida (solo las que tienen algo que contar).
	var l: Array[String] = []
	var gob: Array = (v.st["cargos"] as Array).filter(func(c: Dictionary) -> bool: return ["subsecretario", "ministro", "jefe_servicio"].has(String(c["cargo"])))
	if not gob.is_empty():
		l.append(CarreraTextos.tr_f("En el Estado: %s.", [", ".join(gob.map(func(c: Dictionary) -> String: return CarreraTextos.nombre_cargo(v, String(c["cargo"])).to_lower()))]))
	var h: Dictionary = v.st["hitos"]
	if String(h.get("lider", "")) != "":
		l.append(CarreraTextos.tr_f("En tu partido: %s.", [Idioma.t(String(v.cat["partido_interno"]["cargos"][String(h["lider"])]["nombre"])).to_lower()]))
	if int(h.get("empresa", 0)) > 0:
		l.append(CarreraTextos.tr_f("Tu empresa llegó a ser una %s.", [empresa(v, int(h["empresa"])).to_lower()]))
	if bool(h.get("puerta", false)):
		l.append(Idioma.t("Pasaste por una puerta giratoria."))
	return l
