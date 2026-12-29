class_name BalanceCampana
extends RefCounted
## Balance de la campaña (docs/DECISIONES.md): cuánto te dio cada cosa que hiciste, en puntos de voto del país que llegaron al día de la elección.
## Sale de la huella que ya guarda CampanaDecisiones (historial), con el nombre de cada acción tomado del registro de esa semana. Solo lectura:
## no cambia la partida. La suma de las filas es el total que muestra la noche de la elección («Tu campaña dejó…»).

const DE_PARTIDA := ["maquinaria", "oposicion"]  # con esto llegaste a la campaña: suma, pero no es algo que decidiste en ella


static func filas(m: MotorTurno) -> Array[Dictionary]:
	## En orden: {tipo, sem, region, puntos, en_region, mal, id, publico, titulo, opcion, propia}. `tipo`: «spot», «terreno», «debate», «maquinaria», «oposicion»
	## o el de la decisión de campaña. `id`: la acción de terreno o el mensaje del spot. `titulo` y `opcion`: la decisión y lo que respondiste.
	var res: Array[Dictionary] = []
	if m == null or not m.mod.campana_dec.activo():
		return res
	var registro := _registro(m)
	for h: Dictionary in m.mod.campana_dec.historial():
		var fuente := String(h["fuente"])
		var region := String(h["region"])
		var puntos := float(h["nac"]) + float(h["reg"]) * float(m.regiones.pesos.get(region, 0.0))
		if fuente == "spot_regiones" and not res.is_empty() and res[-1]["tipo"] == "spot":  # el spot para regiones, una sola fila
			res[-1]["puntos"] = float(res[-1]["puntos"]) + puntos
			continue
		var tipo := fuente.trim_suffix("_mal")
		var cola: Array = registro.get(tipo, [])
		var d: Dictionary = cola.pop_front() if not cola.is_empty() else {}
		res.append({"tipo": tipo, "sem": int(h["sem"]), "region": region, "puntos": puntos, "en_region": float(h["reg"]), "mal": fuente != tipo, "id": String(d.get("accion", d.get("mensaje", ""))),
			"publico": String(d.get("publico", "")), "titulo": String(d.get("titulo", "")), "opcion": String(d.get("opcion", "")), "propia": not DE_PARTIDA.has(tipo)})
	return res


static func total(m: MotorTurno) -> float:
	## La suma de todas las filas: lo que tu campaña dejó para el día de la elección.
	var t := 0.0
	for f in filas(m):
		t += float(f["puntos"])
	return t


static func extremos(m: MotorTurno) -> Dictionary:
	## {mejor, peor} entre lo que decidiste en la campaña ({} si no hiciste nada). «peor» falta si hiciste una sola cosa.
	var lista := filas(m).filter(func(f: Dictionary) -> bool: return bool(f["propia"]))
	if lista.is_empty():
		return {}
	var mejor: Dictionary = lista[0]
	var peor: Dictionary = lista[0]
	for f: Dictionary in lista:
		if float(f["puntos"]) > float(mejor["puntos"]):
			mejor = f
		if float(f["puntos"]) <= float(peor["puntos"]):
			peor = f
	if lista.size() == 1:
		return {"mejor": mejor} if float(mejor["puntos"]) > 0.0 else {"peor": peor}
	return {"mejor": mejor, "peor": peor}


static func _registro(m: MotorTurno) -> Dictionary:
	## Lo que el registro guardó de esta campaña, por tipo y en orden: {spot: [detalle…], terreno: […], entrevista: […], …}.
	var res := {}
	var reg := m.estado.registro_acciones
	var i := reg.size() - 1
	while i >= 0 and String(reg[i]["etapa"]) != "campana":
		i -= 1
	while i >= 0 and String(reg[i]["etapa"]) == "campana":
		var d: Dictionary = reg[i]["detalle"]
		var tipo := String({"spot_campana": "spot", "terreno_campana": "terreno", "campana_decision_resuelta": d.get("tipo", "")}.get(String(reg[i]["tipo"]), ""))
		if tipo != "":
			(res.get_or_add(tipo, []) as Array).push_front(d)
		i -= 1
	return res
