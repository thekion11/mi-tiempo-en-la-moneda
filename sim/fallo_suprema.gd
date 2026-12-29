class_name FalloSuprema
extends RefCounted
## «{candidato} votó contra ti» con algo real que detener (registro de la semana 29-dic-2026, punto 14: «la Corte Suprema dice que
## detuvo tu decreto, y no detiene nada»; diseño de instituciones §5: la Corte que nombraste mueve la probabilidad de que un recurso
## detenga una obra o un decreto). Cuando vence el fallo programado al nombrar a un ministro de la Suprema (NombramientosSenado.nombrar,
## con la probabilidad de su perfil en leyes.json › instituciones › quina › eventos › tu_juez_falla_en_contra › prob_perfil), el recurso
## cae sobre lo más reciente que hiciste sin pasar por el Congreso, dentro de `ventana_semanas` de este gobierno: el último decreto
## (carta sin ley, propuesta ni obra) o la última obra que sigue en construcción. Un decreto queda sin efecto (se devuelve `revierte` de
## sus efectos en `indicadores`); una obra se paraliza `obra_dias` días. Si no hay ninguno, no hay fallo: se vuelve a mirar cada semana
## y, pasadas `espera_semanas`, se descarta. Sin RNG (elige el registro); estado: Nombramientos.st()["detenidos"] = [carta o id de obra].

const _NADA := {}
const _VACIA: Array = []


static func objetivo(m: MotorTurno, nom: Nombramientos, cfg: Dictionary) -> Dictionary:
	## Lo que el fallo detendría hoy: {tipo: «decreto» u «obra», carta, nombre, obra (id), region} o {} si no hay nada que detener.
	var e := m.estado
	var reg := e.registro_acciones
	var desde := e.turno_actual - int(cfg["ventana_semanas"])
	var hechos: Array = nom.leer().get("detenidos", _VACIA)
	var repara := String(nom.leer().get("dec", _NADA).get("carta", ""))  # el decreto que la Contraloría tiene en revisión aún no rige
	for i in range(reg.size() - 1, -1, -1):
		var a: Dictionary = reg[i]
		if String(a["etapa"]) != "gobierno" or int(a["turno"]) < desde:
			break
		var t := String(a["tipo"])
		if t == "carta":
			var cid := String(a["detalle"]["id"])
			var c: Dictionary = m._cartas_por_id.get(cid, _NADA)
			if c.is_empty() or hechos.has(cid) or cid == repara or not es_decreto(c):
				continue
			return {"tipo": "decreto", "carta": cid, "nombre": String(c.get("titulo", cid)), "region": String(a["detalle"].get("region", ""))}
		if t == "obra_iniciada":
			var oid := String(a["detalle"]["obra"])
			if hechos.has(oid):
				continue
			for o in e.obras_en_curso:
				if String(o["id"]) == oid:
					return {"tipo": "obra", "carta": String(o["carta_id"]), "obra": oid, "nombre": String(o["nombre"]), "region": String(o.get("region", ""))}
	return _NADA


static func es_decreto(c: Dictionary) -> bool:
	## Carta que rige por decreto (el mismo criterio de MotorCartas para la toma de razón): sin ley, sin propuesta y sin obra.
	return c["requisitos"].get("ley") == null and c.get("abre_propuesta_comite") == null and c.get("obra") == null and not (c["efectos"] as Array).is_empty()


static func detener(m: MotorTurno, nom: Nombramientos, obj: Dictionary, cfg: Dictionary) -> Array:
	## Aplica el fallo: el decreto deja de regir (devuelve parte de sus efectos) o la obra se paraliza. Devuelve los efectos [{ind, delta}].
	var s := nom.st()
	(s.get_or_add("detenidos", []) as Array).append(String(obj["obra" if String(obj["tipo"]) == "obra" else "carta"]))
	var ef: Array = []
	if String(obj["tipo"]) == "obra":
		for o in m.estado.obras_en_curso:
			if String(o["id"]) == String(obj["obra"]):
				o["dias_totales"] = int(o["dias_totales"]) + int(cfg["obra_dias"])
				o["retrasos"] = int(o.get("retrasos", 0)) + 1
	else:
		var inds: Array = cfg["revierte_ind"]
		var vuelta: Array = []
		for x in m._cartas_por_id[String(obj["carta"])]["efectos"]:
			if inds.has(String(x["ind"])) and float(x["delta"]) != 0.0:
				vuelta.append({"ind": String(x["ind"]), "delta": -float(x["delta"]) * float(cfg["revierte"])})
		ef = nom.efectos(vuelta)
	m.estado.registrar_accion("fallo_suprema", {"tipo": String(obj["tipo"]), "carta": String(obj["carta"]), "obra": String(obj.get("obra", ""))}, true)
	return ef
