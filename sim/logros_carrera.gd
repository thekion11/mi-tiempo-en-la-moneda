class_name LogrosCarrera
extends RefCounted
## Logros para rejugar (dueño, 14-dic-2026: «Logros y finales: más finales distintos según tu legado, y logros para rejugar»). Al ver la
## pantalla de fin de un periodo se revisan los requisitos de leyes.json › logros_carrera › catalogo contra el resumen del periodo
## (Desenlaces.resumen) más tres cifras de la colección entre partidas: finales_vistos, mandatos_total y partidas_total. Los logrados se
## guardan en la colección (game/componentes/coleccion.gd), junto a los logros del gobierno y los finales. No dan bonos ni tocan la
## simulación. Algunos son secretos (su nombre se ve al lograrlo). Los que piden una sola cifra mínima muestran tu progreso: la mejor
## marca guardada en la colección. Textos en data/desenlaces.json › logros, con marcas {requisito} que se llenan con la cifra de leyes.json.


static func catalogo(leyes: Dictionary) -> Array:
	## Logros de carrera en el orden de leyes.json: [{id, secreto, requisitos}].
	return leyes.get("logros_carrera", {}).get("catalogo", [])


static func cumplidos(r: Dictionary, leyes: Dictionary) -> Array[String]:
	## Ids de los logros cuyos requisitos cumple el resumen `r` (con las cifras de la colección ya sumadas).
	var res: Array[String] = []
	for l in catalogo(leyes):
		if Desenlaces.cumple(l["requisitos"], r, leyes["legado_carrera"]):
			res.append(String(l["id"]))
	return res


static func con_coleccion(r: Dictionary, finales_vistos: int, mandatos_total: int, partidas_total: int) -> Dictionary:
	## Copia del resumen con las cifras de la colección entre partidas (para los logros de varias partidas).
	var c := r.duplicate()
	c["finales_vistos"] = finales_vistos
	c["mandatos_total"] = mandatos_total
	c["partidas_total"] = partidas_total
	return c


static func meta(l: Dictionary) -> Dictionary:
	## Cifra única que el logro pide como mínimo ({campo, valor}) o {} si pide varias cosas o un máximo: solo esos muestran progreso.
	var mins: Array = []
	for k in l["requisitos"]:
		var clave := String(k)
		if clave.ends_with("_max") or clave == "tramo_min" or clave == "carta_ejecutada":
			return {}
		if clave == "semanas_min":  # pide un mandato completo: condición de entrada, no una marca que mejorar
			continue
		if clave.ends_with("_min"):
			mins.append(clave)
	if mins.size() != 1:
		return {}
	return {"campo": String(mins[0]).substr(0, String(mins[0]).length() - 4), "valor": float(l["requisitos"][mins[0]])}


static func texto(l: Dictionary) -> Dictionary:
	## {nombre, texto} del logro, con las cifras de sus requisitos escritas en el texto.
	var t: Dictionary = Desenlaces.textos().get("logros", {}).get(String(l["id"]), {})
	var v := {}
	for k in l["requisitos"]:
		v[String(k)] = RelatoDesenlace.cifra(l["requisitos"][k]) if (l["requisitos"][k] is float or l["requisitos"][k] is int) else String(l["requisitos"][k])
	return {"nombre": String(t.get("nombre", l["id"])), "texto": String(t.get("texto", "")).format(v)}


static func filas(leyes: Dictionary, logrados: Dictionary, mejores: Dictionary) -> Array[Dictionary]:
	## Para la galería: [{id, nombre, texto, logrado, secreto, progreso, meta}]: un secreto no logrado va con el texto de «secreto»;
	## progreso y meta (cifras) solo en los que piden una cifra mínima y aún no se logran (progreso = mejor marca guardada, hasta la meta).
	var res: Array[Dictionary] = []
	var sec: Dictionary = Desenlaces.textos().get("secreto", {})
	for l in catalogo(leyes):
		var id := String(l["id"])
		var ok := logrados.has(id)
		var oculto := bool(l.get("secreto", false)) and not ok
		var t := texto(l)
		var f := {"id": id, "nombre": String(sec.get("nombre", "???")) if oculto else t["nombre"], "texto": String(sec.get("texto", "")) if oculto else t["texto"],
			"logrado": ok, "secreto": bool(l.get("secreto", false)), "progreso": -1.0, "meta": -1.0}
		var mt := meta(l)
		if not ok and not oculto and not mt.is_empty():
			f["meta"] = float(mt["valor"])
			f["progreso"] = minf(float(mejores.get(String(mt["campo"]), 0.0)), float(mt["valor"]))
		res.append(f)
	return res


static func mejores(previos: Dictionary, r: Dictionary, leyes: Dictionary) -> Dictionary:
	## Mejores marcas para el progreso: por cada campo que algún logro pide como cifra mínima, el mayor valor visto en un fin de periodo.
	var res := previos.duplicate()
	for l in catalogo(leyes):
		var mt := meta(l)
		if mt.is_empty() or not (r.get(mt["campo"]) is float or r.get(mt["campo"]) is int):
			continue
		var req: Dictionary = l["requisitos"]
		if (req.has("motivo") and String(req["motivo"]) != String(r.get("motivo", ""))) or float(r.get("semanas", 0)) < float(req.get("semanas_min", 0)):
			continue  # un periodo que no podía lograrlo (derrota, caída, partida corta) no cuenta como progreso
		res[mt["campo"]] = maxf(float(res.get(mt["campo"], 0.0)), float(r[mt["campo"]]))
	return res
