class_name RetoLinea
extends RefCounted
## Reto semanal de transporte: unir dos comunas de Gran Santiago con un presupuesto fijo y mover la mayor cantidad de viajes al día. La pareja,
## el presupuesto y los tipos permitidos salen de la semana ISO (la misma de DesafioSemanal), iguales para todos. Se juega fuera de la partida:
## no toca ningún estado guardado. Funciones puras; cifras en data/lineas_libres.json › reto.

var reto: Dictionary = {}  # el reto, completo cuando avanzar() devuelve true
var _l: LineasLibres
var _parejas: Array = []
var _k := 0  # pareja que se prueba: semanas seguidas, lejanas en la lista; con un cerro al medio o sin tipo que alcance, la que sigue
var _paso := 0  # tipo, arco y cantidad de estaciones que se prueban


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
		c["d"] = INF
	for k in range((a.geo["comuna"] as Array).size()):  # en una comuna alargada o partida, el centro puede caer afuera: se toma el lugar poblado más cercano
		var i := int(a.geo["comuna"][k])
		if i < 0 or float(a.geo["hab"][k]) <= 0.0:
			continue
		var q := Vector2((k % col + 0.5) / col, (k / col + 0.5) / float(a.geo["filas"]))
		var d := a.metros(q, res[i]["p"])
		if d < float(res[i]["d"]):
			res[i]["d"] = d
			res[i]["dentro"] = q
	for c in res:
		c["p"] = c.get("dentro", c["p"])
	res.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return String(x["n"]) < String(y["n"]))
	return res


static func de_semana(clave: String, l: LineasLibres) -> Dictionary:
	## El reto de esa semana: {clave, a, b: comunas, tope: US$ millones, regla: {id, nombre, modos}, meta: viajes al día de la mejor línea simple}.
	var x := RetoLinea.new(clave, l)
	while not x.avanzar():
		pass
	return x.reto


func _init(clave: String, l: LineasLibres) -> void:
	_l = l
	var c: Dictionary = l.cfg()["reto"]
	var grandes := centros(l.mapa()).filter(func(x: Dictionary) -> bool: return float(x["hab"]) >= float(c["hab_min"]))
	for i in range(grandes.size()):
		for j in range(i + 1, grandes.size()):
			var d := l.mapa().metros(grandes[i]["p"], grandes[j]["p"])
			if d >= float(c["dist_m"][0]) and d <= float(c["dist_m"][1]):
				_parejas.append([grandes[i], grandes[j], d])
	var regla: Dictionary = c["reglas"][posmod(DesafioSemanal.numero_semana(clave), (c["reglas"] as Array).size())]
	reto = {"clave": clave, "regla": regla, "meta": 0.0}
	_pareja()


func _pareja() -> void:
	var c: Dictionary = _l.cfg()["reto"]
	var par: Array = _parejas[posmod(DesafioSemanal.numero_semana(String(reto["clave"])) * int(c["salto"]) + _k, _parejas.size())]
	var red := float(c["redondeo"])
	reto.merge({"a": par[0], "b": par[1], "tope": roundf(float(par[2]) / 1000 * float(c["rodeo"]) * float(reto["regla"]["musd_km"]) / red) * red}, true)


func avanzar() -> bool:
	## Prueba una línea simple más; true si el reto ya está listo. Así la pantalla lo prepara de a poco, sin detenerse.
	var modos: Array = reto["regla"]["modos"]
	var arcos: Array = _l.cfg()["reto"]["arcos"]
	var ks: Array = _l.cfg()["reto"]["simple_estaciones"]
	if _paso < modos.size() * arcos.size() * ks.size():
		var i := _paso / ks.size()
		reto["meta"] = maxf(float(reto["meta"]), _simple(String(modos[i / arcos.size()]), float(arcos[i % arcos.size()]), float(ks[_paso % ks.size()])))
		_paso += 1
		return false
	if float(reto["meta"]) > 0.0 or _k >= _parejas.size() - 1:
		return true
	_k += 1
	_paso = 0
	_pareja()
	return false


func _simple(modo: String, arco: float, k: float) -> float:
	## Los viajes de una línea simple entre los dos centros, recta o en arco hacia un lado, con esa parte de sus estaciones; 0 si no cumple.
	var c: Dictionary = _l.cfg()["reto"]
	var a: Vector2 = reto["a"]["p"]
	var b: Vector2 = reto["b"]["p"]
	var medio := a.lerp(b, 0.5) + (b - a).orthogonal() * arco * 2.0
	var n := maxi(int(_l.cfg()["reglas"]["min_estaciones"]), roundi(_l.mapa().metros(a, b) / float(c["paso_simple_m"][modo]) * k) + 1)
	var est := PackedVector2Array()
	for i in range(n):
		var t := float(i) / (n - 1)
		est.append(a.lerp(medio, t).lerp(medio.lerp(b, t), t))
	var e := _l.estudiar({"modo": modo, "est": est})
	return float(e["viajes"]) if bool(revisar(_l, reto, est, e)["ok"]) and not _l.mapa().sube_cerro(e) else 0.0


static func revisar(l: LineasLibres, r: Dictionary, est: PackedVector2Array, estudio: Dictionary) -> Dictionary:
	## ¿Cumple el reto? {ok, razon («reto_sale» y «reto_llega», con la comuna que falta; «reto_tipo»; «reto_caro», con cuánto se pasa), …}.
	if estudio.is_empty() or est.size() < int(l.cfg()["reglas"]["min_estaciones"]):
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
	## De una a tres: cumplir el reto, igualar a la línea simple y superarla con holgura.
	var res := 0
	for x in l.cfg()["reto"]["estrellas"]:
		res += 1 if viajes >= float(x) * float(r["meta"]) else 0
	return res
