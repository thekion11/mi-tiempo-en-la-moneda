extends SceneTree
## Propuesta (no se corre en el juego): recalcula el trazado de cada variante del Comité con ruta_limpia (abajo), que pasa
## por las mismas estaciones en orden sin brazos de ida y vuelta y con curvas suaves. Sin argumentos solo informa; con «escribir»
## reemplaza los trazados en data/propuestas.json (las estaciones, costos y efectos no cambian).

## Copia de RecorridoTrazado.ruta_limpia (rama de la animación de inauguración) para que esta herramienta no dependa de esa rama.
## Si la regla cambia allá, cambiarla aquí y volver a generar data/propuestas.json.
const GIRO_VUELTA := 115.0  # grados: un giro mayor en una estación es entrar y salir por la misma calle (un brazo)
const LARGO_RUMBO := 0.008  # ~800 m en el plano 0..1 para medir el rumbo con que se llega o se sale de una estación


func _init() -> void:
	var props: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/propuestas.json"))
	var g := GrafoTrazado.new()
	g.cargar(JSON.parse_string(FileAccess.get_file_as_string("res://data/geo/grafo_urbano.json")))
	for p in props:
		for v in p["variantes"]:
			var ids: Array = g.estaciones_base(v)
			var r := ruta_limpia(g, ids)
			var pts: Array = []
			for q in r["puntos"]:
				pts.append([snappedf(float(q[0]), 0.00001), snappedf(float(q[1]), 0.00001)])
			var lejos := 0.0
			for id in ids:
				var best := INF
				for q in pts:
					best = minf(best, (g.pos[id] as Vector2).distance_to(Vector2(q[0], q[1])))
				lejos = maxf(lejos, best)
			var rep := 0
			var vistos := {}
			for q in pts:
				var k := "%.4f,%.4f" % [q[0], q[1]]
				rep += 1 if vistos.has(k) else 0
				vistos[k] = true
			print("%s %s: %d -> %d puntos; estación más lejos de la línea %.4f; puntos repetidos %d; sin conexión %s" % [p["id"], v["id"], (v["trazado"] as Array).size(), pts.size(), lejos, rep, str(r["sin_conexion"])])
			v["trazado"] = pts
	if OS.get_cmdline_user_args().has("escribir"):  # solo los trazados, a un archivo aparte; tools/aplicar_trazados.py los pone en data/
		var nuevos := {}
		for p in props:
			for v in p["variantes"]:
				nuevos["%s/%s" % [p["id"], v["id"]]] = v["trazado"]
		var f := FileAccess.open("user://trazados_limpios.json", FileAccess.WRITE)
		f.store_string(JSON.stringify(nuevos))
		print("escrito ", ProjectSettings.globalize_path("user://trazados_limpios.json"))
	quit()


static func ruta_limpia(grafo: GrafoTrazado, ids: Array) -> Dictionary:
	## Trazado limpio para dibujar y propuesta para las variantes del Comité. El juego guarda el camino más corto por calles entre
	## cada par de estaciones; cuando una estación queda fuera del camino natural, el tramo siguiente vuelve por las mismas calles
	## (brazos de ida y vuelta). Aquí cada tramo se simplifica (se quitan los puntos a menos de ~300 m de la recta entre estaciones):
	## una estación a un lado queda como una V suave en vez de un brazo, y la línea pasa por todas en orden con curvas suaves.
	## Si dos estaciones seguidas no se conectan por el grafo (la última de la Suroriente está fuera de la red), van en recta.
	## Devuelve {puntos, sin_conexion: Array de índices de estación}.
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
			if pts.is_empty() or Vector2(pts[0][0], pts[0][1]).distance_to(grafo.pos[a]) > 0.0005:
				pts.push_front(pa)
			if Vector2(pts[-1][0], pts[-1][1]).distance_to(grafo.pos[b]) > 0.0005:
				pts.append(pb)
		var t := simplificar(pts, 0.012)
		tramos.append([t[0], t[-1]] if _se_devuelve(t) else t)  # un tramo que vuelve sobre sus pasos (un lazo) va en recta
	for k in range(1, tramos.size()):  # estación a la que se entra y se sale por la misma calle (giro de más de GIRO_VUELTA): en recta
		var entra := _rumbo(tramos[k - 1], true)
		var sale := _rumbo(tramos[k], false)
		if entra != Vector2.ZERO and sale != Vector2.ZERO and entra.dot(sale) < cos(deg_to_rad(GIRO_VUELTA)):
			tramos[k - 1] = [tramos[k - 1][0], tramos[k - 1][-1]]
			tramos[k] = [tramos[k][0], tramos[k][-1]]
	var puntos: Array = []
	var fijos := {}  # las estaciones: la curva pasa justo por ellas
	for t in tramos:
		puntos.append_array(t if puntos.is_empty() else t.slice(1))
		fijos[_clave(t[-1])] = true
	return {"puntos": suavizar(puntos, 3, fijos), "sin_conexion": sin_conexion}


static func _se_devuelve(t: Array) -> bool:
	## Si el camino gira más de GIRO_VUELTA en algún punto entre sus estaciones: entra a una calle y vuelve por ella.
	for i in range(1, t.size() - 1):
		var a := Vector2(float(t[i][0]) - float(t[i - 1][0]), float(t[i][1]) - float(t[i - 1][1]))
		var b := Vector2(float(t[i + 1][0]) - float(t[i][0]), float(t[i + 1][1]) - float(t[i][1]))
		if a.length() > 0.0001 and b.length() > 0.0001 and a.normalized().dot(b.normalized()) < cos(deg_to_rad(GIRO_VUELTA)):
			return true
	return false


static func _rumbo(t: Array, al_final: bool) -> Vector2:
	## Rumbo del tramo al llegar a su estación final (o al salir de la inicial), medido sobre los últimos (primeros) ~800 m.
	if t.size() < 2:
		return Vector2.ZERO
	var orden := range(t.size() - 1, -1, -1) if al_final else range(t.size())
	var base := Vector2(float(t[orden[0]][0]), float(t[orden[0]][1]))
	var otro := base
	for i in orden:
		otro = Vector2(float(t[i][0]), float(t[i][1]))
		if otro.distance_to(base) >= LARGO_RUMBO:
			break
	var d := (base - otro) if al_final else (otro - base)
	return d.normalized() if d.length() > 0.0001 else Vector2.ZERO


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


static func suavizar(puntos: Array, vueltas: int, fijos: Dictionary = {}) -> Array:
	## Esquinas redondeadas (Chaikin): cada vuelta corta las esquinas a un cuarto. Los extremos y los puntos `fijos` (por clave) se
	## conservan, para que la línea siga pasando por sus estaciones.
	var p := puntos.duplicate()
	for _v in range(vueltas):
		if p.size() < 3:
			return p
		var q: Array = [p[0]]
		for i in range(p.size() - 1):
			var a := Vector2(float(p[i][0]), float(p[i][1]))
			var b := Vector2(float(p[i + 1][0]), float(p[i + 1][1]))
			if a.distance_to(b) < 0.00001:
				continue
			var c := a.lerp(b, 0.25)
			var d := a.lerp(b, 0.75)
			q.append([c.x, c.y])
			q.append([d.x, d.y])
			if i + 1 < p.size() - 1 and fijos.has(_clave(p[i + 1])):
				q.append(p[i + 1])
		q.append(p[-1])
		p = q
	return p


static func _clave(q: Variant) -> String:
	return "%.5f,%.5f" % [float(q[0]), float(q[1])]
