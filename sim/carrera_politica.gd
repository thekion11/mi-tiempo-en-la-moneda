class_name CarreraPolitica
extends RefCounted
## Política del modo «Carrera desde cero» (§R15, docs/DISENO_CARRERA_POLITICA.md): requisitos legales reales de cada cargo (edad mínima,
## plazo de inscripción y límite de reelecciones de la Ley 21.238, con su fuente en data/carrera_vida.json › cargos), nominación por el
## partido o firmas de independiente, campaña de semanas con acciones, elección (concejal por umbral de votos, alcalde por mayoría simple
## contra un rival), cargo de cuatro años con focos propios y salto a la candidatura presidencial, que se juega en la partida de siempre.
## Calendario propio de la carrera: municipales cada 4 años y presidencial un año después (inscripción en el primer semestre del año de la
## elección; la elección, en el segundo). Funciones estáticas sobre una CarreraVida; cifras ilustrativas en data/carrera_vida.json.

const CARGOS_LOCALES := ["concejal", "alcalde"]


static func es_anio_eleccion(v: CarreraVida, tipo: String, a: int) -> bool:
	## ¿El año `a` de la carrera tiene elección de ese tipo («municipal» o «presidencial»)?
	var c: Dictionary = v.cat["calendario"][tipo]
	return posmod(a - int(c["desfase"]), int(c["cada_anios"])) == 0


static func inscripcion_abierta(v: CarreraVida, tipo: String) -> bool:
	## ¿Este semestre es el de inscripción de candidaturas de ese tipo de elección?
	return v.semestre_anio() == 0 and es_anio_eleccion(v, tipo, v.anio())


static func proxima_inscripcion(v: CarreraVida, tipo: String) -> int:
	## Semestre (t) de la próxima inscripción de ese tipo, desde el actual inclusive.
	var t := int(v.st["t"])
	var spa := int(v.cat["semestres_por_anio"])
	var a := v.anio() + (1 if v.semestre_anio() > 0 else 0)
	while not es_anio_eleccion(v, tipo, a):
		a += 1
	return maxi(a * spa, t)


static func en_campana(v: CarreraVida) -> bool:
	## ¿Hay una candidatura cuya elección es este semestre? (Bloquea avanzar hasta jugar las semanas.)
	var c: Dictionary = v.st["candidatura"]
	return not c.is_empty() and int(c["t_eleccion"]) == int(v.st["t"])


static func requisitos(v: CarreraVida, cargo: String, via: String = "") -> Dictionary:
	## {ok, razon}: ¿puede inscribir esta candidatura ahora? `via` solo para la presidencia: «partido», «independiente» o «propio».
	var cargos: Dictionary = v.cat["cargos"]
	if not cargos.has(cargo):
		return {"ok": false, "razon": "cargo_invalido"}
	var c: Dictionary = cargos[cargo]
	var r := ""
	if v.terminada():
		r = "fin"
	elif not bool(c["jugable"]):
		r = "cargo_no_jugable"
	elif not (v.st["candidatura"] as Dictionary).is_empty():
		r = "ya_candidato"
	elif v.edad(int(v.st["t"]) + 1) < int(c["edad_min"]):
		r = "edad"
	elif not inscripcion_abierta(v, String(c["eleccion"])):
		r = "fuera_de_plazo"
	elif cargo == String(v.st["cargo"]) and int(v.st["terminos"]) > int(c.get("reelecciones_max", 0)):
		r = "reelecciones"
	else:
		r = _nominacion(v, c, via if cargo == "presidente" else ("partido" if String(v.st["partido"]) != "" else "independiente"))
	return {"ok": r == "", "razon": r}


static func _nominacion(v: CarreraVida, c: Dictionary, via: String) -> String:
	match via:
		"partido":
			if String(v.st["partido"]) == "":
				return "via_invalida"
			return "" if float(v.st["apoyo_partido"]) >= float(c["apoyo_partido_min"]) else "sin_apoyo_partido"
		"independiente":
			return "" if float(v.st["red"]) >= float(c["red_firmas_min"]) else "sin_firmas"
		"propio":
			if not c.has("red_fundar_min"):
				return "via_invalida"
			return "" if float(v.st["red"]) >= float(c["red_fundar_min"]) and float(v.st["reputacion"]) >= float(c["reputacion_fundar_min"]) else "sin_fundar"
	return "via_invalida"


static func postular(v: CarreraVida, cargo: String) -> Dictionary:
	## Inscribe una candidatura local (concejal o alcalde); la campaña se juega en el semestre de la elección.
	if cargo == "presidente":
		return {"ok": false, "razon": "via_invalida"}
	var req := requisitos(v, cargo)
	if not bool(req["ok"]):
		return req
	v.st["candidatura"] = {"cargo": cargo, "t_eleccion": int(v.st["t"]) + 1, "semana": 0, "puntos": 0.0}
	v.cronica("candidatura", cargo, "")
	v.anotar("v_postular", {"cargo": cargo})
	return {"ok": true}


static func campana(v: CarreraVida, accion: String) -> Dictionary:
	## Una semana de campaña con una acción; en la última semana se vota.
	if not en_campana(v):
		return {"ok": false, "razon": "sin_campana"}
	if String(v.st["pendiente"]) != "":
		return {"ok": false, "razon": "decision_pendiente"}
	var acciones: Dictionary = v.cat["campana"]["acciones"]
	if not acciones.has(accion):
		return {"ok": false, "razon": "accion_invalida"}
	var a: Dictionary = acciones[accion]
	if float(v.st["ahorros"]) < float(a.get("costo", 0.0)):
		return {"ok": false, "razon": "sin_ahorros"}
	var cand: Dictionary = v.st["candidatura"]
	var clave := "camp%d" % int(cand["semana"])
	var p := float(a["puntos"]) + float(a.get("por_red", 0.0)) * float(v.st["red"]) + float(a.get("por_reputacion", 0.0)) * float(v.st["reputacion"])
	p += float(a.get("azar", 0.0)) * v.azar(clave)
	if String(v.st["partido"]) != "":
		p += float(a.get("por_apoyo", 0.0)) * float(v.st["apoyo_partido"])
	v.aplicar({"ahorros": -float(a.get("costo", 0.0))})
	v.aplicar(a["efectos"])
	if a.has("riesgo") and v.azar(clave + "r") < float(a["riesgo"]["prob"]):
		v.aplicar({"reputacion": float(a["riesgo"]["reputacion"])})
		v.cronica("polemica", accion, "")
	if String(a.get("rasgo", "")) != "":
		v.st["focos"][String(a["rasgo"])] = int(v.st["focos"].get(String(a["rasgo"]), 0)) + 1
	cand["puntos"] = float(cand["puntos"]) + p
	cand["semana"] = int(cand["semana"]) + 1
	v.anotar("v_campana", {"accion": accion})
	if int(cand["semana"]) >= int(v.cat["campana"]["semanas"]):
		_resolver(v)
	return {"ok": true}


static func voto(v: CarreraVida, cargo: String, con_ruido: bool) -> float:
	## Porcentaje de votos del jugador (sin ruido: la proyección que ve en campaña).
	var k: Dictionary = v.cat["campana"][cargo]
	var cand: Dictionary = v.st["candidatura"]
	var x := float(k["base"]) + float(k["por_reputacion"]) * float(v.st["reputacion"]) + float(k["por_red"]) * float(v.st["red"])
	x += float(k["por_punto"]) * float(cand.get("puntos", 0.0))
	if String(v.st["partido"]) != "":
		x += float(k["bono_partido"])
	if String(v.st["cargo"]) == cargo:
		x += float(k["bono_titular"]) + float(k["por_gestion"]) * float(v.st["gestion"])
	elif String(v.st["cargo"]) == "concejal" and k.has("bono_concejal"):
		x += float(k["bono_concejal"])
	if con_ruido:
		x += (v.azar("voto") - 0.5) * float(k["ruido"])
	return clampf(x, 0.0, float(k["techo"]))


static func meta(v: CarreraVida, cargo: String, con_ruido: bool) -> float:
	## Lo que hay que superar: el umbral de un escaño de concejal o el voto del rival principal a alcalde.
	var k: Dictionary = v.cat["campana"][cargo]
	if k.has("umbral"):
		return float(k["umbral"])
	return float(k["rival"]) + ((v.azar("rival") - 0.5) * float(k["ruido_rival"]) if con_ruido else 0.0)


static func _resolver(v: CarreraVida) -> void:
	var cargo := String(v.st["candidatura"]["cargo"])
	var tuyo := snappedf(voto(v, cargo, true), 0.1)
	var otro := snappedf(meta(v, cargo, true), 0.1)
	var gano := tuyo >= otro if (v.cat["campana"][cargo] as Dictionary).has("umbral") else tuyo > otro
	v.st["resultado"] = {"cargo": cargo, "tuyo": tuyo, "meta": otro, "gano": gano, "t": int(v.st["t"])}
	v.st["candidatura"] = {}
	if not gano:
		v.aplicar(v.cat["campana"]["efectos_perder"])
		v.cronica("pierde", cargo, str(tuyo))
		return
	v.aplicar(v.cat["campana"]["efectos_ganar"])
	v.cronica("gana", cargo, str(tuyo))
	var c: Dictionary = v.cat["cargos"][cargo]
	if cargo == String(v.st["cargo"]):
		v.st["terminos"] = int(v.st["terminos"]) + 1
	else:
		v.st["terminos"] = 1
		v.st["gestion"] = 0.0
		v.st["cargos"].append({"cargo": cargo, "t": int(v.st["t"])})
	v.st["cargo"] = cargo
	v.st["cargo_hasta"] = int(v.st["t"]) + int(c["periodo_anios"]) * int(v.cat["semestres_por_anio"])
	if not bool(c["compatible_trabajo"]) and String(v.st["trabajo"]) != "":
		v.cronica("renuncia", String(v.st["trabajo"]), "")
		v.st["trabajo"] = ""


static func al_cambiar_semestre(v: CarreraVida) -> void:
	## Al pasar de semestre: el cargo termina si pasó su periodo sin reelección.
	if String(v.st["cargo"]) != "" and int(v.st["t"]) > int(v.st["cargo_hasta"]):
		v.cronica("fin_cargo", String(v.st["cargo"]), "")
		v.st["cargo"] = ""
		v.st["terminos"] = 0


static func ir_a_presidencia(v: CarreraVida, via: String) -> Dictionary:
	## Inscribe la candidatura presidencial (35 años al día de la elección, art. 25 de la Constitución) y cierra la vida civil:
	## la campaña y el gobierno se juegan en la partida de siempre con el resumen de esta carrera.
	var req := requisitos(v, "presidente", via)
	if not bool(req["ok"]):
		return req
	v.st["fin"] = "presidencia"
	v.st["presidencial"] = {"via": via, "partido": String(v.st["partido"])}
	v.cronica("presidencia", via, String(v.st["partido"]))
	v.anotar("v_presidencial", {"via": via})
	return {"ok": true}


static func cargo_mayor(v: CarreraVida) -> String:
	## El cargo más alto que ejerció ("" si ninguno), según data › orden_cargos.
	var orden: Array = v.cat["orden_cargos"]
	var mejor := ""
	for c in v.st["cargos"]:
		if orden.find(String(c["cargo"])) > orden.find(mejor):
			mejor = String(c["cargo"])
	return mejor


static func resumen_presidencial(v: CarreraVida, leyes: Dictionary) -> Dictionary:
	## Lo que la carrera deja a la partida presidencial: afiliación y partido, personaje (biografía por etapas, rasgos y estilo para
	## MotorPersonaje) y bonos acotados de aprobación y capital según reputación, red y el cargo más alto.
	var pc: Dictionary = v.cat["presidencia"]
	var via := String(v.st["presidencial"].get("via", "independiente"))
	var formacion := String(pc["formacion_defecto"])
	var niveles: Array = v.cat["niveles"]
	var nivel_mejor := -1
	for ti in v.st["titulos"]:
		var inst: Dictionary = v.cat["instituciones"][String(ti["institucion"])]
		if niveles.find(String(inst["nivel"])) > nivel_mejor:
			nivel_mejor = niveles.find(String(inst["nivel"]))
			formacion = String(inst["formacion_personaje"])
	var oficio := String(pc["oficio_defecto"])
	var max_o := 0
	var claves_o: Array = (v.st["oficios"] as Dictionary).keys()
	claves_o.sort()
	for o in claves_o:
		if int(v.st["oficios"][o]) > max_o:
			max_o = int(v.st["oficios"][o])
			oficio = String(o)
	var mayor := cargo_mayor(v)
	var etapas := {"formacion": formacion, "oficio": oficio, "politica": String(pc["politica_personaje"].get(mayor, pc["politica_personaje"][""]))}
	var cfg_pj: Dictionary = leyes["personaje"]
	var personaje := {"nombre": String(v.inicio["nombre"]), "etapas": etapas, "rasgos": _rasgos(v, cfg_pj), "estilo": String(cfg_pj["estilo_defecto"])}
	personaje["habilidad"] = MotorPersonaje.habilidad_propuesta(etapas, cfg_pj, leyes["habilidades"])
	var ap := (float(v.st["reputacion"]) - float(pc["centro"])) * float(pc["por_reputacion"]) + float(pc["bono_cargo"].get(mayor, 0.0))
	var cap := (float(v.st["red"]) - float(pc["centro"])) * float(pc["por_red"])
	return {"afiliacion": {"partido": "existente", "independiente": "independiente", "propio": "propio"}.get(via, "independiente"),
		"partido_base": String(v.st["presidencial"].get("partido", "")), "personaje": personaje,
		"bono_aprobacion": snappedf(clampf(ap, -float(pc["tope_aprobacion"]), float(pc["tope_aprobacion"])), 0.1),
		"bono_capital": snappedf(clampf(cap, -float(pc["tope_capital"]), float(pc["tope_capital"])), 0.1),
		"vida": {"edad": v.edad(), "semestres": int(v.st["t"]), "cargos": (v.st["cargos"] as Array).map(func(c: Dictionary) -> String: return String(c["cargo"])),
			"titulos": (v.st["titulos"] as Array).map(func(ti: Dictionary) -> String: return String(ti["carrera"])), "region": String(v.inicio["region"])}}


static func _rasgos(v: CarreraVida, cfg_pj: Dictionary) -> Array:
	## Dos rasgos: los que más se repitieron en los focos y acciones de la carrera; si faltan, los de data › presidencia › rasgos_defecto.
	var pares: Array = []
	for r in v.st["focos"]:
		if (cfg_pj["rasgos"] as Dictionary).has(String(r)):
			pares.append([int(v.st["focos"][r]), String(r)])
	pares.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0] or (x[0] == y[0] and String(x[1]) < String(y[1])))
	var out: Array = []
	for par in pares:
		if out.size() < int(cfg_pj["rasgos_min"]):
			out.append(String(par[1]))
	for r in v.cat["presidencia"]["rasgos_defecto"]:
		if out.size() < int(cfg_pj["rasgos_min"]) and not out.has(String(r)):
			out.append(String(r))
	return out


static func aplicar_a_partido(partido: Dictionary, resumen: Dictionary) -> void:
	## Suma los bonos de la carrera a los indicadores iniciales del partido (acotados a 0..100) y anota la vida en partido.vida.
	var ind: Dictionary = partido["indicadores_iniciales"]
	ind["aprobacion"] = clampf(float(ind["aprobacion"]) + float(resumen["bono_aprobacion"]), 0.0, 100.0)
	ind["capital"] = clampf(float(ind["capital"]) + float(resumen["bono_capital"]), 0.0, 100.0)
	partido["vida"] = (resumen["vida"] as Dictionary).duplicate(true)
