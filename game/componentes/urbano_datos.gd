class_name UrbanoDatos
extends RefCounted
## Preparación de los datos del mapa urbano al cargarlos (separada de UrbanoBase para no acercarse al tope de 450 líneas).


static func _norm(n: String) -> String:
	return n.to_lower().replace("-", " ").strip_edges()


static func fusionar_futuras(d: Dictionary) -> void:
	## Líneas 7, 8 y 9 (en construcción o proyectadas): se suman a las líneas y estaciones reales. Una estación que ya existe
	## (Baquedano, Puente Cal y Canto, Matta…) se comparte y pasa a ser combinación; las nuevas se añaden con la marca «futuro».
	var f: Variant = Datos.leer_json("res://data/geo/metro_futuro.json")
	if f == null:
		return
	var por_nombre := {}
	for i in range(d["estaciones"].size()):
		por_nombre[_norm(String(d["estaciones"][i]["n"]))] = i
	for lid in f["lineas"]:
		var ln: Dictionary = f["lineas"][lid]
		var orden: Array = []
		var dentro: Array = []  # [nombre, posición] de las estaciones dentro de la ventana del mapa, en orden
		var fuera_ini := false
		var fuera_fin := false
		var n := (ln["estaciones"] as Array).size()
		for k in range(n):
			var e: Dictionary = ln["estaciones"][k]
			var p: Array = e["p"]
			var visible: bool = p[0] >= 0.0 and p[0] <= 1.0 and p[1] >= 0.0 and p[1] <= 1.0
			if not visible:
				if k < n / 2:
					fuera_ini = true
				else:
					fuera_fin = true
				continue
			var clave := _norm(String(e["n"]))
			var nombre := String(e["n"])
			if por_nombre.has(clave):
				var ex: Dictionary = d["estaciones"][por_nombre[clave]]
				if not (ex.get("l", []) as Array).has(lid):
					ex["l"] = (ex.get("l", []) as Array) + [lid]
				nombre = String(ex["n"])
				p = ex["p"]
			else:
				d["estaciones"].append({"n": nombre, "p": p, "l": [lid], "futuro": true})
				por_nombre[clave] = d["estaciones"].size() - 1
			orden.append(nombre)
			dentro.append(p)
		var cabos: Array = []
		if dentro.size() >= 2:
			for fin in range(2):
				var a: Array = dentro[0] if fin == 0 else dentro[dentro.size() - 1]
				var b: Array = dentro[1] if fin == 0 else dentro[dentro.size() - 2]
				var dir := Vector2(float(a[0]) - float(b[0]), float(a[1]) - float(b[1])).normalized()
				cabos.append({"n": orden[0 if fin == 0 else orden.size() - 1], "p": a, "d": [dir.x, dir.y], "sigue": fuera_ini if fin == 0 else fuera_fin})
		d["metro"].append({"id": lid, "color": ln["color"], "vias": ln["vias"], "cabos": cabos, "orden": orden, "futuro": true,
				"estado": ln["estado"], "apertura": ln["apertura"], "apertura_fecha": ln["apertura_fecha"]})


static var _norm_de: Dictionary = {}  # los datos para los que se armó la cartografía normalizada
static var _plano: Dictionary = {}


static func normalizada(d: Dictionary) -> Dictionary:
	## Calles (por jerarquía, en pares de segmentos), río y parques triangulados en el plano 0..1, armados una sola vez:
	## cada vista los lleva a píxeles con una transformación nativa (UrbanoBase.preparar) en vez de punto a punto.
	if is_same(_norm_de, d) and not _plano.is_empty():
		return _plano
	var por_clase: Array = [[], [], [], [], []]
	for k in d["calles"]:
		por_clase[int(k["c"])].append(k["p"])
	var calles: Array = []
	for cl in range(5):
		calles.append(_segmentos(por_clase[cl]))
	var rio := _segmentos(d["rio"])
	var parques: Array = []
	var asp := float(d.get("aspecto", 1.2))
	for pk in d["parques"]:
		var poly := PackedVector2Array()
		var ref := PackedVector2Array()  # triangulación en un plano de ~1000 px con el aspecto real (la de 0..1 pierde precisión)
		for p in pk:
			poly.append(Vector2(float(p[0]), float(p[1])))
			ref.append(Vector2(float(p[0]) * 1000.0 * asp, float(p[1]) * 1000.0))
		var tri := Geometry2D.triangulate_polygon(ref)
		if not tri.is_empty():
			parques.append({"poly": poly, "tri": tri})
	_plano = {"calles": calles, "rio": rio, "parques": parques}
	_metro_isotropo(d, asp, _plano)
	_norm_de = d
	return _plano


static func _segmentos(lista: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for pl in lista:
		for i in range(pl.size() - 1):
			out.append(Vector2(float(pl[i][0]), float(pl[i][1])))
			out.append(Vector2(float(pl[i + 1][0]), float(pl[i + 1][1])))
	return out


static func _metro_isotropo(d: Dictionary, asp: float, out: Dictionary) -> void:
	## Metro en un plano isótropo (x·aspecto, y; el alto del mapa vale 1): las esquinas se redondean con el mismo radio de
	## 220 m que antes se calculaba en píxeles para cada tamaño, y cada estación se ajusta una vez al trazado de sus líneas.
	var radio := 220.0 / UrbanoTrazo.M_ANCHO * asp
	var metro: Array = []
	for l in d["metro"]:
		var cabos: Array = []
		for cb in l.get("cabos", []):
			cabos.append({"p": Vector2(float(cb["p"][0]) * asp, float(cb["p"][1])), "d": Vector2(float(cb["d"][0]), float(cb["d"][1])), "sigue": bool(cb["sigue"])})
		var vias: Array = []
		var seg := PackedVector2Array()
		for via in l["vias"]:
			var pv := PackedVector2Array()
			for q in via:
				pv.append(Vector2(float(q[0]) * asp, float(q[1])))
			pv = UrbanoTrazo.redondear(pv, radio)
			vias.append(pv)
			for k in range(pv.size() - 1):
				seg.append(pv[k])
				seg.append(pv[k + 1])
		metro.append({"id": String(l["id"]), "color": Color(String(l["color"])), "seg": seg, "vias": vias, "cabos": cabos, "linea": l})
	var est := PackedVector2Array()
	var lineas: Array = []
	var nombres: Array = []
	for e in d["estaciones"]:
		var p0 := Vector2(float(e["p"][0]) * asp, float(e["p"][1]))
		var mejor_p := p0
		var mejor_d := 0.045  # ~14 px en el teléfono: una estación lejos de su línea no se arrastra
		for lid in e.get("l", []):
			for l2 in metro:
				if l2["id"] != lid:
					continue
				for via2 in l2["vias"]:
					var q2 := UrbanoTrazo.mas_cercano(p0, via2)
					if q2.distance_to(p0) < mejor_d:
						mejor_d = q2.distance_to(p0)
						mejor_p = q2
		est.append(mejor_p)
		lineas.append(e.get("l", []))
		nombres.append(String(e["n"]))
	out["metro"] = metro
	out["estaciones"] = est
	out["est_lineas"] = lineas
	out["est_nombres"] = nombres
