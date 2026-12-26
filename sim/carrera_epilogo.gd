class_name CarreraEpilogo
extends RefCounted
## Retiro, epílogo y logros de la vida del modo «Carrera desde cero» (§R15 fase 3). Al retirarte (o a los 80 años, o al terminar la
## partida presidencial a la que llegaste desde la carrera) se arma el resumen de tu vida: cargos, títulos, leyes, obras, empresa,
## liderazgo, rival y marcas. De ese resumen salen el destino del epílogo (el primero de data › epilogo › destinos que se cumple) y
## los logros de tu vida (data › logros; ids «vida_*», que se guardan en la colección aparte de los logros del gobierno).


static func retirarse(v: CarreraVida) -> Dictionary:
	## Te retiras de la vida pública cuando quieras (sin campaña ni decisiones pendientes): la vida termina con su epílogo.
	if v.cerrada() != "":
		return {"ok": false, "razon": v.cerrada()}
	if v.bloqueo() != "" or not (v.st["candidatura"] as Dictionary).is_empty():
		return {"ok": false, "razon": "en_campana_o_pendiente"}
	if String(v.st["cargo"]) != "":
		v.cronica("renuncia_cargo", String(v.st["cargo"]), "")
		CarreraGobierno.dejar_cargo(v)
	v.st["fin"] = "retiro"
	v.cronica("retiro_voluntario", "", "")
	v.anotar("v_retirarse", {})
	return {"ok": true}


static func resumen(v: CarreraVida) -> Dictionary:
	## Resumen de la vida para el epílogo, los logros y la partida presidencial (solo datos, sin textos).
	var cargos: Array = []
	for c in v.st["cargos"]:
		if not cargos.has(String(c["cargo"])):
			cargos.append(String(c["cargo"]))
	var abiertas: Array = (v.st["flags"] as Array).filter(func(f: String) -> bool: return (v.cat["lastres"] as Dictionary).has(f) and f != "nota")
	var r: Dictionary = v.st["rival"]
	var pp: Dictionary = v.st["partido_propio"]
	var h: Dictionary = v.st["hitos"]
	var out := {"edad": v.edad(), "semestres": int(v.st["t"]), "region": String(v.inicio["region"]), "region_final": v.region(), "cargos": cargos,
		"titulos": (v.st["titulos"] as Array).map(func(ti: Dictionary) -> String: return String(ti["carrera"])),
		"leyes": (v.st["leyes"] as Array).size(), "obras": (v.st["obras"] as Array).size(), "votos": (v.st["votos"] as Array).size(),
		"contactos": (v.st["contactos"] as Array).map(func(c: Dictionary) -> Dictionary: return {"tipo": String(c["tipo"]), "nombre": String(c["nombre"]), "vinculo": snappedf(float(c["vinculo"]), 0.1)}),
		"rival": {} if r.is_empty() else {"nombre": String(r["nombre"]), "partido": String(r["partido"]), "fuerza": snappedf(float(r["fuerza"]), 0.1), "duelos": int(r["duelos"]), "ganados": int(r["ganados"])},
		"marcas": abiertas, "lider": String(h.get("lider", "")), "partido_propio": {} if not CarreraPartido.inscrito(v) else {"nombre": String(pp["nombre"]), "sigla": String(pp["sigla"]), "orientacion": String(pp["orientacion"])},
		"empresa": int(h.get("empresa", 0)), "laboral": int(h.get("laboral", 0)), "puerta": bool(h.get("puerta", false)),
		"reputacion": snappedf(float(v.st["reputacion"]), 0.1), "red": snappedf(float(v.st["red"]), 0.1), "presidencial": String(v.st["fin"]) == "presidencia",
		"fin": String(v.st["fin"])}
	CarreraLiceo.al_resumen(v, out)  # §R24: claves de los logros del liceo, solo si la vida empezó en el liceo
	return out


static func cumple(req: Dictionary, vida: Dictionary) -> bool:
	## ¿El resumen de la vida cumple los requisitos de un logro o de un destino del epílogo?
	var cargos: Array = vida.get("cargos", [])
	for k in req:
		var x: Variant = req[k]
		var ok := true
		match String(k):
			"titulos_min":
				ok = (vida.get("titulos", []) as Array).size() >= int(x)
			"magister":
				ok = (vida.get("titulos", []) as Array).has("magister_politicas")
			"cargo":
				ok = cargos.has(String(x))
			"cargo_en":
				ok = (x as Array).any(func(c: String) -> bool: return cargos.has(c))
			"cargos_min":
				ok = cargos.size() >= int(x)
			"leyes_min", "obras_min":
				ok = int(vida.get(String(k).trim_suffix("_min"), 0)) >= int(x)
			"lider":
				ok = String(vida.get("lider", "")) == "presidencia"
			"partido_propio":
				ok = not (vida.get("partido_propio", {}) as Dictionary).is_empty()
			"empresa_nivel_min":
				ok = int(vida.get("empresa", 0)) >= int(x)
			"nivel_laboral_min":
				ok = int(vida.get("laboral", 0)) >= int(x)
			"desde_liceo", "liceo_ceal", "liceo_ceal_postulo", "paes_mejorada":  # §R24
				ok = bool(vida.get(String(k), false))
			"paes_min":
				ok = int(vida.get("paes", 0)) >= int(x)
			"flag":
				ok = (vida.get("flags", []) as Array).has(String(x))
			"rival_ganados_min":
				ok = int(vida.get("rival", {}).get("ganados", 0)) >= int(x)
			"sin_lastres":
				ok = (vida.get("marcas", []) as Array).is_empty()
			"presidencial", "presidente", "puerta":
				ok = bool(vida.get(String(k), false))
			"mandato":
				ok = String(vida.get("mandato", "")) == String(x)
			"edad_min":
				ok = int(vida.get("edad", 0)) >= int(x)
			_:
				ok = false
		if not ok:
			return false
	return true


static func logros(vida: Dictionary, cat: Dictionary) -> Array[String]:
	## Ids de los logros de la vida que cumple el resumen (en el orden de data › logros).
	var out: Array[String] = []
	for l in cat.get("logros", []):
		if cumple(l["requisitos"], vida):
			out.append(String(l["id"]))
	return out


static func destino(vida: Dictionary, cat: Dictionary) -> Dictionary:
	## El destino del epílogo: el primero de data › epilogo › destinos cuyos requisitos se cumplen.
	for d in cat["epilogo"]["destinos"]:
		if cumple(d["requisitos"], vida):
			return d
	return {}


static func con_gobierno(vida: Dictionary, etapa: String) -> Dictionary:
	## El resumen de la vida con el final de la partida presidencial: ganaste si llegaste a gobernar; «mandato», cómo terminó.
	var r := vida.duplicate(true)
	r["presidencial"] = true
	r["presidente"] = etapa != "derrota_electoral"
	r["mandato"] = etapa
	if r["presidente"] and not (r["cargos"] as Array).has("presidente"):
		r["cargos"].append("presidente")
	return r
