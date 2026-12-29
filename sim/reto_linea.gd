class_name RetoLinea
extends RefCounted
## Reto semanal de transporte: unir dos comunas de Gran Santiago con un presupuesto fijo y mover la mayor cantidad de viajes al día. La pareja,
## el presupuesto y los tipos permitidos salen de la semana ISO (la misma de DesafioSemanal), iguales para todos. Se juega fuera de la partida:
## no toca ningún estado guardado. Funciones puras; cifras en data/lineas_libres.json › reto.

static func centros(a: AnalisisLinea) -> Array:
	## Las comunas del plano, por nombre: [{i, n, hab, p: centro de su población en el plano 0..1}…].
	var col := int(a.geo["columnas"])
	var res: Array = []
	for i in range((a.geo["comunas"] as Array).size()):
		res.append({"i": i, "n": String(a.geo["comunas"][i]), "hab": 0.0, "p": Vector2.ZERO})
	for k in range((a.geo["comuna"] as Array).size()):
		var i := int(a.geo["comuna"][k])
		if i >= 0:
			var h := float(a.geo["hab"][k])
			res[i]["hab"] += h
			res[i]["p"] += Vector2((k % col + 0.5) / col, (k / col + 0.5) / float(a.geo["filas"])) * h
	for c in res:
		c["p"] = c["p"] / maxf(1.0, float(c["hab"]))
	res.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return String(x["n"]) < String(y["n"]))
	return res


static func de_semana(clave: String, l: LineasLibres) -> Dictionary:
	## El reto de esa semana: {clave, a, b: comunas, tope: US$ millones, regla: {id, nombre, modos}, meta: viajes al día de la línea recta}.
	var c: Dictionary = l.cfg()["reto"]
	var a := l.mapa()
	var grandes := centros(a).filter(func(x: Dictionary) -> bool: return float(x["hab"]) >= float(c["hab_min"]))
	var parejas: Array = []
	for i in range(grandes.size()):
		for j in range(i + 1, grandes.size()):
			var d := a.metros(grandes[i]["p"], grandes[j]["p"])
			if d >= float(c["dist_m"][0]) and d <= float(c["dist_m"][1]):
				parejas.append([grandes[i], grandes[j], d])
	var n := DesafioSemanal.numero_semana(clave)
	var regla: Dictionary = c["reglas"][posmod(n, (c["reglas"] as Array).size())]
	var red := float(c["redondeo"])
	var r := {"clave": clave, "regla": regla, "meta": 0.0}
	for k in range(parejas.size()):  # semanas seguidas, parejas lejanas en la lista; con un cerro al medio o sin tipo que alcance, la que sigue
		var par: Array = parejas[posmod(n * int(c["salto"]) + k, parejas.size())]
		r.merge({"a": par[0], "b": par[1], "tope": roundf(float(par[2]) / 1000 * float(c["rodeo"]) * float(regla["musd_km"]) / red) * red}, true)
		r["meta"] = _recta(l, r)
		if float(r["meta"]) > 0.0:
			break
	return r


static func _recta(l: LineasLibres, r: Dictionary) -> float:
	## Los viajes de la línea recta entre los dos centros, con el mejor tipo que alcanza: la vara con que se dan las estrellas.
	var mejor := 0.0
	var a: Vector2 = r["a"]["p"]
	var b: Vector2 = r["b"]["p"]
	for modo in r["regla"]["modos"]:
		var n := maxi(3, roundi(l.mapa().metros(a, b) / float(l.cfg()["reto"]["paso_recta_m"][modo])) + 1)
		var est := PackedVector2Array()
		for i in range(n):
			est.append(a.lerp(b, float(i) / (n - 1)))
		var e := l.estudiar({"modo": modo, "est": est})
		if not e.is_empty() and float(e["costo"]) <= float(r["tope"]) and not l.mapa().sube_cerro(e):
			mejor = maxf(mejor, float(e["viajes"]))
	return mejor


static func revisar(l: LineasLibres, r: Dictionary, est: PackedVector2Array, estudio: Dictionary) -> Dictionary:
	## ¿Cumple el reto? {ok, razon («reto_sale» y «reto_llega», con la comuna que falta; «reto_tipo»; «reto_caro», con cuánto se pasa), …}.
	if estudio.is_empty() or est.size() < 2:
		return {"ok": false, "razon": "linea_pocas_estaciones"}
	if not (r["regla"]["modos"] as Array).has(String(estudio["modo"])):
		return {"ok": false, "razon": "reto_tipo"}
	var puntas := [l.mapa().comuna_en(est[0]), l.mapa().comuna_en(est[est.size() - 1])]
	var pide := [int(r["a"]["i"]), int(r["b"]["i"])]
	if puntas[0] != pide[0] and puntas[0] != pide[1]:
		return {"ok": false, "razon": "reto_sale", "comuna": r["b" if puntas[1] == pide[0] else "a"]["n"]}
	var otra := 1 if puntas[0] == pide[0] else 0
	if puntas[1] != pide[otra]:
		return {"ok": false, "razon": "reto_llega", "comuna": r["b" if otra == 1 else "a"]["n"]}
	if float(estudio["costo"]) > float(r["tope"]):
		return {"ok": false, "razon": "reto_caro", "falta": float(estudio["costo"]) - float(r["tope"])}
	return {"ok": true, "razon": ""}


static func estrellas(l: LineasLibres, r: Dictionary, viajes: float) -> int:
	## De una a tres: cumplir el reto, igualar a la línea recta y superarla con holgura.
	var res := 0
	for x in l.cfg()["reto"]["estrellas"]:
		res += 1 if viajes >= float(x) * float(r["meta"]) else 0
	return res
