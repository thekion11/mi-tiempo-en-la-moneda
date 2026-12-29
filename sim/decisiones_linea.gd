class_name DecisionesLinea
extends RefCounted
## Las cartas que se eligen al presentar una línea propia: casas en el camino, la alcaldía que pide una estación, cómo se combina, qué
## vehículos, qué andenes y quién paga (data/lineas_libres.json › decisiones). Van en el plan como {decisión: opción}; lo que falta vale por la
## primera opción, que no cambia nada. Algunas se pagan después: `semana` cobra las cuotas y las promesas sin cumplir.

const _NADA := {}


static func lista(l: LineasLibres) -> Array:
	## Las decisiones que puede pedir una línea al presentarla, como están en data/lineas_libres.json.
	return l.cfg().get("decisiones", _NADA).get("lista", [])


static func opcion(l: LineasLibres, dec: Dictionary, id: String) -> Dictionary:
	## La opción elegida para esa decisión; la primera si no se eligió o no existe.
	for d in lista(l):
		if String(d["id"]) == id:
			for o in d["opciones"]:
				if String(o["id"]) == String(dec.get(id, "")):
					return o
			return d["opciones"][0]
	return _NADA


static func cupo(l: LineasLibres, dec: Dictionary) -> float:
	## Cuánta gente cabe en cada vehículo con lo elegido, frente a lo normal (1).
	var k := 1.0
	for id in dec:
		k *= float(opcion(l, dec, id).get("cupo", 1.0))
	return k


static func limpias(l: LineasLibres, dec: Variant, modo: String) -> Dictionary:
	## Solo las elecciones que existen, sirven a ese tipo de línea y cambian algo (la primera opción no se guarda).
	var res := {}
	if not dec is Dictionary:
		return res
	for d in lista(l):
		var id := String(d["id"])
		if not (dec as Dictionary).has(id) or not _sirve(d, modo):
			continue
		var o := opcion(l, dec, id)
		if o != d["opciones"][0] and _sirve(o, modo):
			res[id] = String(o["id"])
	return res


static func _sirve(x: Dictionary, modo: String) -> bool:
	return not x.has("modos") or (x["modos"] as Array).has(modo)


static func que_tocan(l: LineasLibres, a: Dictionary, cuantas_lleva: int) -> Array:
	## Las decisiones que pide este trazado, en orden: [{…la decisión, opciones: las que sirven, datos: para el texto}]. Primero las que nacen del
	## recorrido; después, vehículos y andenes, que se turnan de una línea a otra.
	var c := l.cfg()
	var modo := String(a["modo"])
	var propias: Array = []
	var generales: Array = []
	for d in lista(l):
		if not _sirve(d, modo) or (String(d["cuando"]) == "siempre" and String(a["linea"]) != ""):  # al ampliar, los vehículos y andenes ya son los de la línea
			continue
		var datos := _toca(l, d, a)
		if datos.is_empty():
			continue
		var x: Dictionary = (d as Dictionary).merged({"datos": datos, "opciones": (d["opciones"] as Array).filter(func(o: Dictionary) -> bool: return _sirve(o, modo))}, true)
		(generales if String(d["cuando"]) == "siempre" else propias).append(x)
	if not generales.is_empty():
		for _i in range(cuantas_lleva % generales.size()):
			generales.append(generales.pop_front())
	return (propias + generales).slice(0, int(c["decisiones"]["maximo"]))


static func _toca(l: LineasLibres, d: Dictionary, a: Dictionary) -> Dictionary:
	## Datos para el texto si la decisión corresponde; {} si no.
	match String(d["cuando"]):
		"siempre":
			return {"si": true}
		"rechazo":
			return {"n": a["expropiaciones_base"]} if String(l.mapa().rechazo(int(a["expropiaciones_base"]))) != "Bajo" else {}
		"combinaciones":
			return {"lineas": a["lineas"]} if not (a["lineas"] as Array).is_empty() else {}
		"cara":
			return {"costo": a["costo"]} if float(a["costo"]) >= float(l.cfg()["obras"]["cuenta_musd"]) else {}
		"comuna":
			return _comuna_sin_estacion(l, a)
	return {}


static func _comuna_sin_estacion(l: LineasLibres, a: Dictionary) -> Dictionary:
	## La comuna que la línea más cruza sin parar en ella, y el punto del medio de ese cruce: {comuna, k (su número), p, tramo}.
	var mapa := l.mapa()
	var con := {}
	for q in a["est"]:
		con[mapa.comuna_en(q)] = true
	var va := {}
	var ms := mapa._muestras(a["pts"])
	for q in ms:
		var k := mapa.comuna_en(q)
		if k >= 0 and not con.has(k):
			if not va.has(k):
				va[k] = []
			(va[k] as Array).append(q)
	if (a["est"] as Array).size() >= int(l.cfg()["reglas"]["max_estaciones"]):
		return {}
	var mejor := -1
	for k in va:
		if mejor < 0 or (va[k] as Array).size() > (va[mejor] as Array).size():
			mejor = k
	var c := l.cfg()["reglas"] as Dictionary
	if mejor < 0 or (va[mejor] as Array).size() * float(c["paso_muestra_m"]) < float(c["cruce_m"]):
		return {}
	var p := LineasLibres.ajustar(va[mejor][(va[mejor] as Array).size() / 2])
	for q in a["est"]:
		if mapa.metros(q, p) < float(c["min_distancia_m"]):
			return {}
	return {"comuna": String(mapa.geo["comunas"][mejor]), "k": mejor, "p": p, "tramo": mapa.tramo_de(a["pts"], a["est"], p)}


static func aplicar(l: LineasLibres, a: Dictionary, dec: Dictionary) -> void:
	## Cambia el análisis con lo elegido. `a` ya trae costo, plazo y rechazo de base.
	a["expropiaciones_base"] = a["expropiaciones"]
	a["caja"] = 1.0
	var f := {"costo": 1.0, "plazo": 1.0, "cupo": 1.0, "viajes": 1.0, "aprobacion": 1.0, "expropia": 1.0, "bono": 1.0}
	var s := {"riesgo": 0.0, "capital": 0.0}
	var fijo := 0.0
	for id in dec:
		var o := opcion(l, dec, id)
		for k in f:
			f[k] = float(f[k]) * float(o.get(k, 1.0))
		for k in s:
			s[k] = float(s[k]) + float(o.get(k, 0.0))
		a["caja"] = float(a["caja"]) * float(o.get("caja", 1.0))
		fijo += float(o.get("por_casa", 0.0)) * int(a["expropiaciones"]) + float(o.get("por_combinacion", 0.0)) * (a["combinaciones"] as Array).size()
	a["costo"] = float(a["costo"]) * float(f["costo"]) + fijo
	a["plazo"] = float(a["plazo"]) * float(f["plazo"])
	a["expropiaciones"] = roundi(int(a["expropiaciones"]) * float(f["expropia"]))
	a["rechazo"] = l.mapa().rechazo(int(a["expropiaciones"]))
	a["quieren"] = float(a["quieren"]) * float(f["viajes"]) * (1.0 + float(a["bono"]) * float(f["bono"])) / (1.0 + float(a["bono"]))
	l.mapa().caben(a, float(a["cap_hora"]) * float(f["cupo"]))
	a["dec_aprobacion"] = f["aprobacion"]
	a["dec_riesgo"] = s["riesgo"]
	a["dec_capital"] = s["capital"]


# ---------------------------------------------------------------- lo que se paga después
static func anotar(e: EstadoSimulacion, l: LineasLibres, id: String, p: Dictionary, a: Dictionary) -> void:
	## Al aprobar: deja escrito lo que queda pendiente, y da por cumplidas las promesas a las comunas donde esta línea para.
	var pend: Array = e.extra.get("lineas_luego", [])
	var para := {}
	for q in p["est"]:
		para[l.mapa().comuna_en(q)] = true
	pend = pend.filter(func(x: Dictionary) -> bool: return not (String(x["clave"]) == "promesa" and para.has(int(x["comuna"]))))
	var semana := _semana(e)
	for d in p["dec"]:
		var lu: Dictionary = opcion(l, p["dec"], d).get("luego", _NADA)
		if String(lu.get("clave", "")) == "promesa":
			pend.append({"clave": "promesa", "linea": id, "comuna": int(_comuna_sin_estacion(l, a).get("k", -1)), "sem": semana + int(lu["semanas"]), "aprobacion": float(lu["aprobacion"]), "ciclo": e.ciclo})
		elif String(lu.get("clave", "")) == "cuota":
			pend.append({"clave": "cuota", "linea": id, "sem": semana + int(lu["cada"]), "cada": int(lu["cada"]), "quedan": int(lu["veces"]), "fiscal": cuota(l, a, lu), "ciclo": e.ciclo})
	if pend.is_empty():
		e.extra.erase("lineas_luego")
	else:
		e.extra["lineas_luego"] = pend


static func cuota(l: LineasLibres, a: Dictionary, lu: Dictionary) -> float:
	## Puntos de caja de cada cuota: lo que no se pagó al aprobar, con su recargo, en partes iguales. `lu`: el `luego` de la opción.
	var debe := float(a["costo"]) / float(l.cfg()["reglas"]["musd_por_punto"]) - float(a["fiscal"])
	return snappedf(debe * float(lu["recargo"]) / int(lu["veces"]), 0.001)


static func _semana(e: EstadoSimulacion) -> int:
	return e.turno_actual


static func semana(m: MotorTurno) -> void:
	## Al cerrar la semana de gobierno: cobra las cuotas que vencen y las promesas que no se cumplieron. No toca lo guardado: escribe una lista nueva.
	var e := m.estado
	if not e.extra.has("lineas_luego") or e.etapa != "gobierno":
		return
	var l := m.mod.lineas
	var quedan: Array = []
	for y in e.extra["lineas_luego"]:
		var x: Dictionary = (y as Dictionary).duplicate()
		var promesa := String(x["clave"]) == "promesa"
		if int(x["ciclo"]) != e.ciclo:  # empezó otro gobierno: la deuda sigue, la palabra dada no
			if promesa:
				continue
			x["ciclo"] = e.ciclo
			x["sem"] = _semana(e) + int(x["cada"])
		if _semana(e) < int(x["sem"]):
			quedan.append(x)
			continue
		var ln := l.linea(String(x["linea"]))
		m.fx.causa_en_curso = String(ln.get("nombre", ""))
		if not promesa:
			m.fx.aplicar_efecto({"ind": "fiscal", "delta": -float(x["fiscal"])}, 1.0, "")
			var sigue: Dictionary = (x as Dictionary).merged({"sem": int(x["sem"]) + int(x["cada"]), "quedan": int(x["quedan"]) - 1}, true)
			if int(sigue["quedan"]) > 0:
				quedan.append(sigue)
		else:
			m.fx.aplicar_efecto({"ind": "aprobacion", "delta": float(x["aprobacion"])}, 1.0, String(l.cfg()["region"]))
			e.registrar_accion("linea_promesa_rota", {"linea": x["linea"]}, true)
		m.fx.causa_en_curso = ""
	if quedan.is_empty():
		e.extra.erase("lineas_luego")
	else:
		e.extra["lineas_luego"] = quedan


static func pendientes(m: MotorTurno, id: String) -> Array:
	## Lo que esa línea todavía debe: cuotas y promesas, para mostrarlo en su ficha.
	return (m.estado.extra.get("lineas_luego", []) as Array).filter(func(x: Dictionary) -> bool: return String(x["linea"]) == id)
