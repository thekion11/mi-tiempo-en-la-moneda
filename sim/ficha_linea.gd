class_name FichaLinea
extends RefCounted
## Todo lo que se sabe de una línea para dibujarla (la inauguración, los pasajeros, un mapa): la misma ficha para las trazadas por el jugador, las
## del Comité y las reales que se inauguran en la partida. Dice por dónde va, a qué nivel, dónde para, con qué combina, qué vehículo usa y qué
## se decidió. Lo que no se sabe no va, y lo inventado se marca: quien dibuja no tiene que adivinar. Solo lee, no cambia la partida.

const VERSION := 1
static var _reales: Dictionary = {}  # líneas 7, 8 y 9 con su recorrido detallado
const COLORES: Array[String] = ["#D24BC9", "#00D681", "#1F4BFF", "#B8AD14", "#B8146B", "#5F00CC", "#91D5F2", "#59163E", "#2968A6", "#00A600", "#AE91F2", "#973DF2",
		"#808000", "#004759", "#61F200", "#00B8CC", "#8B63A6", "#CC9B7A", "#208076", "#4BA678", "#803963", "#592D00", "#A6664B", "#0000CC"]


static func color(id: String) -> String:
	## Color de la línea del jugador con ese id («P7» es la séptima). Desde la 25 se repiten.
	return COLORES[(maxi(1, id.trim_prefix("P").to_int()) - 1) % COLORES.size()]


static func de(m: MotorTurno, id: String) -> Dictionary:
	## La ficha de esa línea: {version, id, nombre, info (libre · comite · real), color, modo, vehiculo, trazado: [[x, y]…], niveles: [{desde: índice
	## del trazado, nivel}], estaciones: [{pos, punto: índice del trazado, nombre, nivel, terminal, nueva, combina: [{id, nombre, m, abierta}]}],
	## material, abiertas: {propias, reales}, largo_km, rios, minutos y, si se saben, costo_musd, anios_obra, viajes, decisiones, apertura, tramos}.
	## Una ampliación en obras trae `ampliacion`: {desde_estacion, estaciones}. {} si esa línea no existe.
	for ln in m.estado.lineas_jugador:
		if String(ln["id"]) == id:
			return _propia(m, ln)
	for r in LineasReales.cfg(m).get("lineas", []):
		if String(r["id"]) == id and not bool(r.get("sin_trazado", false)):
			return _real(m, r)
	return {}


static func _propia(m: MotorTurno, ln: Dictionary) -> Dictionary:
	var l := m.mod.lineas
	var id := String(ln["id"])
	var modo := l.modo_de(ln)
	var f := {"version": VERSION, "id": id, "nombre": String(ln["nombre"]), "info": "libre" if ln.has("libre") else "comite", "color": String(ln.get("color", color(id)))}
	if modo == "":  # el tren a Valparaíso: sale del plano de Santiago
		f["fuera_del_mapa"] = true
		modo = l.modo_comite(String(ln["prop"]), String(ln.get("base", ln["variante"])))
	f["modo"] = modo
	var nombres: Array = (ln["nombres_estaciones"] as Array).duplicate()
	var est := AnalisisLinea.puntos_de(ln["estaciones"])
	var pts := AnalisisLinea.puntos_de(ln["trazado"])
	var nuevas := {}
	for am in ln.get("ampliaciones", []):  # en obras: se junta para que la ficha muestre la línea como va a quedar
		var ini := String(am["desde"]) == "ini"
		var suyas := AnalisisLinea.puntos_de(am["estaciones"])
		var tramo := AnalisisLinea.puntos_de(am["trazado"])
		var nom: Array = (am["nombres_estaciones"] as Array).duplicate()
		var antes := est.size()
		if ini:
			suyas.reverse()
			tramo.reverse()
			nom.reverse()
			est = suyas + est
			nombres = nom + nombres
			pts = tramo + pts
		else:
			est.append_array(suyas)
			nombres += nom
			pts.append_array(tramo)
		for k in range(suyas.size()):
			nuevas[k if ini else antes + k] = true
		f["ampliacion"] = {"desde_estacion": suyas.size() if ini else antes - 1, "estaciones": suyas.size()}
	_armar(m, f, pts, est, nombres, nuevas)
	f["material"] = _material(l, id, modo, ln.get("dec", {}))
	if ln.has("musd"):
		f["costo_musd"] = float(ln["musd"])
		f["viajes"] = float(ln["viajes"])
	else:
		var v := _variante(m, String(ln["prop"]), String(ln["variante"]))
		if v.has("costo_musd"):
			f["costo_musd"] = float(v["costo_musd"])
	if not (ln.get("dec", {}) as Dictionary).is_empty():
		f["decisiones"] = (ln["dec"] as Dictionary).duplicate()
	for o in m.estado.obras_en_curso + m.estado.obras_terminadas:
		if String(o.get("linea", "")) == id and not bool(o.get("ampliacion", false)):
			f["anios_obra"] = float(o["dias_totales"]) / (float(l.cfg()["dias_anio"]) * float(m.catalogo_leyes["obras"].get("ritmo", 1.0)))
	return f


static func _real(m: MotorTurno, r: Dictionary) -> Dictionary:
	var id := String(r["id"])
	if _reales.is_empty():
		_reales = Datos.leer_json("res://data/geo/metro_futuro.json")["lineas"]
	if not _reales.has(id):
		return {}
	var geo: Dictionary = _reales[id]
	var f := {"version": VERSION, "id": id, "nombre": String(r["nombre"]), "info": "real", "color": String(geo["color"]).to_upper(), "modo": "metro"}
	var pts := _encadenar(geo["vias"])
	var est: Array = []
	for e in geo["estaciones"]:
		var q := Vector2(float(e["p"][0]), float(e["p"][1]))
		est.append([_donde(m, pts, q)[0], q, String(e["n"])])
	est.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
	_armar(m, f, pts, PackedVector2Array(est.map(func(x: Array) -> Vector2: return x[1])), est.map(func(x: Array) -> String: return x[2]), {})
	f["material"] = _material(m.mod.lineas, id, "metro", {})
	f["apertura"] = String(LineasReales.aperturas(m)[id])
	f["tramos"] = (geo["tramos"] as Array).map(func(t: Dictionary) -> Dictionary: return {"desde": t["desde"], "hasta": t["hasta"], "apertura": t["apertura"]})
	return f


static func _variante(m: MotorTurno, prop: String, variante: String) -> Dictionary:
	for v in m.catalogo_propuestas.get(prop, {}).get("variantes", []):
		if String(v["id"]) == variante:
			return v
	return {}


static func _encadenar(vias: Array) -> PackedVector2Array:
	## Las vías sueltas de una línea real, en una sola, uniendo punta con punta.
	var quedan: Array = vias.map(func(v: Array) -> PackedVector2Array: return AnalisisLinea.puntos_de(v))
	var res: PackedVector2Array = quedan.pop_front()
	while not quedan.is_empty():
		var mejor := [INF, 0, false, false]  # [distancia, cuál, se une al comienzo, va al revés]
		for k in range(quedan.size()):
			var v: PackedVector2Array = quedan[k]
			for x in [[res[-1], v[0], false, false], [res[-1], v[-1], false, true], [res[0], v[-1], true, false], [res[0], v[0], true, true]]:
				var d := (x[0] as Vector2).distance_to(x[1])
				if d < float(mejor[0]):
					mejor = [d, k, x[2], x[3]]
		var une: PackedVector2Array = quedan.pop_at(mejor[1])
		if mejor[3]:
			une.reverse()
		res = une + res if mejor[2] else res + une
	return res


static func _donde(m: MotorTurno, pts: PackedVector2Array, q: Vector2, desde: float = 0.0) -> Array:
	## Lugar del recorrido más cercano a ese punto: [tramo y parte del tramo, lugar, metros]. `desde`: no antes de ahí (los recorridos que vuelven
	## sobre sus pasos); entre dos igual de cerca gana el primero.
	var mapa := m.mod.lineas.mapa()
	var mejor := [desde, pts[int(desde)], INF]
	for i in range(int(desde), pts.size() - 1):
		var a := pts[i] * mapa.esc
		var b := pts[i + 1] * mapa.esc
		var c := Geometry2D.get_closest_point_to_segment(q * mapa.esc, a, b)
		var d := c.distance_to(q * mapa.esc)
		var en := i + (a.distance_to(c) / a.distance_to(b) if a != b else 0.0)
		if d < float(mejor[2]) - 1.0 and en >= desde:
			mejor = [en, c / mapa.esc, d]
	return mejor


static func _sin_dobles(mapa: AnalisisLinea, pts: PackedVector2Array) -> PackedVector2Array:
	var res := PackedVector2Array()
	for q in pts:
		if res.is_empty() or mapa.metros(res[-1], q) > 1.0:
			res.append(q)
	return res


static func _pasando_por(m: MotorTurno, pts: PackedVector2Array, est: PackedVector2Array) -> Dictionary:
	## El recorrido con un punto en cada estación: {pts, en: índice de cada una}.
	var lugares: Array = []
	var ultimo := 0.0
	for q in est:
		var x := _donde(m, pts, q, ultimo)
		ultimo = float(x[0])
		lugares.append(x)
	var mapa := m.mod.lineas.mapa()
	var res := PackedVector2Array()
	var en: Array[int] = []
	for i in range(pts.size()):
		res.append(pts[i])
		while en.size() < lugares.size() and float(lugares[en.size()][0]) < i + 1:
			var q: Vector2 = lugares[en.size()][1]
			if mapa.metros(res[-1], q) <= 1.0:
				en.append(res.size() - 1)
			elif i + 1 < pts.size() and mapa.metros(pts[i + 1], q) <= 1.0:
				en.append(res.size())  # es el punto que viene
			else:
				res.append(q)
				en.append(res.size() - 1)
	return {"pts": res, "en": en}


static func _armar(m: MotorTurno, f: Dictionary, crudos: PackedVector2Array, est: PackedVector2Array, nombres: Array, nuevas: Dictionary) -> void:
	## Trazado con sus cortes de nivel, estaciones y conexiones.
	var l := m.mod.lineas
	var mapa := l.mapa()
	var mo: Dictionary = l.cfg()["modos"][f["modo"]]
	var mat: Dictionary = l.cfg()["material"]
	f["vehiculo"] = String(mat["modos"][f["modo"]]["vehiculo"])
	var pasa := _pasando_por(m, _sin_dobles(mapa, crudos), est)
	var pts: PackedVector2Array = pasa["pts"]
	if f["info"] != "libre":  # las trazadas a mano ya vienen con sus curvas
		var tramos: Array[PackedVector2Array] = []
		for i in range(est.size() - 1):
			tramos.append(pts.slice(pasa["en"][i], int(pasa["en"][i + 1]) + 1))
		pts = _pasando_por(m, _sin_dobles(mapa, TrazoLinea.curvar(tramos, mo, mapa.esc)["pts"]), est)["pts"]
	var base := "subterraneo" if bool(mo["bajo_tierra"]) else ("viaducto" if bool(mo["elevada"]) else "superficie")
	var niveles: Array = [{"desde": 0, "nivel": base}]
	var rios := mapa.cruces_de(pts)
	f["rios"] = rios.size()
	if base == "superficie":  # va por la calle o por su vía, y el río lo cruza en puente
		var cortado := _con_puentes(mapa, pts, rios, float(mat["puente_m"]))
		pts = cortado["pts"]
		niveles = cortado["niveles"]
	var fino: Array = []  # 0,00001 del plano: unos 25 cm, para que las curvas se vean lisas de cerca
	for q in pts:
		fino.append([snappedf(q.x, 0.00001), snappedf(q.y, 0.00001)])
	f["trazado"] = fino
	f["niveles"] = niveles
	var lugares: Array[int] = _pasando_por(m, pts, est)["en"]
	var kms := PackedFloat32Array()
	var ids := l.propias().filter(func(x: Dictionary) -> bool: return String(x["id"]) != String(f["id"]))
	var red: Array = AnalisisLinea.new(m.grafo, l.cfg()).red(ids)["est"]
	var abren := LineasReales.aperturas(m)
	var hoy := LineasReales.hoy(m)
	var abierta := func(id: String) -> bool:
		if id.begins_with("P"):
			return String(l.linea(id).get("estado", "")) == "operativa"
		return not abren.has(id) or EscenarioCalendario.dias(String(abren[id])) <= hoy
	var lista: Array = []
	var antes := 0
	for i in range(est.size()):
		var en := lugares[i]
		if i > 0:
			var km := 0.0
			for k in range(antes, en):
				km += mapa.metros(pts[k], pts[k + 1]) / 1000
			kms.append(km)
		antes = en
		var nivel := base
		for n in niveles:
			if int(n["desde"]) <= en:
				nivel = String(n["nivel"])
		var combina := {}
		for e in red:
			var d := mapa.metros(e["p"], est[i])
			if d > float(l.cfg()["reglas"]["combina_m"]):
				continue
			for x in e["l"]:
				if String(x) != String(f["id"]) and (not combina.has(x) or float(combina[x]["m"]) > d):
					combina[x] = {"id": String(x), "nombre": String(e["n"]), "m": roundi(d), "abierta": abierta.call(String(x))}
		lista.append({"pos": [est[i].x, est[i].y], "punto": en, "nombre": String(nombres[i]) if i < nombres.size() else "", "nivel": nivel,
				"terminal": i == 0 or i == est.size() - 1, "nueva": nuevas.has(i) or nuevas.is_empty(), "combina": combina.values()})
	f["estaciones"] = lista
	var total := 0.0
	for k in range(pts.size() - 1):
		total += mapa.metros(pts[k], pts[k + 1]) / 1000
	f["largo_km"] = snappedf(total, 0.01)
	f["minutos"] = snappedf(TrazoLinea.minutos(kms, PackedFloat32Array(), mo["marcha"]), 0.1)
	var reales: Array = []
	for id in mapa.geo["red"]["lineas"]:
		if String(id) != String(f["id"]) and abierta.call(String(id)):
			reales.append(String(id))
	f["abiertas"] = {"propias": ids.filter(func(x: Dictionary) -> bool: return String(x["estado"]) == "operativa").map(func(x: Dictionary) -> String: return String(x["id"])), "reales": reales}


static func _con_puentes(mapa: AnalisisLinea, pts: PackedVector2Array, rios: Array, medio_m: float) -> Dictionary:
	## Corta el trazado a cada lado de los ríos que cruza: {pts, niveles}. `rios`: [[tramo, punto]…].
	var hasta := PackedFloat32Array([0.0])  # metros recorridos hasta cada punto
	for i in range(1, pts.size()):
		hasta.append(hasta[i - 1] + mapa.metros(pts[i - 1], pts[i]))
	var largo := hasta[-1]
	var zonas: Array = []
	for r in rios:
		var en := hasta[int(r[0])] + mapa.metros(pts[int(r[0])], r[1])
		var a := maxf(0.0, en - medio_m)
		var b := minf(largo, en + medio_m)
		if not zonas.is_empty() and a <= float(zonas[-1][1]):
			zonas[-1][1] = maxf(b, zonas[-1][1])
		else:
			zonas.append([a, b])
	var cortes: Array = []
	for z in zonas:
		cortes += [[z[0], "puente"], [z[1], "superficie"]]
	var res := PackedVector2Array()
	var niveles: Array = [{"desde": 0, "nivel": "superficie"}]
	for i in range(pts.size()):
		while not cortes.is_empty() and float(cortes[0][0]) <= hasta[i]:
			var c: Array = cortes.pop_front()
			var q := pts[i]
			if i > 0 and hasta[i] > hasta[i - 1]:
				q = pts[i - 1].lerp(pts[i], (float(c[0]) - hasta[i - 1]) / (hasta[i] - hasta[i - 1]))
			if float(c[0]) < hasta[i]:
				res.append(q)
			if float(c[0]) >= largo:
				continue
			var en := res.size() - 1 if float(c[0]) < hasta[i] else res.size()
			if int(niveles[-1]["desde"]) == en:
				niveles.pop_back()
			niveles.append({"desde": en, "nivel": c[1]})
		res.append(pts[i])
	return {"pts": res, "niveles": niveles}


static func _material(l: LineasLibres, id: String, modo: String, dec: Dictionary) -> Dictionary:
	## El vehículo: el real si se conoce; si no, uno inventado según el tipo y lo que se decidió al presentarla.
	var mat: Dictionary = l.cfg()["material"]
	var r: Dictionary = (mat["modos"][modo] as Dictionary).duplicate()
	r.erase("vehiculo")
	r.merge(mat["reales"].get(id, {}), true)
	var ve := DecisionesLinea.opcion(l, dec, "trenes")
	r["estado"] = "usado" if String(ve.get("id", "")) == "usados" else "nuevo"
	r["automatico"] = bool(r.get("automatico", false)) or String(ve.get("id", "")) == "autonomos"
	r["coches"] = maxi(1, ceili(int(r["coches"]) * float(DecisionesLinea.opcion(l, dec, "andenes").get("cupo", 1.0))))
	return r
