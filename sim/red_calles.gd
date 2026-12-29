class_name RedCalles
extends RefCounted
## Calles mayores de Gran Santiago como red (data/geo/calles_santiago.json): por dónde va una línea entre dos estaciones. La búsqueda se corta
## en cuanto pasa del desvío permitido, así que entre estaciones cercanas mira solo unas cuadras. Sin azar; empates por orden de llegada.

const LADO := 100  # cuadros por lado del plano para buscar los cruces cercanos (~250 m)
const FINO := 10000.0

var pos := PackedVector2Array()
var _ady: Array[PackedInt32Array] = []  # por cruce: vecino, clase de calle, vecino, clase…
var _cuadros: Dictionary = {}
var _esc := Vector2.ONE
var _cerro: Dictionary = {}  # celdas finas en ladera y sin calle cerca
var _cerro_tam := Vector2i.ONE
var _alto := PackedFloat64Array()  # metros sobre el mar, en una malla gruesa
var _alto_tam := Vector2i.ZERO


func _init(d: Dictionary, esc: Vector2) -> void:
	_esc = esc / 1000  # la red trabaja en km
	var p := String(d["pos"]).split_floats(" ")
	for i in range(0, p.size(), 2):
		var q := Vector2(p[i], p[i + 1]) / FINO
		var c := Vector2i((q * LADO).floor())
		if not _cuadros.has(c):
			_cuadros[c] = PackedInt32Array()
		_cuadros[c].append(pos.size())
		pos.append(q)
		_ady.append(PackedInt32Array())
	var t := String(d["tramos"]).split_floats(" ")
	for i in range(0, t.size(), 3):
		_ady[int(t[i])].append_array([int(t[i + 1]), int(t[i + 2])])
		_ady[int(t[i + 1])].append_array([int(t[i]), int(t[i + 2])])
	if d.has("cerros"):
		_cerro_tam = Vector2i(int(d["cerros"]["columnas"]), int(d["cerros"]["filas"]))
		var s := String(d["cerros"]["series"]).split_floats(" ")
		for i in range(0, s.size(), 2):  # primera celda y cuántas seguidas
			for k in range(int(s[i + 1])):
				_cerro[int(s[i]) + k] = true
	if d.has("alturas"):
		_alto_tam = Vector2i(int(d["alturas"]["columnas"]), int(d["alturas"]["filas"]))
		_alto = String(d["alturas"]["m"]).split_floats(" ")


func altura(q: Vector2) -> float:
	## Metros sobre el mar en un punto del plano, entre los cuatro valores de la malla que lo rodean.
	if _alto.is_empty():
		return 0.0
	var g := (q * Vector2(_alto_tam) - Vector2(0.5, 0.5)).clamp(Vector2.ZERO, Vector2(_alto_tam - Vector2i.ONE))
	var c := Vector2i(g).clamp(Vector2i.ZERO, _alto_tam - Vector2i(2, 2))
	var f := g - Vector2(c)
	var k := c.y * _alto_tam.x + c.x
	return lerpf(lerpf(_alto[k], _alto[k + 1], f.x), lerpf(_alto[k + _alto_tam.x], _alto[k + _alto_tam.x + 1], f.x), f.y)


func metros_en_cuesta(muestras: PackedVector2Array, paso_m: float, trecho: int, tope: float) -> float:
	## Metros de un recorrido, visto en puntos cada `paso_m`, donde un trecho de `trecho` pasos sube o baja más que `tope` (0,03 = 3 %).
	var h := PackedFloat32Array()
	for q in muestras:
		h.append(altura(q))
	var m := 0.0
	for i in range(h.size() - trecho):
		m += paso_m if absf(h[i + trecho] - h[i]) > tope * paso_m * trecho else 0.0
	return m


func en_cerro(q: Vector2) -> bool:
	## ¿Es ladera de un cerro (San Cristóbal, Renca, la precordillera) sin una calle cerca, ni siquiera chica?
	var c := Vector2i(q * Vector2(_cerro_tam)).clamp(Vector2i.ZERO, _cerro_tam - Vector2i.ONE)
	return _cerro.has(c.y * _cerro_tam.x + c.x)


func metros_en_cerro(muestras: PackedVector2Array, paso_m: float) -> float:
	## Metros de un recorrido, visto en puntos cada `paso_m`, que van por ahí.
	var m := 0.0
	for q in muestras:
		m += paso_m if en_cerro(q) else 0.0
	return m


func km(a: Vector2, b: Vector2) -> float:
	## Distancia en km entre dos puntos del plano.
	return ((a - b) * _esc).length()


func cercanos(p: Vector2, radio_km: float, cuantos: int) -> Array:
	## Los cruces más cercanos al punto, hasta ese radio: [[km, cruce], …].
	var res: Array = []
	var c := Vector2i((p * LADO).floor())
	var n := ceili(radio_km / minf(_esc.x, _esc.y) * LADO)
	for y in range(-n, n + 1):
		for x in range(-n, n + 1):
			for i in _cuadros.get(c + Vector2i(x, y), PackedInt32Array()):
				var d := km(pos[i], p)
				if d <= radio_km:
					res.append([d, i])
	res.sort()
	return res.slice(0, cuantos)


func _enganche(p: Vector2, ac: Dictionary) -> Dictionary:
	## Cómo se llega a la red desde un punto: {cruce: [peso en km, km, clase]}. Por la misma calle si el punto está sobre una; a los demás
	## cruces cercanos, cortando por las manzanas (clase -1, con recargo).
	var res := {}
	for x in cercanos(p, float(ac["km"]), int(ac["cruces"])):
		var u: int = x[1]
		var ve := _ady[u]
		for k in range(0, ve.size(), 2):
			var v := ve[k]
			if km(Geometry2D.get_closest_point_to_segment(p * _esc, pos[u] * _esc, pos[v] * _esc) / _esc, p) <= float(ac["sobre_km"]):
				for n in [u, v]:
					var d := km(pos[n], p)
					if not res.has(n) or float(res[n][0]) > d:
						res[n] = [d, d, ve[k + 1], v if n == u else u]
		if not res.has(u):
			res[u] = [float(x[0]) * float(ac["recargo"]), x[0], -1, -1]
	return res


func ruta(a: Vector2, b: Vector2, ac: Dictionary, por_clase: Array, tope: float) -> Dictionary:
	## Camino por las calles entre dos puntos: {pts: puntos intermedios, km: [km por clase de calle; el último, por manzanas]}; {} si su peso
	## pasa de `tope` km. `ac`: {km, cruces, recargo, sobre_km} para llegar a la red. `por_clase`: cuánto pesa un km de cada clase.
	var ini := _enganche(a, ac)
	var fin := _enganche(b, ac)
	var kms := PackedFloat32Array()
	kms.resize(por_clase.size() + 1)
	for u in ini:  # las dos estaciones en la misma cuadra
		if int(ini[u][3]) >= 0 and fin.has(u) and int(fin[u][3]) == int(ini[u][3]):
			kms[int(ini[u][2])] = km(a, b)
			return {"pts": PackedVector2Array(), "km": kms}
	var dist := {}
	var prev := {}  # cruce -> [cruce anterior, clase]
	var hecho := {}
	var cola: Array = []
	var seq := 0
	for u in ini:
		dist[u] = float(ini[u][0])
		seq += 1
		_push(cola, [dist[u] + km(pos[u], b), seq, u])
	var mejor := tope
	var ultimo := -1
	while not cola.is_empty():
		var it := _pop(cola)
		var u: int = it[2]
		if float(it[0]) >= mejor:
			break
		if hecho.has(u):
			continue
		hecho[u] = true
		var du: float = dist[u]
		if fin.has(u) and du + float(fin[u][0]) < mejor:
			mejor = du + float(fin[u][0])
			ultimo = u
		var ve := _ady[u]
		for k in range(0, ve.size(), 2):
			var v := ve[k]
			var alt := du + km(pos[u], pos[v]) * float(por_clase[ve[k + 1]])
			if alt < float(dist.get(v, INF)) and alt + km(pos[v], b) < mejor:
				dist[v] = alt
				prev[v] = [u, ve[k + 1]]
				seq += 1
				_push(cola, [alt + km(pos[v], b), seq, v])
	if ultimo < 0:
		return {}
	var pts := PackedVector2Array()
	kms[int(fin[ultimo][2])] += float(fin[ultimo][1])  # clase -1: el último lugar
	var cur := ultimo
	while prev.has(cur):
		pts.append(pos[cur])
		kms[int(prev[cur][1])] += km(pos[cur], pos[prev[cur][0]])
		cur = prev[cur][0]
	pts.append(pos[cur])
	kms[int(ini[cur][2])] += float(ini[cur][1])
	pts.reverse()
	return {"pts": pts, "km": kms}


static func _push(h: Array, item: Array) -> void:
	h.append(item)
	var i := h.size() - 1
	while i > 0:
		var p := (i - 1) / 2
		if not (h[i][0] < h[p][0] or (h[i][0] == h[p][0] and h[i][1] < h[p][1])):
			return
		var t: Array = h[i]
		h[i] = h[p]
		h[p] = t
		i = p


static func _pop(h: Array) -> Array:
	var top: Array = h[0]
	var ultimo: Array = h.pop_back()
	if h.is_empty():
		return top
	h[0] = ultimo
	var i := 0
	while true:
		var m := i
		for c in [2 * i + 1, 2 * i + 2]:
			if c < h.size() and (h[c][0] < h[m][0] or (h[c][0] == h[m][0] and h[c][1] < h[m][1])):
				m = c
		if m == i:
			return top
		var t: Array = h[i]
		h[i] = h[m]
		h[m] = t
		i = m
	return top
