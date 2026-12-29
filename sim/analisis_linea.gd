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
var _red: Dictionary = {}  # la última que devolvió red()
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
	## La red con que se compara una línea nueva: la real más las líneas del jugador (abiertas o en obras) y sus ampliaciones. Se arma una vez
	## mientras no cambien las suyas; es de solo lectura.
	var clave := propias.hash()
	if not _red.is_empty() and int(_red["clave"]) == clave and is_same(_red["geo"], geo):
		return _red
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
	_red = {"est": est, "cubre": cubre, "paso": paso, "clave": clave, "geo": geo}
	return _red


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
	## Une las estaciones en orden, con las curvas que ese tipo puede tomar: {tramos: [puntos por tramo, sin curvas], pts, km, km_tramos, expro,
	## derechos: cuántos tramos no van por calles, cerradas: curvas que le quedan estrechas, radios}.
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
	var mo: Dictionary = modos[modo]
	expro += TrazoLinea.limpiar(tr, mo, esc) * float(reglas["expro_km_corte"])
	var r := TrazoLinea.curvar(tr, mo, esc)
	r.merge({"tramos": tr, "expro": expro + (r["cerradas"] as Array).size() * float(reglas["expro_curva"]), "derechos": derechos})
	return r


# ---------------------------------------------------------------- análisis
func analizar(ps: PackedVector2Array, modo: String, la_red: Dictionary, propia: String = "") -> Dictionary:
	## Todo lo que se puede saber de la línea antes de aprobarla. `propia`: la línea que se amplía (no cuenta como combinación ni superposición).
	var mo: Dictionary = modos[modo]
	var rec := recorrido(ps, modo)
	var km: float = rec["km"]
	var comb := ConexionesLinea.combinaciones(self, ps, la_red["est"], propia)
	var rios := _cruces(rec["pts"])
	var nuevas := ps.size() - (1 if propia != "" else 0)  # al ampliar, la primera estación ya existe
	var cuesta := 0.0 if bool(mo["bajo_tierra"]) else calles().metros_en_cuesta(_muestras(rec["pts"]), float(reglas["paso_muestra_m"]), int(reglas["cuesta_muestras"]), float(mo["cuesta_max"]))
	var costo := (km + cuesta / 1000 * float(reglas["cuesta_recargo"])) * float(mo["costo_km"]) + nuevas * float(mo["estacion"]) + (comb["lista"] as Array).size() * float(mo["combinacion"]) + rios * float(reglas["rio_musd"])
	var plazo := float(mo["plazo_base"]) + km * float(mo["plazo_km"]) + rios * float(reglas["rio_anios"])
	var expro := roundi(float(rec["expro"]) * float(mo["expropia"]))
	var a := {"modo": modo, "pts": rec["pts"], "km": km, "km_tramos": rec["km_tramos"], "n": ps.size(), "costo": costo, "plazo": plazo, "rios": rios,
			"expropiaciones": expro, "rechazo": rechazo(expro), "combinaciones": comb["lista"], "lineas": comb["lineas"], "cerradas": rec["cerradas"],
			"cuesta_m": cuesta, "rectos": rec["derechos"], "vuelta": _vuelta(ps)}
	a["pierde"] = ConexionesLinea.perdidas(self, ps, rec["tramos"], la_red["est"], comb["lineas"], propia)
	a["cerro_m"] = calles().metros_en_cerro(_muestras(rec["pts"], "paso_cerro_m"), float(reglas["paso_cerro_m"]))
	a["en_cerro"] = -1
	for i in range(ps.size() - 1, 0 if propia != "" else -1, -1):
		if calles().en_cerro(ps[i]):
			a["en_cerro"] = i
	a.merge(ConexionesLinea.superpuesta(self, rec["pts"], la_red["paso"]))
	a.merge(_demanda(ps, mo, la_red["cubre"], (comb["lineas"] as Array).size()))
	a["minutos"] = TrazoLinea.minutos(rec["km_tramos"], rec["radios"], mo["marcha"])
	a["kmh"] = km / maxf(0.01, float(a["minutos"])) * 60
	var rapidez := clampf(1.0 + float(reglas["peso_rapidez"]) * (float(a["kmh"]) / float(mo["kmh_ref"]) - 1.0), float(reglas["rapidez"][0]), float(reglas["rapidez"][1]))
	a["quieren"] = float(a["viajes"]) * (1.0 - float(a["superpuesta"]) * float(reglas["pierde_repetida"])) * rapidez  # donde corre junto a otra, se reparten la gente
	caben(a, float(mo["cap_hora"]))
	return a


func caben(a: Dictionary, cap_hora: float) -> void:
	## Viajes al día según cuánta gente cabe en la hora punta: con más demanda que cupo, el resto se queda abajo.
	a["cap_hora"] = cap_hora
	var tope := cap_hora / (float(reglas["hora_punta"]) * float(reglas["carga_tramo"]))
	a["lleno"] = float(a["quieren"]) / tope
	a["viajes"] = minf(float(a["quieren"]), tope)


func rechazo(expro: int) -> String:
	## Cuánto se oponen los vecinos a esas expropiaciones.
	var rz: Dictionary = cfg["rechazo"]
	return "Alto" if expro >= float(rz["alto"]) else ("Medio" if expro >= float(rz["medio"]) else "Bajo")


func sube_cerro(a: Dictionary) -> bool:
	## ¿Pasa por arriba de un cerro un tipo que va en la superficie, o deja ahí una estación (desde donde otra línea o una ampliación seguiría)?
	return not bool(modos[a["modo"]]["bajo_tierra"]) and (float(a["cerro_m"]) >= float(reglas["cerro_max_m"]) or int(a["en_cerro"]) >= 0)


func _vuelta(ps: PackedVector2Array) -> int:
	## Primera estación donde la línea se devuelve; -1 si ninguna.
	for i in range(1, ps.size() - 1):
		if _gira((ps[i] - ps[i - 1]) * esc, (ps[i + 1] - ps[i]) * esc):
			return i
	return -1


func _demanda(ps: PackedVector2Array, mo: Dictionary, cubre: PackedFloat32Array, combina: int) -> Dictionary:
	## Gente y destinos a distancia de caminar, cuánta no tenía Metro cerca, por comuna, y los viajes al día que saldrían de ahí.
	var parte := _partes(ps, float(mo["radio_m"]))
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
	return {"hab": hab, "hab_nuevos": hab_n, "comunas": lista, "bono": bono, "viajes": peso * float(mo["atrae"]) * (1.0 + bono)}


func _partes(ps: PackedVector2Array, radio: float) -> Dictionary:
	## Qué parte de cada celda queda a esa distancia de alguna estación.
	var parte := {}
	for p in ps:
		for c in _celdas(p, radio):
			parte[c[0]] = maxf(float(parte.get(c[0], 0.0)), c[1])
	return parte


func a_quien(ps: PackedVector2Array, modo: String, cubre: PackedFloat32Array) -> Dictionary:
	## A quién le sirve, para pintarlo en el mapa: {celda: Vector2(habitantes sin otra estación cerca, habitantes que ya tenían)}.
	var parte := _partes(ps, float(modos[modo]["radio_m"]))
	for c in parte:
		var h := float(geo["hab"][c]) * float(parte[c])
		var libre := 1.0 - minf(1.0, cubre[c])
		parte[c] = Vector2(h * libre, h * (1.0 - libre))
	return parte


func comuna_en(q: Vector2) -> int:
	## Índice de la comuna de ese punto en geo › comunas; -1 fuera de todas.
	var col := int(geo["columnas"])
	var fil := int(geo["filas"])
	return int(geo["comuna"][clampi(int(q.y * fil), 0, fil - 1) * col + clampi(int(q.x * col), 0, col - 1)])


func tramo_de(pts: PackedVector2Array, est: PackedVector2Array, p: Vector2) -> int:
	## Entre qué estaciones seguidas queda un punto del recorrido: 0 es entre la primera y la segunda.
	var k := 0
	var mejor := INF
	var res := 0
	for i in range(pts.size() - 1):
		if k + 1 < est.size() - 1 and pts[i] == est[k + 1]:
			k += 1
		var d := metros(Geometry2D.get_closest_point_to_segment(p, pts[i], pts[i + 1]), p)
		if d < mejor:
			mejor = d
			res = k
	return res


func atrae(p: Vector2, radio: float, cubre: PackedFloat32Array) -> float:
	## Viajes al día que saldrían de una estación ahí, contando solo a quien no tiene otra cerca.
	var v := 0.0
	for c in _celdas(p, radio):
		v += (float(geo["hab"][c[0]]) * float(reglas["viajes_hab"]) + float(geo["dest"][c[0]]) * float(reglas["viajes_dest"])) * float(c[1]) * (1.0 - minf(1.0, cubre[c[0]]))
	return v


func _cruces(pts: PackedVector2Array) -> int:
	return cruces_de(pts).size()


func cruces_de(pts: PackedVector2Array) -> Array:
	## Dónde ese recorrido cruza el río, en orden: [[tramo entre dos puntos, lugar]…].
	var res: Array = []
	for j in range(pts.size() - 1):
		for r in _tablas()["rio"]:
			for i in range(r.size() - 1):
				var q: Variant = Geometry2D.segment_intersects_segment(pts[j], pts[j + 1], r[i], r[i + 1])
				if q != null:
					res.append([j, q])
	return res


# ---------------------------------------------------------------- recomendación
func juicio(a: Dictionary) -> Dictionary:
	## Nota y observaciones (JuicioLinea.juzgar) de un análisis que ya trae el costo final.
	return JuicioLinea.juzgar(a, modos[a["modo"]], ver, sube_cerro(a))


func referencia(modo: String) -> Dictionary:
	## La obra real con que se compara el costo por km de ese modo; el viaducto, con el metro subterráneo.
	for r in cfg["referencias"]:
		if String(r["modo"]) == modo:
			return r
	return cfg["referencias"][0]
