class_name JuicioLinea
extends RefCounted
## Nota de 1 a 7 de una línea trazada por el jugador, de dónde sale y qué mirar primero (AnalisisLinea). El texto lo pone la interfaz.


static func juzgar(a: Dictionary, mo: Dictionary, ver: Dictionary, sube_cerro: bool) -> Dictionary:
	## {nota, cruda: la misma sin topes ni redondeo, usd_viaje, partes: [{clave, baja}] de la que más baja a la que menos, obs: [{clave, tono, …}] de la más urgente a la menos}.
	var usd := float(a["costo"]) * 1000 * 1000 / maxf(1.0, float(a["viajes"]))
	var partes := {}
	var obs: Array = []
	partes["costo"] = clampf(inverse_lerp(float(ver["usd_viaje_bueno"]), float(ver["usd_viaje_malo"]), usd), 0.0, 1.0) * float(ver["baja_costo"])
	partes["repetida"] = float(a["superpuesta"]) * float(ver["baja_superpuesta"])
	partes["vecinos"] = float(ver["baja_rechazo"][a["rechazo"]])
	var nueva := float(a["hab_nuevos"]) / maxf(1.0, float(a["hab"]))
	var poca := nueva < float(ver["nueva_min"])
	var pegada := float(a["superpuesta"]) >= float(ver["superpuesta"])
	if pegada:
		obs.append({"clave": "superpuesta", "tono": "mal", "pct": a["superpuesta"], "linea": a["superpuesta_con"]})
	elif poca:
		obs.append({"clave": "poca_nueva", "tono": "mal", "pct": nueva})
	if int(a["vuelta"]) >= 0:
		partes["vuelta"] = float(ver["baja_vuelta"])
		obs.append({"clave": "vuelta", "tono": "mal", "i": a["vuelta"]})
	var baja := float(ver["baja_distancia"])
	var kms: PackedFloat32Array = a["km_tramos"]
	partes["distancia"] = 0.0
	for x in [["cerca", float(mo["ideal_m"][0]), -1.0], ["lejos", float(mo["max_km_estacion"]), 1.0]]:
		for i in range(kms.size()):
			if (kms[i] * 1000 - float(x[1])) * float(x[2]) > 0.0:
				obs.append({"clave": x[0], "tono": "ojo", "i": i, "m": kms[i] * 1000})
				partes["distancia"] += baja
				break
	var pierde: Array = a["pierde"]
	var sola := (a["combinaciones"] as Array).is_empty()
	var faltan := 0
	for p in pierde:
		faltan += (p["l"] as Array).size()
	partes["combina"] = (float(ver["baja_sin_combinacion"]) if sola else 0.0) + minf(float(ver["tope_cruce"]), faltan * float(ver["baja_cruce"]))
	if not pierde.is_empty():
		obs.append({"clave": "pierde", "tono": "ojo"}.merged(pierde[0]))
	elif sola:
		obs.append({"clave": "sin_combinacion", "tono": "ojo"})
	var cerradas: Array = a["cerradas"]
	partes["curvas"] = minf(float(ver["tope_curva"]), cerradas.size() * float(ver["baja_curva"]))
	if not cerradas.is_empty():
		obs.append({"clave": "curva", "tono": "ojo", "n": cerradas.size()}.merged(cerradas[0]))
	if float(a["cuesta_m"]) > 0.0:
		obs.append({"clave": "cuesta", "tono": "ojo", "m": a["cuesta_m"]})
	if float(a["lleno"]) > 1.0:
		obs.append({"clave": "llena", "tono": "ojo", "quieren": a["quieren"], "caben": a["viajes"]})
	if String(a["rechazo"]) != "Bajo":
		obs.append({"clave": "rechazo", "tono": "mal" if String(a["rechazo"]) == "Alto" else "ojo", "n": a["expropiaciones"]})
	var nota := float(ver["nota_max"])
	for k in partes:
		nota -= float(partes[k])
	var buena := float(ver["nota_buena"])
	if poca or pegada:  # sin gente nueva no es una buena línea, por barata que salga
		partes["poca_nueva"] = maxf(0.0, nota - (buena - float(ver["paso_nota"])))
		nota -= float(partes["poca_nueva"])
	if sube_cerro:
		partes["cerro"] = maxf(0.0, nota - float(ver["nota_cerro"]))
		nota -= float(partes["cerro"])
	var cruda := nota
	nota = snappedf(clampf(nota, float(ver["nota_min"]), float(ver["nota_max"])), float(ver["paso_nota"]))
	if sube_cerro:
		obs.push_front({"clave": "cerro", "tono": "mal"})
	elif nota >= buena:
		obs.push_front({"clave": "buena", "tono": "bien", "hab": a["hab_nuevos"]})
	elif not pegada and float(partes["costo"]) >= maxf(float(ver["aviso_costo"]), float(partes["repetida"])):  # el costo es lo que más baja la nota
		obs.push_front({"clave": "cara", "tono": "mal", "usd": usd})
	elif obs.is_empty():
		obs.append({"clave": "regular", "tono": "ojo", "usd": usd})
	var lista: Array = []
	for k in partes:
		if float(partes[k]) >= float(ver["paso_nota"]) * 0.5:
			lista.append({"clave": k, "baja": partes[k]})
	lista.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x["baja"]) > float(y["baja"]) or (float(x["baja"]) == float(y["baja"]) and String(x["clave"]) < String(y["clave"])))
	return {"nota": nota, "cruda": cruda, "usd_viaje": usd, "partes": lista, "obs": obs}
