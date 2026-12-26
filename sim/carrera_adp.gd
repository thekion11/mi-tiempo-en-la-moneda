class_name CarreraAdp
extends RefCounted
## Alta Dirección Pública del modo «Carrera desde cero» (§R15 fase 3): concursos por mérito para dirigir un servicio público
## (Ley 19.882: análisis curricular, entrevistas, nómina y elección de la autoridad; tres años renovables hasta dos veces; no exige
## militancia). Cada semestre hay unos pocos concursos abiertos; postulas, y al cerrar el semestre se sabe si entraste a la nómina y
## si la autoridad te eligió. En el cargo firmas un convenio de desempeño: si lo cumples te renuevan; si no, o si llega un gobierno
## de otro bloque, te pueden pedir la renuncia. Cifras ilustrativas en data/carrera_vida.json › adp.


static func servicio(v: CarreraVida, id: String) -> Dictionary:
	## Ficha de un servicio del catálogo ({} si no existe).
	for s in v.cat["adp"]["servicios"]:
		if String(s["id"]) == id:
			return s
	return {}


static func abiertos(v: CarreraVida) -> Array:
	## Ids de los servicios con concurso abierto este semestre (fijos para esta semilla y este semestre).
	var ids: Array = (v.cat["adp"]["servicios"] as Array).map(func(s: Dictionary) -> String: return String(s["id"]))
	ids.sort_custom(func(a: String, b: String) -> bool: return Huella.fnv32("%d|adp%d|%s" % [v.semilla, int(v.st["t"]), a]) < Huella.fnv32("%d|adp%d|%s" % [v.semilla, int(v.st["t"]), b]))
	return ids.slice(0, int(v.cat["adp"]["abiertos"]))


static func requisitos(v: CarreraVida, id: String) -> Dictionary:
	## {ok, razon}: ¿puede postular hoy a ese concurso?
	var r := ""
	if v.cerrada() != "":
		r = v.cerrada()
	elif not abiertos(v).has(id):
		r = "servicio_invalido"
	elif not (v.st["concurso"] as Dictionary).is_empty():
		r = "ya_concursas"
	elif String(v.st["cargo"]) != "":
		r = "con_cargo"
	elif not (v.st["candidatura"] as Dictionary).is_empty():
		r = "ya_candidato"
	elif v.nivel_titulo() != "profesional":
		r = "requiere_titulo_adp"
	elif int(v.st["exp"]) < int(v.cat["adp"]["experiencia_min"]):
		r = "sin_experiencia"
	return {"ok": r == "", "razon": r}


static func postular(v: CarreraVida, id: String) -> Dictionary:
	## Postula al concurso; se resuelve al cerrar el semestre.
	var req := requisitos(v, id)
	if not bool(req["ok"]):
		return req
	v.st["concurso"] = {"servicio": id, "t": int(v.st["t"])}
	v.cronica("concurso", id, "")
	v.anotar("v_adp", {"servicio": id})
	return {"ok": true}


static func merito(v: CarreraVida, con_ruido: bool) -> float:
	## Puntaje de mérito del concurso: títulos, magíster, experiencia, gestión, cargos y reputación (no cuenta la militancia).
	var k: Dictionary = v.cat["adp"]["merito"]
	var x := float(k["base"]) + float(k["por_reputacion"]) * float(v.st["reputacion"]) + float(k["por_gestion"]) * float(v.st["gestion"])
	x += float(k["titulo_profesional"]) if v.nivel_titulo() == "profesional" else 0.0
	x += float(k["magister"]) if v.tiene_titulo_de("magister_politicas") else 0.0
	x += float(k["por_semestre"]) * mini(int(v.st["exp"]), int(k["tope_semestres"])) + float(k["por_cargo"]) * (v.st["cargos"] as Array).size()
	if con_ruido:
		x += (v.azar("adp_merito") - 0.5) * float(k["ruido"])
	return snappedf(x, 0.1)


static func al_cerrar(v: CarreraVida) -> void:
	## Cierre del semestre: se resuelve el concurso (nómina y elección de la autoridad) y se decide la renovación del jefe de servicio.
	var a: Dictionary = v.cat["adp"]
	var c: Dictionary = v.st["concurso"]
	if not c.is_empty() and int(c["t"]) == int(v.st["t"]):
		v.st["concurso"] = {}
		var x := merito(v, true)
		if x < float(a["nomina"]):
			v.aplicar(a["efectos_pierde"])
			v.cronica("concurso_pierde", String(c["servicio"]), str(x))
			return
		var af := CarreraGobierno.afinidad(v)
		var p := float(a["eleccion"]["base"]) + float(a["eleccion"].get(af + "_bloque", 0.0))
		if v.azar("adp_eleccion") >= p:
			v.cronica("concurso_nomina", String(c["servicio"]), str(x))
			return
		v.aplicar(a["efectos_gana"])
		v.st["cargo"] = "jefe_servicio"
		v.st["cargo_hasta"] = int(v.st["t"]) + int(v.cat["cargos"]["jefe_servicio"]["periodo_anios"]) * int(v.cat["semestres_por_anio"])
		v.st["terminos"] = 1
		v.st["gestion"] = 0.0
		v.st["cargos"].append({"cargo": "jefe_servicio", "t": int(v.st["t"])})
		v.st["mandato"] = {"servicio": String(c["servicio"]), "cumplimiento": float(a["convenio"]["inicial"]), "bloque": CarreraGobierno.bloque(v, CarreraGobierno.ciclo(v))}
		if String(v.st["trabajo"]) != "":
			v.cronica("renuncia", String(v.st["trabajo"]), "")
			v.st["trabajo"] = ""
		v.cronica("concurso_gana", String(c["servicio"]), str(x))
	elif String(v.st["cargo"]) == "jefe_servicio" and int(v.st["t"]) == int(v.st["cargo_hasta"]):
		var cv: Dictionary = a["convenio"]
		if float(v.st["mandato"]["cumplimiento"]) >= float(cv["minimo_renovar"]) and int(v.st["terminos"]) <= int(v.cat["cargos"]["jefe_servicio"]["reelecciones_max"]):
			v.st["terminos"] = int(v.st["terminos"]) + 1
			v.st["cargo_hasta"] = int(v.st["cargo_hasta"]) + int(v.cat["cargos"]["jefe_servicio"]["periodo_anios"]) * int(v.cat["semestres_por_anio"])
			v.cronica("adp_renueva", String(v.st["mandato"]["servicio"]), "")


static func al_iniciar_semestre(v: CarreraVida) -> void:
	## Al empezar el semestre: el convenio se exige de nuevo; si va mal o cambia el gobierno a otro bloque, te pueden pedir la renuncia.
	if String(v.st["cargo"]) != "jefe_servicio" or v.terminada():
		return
	var cv: Dictionary = v.cat["adp"]["convenio"]
	var m: Dictionary = v.st["mandato"]
	m["cumplimiento"] = clampf(float(m["cumplimiento"]) - float(cv["decae"]), 0.0, 100.0)
	var k := CarreraGobierno.ciclo(v)
	var bl := CarreraGobierno.bloque(v, k)
	if int(v.st["t"]) == CarreraGobierno.inicio(v, k) and bl != String(m["bloque"]):
		m["bloque"] = bl
		if v.azar("adp_otro_gobierno") < float(cv["prob_renuncia_otro_bloque"]):
			CarreraGobierno.salir(v, "cambio_gobierno")
			return
	if float(m["cumplimiento"]) < float(cv["riesgo_bajo"]) and v.azar("adp_convenio") < float(cv["prob_renuncia_bajo"]):
		CarreraGobierno.salir(v, "convenio")


static func foco(v: CarreraVida, m: Dictionary, tipo: String) -> void:
	## El foco del semestre suma al cumplimiento del convenio de desempeño.
	var cv: Dictionary = v.cat["adp"]["convenio"]
	m["cumplimiento"] = clampf(float(m["cumplimiento"]) + float(cv["por_foco" if tipo == "convenio" else "por_foco_medio"]), 0.0, 100.0)
