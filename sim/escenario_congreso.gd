class_name EscenarioCongreso
extends RefCounted
## Congreso «elegido» de un escenario (§FD, Fase 3; docs/ESCENARIOS.md): `fuerza_regional` da a cada partido una fuerza de 0 a 100
## en las regiones que el escenario nombra. Los escaños de los partidos salen de un D'Hondt por región con los cupos reales
## (leyes.congreso_electo: diputados y senadores por región) y se llevan después al total de escaños de los partidos del juego
## (la suma de data/coalicion.json), con restos mayores. Así el peso de los aliados en el Congreso no cambia respecto de una
## partida normal: cambia cómo se reparte. Una región que el escenario no nombra usa los escaños que cada partido trae (fijos o
## cambiados a mano) como fuerza. Sin azar: la misma entrada da siempre los mismos escaños.

const CAMPO := "fuerza_regional"


static func hay(e: Dictionary) -> bool:
	## true si el escenario trae fuerza por región (Congreso «elegido»).
	return e.get(CAMPO) is Dictionary and not (e[CAMPO] as Dictionary).is_empty()


static func errores(e: Dictionary, final: Array, datos: Dictionary, politica: bool) -> Array[String]:
	## Forma de `fuerza_regional`: regiones del juego, partidos del escenario y números de 0 a 100. Con `politica`, además, cada
	## región nombrada debe tener algún partido con fuerza.
	var out: Array[String] = []
	if not e.has(CAMPO):
		return out
	var fz: Variant = e[CAMPO]
	if not (fz is Dictionary):
		out.append("«fuerza_regional» debe ser un objeto con una entrada por región.")
		return out
	var regiones := {}
	for reg in datos.get("regiones", []):
		regiones[String(reg["id"])] = true
	var ids := {}
	for p in final:
		ids[String(p["id"])] = true
	for r in (fz as Dictionary).keys():
		var fila: Variant = fz[r]
		if not regiones.has(String(r)) or not (fila is Dictionary):
			out.append("«fuerza_regional»: región desconocida «%s»." % str(r))
			continue
		var suma := 0.0
		for pid in (fila as Dictionary).keys():
			var v: Variant = fila[pid]
			if not ids.has(String(pid)):
				out.append("«fuerza_regional» en «%s»: el partido «%s» no está en el escenario." % [String(r), str(pid)])
			elif not ((v is int) or (v is float)) or not is_finite(float(v)) or float(v) < 0.0 or float(v) > 100.0:
				out.append("«fuerza_regional» en «%s»: la fuerza de «%s» va de 0 a 100." % [String(r), String(pid)])
			else:
				suma += float(v)
		if politica and suma <= 0.0:
			out.append("«fuerza_regional» en «%s»: algún partido debe tener fuerza." % String(r))
	return out


static func resultado(datos: Dictionary, final: Array, fz: Dictionary, e: Dictionary = {}) -> Dictionary:
	## {partido_id: {"senado": n, "camara": n}} con la fuerza por región. `final` es el catálogo del escenario ya armado; `e`, el escenario
	## (con un `congreso` propio, los partidos reparten la parte de esas cámaras: EscenarioCamaras.totales_partidos).
	var ce: Dictionary = (datos.get("leyes", {}) as Dictionary).get("congreso_electo", {})
	var bruto := {}
	for p in final:
		bruto[String(p["id"])] = {"senado": 0, "camara": 0}
	for par in [["camara", "diputados_por_region", "escanos_camara"], ["senado", "senadores_por_region", "escanos_senado"]]:
		var cupos: Dictionary = ce.get(par[1], {})
		for reg in cupos.keys():
			var votos: Array = []
			var fila: Dictionary = fz.get(String(reg), {}) if fz.get(String(reg)) is Dictionary else {}
			var suma := 0.0
			for p in final:
				var v: Variant = fila.get(String(p["id"]), 0.0)
				votos.append(float(v) if (v is int or v is float) and is_finite(float(v)) and float(v) > 0.0 else 0.0)
				suma += float(votos[-1])
			if suma <= 0.0:  # región sin fuerza: pesan los escaños que trae cada partido
				votos.clear()
				for p in final:
					votos.append(float(int(p.get(par[2], 0))))
					suma += float(votos[-1])
			if suma <= 0.0:  # ni fuerza ni escaños propios (todos los partidos son nuevos): la región no reparte a nadie en particular
				continue
			var rep := EleccionParlamentaria.dhondt(votos, int(cupos[reg]))
			for i in final.size():
				bruto[String(final[i]["id"])][par[0]] += rep[i]
	var totales := EscenarioCamaras.totales_partidos(datos, e)
	var out := {}
	for p in final:
		out[String(p["id"])] = {"senado": 0, "camara": 0}
	for camara in ["senado", "camara"]:
		var pesos: Array = []
		for p in final:
			pesos.append(int(bruto[String(p["id"])][camara]))
		var rep := restos_mayores(pesos, int(totales[camara]))
		for i in final.size():
			out[String(final[i]["id"])][camara] = rep[i]
	return out


static func restos_mayores(pesos: Array, total: int) -> Array[int]:
	## Reparte `total` en proporción a `pesos` (enteros) con el método de restos mayores. Empates: el índice menor.
	var r: Array[int] = []
	r.resize(pesos.size())
	r.fill(0)
	var suma := 0
	for w in pesos:
		suma += int(w)
	if suma <= 0 or total <= 0:
		return r
	var restos: Array = []
	var dado := 0
	for i in pesos.size():
		var exacto := int(pesos[i]) * total
		@warning_ignore("integer_division")
		r[i] = exacto / suma
		dado += r[i]
		restos.append([exacto % suma, i])
	restos.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] or (a[0] == b[0] and a[1] < b[1]))
	for k in total - dado:
		r[int(restos[k][1])] += 1
	return r


static func aplicar(datos: Dictionary, final: Array, fz: Dictionary, e: Dictionary = {}) -> void:
	## Pone en el catálogo `final` los escaños que da la fuerza por región.
	var res := resultado(datos, final, fz, e)
	for p in final:
		p["escanos_senado"] = int(res[String(p["id"])]["senado"])
		p["escanos_camara"] = int(res[String(p["id"])]["camara"])
