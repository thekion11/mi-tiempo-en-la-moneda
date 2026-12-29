class_name EntrevistasGabinete
extends RefCounted
## Ternas y entrevistas del cambio de gabinete (dueño, 14-dic-2026: «Gabinete en crisis: cambios de gabinete con entrevistas a candidatos,
## cada uno con fortalezas y riesgos»). Funciones puras de solo lectura sobre el motor, salvo `inyectar` (ver abajo).
## - Terna de un ministerio: los otros candidatos de data/ministros.json para ese cargo y la figura del elenco ampliado que calza
##   (leyes.json › crisis_gabinete › elenco_candidatos), sin el ministro saliente ni quien ya está en el gabinete; hasta `terna`.
## - Entrevista: cuatro preguntas (prioridades, lealtad, experiencia, polémicas); cada respuesta deja ver un nivel (alta, media, baja)
##   de una parte de la ficha (afinidad con tu partido o con el aliado dueño de la cuota, lealtad y ambición, competencia, riesgo de
##   escándalo y rasgo) con su fortaleza o su riesgo. Lo que no se pregunta queda oculto. Umbrales en crisis_gabinete › entrevista;
##   textos en data/lineas_personajes.json › entrevista (solo presentación: no entran en la huella).
## - Una figura del elenco nombrada ministra entra al catálogo de ministros del motor con su id (misma cara, misma ficha viva): `inyectar`.
##   Lo nombrado queda en estado.extra["crisis_gab"]["elenco"] y `reinyectar` lo repone al restaurar una instantánea.

const PREGUNTAS := ["prioridades", "lealtad", "experiencia", "polemicas"]
const _NADA := {}


static func cfg(m: MotorTurno) -> Dictionary:
	## Sección leyes.json › crisis_gabinete ({} si no existe: el módulo queda apagado).
	return m.catalogo_leyes.get("crisis_gabinete", _NADA)


static func del_elenco(m: MotorTurno, slot: String) -> Dictionary:
	## Figura del elenco ampliado que calza con ese ministerio: {ministerio, id, estilo, bono_ejecucion, riesgo_escandalo, reduccion_costo_pa}
	## y su ficha de data/elenco_ampliado.json en «pj» ({} si no hay o falta el archivo).
	for e in cfg(m).get("elenco_candidatos", []):
		if String(e["ministerio"]) == slot:
			for p in FichasPersonajes.ampliado():
				if String(p["id"]) == String(e["id"]):
					var r: Dictionary = e.duplicate()
					r["pj"] = p
					return r
	return {}


static func terna(m: MotorTurno, slot: String) -> Array[String]:
	## Candidatos para reemplazar al ministro de `slot`: los de data/ministros.json para ese cargo (por id) y la figura del elenco que calza,
	## sin quien ocupa hoy el cargo ni quien ya está en el gabinete. Hasta crisis_gabinete › terna.
	var res: Array[String] = []
	var ids: Array = m.catalogo_ministros.keys()
	ids.sort()
	var el := del_elenco(m, slot)
	var con_elenco := not el.is_empty() and not m.estado.gabinete.has(String(el["id"]))
	var tope := int(cfg(m).get("terna", 3)) - (1 if con_elenco else 0)  # con 4 o más candidatos por cargo (r7) la figura del elenco conserva su lugar
	for id in ids:
		if res.size() >= tope:
			break
		if m.gabinete.slot_de(String(id)) == slot and not m.estado.gabinete.has(String(id)) and (el.is_empty() or String(id) != String(el["id"])):
			res.append(String(id))
	if con_elenco:
		res.append(String(el["id"]))
	return res


static func es_del_elenco(m: MotorTurno, id: String) -> bool:
	## ¿Es una figura del elenco ampliado (aún no nombrada o ya inyectada en el catálogo)?
	return bool(m.catalogo_ministros.get(id, _NADA).get("elenco", false)) or not m.catalogo_ministros.has(id)


static func datos(m: MotorTurno, slot: String, id: String) -> Dictionary:
	## Ficha completa del candidato (para la entrevista y las pruebas; la interfaz solo muestra lo que se reveló): {id, nombre, cargo, estilo,
	## publico (texto de presentación), perfil, afinidad, aliado, afinidad_aliado, lealtad, ambicion, competencia, relacion, riesgo, rasgo, elenco}.
	var mi: Dictionary = m.catalogo_ministros.get(id, _NADA)
	var el := {} if not mi.is_empty() and not bool(mi.get("elenco", false)) else del_elenco(m, slot)
	var b := FichasPersonajes.base(m, id)
	var vivo := m.mod.profundidad.estado_de(id)
	var perfil: Dictionary = FichasPersonajes.eje(mi.get("perfil", el.get("pj", _NADA).get("ideologia", b.get("perfil", {}))))
	var dist := float(m.catalogo_leyes["gabinete"]["identidad"]["distancia_max"])
	var res := {"id": id, "slot": slot, "nombre": String(mi.get("alias", el.get("pj", _NADA).get("nombre", b.get("nombre", id)))),
		"cargo": String(m.catalogo_ministros.get(slot, _NADA).get("cartera", slot)), "estilo": String(mi.get("estilo", el.get("estilo", ""))),
		"publico": String(mi.get("rasgo", el.get("pj", _NADA).get("rol", ""))), "perfil": perfil, "elenco": not el.is_empty(),
		"afinidad": FichasPersonajes.afinidad(perfil, m.estado.partido, dist),
		"lealtad": float(vivo.get("lealtad", b.get("lealtad", 50.0))), "ambicion": float(vivo.get("ambicion", b.get("ambicion", 50.0))),
		"competencia": float(vivo.get("competencia", b.get("competencia", 50.0))), "relacion": float(vivo.get("relacion", 50.0)),
		"rasgo": String(vivo.get("rasgo", b.get("rasgo", ""))),
		"riesgo": float(mi.get("riesgo_escandalo", el.get("riesgo_escandalo", 0.0))), "aliado": "", "afinidad_aliado": 1.0}
	for pid in m.estado.coalicion:
		if (m.estado.coalicion[pid].get("ministros", []) as Array).has(slot) and m.coalicion.partidos.has(pid):
			res["aliado"] = String(m.coalicion.partidos[pid].get("sigla", pid))
			res["aliado_id"] = String(pid)
			res["afinidad_aliado"] = FichasPersonajes.afinidad(FichasPersonajes.eje(m.coalicion.partidos[pid]["ideologia"]), {"eje_eco": perfil["eco"], "eje_inst": perfil["inst"]},
					float(m.catalogo_leyes["coalicion"]["distancia_max"]))
			break
	return res


static func nivel(m: MotorTurno, d: Dictionary, pregunta: String) -> String:
	## Nivel que deja ver la pregunta: «alta» (fortaleza), «media», «baja» (riesgo), «rota» (lealtad de alguien que ya sacaste) o «aliado»
	## (prioridades que chocan con el partido dueño de la cuota del ministerio). "" si la pregunta no existe.
	var c: Dictionary = cfg(m)["entrevista"]
	match pregunta:
		"prioridades":
			if float(d["afinidad"]) < float(c["afinidad_baja"]):
				return "baja"
			if String(d["aliado"]) != "" and float(d["afinidad_aliado"]) < float(c["afinidad_baja"]):
				return "aliado"
			return "alta" if float(d["afinidad"]) >= float(c["afinidad_alta"]) else "media"
		"lealtad":
			if float(d["relacion"]) < float(c["relacion_rota"]):
				return "rota"
			if float(d["lealtad"]) < float(c["lealtad_baja"]) or float(d["ambicion"]) >= float(c["ambicion_alta"]):
				return "baja"
			return "alta" if float(d["lealtad"]) >= float(c["lealtad_alta"]) else "media"
		"experiencia":
			if float(d["competencia"]) < float(c["competencia_baja"]):
				return "baja"
			return "alta" if float(d["competencia"]) >= float(c["competencia_alta"]) else "media"
		"polemicas":
			if float(d["riesgo"]) >= float(c["riesgo_alto"]) or (c["rasgos_riesgosos"] as Array).has(String(d["rasgo"])):
				return "baja"
			return "alta" if float(d["riesgo"]) <= float(c["riesgo_bajo"]) else "media"
	return ""


static func responder(m: MotorTurno, slot: String, id: String, pregunta: String) -> Dictionary:
	## Respuesta a una pregunta: {pregunta, texto_pregunta, nivel, respuesta, fortaleza, riesgo, revela}. La respuesta sale del banco de
	## líneas (elegida por el id y la pregunta: siempre la misma); fortaleza o riesgo, si los hay, y la parte de la ficha que se reveló.
	var d := datos(m, slot, id)
	var nv := nivel(m, d, pregunta)
	var t: Dictionary = FichasPersonajes.lineas().get("entrevista", _NADA)
	var banco: Array = t.get("respuestas", _NADA).get(pregunta, _NADA).get("media" if nv == "aliado" else nv, [])
	var vars := {"partido": String(m.estado.partido.get("nombre", "tu partido")), "aliado": String(d["aliado"]), "cargo": String(d["cargo"])}
	var resp := _llenar(String(banco[Huella.fnv32("%s:%s" % [id, pregunta]) % banco.size()]) if not banco.is_empty() else "", vars)
	var fort := _llenar(String(t.get("fortalezas", _NADA).get(pregunta, _NADA).get(nv, "")), vars)
	var ries := _llenar(String(t.get("riesgos", _NADA).get(pregunta, _NADA).get(nv, "")), vars)
	var rv := String(t.get("revela", _NADA).get(pregunta, ""))
	match pregunta:
		"prioridades":
			rv = rv.replace("{valor}", str(roundi(float(d["afinidad"]) * 100.0)))
		"lealtad":
			rv = rv.replace("{valor2}", str(roundi(float(d["ambicion"])))).replace("{valor}", str(roundi(float(d["lealtad"]))))
		"experiencia":
			rv = rv.replace("{valor}", str(roundi(float(d["competencia"]))))
		"polemicas":
			rv = rv.replace("{valor}", String(t.get("riesgo_nivel", _NADA).get(nv, nv)))
	return {"pregunta": pregunta, "texto_pregunta": String(t.get("preguntas", _NADA).get(pregunta, pregunta)), "nivel": nv, "respuesta": resp,
		"fortaleza": fort, "riesgo": ries, "revela": rv}


static func _llenar(s: String, vars: Dictionary) -> String:
	for k in vars:
		s = s.replace("{%s}" % k, String(vars[k]))
	return s


static func resumen(respuestas: Array) -> String:
	## «Técnica sólida, pero choca con el partido»: fortalezas y riesgos de lo ya preguntado en una línea ("" si aún no se sabe nada).
	var f: Array[String] = []
	var r: Array[String] = []
	for x in respuestas:
		if String(x["fortaleza"]) != "":
			f.append(minuscula_inicial(String(x["fortaleza"])))
		if String(x["riesgo"]) != "":
			r.append(minuscula_inicial(String(x["riesgo"])))
	var s := ", ".join(f)
	if not r.is_empty():
		s = ("%s, pero %s" % [s, " y ".join(r)]) if s != "" else " y ".join(r)
	return s.left(1).to_upper() + s.substr(1)


static func minuscula_inicial(s: String) -> String:
	## Una pieza en medio de la frase: solo su primera letra va en minúscula («Choca con RN» -> «choca con RN»); el resto, con sus siglas
	## y nombres propios, queda igual, y una pieza que parte con una sigla («PS…») no se toca.
	var w := s.get_slice(" ", 0)
	if w.length() > 1 and w == w.to_upper() and w != w.to_lower():
		return s
	return s.left(1).to_lower() + s.substr(1)


static func inyectar(m: MotorTurno, slot: String, id: String) -> void:
	## Una figura del elenco nombrada ministra entra al catálogo de ministros de este motor con su id y los números de
	## crisis_gabinete › elenco_candidatos; el área y la cartera son las del ministerio. No toca los datos compartidos.
	if m.catalogo_ministros.has(id):
		return
	var el := del_elenco(m, slot)
	var base: Dictionary = m.catalogo_ministros.get(slot, _NADA)
	if el.is_empty() or base.is_empty():
		return
	var pj: Dictionary = el["pj"]
	m.catalogo_ministros[id] = {"id": id, "cartera": base["cartera"], "alias": String(pj.get("nombre", id)), "categoria_afin": base["categoria_afin"],
		"reduccion_costo_pa": el["reduccion_costo_pa"], "bono_ejecucion": el["bono_ejecucion"], "riesgo_escandalo": el["riesgo_escandalo"],
		"ministerio": slot, "estilo": el["estilo"], "rasgo": String(pj.get("rasgo", "")).left(80), "perfil": FichasPersonajes.eje(pj.get("ideologia", 0.0)),
		"frase": "", "bio": String(pj.get("rol", "")), "elenco": true}
	FichasPersonajes._cache.erase(id)  # su ficha base pasa a ser la de un ministro (la ficha viva sigue igual)


static func reinyectar(m: MotorTurno) -> void:
	## Repone en el catálogo a las figuras del elenco nombradas en la partida (al restaurar una instantánea, que no rehace las entradas).
	var nombrados: Dictionary = m.estado.extra.get("crisis_gab", _NADA).get("elenco", _NADA)
	for id in nombrados:
		inyectar(m, String(nombrados[id]), String(id))
