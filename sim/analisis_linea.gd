class_name AnalisisLinea
extends RefCounted
## Análisis de una línea de transporte que el jugador traza libremente en Gran Santiago (data/lineas_libres.json): recorrido por las calles
## (RedCalles), km, costo, plazo, gente que atiende por zona, combinaciones, superposición con otras líneas, expropiaciones, ríos y una nota.
## Cuenta pura: no toca el estado ni usa azar. Las posiciones van en el plano 0..1 del mapa (x crece al oriente, y al sur).
## Habitantes y destinos por zona, red real y ríos: data/geo/demanda_santiago.json, dentro de grafo › demanda.

const _NADA := {}
static var _reales: Dictionary = {}  # tablas de la red real (iguales para toda partida con los mismos datos): ver _tablas

var reglas: Dictionary
var modos: Dictionary
var ver: Dictionary
var cfg: Dictionary
var geo: Dictionary
var grafo: GrafoTrazado
var esc := Vector2.ONE  # metros por unidad del plano
var _red_calles: RedCalles
var _tramos: Dictionary = {}  # recorrido entre dos estaciones: buscarlo por las calles es lo caro, y al mover una estación solo cambian dos


func _init(p_grafo: GrafoTrazado, p_cfg: Dictionary) -> void:
	grafo = p_grafo
	cfg = p_cfg
	reglas = cfg["reglas"]
	modos = cfg["modos"]
	ver = cfg["veredicto"]
	geo = grafo.demanda()
	esc = Vector2(float(geo["plano_m"][0]), float(geo["plano_m"][1]))


func metros(a: Vector2, b: Vector2) -> float:
	## Distancia en metros entre dos puntos del plano.
	return ((a - b) * esc).length()


# ---------------------------------------------------------------- red real y líneas propias
func _tablas() -> Dictionary:
	## Red real, armada una vez: estaciones, qué parte de cada celda ya tiene una cerca y por qué celdas finas pasa cada línea.
	if not _reales.is_empty() and is_same(_reales["geo"], geo):
		return _reales
	var est: Array = []
	for e in geo["red"]["estaciones"]:
		est.append({"n": String(e["n"]), "p": Vector2(float(e["p"][0]), float(e["p"][1])), "l": e["l"]})
	var cubre := PackedFloat32Array()
	cubre.resize(int(geo["columnas"]) * int(geo["filas"]))
	for e in est:
		_cubrir(cubre, e["p"], float(modos["metro"]["radio_m"]))
	var paso := {}
	for lid in geo["red"]["lineas"]:
		for via in geo["red"]["lineas"][lid]["trazado"]:
			_marcar(paso, String(lid), puntos_de(via))
	var rio: Array[PackedVector2Array] = []
	for r in geo["rio"]:
		rio.append(puntos_de(r))
	_reales = {"geo": geo, "est": est, "cubre": cubre, "paso": paso, "rio": rio}
	return _reales


static func puntos_de(lista: Array) -> PackedVector2Array:
	## Lista [[x, y], …] del guardado o de los datos como puntos.
	var r := PackedVector2Array()
	for q in lista:
		r.append(Vector2(float(q[0]), float(q[1])))
	return r


func _celdas(p: Vector2, radio: float) -> Array:
	## [[índice de celda, parte de la celda que queda a esa distancia (0 a 1)], …] alrededor de un punto. El borde es gradual.
	var col := int(geo["columnas"])
	var fil := int(geo["filas"])
	var tam := Vector2(esc.x / col, esc.y / fil)
	var borde := float(reglas["mitad_borde_m"])
	var q := p * esc
	var res: Array = []
	for y in range(maxi(0, int((q.y - radio - borde) / tam.y)), mini(fil - 1, int((q.y + radio + borde) / tam.y)) + 1):
		for x in range(maxi(0, int((q.x - radio - borde) / tam.x)), mini(col - 1, int((q.x + radio + borde) / tam.x)) + 1):
			var w := clampf((radio + borde - Vector2((x + 0.5) * tam.x, (y + 0.5) * tam.y).distance_to(q)) / (2.0 * borde), 0.0, 1.0)
			if w > 0.0:
				res.append([y * col + x, w])
	return res


func _cubrir(cubre: PackedFloat32Array, p: Vector2, radio: float) -> void:
	for c in _celdas(p, radio):
		cubre[c[0]] = maxf(cubre[c[0]], c[1])


func _fina(p: Vector2) -> Vector2i:
	## Celda de la malla fina (200 m) con que se mira si dos líneas corren juntas.
	return Vector2i((p * esc / (float(reglas["cerca_linea_m"]) * 0.5)).floor())


func _marcar(paso: Dictionary, id: String, pts: PackedVector2Array) -> void:
	var lado := int(reglas["malla_lineas"]) / 2
	for q in _muestras(pts):
		var c := _fina(q)
		for dy in range(-lado, lado + 1):
			for dx in range(-lado, lado + 1):
				if absi(dx) + absi(dy) > lado:
					continue
				var k := c + Vector2i(dx, dy)
				if not paso.has(k):
					paso[k] = [id]
				elif not (paso[k] as Array).has(id):
					(paso[k] as Array).append(id)


func _muestras(pts: PackedVector2Array, cada: String = "paso_muestra_m") -> PackedVector2Array:
	## Un punto cada tantos metros (la regla `cada`) a lo largo del recorrido.
	var res := PackedVector2Array()
	var paso := float(reglas[cada])
	var falta := paso * 0.5
	for i in range(pts.size() - 1):
		var m := metros(pts[i], pts[i + 1])
		while falta < m:
			res.append(pts[i].lerp(pts[i + 1], falta / m))
			falta += paso
		falta -= m
	return res


func red(propias: Array) -> Dictionary:
	## La red con que se compara una línea nueva: la real más las líneas del jugador (abiertas o en obras) y sus ampliaciones.
	var t := _tablas()
	var est: Array = (t["est"] as Array).duplicate()
	var cubre: PackedFloat32Array = t["cubre"].duplicate()
	var paso: Dictionary = t["paso"].duplicate(true) if not propias.is_empty() else t["paso"]
	for ln in propias:
		var radio := float(modos.get(String(ln.get("modo", "")), modos["metro"])["radio_m"])
		for parte in [ln] + (ln.get("ampliaciones", []) as Array):
			var ps := puntos_de(parte["estaciones"])
			for i in range(ps.size()):
				est.append({"n": String(parte["nombres_estaciones"][i]) if i < (parte["nombres_estaciones"] as Array).size() else "", "p": ps[i], "l": [String(ln["id"])]})
				_cubrir(cubre, ps[i], radio)
			_marcar(paso, String(ln["id"]), puntos_de(parte["trazado"]))
	return {"est": est, "cubre": cubre, "paso": paso}


# ---------------------------------------------------------------- recorrido
func _tramo(a: Vector2, b: Vector2, modo: String) -> Dictionary:
	## Recorrido entre dos estaciones: {pts, expro, calles: ¿va por calles?}. Sigue las calles mayores, sin los recovecos más chicos que
	## `suaviza`; si eso alarga demasiado el camino (desvio del modo) o se devuelve, va derecho y expropia más.
	var k := "%.4f,%.4f|%.4f,%.4f|%s" % [a.x, a.y, b.x, b.y, modo]
	if _tramos.has(k):
		return _tramos[k]
	var mo: Dictionary = modos[modo]
	var recta := metros(a, b) / 1000
	var r := {"pts": PackedVector2Array([a, b]), "expro": float(reglas["expro_km_recta"]) * recta, "calles": false}
	var via := calles().ruta(a, b, reglas["acceso"], mo["calles"], recta * float(mo["desvio"]) + float(reglas["desvio_fijo_km"]))
	if not via.is_empty():
		var pts := PackedVector2Array([a])
		pts.append_array(via["pts"])
		pts.append(b)
		pts = simplificar(pts, float(mo["suaviza"]))
		if not _se_devuelve(pts):
			var expro := 0.0
			for i in range(via["km"].size()):
				expro += via["km"][i] * float(reglas["expro_km_clase"][i])
			r = {"pts": pts, "expro": expro, "calles": true}
	_tramos[k] = r
	return r


func calles() -> RedCalles:
	## La red de calles, armada la primera vez que se pide un recorrido.
	if _red_calles == null:
		_red_calles = RedCalles.new(grafo.calles(), esc)
	return _red_calles


static func simplificar(pts: PackedVector2Array, tol: float) -> PackedVector2Array:
	## Douglas-Peucker: quita los puntos a menos de `tol` de la recta entre los que quedan.
	if pts.size() < 3:
		return pts
	var peor := -1.0
	var k := 0
	for i in range(1, pts.size() - 1):
		var d := Geometry2D.get_closest_point_to_segment(pts[i], pts[0], pts[pts.size() - 1]).distance_to(pts[i])
		if d > peor:
			peor = d
			k = i
	if peor <= tol:
		return PackedVector2Array([pts[0], pts[pts.size() - 1]])
	var izq := simplificar(pts.slice(0, k + 1), tol)
	izq.append_array(simplificar(pts.slice(k), tol).slice(1))
	return izq


func _gira(u: Vector2, v: Vector2) -> bool:
	return u.length() > 0.0 and v.length() > 0.0 and u.normalized().dot(v.normalized()) < cos(deg_to_rad(float(reglas["giro_vuelta"])))


func _se_devuelve(t: PackedVector2Array) -> bool:
	## El camino entra a una calle y vuelve por la misma antes de llegar.
	for i in range(1, t.size() - 1):
		if _gira((t[i] - t[i - 1]) * esc, (t[i + 1] - t[i]) * esc):
			return true
	return false


func recorrido(ps: PackedVector2Array, modo: String) -> Dictionary:
	## Une las estaciones en orden: {tramos: [puntos por tramo], pts, km, km_tramos, expro, derechos: cuántos tramos no van por calles}.
	var tr: Array[PackedVector2Array] = []
	var expro := 0.0
	var derechos := 0
	for i in range(ps.size() - 1):
		var t := _tramo(ps[i], ps[i + 1], modo)
		tr.append((t["pts"] as PackedVector2Array).duplicate())  # copia: abajo se recorta, y el tramo guardado sirve a otras líneas
		expro += float(t["expro"])
		if not t["calles"]:
			derechos += 1
	for i in range(1, tr.size()):  # se entra y se sale de la estación por la misma calle: se quita ese brazo, doblez a doblez
		var a := tr[i - 1]
		var b := tr[i]
		while a.size() + b.size() > 4 and _gira((ps[i] - a[a.size() - 2]) * esc, (b[1] - ps[i]) * esc):
			if b.size() == 2 or (a.size() > 2 and metros(a[a.size() - 2], ps[i]) <= metros(b[1], ps[i])):
				a.remove_at(a.size() - 2)
			else:
				b.remove_at(1)
		tr[i - 1] = a
		tr[i] = b
	var pts := PackedVector2Array()
	var kms := PackedFloat32Array()
	var km := 0.0
	for t in tr:
		var m := 0.0
		for j in range(t.size() - 1):
			m += metros(t[j], t[j + 1])
		kms.append(m / 1000)
		km += m / 1000
		pts.append_array(t if pts.is_empty() else t.slice(1))
	return {"tramos": tr, "pts": pts, "km": km, "km_tramos": kms, "expro": expro, "derechos": derechos}


# ---------------------------------------------------------------- análisis
func analizar(ps: PackedVector2Array, modo: String, la_red: Dictionary, propia: String = "") -> Dictionary:
	## Todo lo que se puede saber de la línea antes de aprobarla. `propia`: la línea que se amplía (no cuenta como combinación ni superposición).
	var mo: Dictionary = modos[modo]
	var rec := recorrido(ps, modo)
	var km: float = rec["km"]
	var comb := _combinaciones(ps, la_red["est"], propia)
	var rios := _cruces(rec["pts"])
	var nuevas := ps.size() - (1 if propia != "" else 0)  # al ampliar, la primera estación ya existe
	var costo := km * float(mo["costo_km"]) + nuevas * float(mo["estacion"]) + (comb["lista"] as Array).size() * float(mo["combinacion"]) + rios * float(reglas["rio_musd"])
	var plazo := float(mo["plazo_base"]) + km * float(mo["plazo_km"]) + rios * float(reglas["rio_anios"])
	var expro := roundi(float(rec["expro"]) * float(mo["expropia"]))
	var rz: Dictionary = cfg["rechazo"]
	var a := {"modo": modo, "pts": rec["pts"], "km": km, "km_tramos": rec["km_tramos"], "n": ps.size(), "costo": costo, "plazo": plazo, "rios": rios,
			"expropiaciones": expro, "rechazo": "Alto" if expro >= float(rz["alto"]) else ("Medio" if expro >= float(rz["medio"]) else "Bajo"),
			"combinaciones": comb["lista"], "lineas": comb["lineas"], "casi": comb["casi"]}
	a["rectos"] = rec["derechos"]
	a["vuelta"] = _vuelta(ps)
	a["cerro_m"] = _en_cerro(rec["pts"])
	a.merge(_superpuesta(rec["pts"], la_red["paso"]))
	a.merge(_demanda(ps, mo, la_red["cubre"], (comb["lineas"] as Array).size()))
	a["viajes"] = float(a["viajes"]) * (1.0 - float(a["superpuesta"]) * float(reglas["pierde_repetida"]))  # donde corre junto a otra, se reparten la gente
	return a


func _en_cerro(pts: PackedVector2Array) -> float:
	## Metros del recorrido por la ladera de un cerro (San Cristóbal, Renca, la precordillera) sin una calle cerca, ni siquiera chica.
	var ce: Dictionary = grafo.calles().get("cerros", _NADA)
	if ce.is_empty():
		return 0.0
	if not _tablas().has("cerro"):
		var celdas := {}
		var s := String(ce["series"]).split_floats(" ")
		for i in range(0, s.size(), 2):
			for k in range(int(s[i + 1])):
				celdas[int(s[i]) + k] = true
		_reales["cerro"] = celdas
	var col := int(ce["columnas"])
	var m := 0.0
	for q in _muestras(pts, "paso_cerro_m"):
		if _reales["cerro"].has(mini(int(q.y * int(ce["filas"])), int(ce["filas"]) - 1) * col + mini(int(q.x * col), col - 1)):
			m += float(reglas["paso_cerro_m"])
	return m


func sube_cerro(a: Dictionary) -> bool:
	## ¿Pasa por arriba de un cerro un tipo que va en la superficie?
	return not bool(modos[a["modo"]]["bajo_tierra"]) and float(a["cerro_m"]) >= float(reglas["cerro_max_m"])


func _vuelta(ps: PackedVector2Array) -> int:
	## Primera estación donde la línea se devuelve; -1 si ninguna.
	for i in range(1, ps.size() - 1):
		if _gira((ps[i] - ps[i - 1]) * esc, (ps[i + 1] - ps[i]) * esc):
			return i
	return -1


func _combinaciones(ps: PackedVector2Array, est: Array, propia: String) -> Dictionary:
	## Estaciones existentes a menos de combina_m de las nuevas: {lista: [{i, n, l, m}], lineas: [ids], casi: la que quedó cerca sin combinar}.
	var lista: Array = []
	var ids: Array[String] = []
	var casi := {}
	for i in range(0 if propia == "" else 1, ps.size()):  # al ampliar, la punta existente ya tenía sus combinaciones
		var mejor := {}
		var suyas: Array[String] = []
		for e in est:
			var ls: Array = (e["l"] as Array).filter(func(x: Variant) -> bool: return String(x) != propia)
			if ls.is_empty():
				continue
			var m := metros(ps[i], e["p"])
			if m <= float(reglas["combina_m"]):
				for x in ls:
					if not suyas.has(String(x)):
						suyas.append(String(x))
				if mejor.is_empty() or m < float(mejor["m"]):
					mejor = {"i": i, "n": e["n"], "m": m, "p": ps[i]}
			elif m <= float(reglas["lejos_combinacion_m"]) and (casi.is_empty() or m < float(casi["m"])):
				casi = {"i": i, "n": e["n"], "m": m, "l": ls}
		if not mejor.is_empty():
			mejor["l"] = suyas
			lista.append(mejor)
			for x in suyas:
				if not ids.has(x):
					ids.append(x)
	return {"lista": lista, "lineas": ids, "casi": casi}


func _demanda(ps: PackedVector2Array, mo: Dictionary, cubre: PackedFloat32Array, combina: int) -> Dictionary:
	## Gente y destinos a distancia de caminar, cuánta no tenía Metro cerca, por comuna, y los viajes al día que saldrían de ahí.
	var parte := {}
	for p in ps:
		for c in _celdas(p, float(mo["radio_m"])):
			parte[c[0]] = maxf(float(parte.get(c[0], 0.0)), c[1])
	var hab := 0.0
	var hab_n := 0.0
	var peso := 0.0  # viajes antes de contar modo y combinaciones
	var com := {}
	var ya := float(reglas["parte_ya_atendida"])
	for c in parte:
		var w: float = parte[c]
		var libre := 1.0 - minf(1.0, cubre[c])
		var h := float(geo["hab"][c]) * w
		hab += h
		hab_n += h * libre
		peso += (h * float(reglas["viajes_hab"]) + float(geo["dest"][c]) * w * float(reglas["viajes_dest"])) * (libre + ya * (1.0 - libre))
		var k := int(geo["comuna"][c])
		if k >= 0 and h > 0.0:
			com[k] = float(com.get(k, 0.0)) + h
	var lista: Array = []
	for k in com:
		lista.append({"n": String(geo["comunas"][k]), "hab": com[k]})
	lista.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x["hab"]) > float(y["hab"]) or (float(x["hab"]) == float(y["hab"]) and String(x["n"]) < String(y["n"])))
	var bono := minf(float(reglas["tope_combinacion"]), combina * float(reglas["bono_combinacion"]))
	return {"hab": hab, "hab_nuevos": hab_n, "comunas": lista, "viajes": peso * float(mo["atrae"]) * (1.0 + bono)}


func _superpuesta(pts: PackedVector2Array, paso: Dictionary) -> Dictionary:
	## Parte del recorrido que corre pegada a otra línea, con cuál y cuánto con esa sola. Cruzarla o llegar a una combinación no cuenta: solo
	## los trechos juntos de más de cruce_m.
	var ms := _muestras(pts)
	var largo := ceili(float(reglas["cruce_m"]) / float(reglas["paso_muestra_m"]))
	var juntas := {}
	var por := {}
	var desde := {}  # línea -> muestra donde empezó a ir pegada
	for i in range(ms.size() + 1):
		var ids: Array = paso.get(_fina(ms[i]), []) if i < ms.size() else []
		for x in desde.keys():
			if not ids.has(x):
				if i - int(desde[x]) >= largo:
					por[x] = int(por.get(x, 0)) + i - int(desde[x])
					for k in range(int(desde[x]), i):
						juntas[k] = true
				desde.erase(x)
		for x in ids:
			if not desde.has(x):
				desde[x] = i
	var con := ""
	for x in por:
		if con == "" or int(por[x]) > int(por[con]):
			con = x
	var n := maxf(1.0, ms.size())
	return {"superpuesta": juntas.size() / n, "superpuesta_con": con, "superpuesta_una": float(por.get(con, 0)) / n}


func _cruces(pts: PackedVector2Array) -> int:
	var n := 0
	for r in _tablas()["rio"]:
		for i in range(r.size() - 1):
			for j in range(pts.size() - 1):
				if Geometry2D.segment_intersects_segment(pts[j], pts[j + 1], r[i], r[i + 1]) != null:
					n += 1
	return n


# ---------------------------------------------------------------- recomendación
func juicio(a: Dictionary) -> Dictionary:
	## Nota de 1 a 7 y las observaciones, de la más urgente a la menos: {nota, usd_viaje, obs: [{clave, tono, …}]}. `a`: analizar() ya con el
	## costo final. El texto lo pone la interfaz.
	var mo: Dictionary = modos[a["modo"]]
	var usd := float(a["costo"]) * 1000 * 1000 / maxf(1.0, float(a["viajes"]))
	var caro := clampf(inverse_lerp(float(ver["usd_viaje_bueno"]), float(ver["usd_viaje_malo"]), usd), 0.0, 1.0)
	var pierde := caro * float(ver["baja_costo"])
	var repetida := float(a["superpuesta"]) * float(ver["baja_superpuesta"])
	var nueva := float(a["hab_nuevos"]) / maxf(1.0, float(a["hab"]))
	var poca := nueva < float(ver["nueva_min"])
	var nota := float(ver["nota_max"]) - pierde - repetida - float(ver["baja_rechazo"][a["rechazo"]])
	var obs: Array = []
	if float(a["superpuesta"]) >= float(ver["superpuesta"]):
		obs.append({"clave": "superpuesta", "tono": "mal", "pct": a["superpuesta"], "linea": a["superpuesta_con"]})
	elif poca:
		obs.append({"clave": "poca_nueva", "tono": "mal", "pct": nueva})
	if int(a["vuelta"]) >= 0:
		nota -= float(ver["baja_vuelta"])
		obs.append({"clave": "vuelta", "tono": "mal", "i": a["vuelta"]})
	var kms: PackedFloat32Array = a["km_tramos"]
	for i in range(kms.size()):
		if kms[i] * 1000 < float(mo["ideal_m"][0]):
			obs.append({"clave": "cerca", "tono": "ojo", "i": i, "m": kms[i] * 1000})
			nota -= float(ver["baja_distancia"])
			break
	for i in range(kms.size()):
		if kms[i] * 1000 > float(mo["max_km_estacion"]):
			obs.append({"clave": "lejos", "tono": "ojo", "i": i, "m": kms[i] * 1000})
			nota -= float(ver["baja_distancia"])
			break
	if (a["combinaciones"] as Array).is_empty():
		nota -= float(ver["baja_sin_combinacion"])
		obs.append({"clave": "casi_combina", "tono": "ojo"}.merged(a["casi"]) if not (a["casi"] as Dictionary).is_empty() else {"clave": "sin_combinacion", "tono": "ojo"})
	if String(a["rechazo"]) != "Bajo":
		obs.append({"clave": "rechazo", "tono": "mal" if String(a["rechazo"]) == "Alto" else "ojo", "n": a["expropiaciones"]})
	var buena := float(ver["nota_buena"])
	if poca or float(a["superpuesta"]) >= float(ver["superpuesta"]):
		nota = minf(nota, buena - float(ver["paso_nota"]))  # sin gente nueva no es una buena línea, por barata que salga
	nota = snappedf(clampf(nota, float(ver["nota_min"]), float(ver["nota_max"])), float(ver["paso_nota"]))
	if sube_cerro(a):
		nota = minf(nota, float(ver["nota_cerro"]))
		obs.push_front({"clave": "cerro", "tono": "mal"})
	elif nota >= buena:
		obs.push_front({"clave": "buena", "tono": "bien", "hab": a["hab_nuevos"]})
	elif float(a["superpuesta"]) < float(ver["superpuesta"]) and pierde >= maxf(float(ver["aviso_costo"]), repetida):  # el costo es lo que más baja la nota
		obs.push_front({"clave": "cara", "tono": "mal", "usd": usd})
	elif obs.is_empty():
		obs.append({"clave": "regular", "tono": "ojo", "usd": usd})
	return {"nota": nota, "usd_viaje": usd, "obs": obs}


func referencia(modo: String) -> Dictionary:
	## La obra real con que se compara el costo por km de ese modo; el viaducto, con el metro subterráneo.
	for r in cfg["referencias"]:
		if String(r["modo"]) == modo:
			return r
	return cfg["referencias"][0]
