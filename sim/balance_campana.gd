class_name BalanceCampana
extends RefCounted
## Balance de la campaña (docs/DECISIONES.md): cuánto te dio cada cosa que hiciste, en puntos de voto del país que llegaron al día de la elección.
## Sale de la huella que ya guarda CampanaDecisiones (historial), con el nombre de cada acción tomado del registro de acciones y tu respuesta, del
## guardado. Solo lectura: no escribe nada en la partida. La suma de las filas es el total de la noche de la elección («Tu campaña dejó…»).

const DE_PARTIDA := ["maquinaria", "oposicion"]  # con esto llegaste a la campaña: suma, pero no es algo que decidiste en ella


static func filas(m: MotorTurno) -> Array[Dictionary]:
	## En orden: {tipo, sem, region, puntos, en_region, mal, tope, id, titulo, opcion, propia}. `tipo`: «spot», «terreno», «debate», «maquinaria»,
	## «oposicion» o el de la decisión de campaña. `id`: la acción de terreno, el mensaje del spot o cómo terminó el debate. `titulo` y `opcion`: la
	## decisión y lo que respondiste. `tope`: con esa acción tu campaña (o esa región) llegó al máximo que puede sumar.
	var res: Array[Dictionary] = []
	if m == null or not m.mod.campana_dec.activo():
		return res
	var registro := _registro(m)
	var topes: Dictionary = m.mod.campana_dec.cfg()["huella"]
	var error := 0.0  # el historial guarda cada cosa redondeada a centésimas
	var suma := {}  # "" → país; región → lo acumulado allí
	for h: Dictionary in m.mod.campana_dec.historial():
		var fuente := String(h["fuente"])
		var region := String(h["region"])
		var puntos := float(h["nac"]) + float(h["reg"]) * float(m.regiones.pesos.get(region, 0.0))
		error += 0.5 / 100.0
		suma[""] = float(suma.get("", 0.0)) + float(h["nac"])
		if region != "":
			suma[region] = float(suma.get(region, 0.0)) + float(h["reg"])
		if fuente == "spot_regiones" and not res.is_empty() and res[-1]["tipo"] == "spot":  # el spot para regiones, una sola fila
			res[-1]["puntos"] = float(res[-1]["puntos"]) + puntos
			continue
		var tipo := fuente.trim_suffix("_mal")
		var cola: Array = registro.get(tipo, [])
		var d: Dictionary = cola.pop_front() if not cola.is_empty() else {}
		var regional := region != "" and float(h["nac"]) == 0.0
		var tope: bool = absf(float(suma[region if regional else ""])) >= float(topes["tope_region" if regional else "tope_nacional"]) - error
		res.append({"tipo": tipo, "sem": int(h["sem"]), "region": region, "puntos": puntos, "en_region": float(h["reg"]), "mal": fuente != tipo, "tope": tope,
			"id": String(d.get("accion", d.get("mensaje", d.get("resultado", "")))), "titulo": String(d.get("titulo", "")), "opcion": String(d.get("opcion", "")),
			"propia": not DE_PARTIDA.has(tipo)})
	return res


static func total(m: MotorTurno) -> float:
	## Lo que tu campaña dejó para el día de la elección (el mismo número de la pantalla).
	return m.mod.campana_dec.nacional() + m.mod.campana_dec.equivalente_nacional()


static func extremos(m: MotorTurno) -> Dictionary:
	## {mejor, peor} entre lo que decidiste en la campaña. «mejor» falta si nada sumó votos; «peor», si hiciste una sola cosa y sumó; {} si nada.
	var res := {}
	var n := 0
	for f in filas(m):
		if not bool(f["propia"]):
			continue
		n += 1
		if float(f["puntos"]) > float(res.get("mejor", {"puntos": 0.5 / 100.0})["puntos"]):
			res["mejor"] = f
		if not res.has("peor") or float(f["puntos"]) <= float(res["peor"]["puntos"]):
			res["peor"] = f
	if n == 1 and res.has("mejor"):
		res.erase("peor")
	return res


static func _registro(m: MotorTurno) -> Dictionary:
	## Lo que el registro guardó de esta campaña, por tipo y en orden: {spot: [detalle…], terreno: […], debate: […], entrevista: [{titulo, opcion}…], …}.
	var res := {}
	var reg := m.estado.registro_acciones
	var fin := reg.size()
	while fin > 0 and String(reg[fin - 1]["etapa"]) != "campana":
		fin -= 1
	var ini := fin
	while ini > 0 and String(reg[ini - 1]["etapa"]) == "campana":
		ini -= 1
	var respuestas := {}  # id de la decisión → la opción que elegiste
	for ent in m.estado.entradas:
		if String(ent["tipo"]) == "ext" and String(ent.get("modulo", "")) == CampanaDecisiones.MODULO and String(ent["accion"]) == "decidir":
			respuestas[String(ent["a"])] = int(ent["b"])
	var abierta := {}
	for i in range(ini, fin):
		var d: Dictionary = reg[i]["detalle"]
		match String(reg[i]["tipo"]):
			"spot_campana":
				(res.get_or_add("spot", []) as Array).append(d)
			"terreno_campana":
				(res.get_or_add("terreno", []) as Array).append(d)
			"debate":
				(res.get_or_add("debate", []) as Array).append(d)
			"campana_decision":
				abierta = d
			"campana_decision_resuelta":
				(res.get_or_add(String(d["tipo"]), []) as Array).append(_decision(m, abierta, int(respuestas.get(String(d["id"]), -1))))
	return res


static func _decision(m: MotorTurno, d: Dictionary, cual: int) -> Dictionary:
	## {titulo, opcion} de una decisión, como se vieron ({} si no se puede saber).
	var tipo := String(d.get("tipo", ""))
	var p := {"tipo": tipo, "region": String(d.get("region", "")), "medio": String(d.get("medio", "")), "tema": String(d.get("tema", "")), "ev": String(d.get("tema", ""))}
	var cd := m.mod.campana_dec
	var titulo := String(cd.cfg()["eventos"].get(tipo, {}).get("titulo", "")) if tipo != "" else ""
	if tipo == EntrevistasCampana.TIPO:
		titulo = String(EntrevistasCampana.evento(m, p, "")["titulo"])
	elif tipo == MazoCampana.TIPO:
		titulo = String(MazoCampana.evento(m, p, String(cd.rival().get("nombre", "")))["titulo"])
	if titulo == "":
		return {}
	var ops := cd._opciones(p)
	return {"titulo": titulo, "opcion": String(ops[cual]["texto"]) if cual >= 0 and cual < ops.size() else ""}
