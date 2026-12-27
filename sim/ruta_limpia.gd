class_name RutaLimpia
extends RefCounted
## Trazado limpio de una línea del Comité: pasa por las estaciones en orden sin brazos de ida y vuelta y con curvas suaves.
## Lo usan las variantes A/B/C (data/propuestas.json, generado con tools/trazados_limpios.gd) y el «Trazado propio» del jugador
## (GrafoTrazado.variante_modificada), para que una variante modificada sin mover nada tenga el mismo trazado que la base.
## Determinista y sin nodos de Godot. Sus tolerancias están en data/geo/grafo_urbano.json → parametros.trazado_limpio.


static func puntos(grafo: GrafoTrazado, ids: Array) -> Array:
	## Puntos del trazado limpio redondeados como se guardan en data/propuestas.json.
	var lp: Dictionary = grafo.params["trazado_limpio"]
	var paso := float(lp["redondeo"])
	var res: Array = []
	for q in calcular(grafo, ids)["puntos"]:
		res.append([snappedf(float(q[0]), paso), snappedf(float(q[1]), paso)])
	return res


static func calcular(grafo: GrafoTrazado, ids: Array) -> Dictionary:
	## El juego guarda el camino más corto por calles entre cada par de estaciones; cuando una estación queda fuera del camino
	## natural, el tramo siguiente vuelve por las mismas calles (brazos de ida y vuelta). Aquí cada tramo se simplifica (se quitan
	## los puntos cercanos a la recta entre estaciones): una estación a un lado queda como una V suave en vez de un brazo, y la línea
	## pasa por todas en orden con curvas suaves. Si dos estaciones seguidas no se conectan por el grafo, van en recta.
	## Devuelve {puntos, sin_conexion: Array de índices de estación}.
	var lp: Dictionary = grafo.params["trazado_limpio"]
	var tramos: Array = []
	var sin_conexion: Array = []
	for k in range(ids.size() - 1):
		var a := String(ids[k])
		var b := String(ids[k + 1])
		var camino := grafo.ruta(a, b)
		var pts: Array = []
		if camino.size() < 2:
			sin_conexion.append(k + 1)
		for i in range(camino.size() - 1):
			for e in grafo.ady[camino[i]]:
				if e["a"] == camino[i + 1]:
					pts.append_array(e["poly"] if pts.is_empty() else e["poly"].slice(1))
					break
		if grafo.pos.has(a) and grafo.pos.has(b):
			# las geometrías de algunas calles del grafo no llegan hasta el nodo (en la Suroriente quedan a más de 2 km de su última
			# estación): el tramo empieza y termina justo en las estaciones, aunque eso sume una recta
			var pa := [grafo.pos[a].x, grafo.pos[a].y]
			var pb := [grafo.pos[b].x, grafo.pos[b].y]
			if pts.is_empty() or Vector2(pts[0][0], pts[0][1]).distance_to(grafo.pos[a]) > float(lp["pegado_estacion"]):
				pts.push_front(pa)
			if Vector2(pts[-1][0], pts[-1][1]).distance_to(grafo.pos[b]) > float(lp["pegado_estacion"]):
				pts.append(pb)
		if pts.is_empty():  # estación que no está en el grafo (solo con datos inválidos): ese tramo no se dibuja
			continue
		var t := simplificar(pts, float(lp["tolerancia"]))
		tramos.append([t[0], t[-1]] if _se_devuelve(t, lp) else t)  # un tramo que vuelve sobre sus pasos (un lazo) va en recta
	var giro := cos(deg_to_rad(float(lp["giro_vuelta_grados"])))
	for k in range(1, tramos.size()):  # estación a la que se entra y se sale por la misma calle (giro mayor que el tope): en recta
		var entra := _rumbo(tramos[k - 1], true, lp)
		var sale := _rumbo(tramos[k], false, lp)
		if entra != Vector2.ZERO and sale != Vector2.ZERO and entra.dot(sale) < giro:
			tramos[k - 1] = [tramos[k - 1][0], tramos[k - 1][-1]]
			tramos[k] = [tramos[k][0], tramos[k][-1]]
	var res: Array = []
	var fijos := {}  # las estaciones: la curva pasa justo por ellas
	for t in tramos:
		res.append_array(t if res.is_empty() else t.slice(1))
		fijos[_clave(t[-1])] = true
	return {"puntos": suavizar(res, int(lp["vueltas_suavizado"]), lp, fijos), "sin_conexion": sin_conexion}


static func _se_devuelve(t: Array, lp: Dictionary) -> bool:
	## Si el camino gira más que el tope en algún punto entre sus estaciones: entra a una calle y vuelve por ella.
	var minimo := float(lp["minimo_tramo"])
	var giro := cos(deg_to_rad(float(lp["giro_vuelta_grados"])))
	for i in range(1, t.size() - 1):
		var a := Vector2(float(t[i][0]) - float(t[i - 1][0]), float(t[i][1]) - float(t[i - 1][1]))
		var b := Vector2(float(t[i + 1][0]) - float(t[i][0]), float(t[i + 1][1]) - float(t[i][1]))
		if a.length() > minimo and b.length() > minimo and a.normalized().dot(b.normalized()) < giro:
			return true
	return false


static func _rumbo(t: Array, al_final: bool, lp: Dictionary) -> Vector2:
	## Rumbo del tramo al llegar a su estación final (o al salir de la inicial), medido sobre su último (primer) trozo.
	if t.size() < 2:
		return Vector2.ZERO
	var orden := range(t.size() - 1, -1, -1) if al_final else range(t.size())
	var base := Vector2(float(t[orden[0]][0]), float(t[orden[0]][1]))
	var otro := base
	for i in orden:
		otro = Vector2(float(t[i][0]), float(t[i][1]))
		if otro.distance_to(base) >= float(lp["largo_rumbo"]):
			break
	var d := (base - otro) if al_final else (otro - base)
	return d.normalized() if d.length() > float(lp["minimo_tramo"]) else Vector2.ZERO


static func simplificar(pts: Array, tol: float) -> Array:
	## Douglas-Peucker: quita los puntos que se apartan menos de `tol` de la recta entre sus vecinos conservados.
	if pts.size() < 3:
		return pts.duplicate()
	var a := Vector2(float(pts[0][0]), float(pts[0][1]))
	var b := Vector2(float(pts[-1][0]), float(pts[-1][1]))
	var peor := 0
	var dmax := -1.0
	for i in range(1, pts.size() - 1):
		var p := Vector2(float(pts[i][0]), float(pts[i][1]))
		var d := Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p)
		if d > dmax:
			dmax = d
			peor = i
	if dmax <= tol:
		return [pts[0], pts[-1]]
	var izq := simplificar(pts.slice(0, peor + 1), tol)
	var der := simplificar(pts.slice(peor), tol)
	return izq.slice(0, izq.size() - 1) + der


static func suavizar(entrada: Array, vueltas: int, lp: Dictionary, fijos: Dictionary = {}) -> Array:
	## Esquinas redondeadas (Chaikin): cada vuelta corta las esquinas. Los extremos y los puntos `fijos` (por clave) se conservan,
	## para que la línea siga pasando por sus estaciones.
	var corte := float(lp["corte_esquinas"])
	var minimo := float(lp["redondeo"])
	var p := entrada.duplicate()
	for _v in range(vueltas):
		if p.size() < 3:
			return p
		var q: Array = [p[0]]
		for i in range(p.size() - 1):
			var a := Vector2(float(p[i][0]), float(p[i][1]))
			var b := Vector2(float(p[i + 1][0]), float(p[i + 1][1]))
			if a.distance_to(b) < minimo:
				continue
			var c := a.lerp(b, corte)
			var d := a.lerp(b, 1.0 - corte)
			q.append([c.x, c.y])
			q.append([d.x, d.y])
			if i + 1 < p.size() - 1 and fijos.has(_clave(p[i + 1])):
				q.append(p[i + 1])
		q.append(p[-1])
		p = q
	return p


static func _clave(q: Variant) -> String:
	return "%.5f,%.5f" % [float(q[0]), float(q[1])]
