extends SceneTree
## La ficha con que se dibuja cada línea en su inauguración (dueño, 26-dic-2026: «debe dibujarse basándose en el proyecto real»): misma forma para
## las propias, las del Comité y las reales; el recorrido pasa por sus estaciones, dice a qué nivel va y con qué combina, y marca lo inventado.
## También, que las variantes del Comité calcen con la red: sin idas y vueltas y con parada en cada línea que cruzan.

const Cap := preload("res://tests/captura_lineas_libres.gd")
const CAMPOS := ["version", "id", "nombre", "info", "color", "modo", "vehiculo", "trazado", "niveles", "estaciones", "material", "abiertas", "largo_km", "rios", "minutos"]
const NIVELES := ["subterraneo", "viaducto", "superficie", "trinchera", "puente"]
var _fallos := 0
var _m: MotorTurno


func _check(c: bool, m: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO FICHA: ", m)


func _init() -> void:
	var datos := Datos.cargar_todo()
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	_m = Partida.crear(datos, 7, GeneradorPartido.construir_partido("P", "P", "metropolitana", resp, datos["ideologia"]))
	_m.estado.etapa = "gobierno"
	_m.estado.turno_actual = 6
	_m.estado.dia_actual = 36
	_libres()
	_reales()
	_comite()
	_antiguas()
	_movidas()
	_check(FichaLinea.de(_m, "P99").is_empty() and FichaLinea.de(_m, "").is_empty(), "una línea que no existe no tiene ficha")
	if _fallos == 0:
		print("FICHA LINEA OK")
	quit(0 if _fallos == 0 else 1)


func _forma(f: Dictionary, quien: String) -> void:
	## Lo que se cumple en toda ficha.
	for c in CAMPOS:
		_check(f.has(c), "%s trae %s" % [quien, c])
	var pts := AnalisisLinea.puntos_de(f["trazado"])
	var est: Array = f["estaciones"]
	var mapa := _m.mod.lineas.mapa()
	_check(int(est[0]["punto"]) == 0 and int(est[-1]["punto"]) == pts.size() - 1, "%s empieza y termina en sus terminales" % quien)
	var antes := -1
	for e in est:
		var q := Vector2(e["pos"][0], e["pos"][1])
		_check(int(e["punto"]) > antes, "%s: las estaciones van en orden" % quien)
		antes = int(e["punto"])
		_check(mapa.metros(pts[antes], q) < 90.0, "%s pasa por %s (a %d m)" % [quien, e["nombre"], mapa.metros(pts[antes], q)])
		_check(NIVELES.has(e["nivel"]), "%s: nivel de la estación" % quien)
		for c in e["combina"]:
			_check(String(c["id"]) != String(f["id"]) and int(c["m"]) <= 300 and typeof(c["abierta"]) == TYPE_BOOL, "%s: combinación bien armada" % quien)
	for i in range(1, pts.size()):
		_check(pts[i] != pts[i - 1], "%s: sin puntos repetidos" % quien)
	var niv: Array = f["niveles"]
	_check(int(niv[0]["desde"]) == 0, "%s: los niveles parten del comienzo" % quien)
	for i in range(niv.size()):
		_check(NIVELES.has(niv[i]["nivel"]) and int(niv[i]["desde"]) < pts.size() and (i == 0 or int(niv[i]["desde"]) > int(niv[i - 1]["desde"])), "%s: niveles en orden" % quien)
	_check(Color.html_is_valid(String(f["color"])), "%s: color" % quien)
	for c in ["modelo", "inventado", "coches", "largo_coche_m", "ancho_m", "alto_m", "estado", "automatico"]:
		_check(f["material"].has(c), "%s: material con %s" % [quien, c])
	_check(JSON.stringify(f) != "" and JSON.parse_string(JSON.stringify(f)) is Dictionary, "%s: se puede guardar como texto" % quien)


func _libres() -> void:
	Cap.con_cinco(_m)
	var colores := {}
	var vehiculos := {}
	for ln in _m.estado.lineas_jugador:
		var antes := var_to_str(_m.estado.lineas_jugador)
		var f := FichaLinea.de(_m, String(ln["id"]))
		_forma(f, String(ln["id"]))
		_check(var_to_str(_m.estado.lineas_jugador) == antes, "pedir la ficha no cambia la partida")
		_check(f["info"] == "libre" and bool(f["material"]["inventado"]), "una línea propia es libre y su vehículo es inventado")
		_check(absf(float(f["largo_km"]) - float(ln["km"])) < 0.15, "mide lo que se aprobó (%.2f y %.2f)" % [f["largo_km"], ln["km"]])
		colores[f["color"]] = true
		vehiculos[f["vehiculo"]] = true
	_check(colores.size() == _m.estado.lineas_jugador.size() and vehiculos.size() == 4, "cada una con su color, y cada tipo con su vehículo")
	_check((FichaLinea.de(_m, "P1")["abiertas"]["propias"] as Array).size() == 2 and (FichaLinea.de(_m, "P1")["abiertas"]["reales"] as Array).has("L1"), "dice qué líneas ya están abiertas")
	# un tranvía que cruza el Mapocho va en puente
	_m.estado.pa_actual = 10
	_m.estado.indicadores["fiscal"] = 95.0
	_m.estado.indicadores["capital"] = 90.0
	var l := _m.mod.lineas
	var r := l.aprobar({"est": Cap.puntos([[.5170, .2160], [.5170, .2560], [.5190, .2790], [.5250, .3080]]), "modo": "tranvia"})
	_check(bool(r["ok"]), "tranvía de prueba: %s" % str(r))
	if bool(r["ok"]):
		var f := FichaLinea.de(_m, String(_m.estado.lineas_jugador[-1]["id"]))
		_forma(f, "tranvía sobre el río")
		_check(int(f["rios"]) >= 1 and (f["niveles"] as Array).any(func(n: Dictionary) -> bool: return n["nivel"] == "puente"), "cruza el río en puente (%s)" % str(f["niveles"]))
		_check((f["niveles"] as Array)[-1]["nivel"] == "superficie", "y vuelve a la calle")


func _reales() -> void:
	for id in ["L7", "L8", "L9"]:
		var f := FichaLinea.de(_m, id)
		_forma(f, id)
		_check(f["info"] == "real" and int(f["material"]["coches"]) == 5 and bool(f["material"]["inventado"]) == (id != "L7"), "%s: solo el tren de la 7 es conocido" % id)
		_check((f["estaciones"] as Array).all(func(e: Dictionary) -> bool: return String(e["nombre"]) != ""), "%s: con el nombre de sus estaciones" % id)
	var siete := FichaLinea.de(_m, "L7")
	_check((siete["estaciones"] as Array).size() == 19 and absf(float(siete["largo_km"]) - 26.0) < 1.5 and String(siete["apertura"]) == "2028-12-01", "la 7 tiene 19 estaciones y unos 26 km")
	_check(siete["estaciones"].any(func(e: Dictionary) -> bool: return e["nombre"] == "Baquedano" and (e["combina"] as Array).size() >= 2), "la 7 combina en Baquedano")


func _comite() -> void:
	for p in _m.catalogo_propuestas.values():
		for v in p["variantes"]:
			var quien := "%s %s" % [p["id"], v["id"]]
			LineasJugador.registrar(_m, p, p["id"], v, v["id"], {}, {}, "P90")
			var f := FichaLinea.de(_m, "P90")
			_m.estado.lineas_jugador.pop_back()
			_forma(f, quien)
			_check(bool(f.get("fuera_del_mapa", false)) == (String(p["region"]) != "metropolitana"), "%s: dice si sale del mapa" % quien)
			_check(f["costo_musd"] == float(v["costo_musd"]), "%s: costo de la variante" % quien)
			var pts := AnalisisLinea.puntos_de(v["trazado"])
			var vistos := {}
			for i in range(pts.size()):
				_check(not vistos.has(pts[i]), "%s: el recorrido no vuelve sobre sus pasos" % quien)
				vistos[pts[i]] = true
			_cruces(v, quien)
			var recta := 0.0
			for i in range(1, v["estaciones"].size()):
				recta += _m.mod.lineas.mapa().metros(_m.grafo.pos[v["estaciones"][i - 1]], _m.grafo.pos[v["estaciones"][i]]) / 1000.0
			_check(float(f["largo_km"]) <= recta * 1.3, "%s: %.1f km para %.1f en línea recta" % [quien, f["largo_km"], recta])
			_check(_iguales(_m.mod.lineas.trazado_comite(p["id"], v["id"], v["estaciones"]), v["trazado"]), "%s: al editarla sin cambios queda igual" % quien)


func _antiguas() -> void:
	## Partidas guardadas antes de que las variantes combinaran con la red: los nombres siguen en su estación, un trazado propio cuesta lo que
	## costaba, y el tipo de línea es el de la variante que se modificó.
	for p in _m.catalogo_propuestas.values():
		for v in p["variantes"]:
			var quien := "%s %s" % [p["id"], v["id"]]
			var antes: Array = v.get("estaciones_antes", v["estaciones"])
			LineasJugador.registrar(_m, p, p["id"], v, v["id"], {}, {"linea": "", "estaciones": antes}, "P90")
			var ln: Dictionary = _m.estado.lineas_jugador.pop_back()
			var lejos := 0.0
			for id in antes:
				var i := (ln["nombres_estaciones"] as Array).find(id)
				_check(i >= 0, "%s: no se pierde el nombre de %s" % [quien, id])
				if i >= 0:
					lejos = maxf(lejos, _m.mod.lineas.mapa().metros(_m.grafo.pos[id], _m.grafo.pos[v["estaciones"][i]]))
			_check(lejos < 1700.0, "%s: cada nombre queda en su estación o en la que se corrió (%.0f m)" % [quien, lejos])
			var vieja := _m.grafo.variante_modificada(LineasJugador.base_de(v, {"base": v["id"]}), antes, 0.0, 0.0)
			var nueva := _m.grafo.variante_modificada(LineasJugador.base_de(v, {"base": v["id"], "red_real": true}), v["estaciones"], 0.0, 0.0)
			for x in [vieja, nueva]:
				_check(absf(float(x["costo_musd"]) - float(v["costo_musd"])) <= 10.0 and absf(float(x["plazo_anios"]) - float(v["plazo_anios"])) < 0.11, "%s: sin mover nada, cuesta y demora lo mismo" % quien)
			LineasJugador.registrar(_m, p, p["id"], nueva, "M", {"base": v["id"], "estaciones": v["estaciones"]}, {}, "P91")
			var propia: Dictionary = _m.estado.lineas_jugador.back()
			var f := FichaLinea.de(_m, "P91")
			_m.estado.lineas_jugador.pop_back()
			_check(String(f["modo"]) == _m.mod.lineas.modo_comite(p["id"], v["id"]), "%s: modificada sigue siendo del mismo tipo (%s)" % [quien, f["modo"]])
			_check(_iguales(propia["trazado"], v["trazado"]), "%s: modificada sin mover nada, el mismo recorrido" % quien)


func _movidas() -> void:
	## Al correr una estación a la esquina vecina, el recorrido pasa por todas y no da rodeos (idea rescatada de #322).
	var n := 0
	for p in _m.catalogo_propuestas.values():
		for v in p["variantes"]:
			var ids: Array = v["estaciones"].duplicate()
			var k := ids.size() / 2
			for e in _m.grafo.ady[String(ids[k])]:
				if not ids.has(String(e["a"])):
					ids[k] = String(e["a"])
					break
			if ids == v["estaciones"] or not _m.grafo.estaciones_validas(ids):
				continue
			n += 1
			var t := AnalisisLinea.puntos_de(_m.mod.lineas.trazado_comite(p["id"], v["id"], ids))
			var mapa := _m.mod.lineas.mapa()
			var largo := 0.0
			var recta := 0.0
			for i in range(1, t.size()):
				largo += mapa.metros(t[i - 1], t[i])
			for i in range(ids.size()):
				var q: Vector2 = _m.grafo.pos[ids[i]]
				var cerca := INF
				for x in t:
					cerca = minf(cerca, mapa.metros(q, x))
				_check(cerca < 30.0, "%s %s movida: pasa por %s (a %.0f m)" % [p["id"], v["id"], ids[i], cerca])
				if i > 0:
					recta += mapa.metros(_m.grafo.pos[ids[i - 1]], q)
			_check(largo >= recta * 0.99 and largo <= recta * 1.35, "%s %s movida: %.0f m para %.0f en línea recta" % [p["id"], v["id"], largo, recta])
	_check(n >= 10, "se corrió una estación en %d variantes" % n)


func _iguales(a: Array, b: Array) -> bool:
	return a.size() == b.size() and range(a.size()).all(func(i: int) -> bool: return absf(a[i][0] - b[i][0]) + absf(a[i][1] - b[i][1]) < 0.00001)


func _cruces(v: Dictionary, quien: String) -> void:
	## Si pasa a menos de 300 m de una estación de otra línea, combina con esa línea en alguna parte.
	var mapa := _m.mod.lineas.mapa()
	var ps := PackedVector2Array()
	for id in v["estaciones"]:
		ps.append(_m.grafo.pos[id])
	var ya := {}
	var roza := {}
	var pts := AnalisisLinea.puntos_de(v["trazado"])
	for e in mapa.red([])["est"]:
		for q in ps:
			if mapa.metros(q, e["p"]) <= 300.0:
				for x in e["l"]:
					ya[x] = true
		for i in range(1, pts.size()):
			if Geometry2D.get_closest_point_to_segment(e["p"] * mapa.esc, pts[i - 1] * mapa.esc, pts[i] * mapa.esc).distance_to(e["p"] * mapa.esc) < 290.0:
				for x in e["l"]:
					roza[x] = e["n"]
	for x in roza:
		_check(ya.has(x), "%s pasa junto a %s y no combina con %s" % [quien, roza[x], x])
