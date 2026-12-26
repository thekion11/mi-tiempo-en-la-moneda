class_name CarreraPolitica
extends RefCounted
## Política del modo «Carrera desde cero» (§R15, docs/DISENO_CARRERA_POLITICA.md): requisitos legales reales de cada cargo (edad mínima,
## residencia de dos años, plazo de inscripción, límite de reelecciones de la Ley 21.238, inhabilidad del art. 57 de la Constitución para
## ir al Congreso, mitad del Senado que se renueva; fuentes en data/carrera_vida.json › cargos), nominación por el partido (o primarias,
## Ley 20.640) o firmas de independiente, campaña de semanas con acciones, elección (concejal por umbral, alcalde por mayoría simple,
## gobernador con segunda vuelta del 40 %, consejero regional, diputado y senador por listas con D'Hondt en CarreraListas) y cargo con
## focos propios. Calendario propio: municipales y regionales cada 4 años y presidencial y parlamentarias un año después (inscripción
## en el primer semestre del año de la elección; la elección, en el segundo). Funciones estáticas sobre una CarreraVida.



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
	var t_e := int(v.st["t"]) + 1
	var r := ""
	if v.cerrada() != "":
		r = v.cerrada()
	elif not bool(c["jugable"]):
		r = "cargo_no_jugable"
	elif c.has("nombramiento"):
		r = "por_nombramiento"
	elif not (v.st["candidatura"] as Dictionary).is_empty():
		r = "ya_candidato"
	elif v.edad(t_e) < int(c["edad_min"]):
		r = "edad"
	elif not inscripcion_abierta(v, String(c["eleccion"])):
		r = "fuera_de_plazo"
	elif bool(c.get("senado", false)) and not CarreraListas.renueva_senado(v, v.anio()):
		r = "sin_senado"
	elif bool(c.get("residencia", false)) and not CarreraRed.residencia_ok(v, t_e):
		r = "residencia"
	elif bool(c.get("inhabilidad", false)) and inhabilitado(v, t_e):
		r = "inhabilidad"
	elif cargo == String(v.st["cargo"]) and int(v.st["terminos"]) > int(c.get("reelecciones_max", 0)):
		r = "reelecciones"
	elif int(v.st["primaria_perdida"].get(cargo, -1)) == t_e:
		r = "perdio_primaria"
	else:
		r = _nominacion(v, c, via if cargo == "presidente" else ("partido" if String(v.st["partido"]) != "" else "independiente"))
	return {"ok": r == "", "razon": r}


static func inhabilitado(v: CarreraVida, t_eleccion: int) -> bool:
	## Art. 57 de la Constitución: ¿fue (o es) autoridad local o regional dentro del año anterior a la elección?
	var inh: Dictionary = v.cat["inhabilidad"]
	if (inh["cargos"] as Array).has(String(v.st["cargo"])):
		return true
	var ex: Dictionary = v.st["ex_cargo"]
	return not ex.is_empty() and (inh["cargos"] as Array).has(String(ex["cargo"])) and int(ex["hasta"]) >= t_eleccion - int(inh["semestres"])


static func apoyo_requerido(v: CarreraVida, c: Dictionary) -> float:
	## Apoyo del partido que pide la nominación directa; una mentoría cercana lo rebaja.
	var m := CarreraRed.contacto(v, "mentor")
	var rebaja := 0.0 if m.is_empty() else float(v.cat["contactos"]["tipos"]["mentor"]["nominacion"]) * float(m["vinculo"]) / 100.0
	return float(c["apoyo_partido_min"]) - rebaja - CarreraPartido.nominacion(v)


static func _nominacion(v: CarreraVida, c: Dictionary, via: String) -> String:
	match via:
		"partido":
			if String(v.st["partido"]) == "":
				return "via_invalida"
			return "" if float(v.st["apoyo_partido"]) >= apoyo_requerido(v, c) else "sin_apoyo_partido"
		"independiente":
			return "" if float(v.st["red"]) >= float(c["red_firmas_min"]) else "sin_firmas"
		"propio":
			if not c.has("red_fundar_min"):
				return "via_invalida"
			return "" if float(v.st["red"]) >= float(c["red_fundar_min"]) and float(v.st["reputacion"]) >= float(c["reputacion_fundar_min"]) else "sin_fundar"
	return "via_invalida"


static func postular(v: CarreraVida, cargo: String) -> Dictionary:
	## Inscribe una candidatura (no presidencial); la campaña se juega en el semestre de la elección.
	if cargo == "presidente":
		return {"ok": false, "razon": "via_invalida"}
	var req := requisitos(v, cargo)
	if not bool(req["ok"]):
		return req
	_inscribir(v, cargo)
	v.anotar("v_postular", {"cargo": cargo})
	return {"ok": true}


static func _inscribir(v: CarreraVida, cargo: String) -> void:
	v.st["candidatura"] = {"cargo": cargo, "t_eleccion": int(v.st["t"]) + 1, "semana": 0, "puntos": 0.0, "vuelta": 1, "puntos2": 0.0}
	v.cronica("candidatura", cargo, "")
	CarreraRed.crear_rival(v)
	var e := CarreraRed.contacto(v, "empresario")
	if not e.is_empty():  # aporte legal y declarado de tu contacto empresario
		v.aplicar({"ahorros": float(v.cat["contactos"]["tipos"]["empresario"]["aporte"]) * float(e["vinculo"]) / 100.0})


static func primaria(v: CarreraVida, cargo: String) -> Dictionary:
	## Primaria legal (Ley 20.640) cuando el partido no te nomina directo pero tienes al menos la mitad del apoyo que pide. Ganarla
	## inscribe la candidatura; perderla te deja fuera de ese cargo en esa elección.
	var k: Dictionary = v.cat["primarias"]
	if not (k["cargos"] as Array).has(cargo):
		return {"ok": false, "razon": "cargo_invalido"}
	var req := requisitos(v, cargo, "partido")
	if bool(req["ok"]):
		return {"ok": false, "razon": "primaria_innecesaria"}
	if String(req["razon"]) != "sin_apoyo_partido":
		return req
	var c: Dictionary = v.cat["cargos"][cargo]
	if float(v.st["apoyo_partido"]) < apoyo_requerido(v, c) * float(k["apoyo_fraccion"]):
		return {"ok": false, "razon": "sin_primaria"}
	var op := CarreraRed.contacto(v, "operador")
	var x := float(k["base"]) + float(k["por_apoyo"]) * float(v.st["apoyo_partido"]) + float(k["por_red"]) * float(v.st["red"])
	x += float(k["por_reputacion"]) * float(v.st["reputacion"]) + (v.azar("primaria") - 0.5) * float(k["ruido"])
	if not op.is_empty():
		x += float(v.cat["contactos"]["tipos"]["operador"]["primaria"]) * float(op["vinculo"]) / 100.0
	x = snappedf(clampf(x, 0.0, 100.0), 0.1)
	var gano := x >= float(k["meta"])
	v.aplicar(k["efectos_ganar"] if gano else k["efectos_perder"])
	v.cronica("primaria_gana" if gano else "primaria_pierde", cargo, str(x))
	v.anotar("v_primaria", {"cargo": cargo})
	if gano:
		if cargo == "presidente":
			CarreraPresidencia.cerrar(v, "partido")
		else:
			_inscribir(v, cargo)
	else:
		v.st["primaria_perdida"][cargo] = int(v.st["t"]) + 1
	return {"ok": true, "gano": gano, "votos": x}


static func campana(v: CarreraVida, accion: String) -> Dictionary:
	## Una semana de campaña con una acción; en la última semana se vota (en la segunda vuelta, sus propias semanas).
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
	var clave := "camp%d_%d" % [int(cand["vuelta"]), int(cand["semana"])]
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
	var clave_p := "puntos" if int(cand["vuelta"]) == 1 else "puntos2"
	cand[clave_p] = float(cand[clave_p]) + p
	cand["semana"] = int(cand["semana"]) + 1
	v.anotar("v_campana", {"accion": accion})
	if int(cand["semana"]) >= semanas(v):
		_resolver(v)
	return {"ok": true}


static func semanas(v: CarreraVida) -> int:
	## Semanas de la vuelta en curso (la segunda vuelta de gobernador tiene las suyas).
	var cand: Dictionary = v.st["candidatura"]
	return int(v.cat["balotaje"]["semanas_segunda"]) if int(cand.get("vuelta", 1)) == 2 else int(v.cat["campana"]["semanas"])


static func modo(v: CarreraVida, cargo: String) -> String:
	## Sistema electoral del cargo: «umbral», «mayoria», «balotaje» o «lista».
	return String(v.cat["cargos"][cargo].get("modo", "mayoria"))


static func voto(v: CarreraVida, cargo: String, con_ruido: bool) -> float:
	## Porcentaje de votos del jugador en elecciones uninominales (sin ruido: la proyección que ve en campaña).
	var k: Dictionary = v.cat["campana"][cargo]
	var cand: Dictionary = v.st["candidatura"]
	var x := float(k["base"]) + float(k["por_reputacion"]) * float(v.st["reputacion"]) + float(k["por_red"]) * float(v.st["red"])
	x += float(k["por_punto"]) * float(cand.get("puntos", 0.0)) + float(k.get("por_bono", 1.0)) * CarreraRed.bono(v, cargo)
	if String(v.st["partido"]) != "":
		x += float(k["bono_partido"])
	if String(v.st["cargo"]) == cargo:
		x += float(k["bono_titular"]) + float(k["por_gestion"]) * float(v.st["gestion"])
	elif String(v.st["cargo"]) == "concejal" and k.has("bono_concejal"):
		x += float(k["bono_concejal"])
	elif String(v.st["cargo"]) == "alcalde" and k.has("bono_alcalde"):
		x += float(k["bono_alcalde"])
	if con_ruido:
		x += (v.azar("voto") - 0.5) * float(k["ruido"])
	return clampf(x, 0.0, float(k["techo"]))


static func meta(v: CarreraVida, cargo: String, con_ruido: bool) -> float:
	## Lo que hay que superar: el umbral de un escaño de concejal o el voto del rival principal a alcalde (más fuerte si es tu rival).
	var k: Dictionary = v.cat["campana"][cargo]
	if k.has("umbral"):
		return float(k["umbral"])
	return float(k["rival"]) + CarreraRed.presion(v, "alcalde") + ((v.azar("rival") - 0.5) * float(k["ruido_rival"]) if con_ruido else 0.0)


static func _resolver(v: CarreraVida) -> void:
	var cand: Dictionary = v.st["candidatura"]
	var cargo := String(cand["cargo"])
	var res := {"cargo": cargo, "t": int(v.st["t"]), "modo": modo(v, cargo)}
	match String(res["modo"]):
		"lista":
			res.merge(CarreraListas.calcular(v, cargo, true), true)
		"balotaje":
			if int(cand["vuelta"]) == 1:
				var pv := CarreraListas.primera_vuelta(v, true)
				res.merge(pv, true)
				if bool(pv["pasa"]):  # nadie llegó al 40 % y quedaste entre los dos primeros: segunda vuelta
					cand["vuelta"] = 2
					cand["semana"] = 0
					cand["v1"] = pv
					v.st["resultado"] = res
					v.cronica("segunda_vuelta", cargo, str(pv["tuyo"]))
					return
			else:
				res.merge(cand["v1"], true)
				res["segunda"] = CarreraListas.segunda_vuelta(v, true)
				res["gano"] = float(res["segunda"]) > float(v.cat["balotaje"]["mayoria"])
		_:
			res["tuyo"] = snappedf(voto(v, cargo, true), 0.1)
			res["meta"] = snappedf(meta(v, cargo, true), 0.1)
			res["gano"] = float(res["tuyo"]) >= float(res["meta"]) if String(res["modo"]) == "umbral" else float(res["tuyo"]) > float(res["meta"])
	v.st["resultado"] = res
	v.st["candidatura"] = {}
	var gano := bool(res["gano"])
	var marca := str(res.get("segunda", res.get("tuyo", res.get("lista", 0.0))))
	if String(res["modo"]) != "umbral":
		CarreraRed.duelo(v, gano, cargo)
	if not gano:
		v.aplicar(v.cat["campana"]["efectos_perder"])
		v.cronica("pierde", cargo, marca)
		return
	v.aplicar(v.cat["campana"]["efectos_ganar"])
	v.cronica("gana", cargo, marca)
	_asumir(v, cargo)


static func _asumir(v: CarreraVida, cargo: String) -> void:
	var c: Dictionary = v.cat["cargos"][cargo]
	if cargo == String(v.st["cargo"]):
		v.st["terminos"] = int(v.st["terminos"]) + 1
	else:
		if String(v.st["cargo"]) != "":  # deja el cargo anterior al asumir el nuevo
			v.cronica("fin_cargo", String(v.st["cargo"]), "")
			CarreraGobierno.dejar_cargo(v)
		v.st["terminos"] = 1
		v.st["gestion"] = 0.0
		v.st["cargos"].append({"cargo": cargo, "t": int(v.st["t"])})
		CarreraMandato.iniciar(v, cargo)
	v.st["cargo"] = cargo
	v.st["cargo_hasta"] = int(v.st["t"]) + int(c["periodo_anios"]) * int(v.cat["semestres_por_anio"])
	if not bool(c["compatible_trabajo"]) and String(v.st["trabajo"]) != "":
		v.cronica("renuncia", String(v.st["trabajo"]), "")
		v.st["trabajo"] = ""


static func al_cambiar_semestre(v: CarreraVida) -> void:
	## Al pasar de semestre: el cargo termina si pasó su periodo sin reelección.
	if String(v.st["cargo"]) != "" and int(v.st["t"]) > int(v.st["cargo_hasta"]):
		v.cronica("fin_cargo", String(v.st["cargo"]), "")
		CarreraGobierno.dejar_cargo(v)
		v.st["ex_cargo"]["hasta"] = int(v.st["t"]) - 1
		var exr: Dictionary = v.st["ex_regula"]
		if int(exr.get("hasta", -1)) == int(v.st["t"]):  # dejó el cargo al cerrar el semestre anterior
			exr["hasta"] = int(v.st["t"]) - 1


static func renunciar(v: CarreraVida) -> Dictionary:
	## Renuncia al cargo que ejerces (por ejemplo, un año antes de ir al Congreso, por la inhabilidad del art. 57).
	if v.terminada():
		return {"ok": false, "razon": "fin"}
	if String(v.st["cargo"]) == "":
		return {"ok": false, "razon": "sin_cargo"}
	v.cronica("renuncia_cargo", String(v.st["cargo"]), "")
	CarreraGobierno.dejar_cargo(v)
	v.anotar("v_renunciar", {})
	return {"ok": true}
