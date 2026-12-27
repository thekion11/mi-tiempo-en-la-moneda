extends SceneTree
## «Modificar trazado» del Comité: el trazado propio usa la misma ruta limpia que las variantes A/B/C (RutaLimpia). Sin mover
## estaciones debe dar el mismo trazado y largo que la base; moviendo una estación, un trazado válido que pasa por todas en orden.

const M_X := 26003.0  # metros por unidad del plano en x (Gran Santiago)
const M_Y := 21128.0  # metros por unidad del plano en y

var _fallos: int = 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_fallos += 1
		print("FALLO TRAZADO MODIFICADO: ", msg)


func _largo(t: Array) -> float:
	var s := 0.0
	for i in range(t.size() - 1):
		var dx := (float(t[i + 1][0]) - float(t[i][0])) * M_X
		var dy := (float(t[i + 1][1]) - float(t[i][1])) * M_Y
		s += sqrt(dx * dx + dy * dy)
	return s


func _mismos(a: Array, b: Array) -> bool:
	## Mismos puntos (los de data/ pasan por JSON: se comparan hasta el redondeo con que se guardan).
	if a.size() != b.size():
		return false
	for i in range(a.size()):
		if absf(float(a[i][0]) - float(b[i][0])) > 1e-7 or absf(float(a[i][1]) - float(b[i][1])) > 1e-7:
			return false
	return true


func _cerca(g: GrafoTrazado, id: String, t: Array) -> float:
	var best := INF
	for q in t:
		best = minf(best, (g.pos[id] as Vector2).distance_to(Vector2(float(q[0]), float(q[1]))))
	return best


func _init() -> void:
	var datos := Datos.cargar_todo()
	var g := GrafoTrazado.new()
	g.cargar(datos["grafo"])
	var n_var := 0
	var n_mov := 0
	for p in datos["propuestas"]:
		for v in p["variantes"]:
			n_var += 1
			var ctx := "%s/%s" % [p["id"], v["id"]]
			var ests: Array = g.estaciones_base(v)
			_check(g.estaciones_validas(ests), "%s: estaciones base inválidas" % ctx)
			# 1) sin mover nada: el mismo trazado limpio que la base (y el mismo largo, dentro del 1 %)
			var igual := g.variante_modificada(v, ests, 0.0, 0.0)
			var lb := _largo(v["trazado"])
			var lm := _largo(igual["trazado"])
			_check(absf(lm - lb) <= 0.01 * lb, "%s: el trazado propio sin cambios mide %.0f m y la base %.0f m" % [ctx, lm, lb])
			_check(_mismos(igual["trazado"], v["trazado"]), "%s: el trazado propio sin cambios no es el de la base" % ctx)
			var con_sliders := g.variante_modificada(v, ests, 1.0, 1.0)
			_check(con_sliders["trazado"] == igual["trazado"], "%s: los sliders no deben mover el trazado" % ctx)
			# 2) moviendo una estación intermedia a un nodo vecino por calle: trazado válido y limpio
			var k := ests.size() / 2
			var nuevo := ""
			for e in g.ady[String(ests[k])]:
				var cand := String(e["a"])
				if cand != String(ests[k - 1]) and cand != String(ests[k + 1]) and not ests.has(cand):
					nuevo = cand
					break
			if nuevo == "":
				continue
			var movidas := ests.duplicate()
			movidas[k] = nuevo
			if not g.estaciones_validas(movidas):
				continue
			n_mov += 1
			var mov := g.variante_modificada(v, movidas, 0.0, 0.0)
			var t: Array = mov["trazado"]
			_check(t.size() >= 2, "%s: el trazado movido quedó vacío" % ctx)
			var finito := true
			for q in t:
				finito = finito and is_finite(float(q[0])) and is_finite(float(q[1]))
			_check(finito, "%s: el trazado movido tiene puntos no finitos" % ctx)
			for id in movidas:
				_check(_cerca(g, String(id), t) < 0.001, "%s: el trazado movido no pasa por la estación %s" % [ctx, id])
			var cuerdas := 0.0
			for i in range(movidas.size() - 1):
				cuerdas += _largo([[g.pos[movidas[i]].x, g.pos[movidas[i]].y], [g.pos[movidas[i + 1]].x, g.pos[movidas[i + 1]].y]])
			var crudo := _largo(g.evaluar(movidas)["puntos"])
			var lt := _largo(t)
			_check(lt >= 0.99 * cuerdas, "%s: el trazado movido (%.0f m) es más corto que las rectas entre estaciones (%.0f m)" % [ctx, lt, cuerdas])
			_check(lt <= crudo * 1.05 + 500.0, "%s: el trazado movido (%.0f m) no está limpio (camino por calles %.0f m)" % [ctx, lt, crudo])
			_check(mov["trazado"] == RutaLimpia.puntos(g, movidas), "%s: el trazado movido no es la ruta limpia de sus estaciones" % ctx)
	_check(n_var == 15, "se esperaban 15 variantes del Comité y hay %d" % n_var)
	_check(n_mov >= 10, "se movió una estación en solo %d variantes" % n_mov)
	if _fallos == 0:
		print("TRAZADO MODIFICADO OK (%d variantes; %d con una estación movida)" % [n_var, n_mov])
	quit(0 if _fallos == 0 else 1)
