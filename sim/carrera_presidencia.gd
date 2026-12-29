class_name CarreraPresidencia
extends RefCounted
## Salto del modo «Carrera desde cero» (§R15) a la partida presidencial de siempre: inscripción de la candidatura (directa por el
## partido, como independiente, fundando partido propio o tras ganar la primaria) y lo que la vida deja a la campaña: personaje
## (biografía, rasgos, estilo y habilidad para MotorPersonaje), afiliación, bonos acotados de aprobación y capital y, desde la
## fase 3, la herencia de CarreraHerencia (figuras, esqueletos, reputación, rival del debate y cohesión) y el resumen de la vida.


static func ir_a_presidencia(v: CarreraVida, via: String) -> Dictionary:
	## Inscribe la candidatura presidencial (35 años al día de la elección, art. 25 de la Constitución) y cierra la vida civil:
	## la campaña y el gobierno se juegan en la partida de siempre con el resumen de esta carrera. Por primarias: CarreraPolitica.primaria.
	var req := CarreraPolitica.requisitos(v, "presidente", via)
	if not bool(req["ok"]):
		return req
	cerrar(v, via)
	v.anotar("v_presidencial", {"via": via})
	return {"ok": true}


static func cerrar(v: CarreraVida, via: String) -> void:
	## Cierra la vida civil con la candidatura presidencial inscrita (directa o tras ganar la primaria).
	CarreraGobierno.dejar_cargo(v)
	v.st["fin"] = "presidencia"
	v.st["presidencial"] = {"via": via, "partido": String(v.st["partido"])}
	v.cronica("presidencia", via, String(v.st["partido"]))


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
	var oc: Dictionary = leyes["expresidente"]["otro_cargo"]  # §R23: «presidente» (al volver de La Moneda) cuenta como el cargo más alto
	var politica := String(oc["politica_presidente"]) if mayor == "presidente" else String(pc["politica_personaje"].get(mayor, pc["politica_personaje"][""]))
	var etapas := {"formacion": formacion, "oficio": oficio, "politica": politica}
	var cfg_pj: Dictionary = leyes["personaje"]
	var personaje := {"nombre": String(v.inicio["nombre"]), "etapas": etapas, "rasgos": _rasgos(v, cfg_pj), "estilo": String(cfg_pj["estilo_defecto"])}
	personaje["habilidad"] = MotorPersonaje.habilidad_propuesta(etapas, cfg_pj, leyes["habilidades"])
	var ap := (float(v.st["reputacion"]) - float(pc["centro"])) * float(pc["por_reputacion"]) + (float(oc["bono_cargo_presidente"]) if mayor == "presidente" else float(pc["bono_cargo"].get(mayor, 0.0)))
	var cap := (float(v.st["red"]) - float(pc["centro"])) * float(pc["por_red"])
	var vida := CarreraEpilogo.resumen(v)
	vida["rival"] = CarreraHerencia.rival(v)
	vida["familia"] = CarreraFamilia.herencia(v)  # quién te espera en La Moneda de noche (NocheFamilia)
	vida["habilidad"] = CarreraHerencia.puntos_habilidad(v, leyes)
	vida["estado"] = CarreraMoneda.copia(v)  # §R23: para volver a la Carrera al dejar La Moneda
	var previo := CarreraMoneda.previo(v)  # §R23: si ya pasaste por La Moneda, tu legado y la reforma vigente
	var propio := String(v.st["presidencial"].get("partido", "")) == "propio"
	return {"previo": previo, "bono_legado": float(LegadoCarrera.resumen(previo.get("carrera", []), leyes["legado_carrera"])["bono"]) if not previo.is_empty() else 0.0,
		"afiliacion": "propio" if propio else {"partido": "existente", "independiente": "independiente", "propio": "propio"}.get(via, "independiente"),
		"partido_base": "" if propio else String(v.st["presidencial"].get("partido", "")), "personaje": personaje,
		"partido_propio": vida["partido_propio"],
		"bono_aprobacion": snappedf(clampf(ap, -float(pc["tope_aprobacion"]), float(pc["tope_aprobacion"])), 0.1),
		"bono_capital": snappedf(clampf(cap, -float(pc["tope_capital"]), float(pc["tope_capital"])), 0.1),
		"herencia": {"personaje": CarreraHerencia.personaje(v), "cohesion": CarreraHerencia.cohesion(v)}, "vida": vida}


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
	## Suma los bonos de la carrera (y el del legado si ya gobernaste, §R23) a los indicadores iniciales del partido (acotados a 0..100) y
	## anota la vida en partido.vida (con la copia de la vida en partido.vida.estado) y, si ya pasaste por La Moneda, partido.previo.
	var ind: Dictionary = partido["indicadores_iniciales"]
	ind["aprobacion"] = clampf(float(ind["aprobacion"]) + float(resumen["bono_aprobacion"]) + float(resumen.get("bono_legado", 0.0)), 0.0, 100.0)
	ind["capital"] = clampf(float(ind["capital"]) + float(resumen["bono_capital"]), 0.0, 100.0)
	partido["vida"] = (resumen["vida"] as Dictionary).duplicate(true)
	if not (resumen.get("previo", {}) as Dictionary).is_empty():  # §R23: CarreraMoneda.al_crear lo pasa a la partida
		partido["previo"] = (resumen["previo"] as Dictionary).duplicate(true)
	CarreraHerencia.aplicar(partido, resumen)
