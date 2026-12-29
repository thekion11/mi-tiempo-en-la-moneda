class_name ConexionesLinea
extends RefCounted
## Cómo se integra una línea trazada por el jugador con las que ya existen, reales y suyas (AnalisisLinea): dónde combina y qué líneas cruza o
## roza sin parar en ellas, con la estación donde convendría hacerlo. Cuenta pura.


static func _ajenas(e: Dictionary, propia: String) -> Array:
	return (e["l"] as Array).filter(func(x: Variant) -> bool: return String(x) != propia)


static func combinaciones(an: AnalisisLinea, ps: PackedVector2Array, est: Array, propia: String) -> Dictionary:
	## Estaciones existentes a menos de combina_m de las nuevas: {lista: [{i, n, l, m, p}], lineas: [ids]}.
	var lista: Array = []
	var ids: Array[String] = []
	var cerca := float(an.reglas["combina_m"])
	for i in range(0 if propia == "" else 1, ps.size()):  # al ampliar, la punta existente ya tenía sus combinaciones
		var mejor := {}
		var suyas: Array[String] = []
		for e in est:
			var m := an.metros(ps[i], e["p"])
			if m > cerca:
				continue
			var ls := _ajenas(e, propia)
			if ls.is_empty():
				continue
			for x in ls:
				if not suyas.has(String(x)):
					suyas.append(String(x))
			if mejor.is_empty() or m < float(mejor["m"]):
				mejor = {"i": i, "n": e["n"], "m": m, "p": ps[i], "en": e["p"]}
		if not mejor.is_empty():
			mejor["l"] = suyas
			lista.append(mejor)
			for x in suyas:
				if not ids.has(x):
					ids.append(x)
	return {"lista": lista, "lineas": ids}


static func perdidas(an: AnalisisLinea, ps: PackedVector2Array, tramos: Array[PackedVector2Array], est: Array, ya: Array, propia: String) -> Array:
	## Líneas con las que no combina aunque pasa a menos de lejos_combinacion_m de una estación suya: [{n, p, l: líneas que sumaría, m: a cuánto
	## pasa el recorrido, tramo, i: su estación más cercana, im: a cuánto queda}], de la que más líneas suma a la que menos.
	var lejos := float(an.reglas["lejos_combinacion_m"])
	var hay: Array = []
	var pistas: Array[PackedVector2Array] = []  # en metros
	for t in tramos:
		pistas.append(Transform2D(Vector2(an.esc.x, 0.0), Vector2(0.0, an.esc.y), Vector2.ZERO) * t)
	for e in est:
		var faltan := _ajenas(e, propia).filter(func(x: Variant) -> bool: return not ya.has(String(x)))
		if faltan.is_empty():
			continue
		var q: Vector2 = (e["p"] as Vector2) * an.esc
		var d := lejos
		var en := -1
		for k in range(pistas.size()):
			var t := pistas[k]
			for j in range(t.size() - 1):
				var m := Geometry2D.get_closest_point_to_segment(q, t[j], t[j + 1]).distance_to(q)
				if m < d:
					d = m
					en = k
		if en >= 0:
			hay.append({"n": e["n"], "p": e["p"], "l": faltan, "m": d, "tramo": en})
	hay.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var na := (a["l"] as Array).size()
		var nb := (b["l"] as Array).size()
		return na > nb or (na == nb and (float(a["m"]) < float(b["m"]) or (float(a["m"]) == float(b["m"]) and String(a["n"]) < String(b["n"])))))
	var res: Array = []
	var cubre: Array = []
	for h in hay:
		var suma: Array = (h["l"] as Array).filter(func(x: Variant) -> bool: return not cubre.has(x))
		if suma.is_empty():
			continue
		cubre.append_array(suma)
		h["l"] = suma
		h["im"] = INF
		for i in range(0 if propia == "" else 1, ps.size()):
			var m := an.metros(ps[i], h["p"])
			if m < float(h["im"]):
				h["im"] = m
				h["i"] = i
		res.append(h)
	return res


static func superpuesta(an: AnalisisLinea, pts: PackedVector2Array, paso: Dictionary) -> Dictionary:
	## Parte del recorrido que corre pegada a otra línea, con cuál, cuánto con esa sola y por dónde. Cruzarla o llegar a una combinación no
	## cuenta: solo los trechos juntos de más de cruce_m.
	var ms := an._muestras(pts)
	var largo := ceili(float(an.reglas["cruce_m"]) / float(an.reglas["paso_muestra_m"]))
	var juntas := {}
	var por := {}
	var desde := {}  # línea -> muestra donde empezó a ir pegada
	for i in range(ms.size() + 1):
		var ids: Array = paso.get(an._fina(ms[i]), []) if i < ms.size() else []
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
	var trechos: Array[PackedVector2Array] = []
	for i in range(ms.size()):
		if juntas.has(i):
			if not juntas.has(i - 1):
				trechos.append(PackedVector2Array())
			trechos[trechos.size() - 1].append(ms[i])
	var n := maxf(1.0, ms.size())
	return {"superpuesta": juntas.size() / n, "superpuesta_con": con, "superpuesta_una": float(por.get(con, 0)) / n, "trechos_juntos": trechos}
