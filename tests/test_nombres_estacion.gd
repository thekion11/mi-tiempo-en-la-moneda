extends SceneTree
## Nombres y combinaciones de las estaciones de las 15 variantes del Comité, como los sugiere el juego y como los dibuja la
## inauguración: cada nombre calza con su ubicación real (una estación real solo da su nombre a una combinación, a menos de
## NombresEstacion.COMBINA_M; «X Poniente» queda al poniente de X) y toda estación a esa distancia de una existente abierta se dibuja
## como combinación. Nació de la cuarta muestra, donde «Plaza Baquedano» salía en Puente Cal y Canto y faltaban combinaciones.

const AEROPUERTO_LATLON := [-33.393, -70.786]  # Arturo Merino Benítez (los datos lo tenían 15 km al sur)
const ESTACION_CENTRAL_LATLON := [-33.452, -70.679]
const TOLERANCIA_LUGAR_M := 1000.0
const PUNTOS := {"Oriente": Vector2.RIGHT, "Poniente": Vector2.LEFT, "Norte": Vector2.UP, "Sur": Vector2.DOWN,
	"Nororiente": Vector2(0.71, -0.71), "Norponiente": Vector2(-0.71, -0.71), "Suroriente": Vector2(0.71, 0.71), "Surponiente": Vector2(-0.71, 0.71)}

var _fallos := 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_fallos += 1
		print("FALLO NOMBRES: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	var d := UrbanoBase.datos()
	var props: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/propuestas.json"))
	var g := GrafoTrazado.new()
	g.cargar(JSON.parse_string(FileAccess.get_file_as_string("res://data/geo/grafo_urbano.json")))
	_lugares(d)
	var n := 0
	for p in props:
		for v in p["variantes"]:
			var pos: Array = []
			for id in g.estaciones_base(v):
				pos.append([g.pos[id].x, g.pos[id].y])
			var nombres := NombresEstacion.sugerir(pos)
			for i in range(pos.size()):
				_nombre(d, "%s %s #%d" % [p["id"], v["id"], i + 1], pos[i], nombres[i])
				n += 1
			await _combinaciones(p, v, pos, nombres)
	_check(n >= 60, "se revisaron %d estaciones de las variantes" % n)
	_cada_estacion(d)
	for i in range(21):  # en todo el mapa, también lejos de todo, un nombre útil: nunca «Estación N»
		for j in range(21):
			var q := NombresEstacion.sugerir([[i / 20.0, j / 20.0]])[0]
			_check(not (q.begins_with("Estación ") and q.trim_prefix("Estación ").is_valid_int()), "en (%d, %d) se sugiere «%s»" % [i, j, q])
	print("NOMBRES DE ESTACIÓN OK" if _fallos == 0 else "NOMBRES DE ESTACIÓN: %d fallos" % _fallos)
	quit(0 if _fallos == 0 else 1)


func _cada_estacion(d: Dictionary) -> void:
	## Sobre cada estación real (combinación) el nombre va entero, aunque sea largo; a 600 m al poniente, al oriente y al sur, el
	## nombre calza y no empieza con un artículo suelto («de Magallanes Poniente»).
	for e in d["estaciones"]:
		var en := NombresEstacion.sugerir([e["p"]])
		_check(en[0] == String(e["n"]) or (String(e["n"]).length() > NombresEstacion.LARGO_COMBINACION and String(e["n"]).ends_with(" " + en[0])),
				"sobre la estación %s se sugiere «%s»" % [e["n"], en[0]])
		for dx in [Vector2(-600, 0), Vector2(600, 0), Vector2(0, 600)]:
			var q := [float(e["p"][0]) + dx.x / NombresEstacion.M_ANCHO, float(e["p"][1]) + dx.y / NombresEstacion.M_ALTO]
			var nombre := NombresEstacion.sugerir([q])[0]
			_nombre(d, "a 600 m de %s" % e["n"], q, nombre)
			if NombresEstacion.ARTICULOS.has(nombre.get_slice(" ", 0).to_lower()):  # vale si un nombre real empieza igual («Los Héroes Sur»)
				var sin_punto := nombre
				for pt in PUNTOS:
					sin_punto = sin_punto.trim_suffix(" " + String(pt))
				var de_verdad := false
				for x in d["estaciones"] + d["lugares"]:
					de_verdad = de_verdad or String(x["n"]).begins_with(sin_punto)
				_check(de_verdad, "«%s» empieza con un artículo suelto" % nombre)


func _plano(d: Dictionary, latlon: Array) -> Array:
	var bb: Array = d["bbox"]
	return [(float(latlon[1]) - float(bb[0])) / (float(bb[2]) - float(bb[0])), (float(bb[3]) - float(latlon[0])) / (float(bb[3]) - float(bb[1]))]


func _lugares(d: Dictionary) -> void:
	for l in d["lugares"]:
		if l["n"] == "Aeropuerto":
			_check(NombresEstacion.metros(l["p"], _plano(d, AEROPUERTO_LATLON)) < TOLERANCIA_LUGAR_M, "el Aeropuerto está en Pudahuel, al norponiente")
		if l["n"] == "Estación Central":
			_check(NombresEstacion.metros(l["p"], _plano(d, ESTACION_CENTRAL_LATLON)) < TOLERANCIA_LUGAR_M, "Estación Central está en la Alameda")


func _nombre(d: Dictionary, donde: String, p: Array, nombre: String) -> void:
	var base := nombre.trim_suffix(" 2").trim_suffix(" 3")
	_check(not (base.begins_with("Estación ") and base.trim_prefix("Estación ").is_valid_int()), "%s: «%s» no es un nombre útil para una inauguración" % [donde, nombre])
	var comb := NombresEstacion.combina_con(p)
	if not comb.is_empty():
		_check(base == String(comb[0]["n"]), "%s: a %d m de %s es combinación y debe llamarse así, no «%s»" % [donde, roundi(float(comb[0]["m"])), comb[0]["n"], nombre])
		return
	for e in d["estaciones"]:
		_check(String(e["n"]) != base, "%s: «%s» es una estación real a %d m, fuera de la distancia de combinación" % [donde, nombre, roundi(NombresEstacion.metros(p, e["p"]))])
	for punto in PUNTOS:
		if base.ends_with(" " + String(punto)):
			var de := base.trim_suffix(" " + String(punto))
			var hallada := false
			for e in d["estaciones"]:
				if String(e["n"]).ends_with(de) and NombresEstacion.metros(p, e["p"]) < NombresEstacion.RADIO_ESTACION_M:
					var dir := Vector2((float(p[0]) - float(e["p"][0])) * NombresEstacion.M_ANCHO, (float(p[1]) - float(e["p"][1])) * NombresEstacion.M_ALTO)
					hallada = hallada or dir.normalized().dot(PUNTOS[punto]) > 0.7
			for c in RecorridoTrazado.COMUNAS:  # o al rumbo dicho del centro de esa comuna
				if String(c[0]) == de:
					var q := _plano(d, [c[1], c[2]])
					var dir := Vector2((float(p[0]) - float(q[0])) * NombresEstacion.M_ANCHO, (float(p[1]) - float(q[1])) * NombresEstacion.M_ALTO)
					hallada = hallada or dir.normalized().dot(PUNTOS[punto]) > 0.9  # dentro de su octavo de rosa (±22,5°)
			_check(hallada, "%s: «%s» debe quedar al %s de una estación %s cercana" % [donde, nombre, String(punto).to_lower(), de])
	for l in d["lugares"]:
		if String(l["n"]) == base:
			_check(NombresEstacion.metros(p, l["p"]) < NombresEstacion.RADIO_LUGAR_M, "%s: «%s» queda lejos de ese lugar" % [donde, nombre])


func _combinaciones(p: Dictionary, v: Dictionary, pos: Array, nombres: Array) -> void:
	## La inauguración dibuja como combinación toda estación a menos de COMBINA_M de una existente abierta (fecha de 2030: L7 y L9 abiertas).
	UrbanoBase.fecha_iso = "2030-06-01"
	var mapa := RecorridoObra3D.new()
	mapa.size = Vector2(390, 844)
	root.add_child(mapa)
	await process_frame
	mapa.poner_linea({"nombre": "Prueba", "trazado": pos, "estaciones": pos, "nombres_estaciones": nombres}, Color.RED, false)
	var abiertas := {}
	for l in UrbanoBase.datos()["metro"]:
		if UrbanoBase.abierta(l):
			abiertas[String(l["id"])] = true
	var i := 0
	for r in mapa.rotulos:
		if r["tipo"] != "estacion":
			continue
		var debe := false
		for e in NombresEstacion.combina_con(pos[i]):
			for id in e["l"]:
				debe = debe or abiertas.has(String(id))
		_check(debe == not (r["combina"] as Array).is_empty(), "%s %s #%d (%s): combinación %s y se dibujó %s" % [p["id"], v["id"], i + 1, r["texto"],
				"esperada" if debe else "no esperada", str(r["combina"])])
		i += 1
	_check(i == pos.size(), "%s %s: la inauguración dibujó %d de %d estaciones" % [p["id"], v["id"], i, pos.size()])
	mapa.queue_free()
