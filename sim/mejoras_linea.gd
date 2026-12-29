class_name MejorasLinea
extends RefCounted
## Qué cambio mejoraría más una línea que se está trazando: prueba de a uno (combinar con la que cruza, mover una estación a donde hay más
## gente, agregar, quitar, ordenar, otro tipo, otro ritmo), los estudia con las mismas cuentas del análisis y se queda con los que más suben la
## nota. Solo consulta: no toca la partida. Se avanza de a un cambio con `seguir`, para repartir el trabajo entre cuadros de pantalla.

const TRAZADO := ["linea_cerro", "linea_repetida", "linea_corta", "linea_estaciones_juntas"]  # lo que se arregla moviendo la línea

var _l: LineasLibres
var _plan: Dictionary
var _nota := 0.0
var _traba := ""  # por qué no se aprueba hoy, si es por el trazado
var _partes: Dictionary = {}  # lo que cada cosa le baja a la nota de hoy
var _pendientes: Array = []
var _hallados: Array = []


func _init(l: LineasLibres, plan: Dictionary, veredicto: Dictionary) -> void:
	## `veredicto`: LineasLibres.verificar(plan), ya hecho.
	_l = l
	_plan = plan
	var a: Dictionary = veredicto.get("estudio", {})
	_traba = String(veredicto["razon"]) if TRAZADO.has(String(veredicto["razon"])) else ""
	if a.is_empty():
		return
	_nota = float(a["cruda"])
	_partes = _bajas(a)
	_proponer(a)


func seguir() -> bool:
	## Estudia el próximo cambio posible. true mientras queden.
	if _pendientes.is_empty():
		return false
	var c: Dictionary = _pendientes.pop_front()
	var v := _l.verificar(c["plan"])
	var a: Dictionary = v.get("estudio", {})
	if a.is_empty() or TRAZADO.has(String(v["razon"])) and String(v["razon"]) != _traba:
		return not _pendientes.is_empty()
	var sube := float(a["cruda"]) - _nota
	var abre := _traba != "" and not TRAZADO.has(String(v["razon"]))  # ahora sí se podría aprobar
	if sube >= float(_l.cfg()["mejoras"]["minimo"]) or abre:
		c["sube"] = sube
		c["nota"] = a["nota"]
		c["cruda"] = a["cruda"]
		c["abre"] = abre
		c["por"] = _por(_bajas(a))
		c["viajes"] = a["viajes"]
		c["costo"] = a["costo"]
		_hallados.append(c)
	return not _pendientes.is_empty()


static func _bajas(a: Dictionary) -> Dictionary:
	var r := {}
	for x in a["partes"]:
		r[x["clave"]] = float(x["baja"])
	return r


func _por(nuevas: Dictionary) -> String:
	## Por qué sube la nota con ese cambio: la parte que más deja de restar.
	var mejor := ""
	var gana := 0.0
	for k in _partes:
		var x := float(_partes[k]) - float(nuevas.get(k, 0.0))
		if x > gana + 0.001:
			gana = x
			mejor = k
	return mejor


func mejores() -> Array:
	## Los cambios que sirven, de mejor a peor y a lo más uno de cada clase: [{clave, por, plan, sube, nota, abre, viajes, costo, …}].
	var orden := _hallados.duplicate()
	orden.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		if bool(x["abre"]) != bool(y["abre"]):
			return bool(x["abre"])
		return float(x["cruda"]) > float(y["cruda"]) or (float(x["cruda"]) == float(y["cruda"]) and int(x["orden"]) < int(y["orden"])))
	var res: Array = []
	var visto := {}
	for c in orden:
		if not visto.has(c["clave"]):
			visto[c["clave"]] = true
			res.append(c)
	return res.slice(0, int(_l.cfg()["mejoras"]["muestra"]))


func _agregar(clave: String, cambia: Dictionary, datos: Dictionary = {}) -> void:
	_pendientes.append({"clave": clave, "plan": _plan.merged(cambia, true), "orden": _pendientes.size()}.merged(datos))


func _est() -> PackedVector2Array:
	return (_plan["est"] as PackedVector2Array).duplicate()


func _proponer(a: Dictionary) -> void:
	var c := _l.cfg()
	var mapa := _l.mapa()
	var base := 0 if String(a["linea"]) == "" else 1  # al ampliar, la 0 del análisis es la punta que ya existe
	var est := _est()
	var minimo := float(c["reglas"]["min_distancia_m"])
	for p in a["pierde"]:
		var q := LineasLibres.ajustar(p["p"])
		var i := int(p["i"]) - base
		var x := est.duplicate()
		if float(p["im"]) <= float(c["reglas"]["lejos_combinacion_m"]) and i >= 0:
			x[i] = q
			_agregar("combinar", {"est": x}, {"i": i, "n": p["n"], "l": p["l"], "p": q, "mueve": true})
		else:
			x.insert(int(p["tramo"]) + 1 - base, q)
			_agregar("combinar", {"est": x}, {"i": int(p["tramo"]) + 1 - base, "n": p["n"], "l": p["l"], "p": q, "mueve": false})
	if int(a["vuelta"]) >= 0:
		_agregar("ordenar", {"est": _en_orden(est, a["est"][0] if base == 1 else Vector2.INF)})
	var kms: PackedFloat32Array = a["km_tramos"]
	var mo: Dictionary = c["modos"][a["modo"]]
	for k in range(kms.size()):
		if kms[k] * 1000 < float(mo["ideal_m"][0]) or (a["cerradas"] as Array).any(func(z: Dictionary) -> bool: return int(z["i"]) == k):
			for i in [k - base, k + 1 - base]:
				if i >= 0 and i < est.size() and est.size() > 2:
					_quitar(est, i)
		if kms[k] * 1000 > float(mo["max_km_estacion"]):
			var medio := _a_mitad(a["pts"], a["est"][k], a["est"][k + 1])
			var x := est.duplicate()
			x.insert(k + 1 - base, medio)
			_agregar("agregar", {"est": x}, {"i": k + 1 - base, "p": medio})
	if est.size() > 3:
		_quitar(est, est.size() - 1)
		if base == 0:
			_quitar(est, 0)
	for x in _hacia_la_gente(est, mo, a):
		_agregar("mover", {"est": x["est"]}, {"i": x["i"], "p": x["p"], "rumbo": x["rumbo"], "m": x["m"]})
	if base == 0:
		for modo in c["modos"]:
			if String(modo) != String(a["modo"]) and float(a["km"]) >= float(c["modos"][modo]["min_km"]):
				_agregar("tipo", {"modo": String(modo)}, {"modo": String(modo)})
	if String(a["ritmo"]) != String(c["ritmos"][0]["id"]):
		_agregar("ritmo", {"ritmo": String(c["ritmos"][0]["id"])})
	_pendientes = _pendientes.filter(func(x: Dictionary) -> bool: return _separadas(x["plan"]["est"], minimo, mapa))


func _separadas(est: PackedVector2Array, minimo: float, mapa: AnalisisLinea) -> bool:
	for i in range(est.size()):
		for j in range(i):
			if mapa.metros(est[i], est[j]) < minimo:
				return false
	return est.size() <= int(_l.cfg()["reglas"]["max_estaciones"])


func _quitar(est: PackedVector2Array, i: int) -> void:
	for c in _pendientes:
		if String(c["clave"]) == "quitar" and int(c["i"]) == i:
			return
	var x := est.duplicate()
	x.remove_at(i)
	_agregar("quitar", {"est": x}, {"i": i, "p": est[i]})


func _a_mitad(pts: PackedVector2Array, a: Vector2, b: Vector2) -> Vector2:
	## El punto del recorrido a medio camino entre dos estaciones suyas.
	var mapa := _l.mapa()
	var mejor := INF
	var res := (a + b) * 0.5
	for q in pts:
		var d := absf(mapa.metros(q, a) - mapa.metros(q, b)) + mapa.metros(q, a) + mapa.metros(q, b)
		if d < mejor:
			mejor = d
			res = q
	return LineasLibres.ajustar(res)


func _en_orden(est: PackedVector2Array, punta: Vector2) -> PackedVector2Array:
	## Las mismas estaciones, cada una seguida de la más cercana: desde la punta que se amplía o desde la que da el camino más corto.
	var mapa := _l.mapa()
	var mejor := est
	var corto := INF
	for ini in range(est.size() if punta == Vector2.INF else 1):
		var quedan := est.duplicate()
		var x := PackedVector2Array()
		var aqui := punta
		var km := 0.0
		if punta == Vector2.INF:
			aqui = est[ini]
			x.append(aqui)
			quedan.remove_at(ini)
		while not quedan.is_empty():
			var k := 0
			for j in range(1, quedan.size()):
				if mapa.metros(aqui, quedan[j]) < mapa.metros(aqui, quedan[k]):
					k = j
			km += mapa.metros(aqui, quedan[k])
			aqui = quedan[k]
			x.append(aqui)
			quedan.remove_at(k)
		if km < corto:
			corto = km
			mejor = x
	return mejor


func _hacia_la_gente(est: PackedVector2Array, mo: Dictionary, a: Dictionary) -> Array:
	## Las estaciones que ganan más gente sin transporte cerca al correrlas unas cuadras: [{est, i, p, rumbo (0 = norte, sigue al reloj), m}].
	var mj: Dictionary = _l.cfg()["mejoras"]
	var mapa := _l.mapa()
	var red := mapa.red(_l.propias())
	var fijas := {}
	for c in a["combinaciones"]:
		fijas[int(c["i"]) - (0 if String(a["linea"]) == "" else 1)] = true
	var res: Array = []
	for i in range(est.size()):
		if fijas.has(i):
			continue
		var hoy := mapa.atrae(est[i], float(mo["radio_m"]), red["cubre"])
		var mejor := {}
		for r in range(8):
			var q := LineasLibres.ajustar(est[i] + Vector2.UP.rotated(TAU * r / 8.0) * float(mj["corre_m"]) / mapa.esc)
			var gana := mapa.atrae(q, float(mo["radio_m"]), red["cubre"]) - hoy
			if gana > 0.0 and (mejor.is_empty() or gana > float(mejor["gana"])):
				mejor = {"gana": gana, "i": i, "p": q, "rumbo": r, "m": mj["corre_m"]}
		if not mejor.is_empty():
			var x := est.duplicate()
			x[i] = mejor["p"]
			mejor["est"] = x
			res.append(mejor)
	res.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x["gana"]) > float(y["gana"]) or (float(x["gana"]) == float(y["gana"]) and int(x["i"]) < int(y["i"])))
	return res.slice(0, int(mj["corre_prueba"]))
