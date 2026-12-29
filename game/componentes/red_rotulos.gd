class_name RedRotulos
extends RefCounted
## Dónde va cada nombre en el plano de «Tus líneas» (RedVista). Se eligen todos juntos: ninguno queda más cerca de otra estación que de la suya,
## no se tapan entre sí ni tapan las líneas, y el que queda apartado lleva una guía hasta su estación. Si uno solo cabe donde confundiría,
## se omite (los terminales y las combinaciones, al último). Solo presentación: los pesos son de interfaz.

const PESO_VIA := 6.0  # tapar cada punto de una línea
const PESO_AREA := 6.0  # tapar un nombre, una ficha o una estación, por superficie
const PESO_LEJOS := 2.0  # cada píxel de más hasta su estación
const PESO_CONFUNDE := 170.0  # quedar más cerca de otra estación destacada que de la suya
const PESO_CONFUNDE_FONDO := 55.0  # lo mismo con una estación de fondo
const PESO_CHICA := 8.0
const PESO_CORTADO := 200.0
const CON_GUIA := 0.3  # con guía hasta su estación se confunde menos
const PESO_GUIA := 14.0
const PESO_CRUCE := 60.0  # una guía que pasa por encima de otro nombre
const HOLGADO := 20.0  # con varios lugares así de buenos no se buscan otros más lejos ni con letra más chica
const LARGO := 14  # letras de un nombre acortado
const CORRIDAS := 3  # veces que un nombre puede correr a otros
const MOLESTA := 0.35
const BASTAN := 3
const CELDA := 24.0

var tam := Vector2.ZERO
var e: float = 1.0
var ocupados: Array[Rect2] = []  # estaciones tuyas y fichas: nadie las tapa
var _vias := {}  # celda -> puntos de las líneas dibujadas
var _marcas := {}  # celda -> [punto, peso]


func vias(pts: Array[Vector2]) -> void:
	for p in pts:
		_sumar(_vias, p, p)


func marcas(pts: Array) -> void:
	## Estaciones con las que un nombre se puede confundir: [[punto, ¿destacada?]].
	for m in pts:
		_sumar(_marcas, m[0], [m[0], PESO_CONFUNDE if bool(m[1]) else PESO_CONFUNDE_FONDO])


func _sumar(d: Dictionary, p: Vector2, x: Variant) -> void:
	var k := Vector2i((p / CELDA).floor())
	if not d.has(k):
		d[k] = []
	(d[k] as Array).append(x)


func _en(d: Dictionary, caja: Rect2) -> Array:
	var res: Array = []
	var a := Vector2i((caja.position / CELDA).floor())
	var b := Vector2i((caja.end / CELDA).floor())
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			res.append_array(d.get(Vector2i(x, y), []))
	return res


func tapa_vias(caja: Rect2) -> int:
	## Puntos de líneas que quedan debajo de esa caja.
	var n := 0
	for v: Vector2 in _en(_vias, caja):
		n += 1 if caja.has_point(v) else 0
	return n


static func choque(caja: Rect2, otras: Array[Rect2]) -> float:
	## Superficie de `caja` que tapa algo ya puesto.
	var s := 0.0
	for o in otras:
		s += caja.intersection(o).get_area()
	return s


static func _pisa(p: Vector2, o: Dictionary, otro: Dictionary) -> bool:
	## ¿La guía de `o` (desde su estación `p`) pasa por el nombre `otro`?
	if not bool(o["guia"]):
		return false
	var caja: Rect2 = o["caja"]
	var q := p.clamp(caja.position, caja.end)
	var b: Rect2 = otro["caja"]
	for t in [0.2, 0.4, 0.6, 0.8]:
		if b.has_point(p.lerp(q, float(t))):
			return true
	return false


static func distancia(p: Vector2, caja: Rect2) -> float:
	return p.distance_to(p.clamp(caja.position, caja.end))


func resolver(f: Font, pedidos: Array) -> Array:
	## `pedidos`: [{p, n (nombre), letra, omitir (cuánto cuesta no ponerlo), entero (opcional: nunca se acorta)}]. Devuelve, en el mismo orden, {} si se omite o
	## {caja, texto, letra, guia (¿apartado de su estación?)}.
	var opciones: Array = pedidos.map(func(x: Dictionary) -> Array: return _opciones(f, x))
	var res: Array = []
	res.resize(pedidos.size())
	res.fill({})
	var cola: Array = range(pedidos.size())
	cola.sort_custom(func(a: int, b: int) -> bool: return float(pedidos[a]["omitir"]) > float(pedidos[b]["omitir"]))
	var veces := {}
	while not cola.is_empty():  # cada uno al mejor lugar; si está ocupado, puede correr a otro, que busca de nuevo
		var i: int = cola.pop_front()
		veces[i] = int(veces.get(i, 0)) + 1
		var x := _elegir(i, pedidos, opciones, res, int(veces[i]) <= CORRIDAS)
		if x.is_empty():
			continue
		for j in range(res.size()):
			if j != i and _topa(x, res[j]):
				res[j] = {}
				cola.push_back(j)
		res[i] = x
	for vuelta in range(2):  # con todos puestos, cada uno revisa si quedó algo mejor libre
		for i in range(pedidos.size()):
			res[i] = {}
			res[i] = _elegir(i, pedidos, opciones, res, false)
	return res


static func _topa(o: Dictionary, otro: Dictionary) -> bool:
	return not otro.is_empty() and (o["caja"] as Rect2).intersects(otro["caja"])


static func _elegir(i: int, pedidos: Array, opciones: Array, res: Array, corre: bool) -> Dictionary:
	## El mejor lugar para el nombre `i` con los demás donde están ({}: mejor sin él). `corre`: puede pedir el lugar de otro.
	var mejor := {}
	var costo := float(pedidos[i]["omitir"])
	for o: Dictionary in opciones[i]:
		var c := float(o["costo"])
		if c >= costo:
			break  # van del más barato al más caro
		for j in range(res.size()):
			if j == i or (res[j] as Dictionary).is_empty():
				continue
			if _topa(o, res[j]):
				c += float(pedidos[j]["omitir"]) * MOLESTA if corre else INF
			c += PESO_CRUCE * float(int(_pisa(pedidos[i]["p"], o, res[j])) + int(_pisa(pedidos[j]["p"], res[j], o)))
			if c >= costo:
				break
		if c < costo:
			costo = c
			mejor = o
	return mejor


func _opciones(f: Font, x: Dictionary) -> Array:
	var nombre := String(x["n"])
	var letra := int(x["letra"])
	var formas: Array = [[nombre, letra, 0.0], [nombre, letra - 1, PESO_CHICA]]
	if nombre.length() > LARGO + 1 and not bool(x.get("entero", false)):
		formas.append([nombre.left(LARGO).strip_edges() + "…", letra - 1, PESO_CORTADO])
	var a := 7.5 * e
	var res: Array = []
	for fo in formas:
		var w := f.get_string_size(String(fo[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(fo[1])).x + 2.0
		var h := float(fo[1]) * 1.3
		_medir(fo, x, _cerca(a, w, h), Vector2(w, h), a, res)
		if float(x["omitir"]) > 100.0 and _buenos(res) < BASTAN:  # las tuyas también pueden quedar apartadas, con guía
			_medir(fo, x, _apartados(a, w, h, bool(x.get("entero", false)) or float(x["omitir"]) >= float(RedVista.IMPORTA["terminal"])), Vector2(w, h), a, res)
		if _buenos(res) >= BASTAN:
			break
	res.sort_custom(func(u: Dictionary, v: Dictionary) -> bool: return float(u["costo"]) < float(v["costo"]))
	return res


static func _buenos(res: Array) -> int:
	return res.reduce(func(n: int, o: Dictionary) -> int: return n + (1 if float(o["costo"]) <= HOLGADO else 0), 0)


func _cruza(p: Vector2, q: Vector2) -> float:
	## Lo que cuesta que una guía pase por encima de otra estación o de la ficha de una línea.
	var s := 0.0
	for o in ocupados:
		for t in [0.25, 0.5, 0.75]:
			if not o.has_point(p) and o.has_point(p.lerp(q, float(t))):
				s += PESO_CRUCE
	for m in _en(_marcas, Rect2(p, Vector2.ZERO).expand(q).grow(4.0 * e)):
		if (m[0] as Vector2).distance_to(p) > 4.0 * e and Geometry2D.get_closest_point_to_segment(m[0], p, q).distance_to(m[0]) < 4.0 * e:
			s += float(m[1]) * 0.5
	return s


static func _cerca(a: float, w: float, h: float) -> Array[Vector2]:
	## Lugares pegados a la estación, del preferido al menos.
	return [Vector2(a, -h * 0.5), Vector2(-a - w, -h * 0.5), Vector2(a * 0.7, -h - a * 0.4), Vector2(a * 0.7, a * 0.4), Vector2(-a * 0.7 - w, -h - a * 0.4), Vector2(-a * 0.7 - w, a * 0.4),
			Vector2(-w * 0.5, -h - a), Vector2(-w * 0.5, a), Vector2(-w * 0.2, -h - a), Vector2(-w * 0.8, -h - a), Vector2(-w * 0.2, a), Vector2(-w * 0.8, a)]


static func _apartados(a: float, w: float, h: float, mas: bool = false) -> Array[Vector2]:
	var res: Array[Vector2] = []
	for radio in [2.4, 3.8, 5.4, 7.6, 10.5] + ([13.5, 17.0, 21.0] if mas else []):
		for q in range(12):
			var u := Vector2.from_angle(float(q) * TAU / 12.0)
			res.append(u * a * float(radio) + Vector2(-w if u.x < -0.3 else (0.0 if u.x > 0.3 else -w * 0.5), -h if u.y < -0.3 else (0.0 if u.y > 0.3 else -h * 0.5)))
	return res


func _medir(fo: Array, x: Dictionary, puestos: Array[Vector2], medida: Vector2, a: float, res: Array) -> void:
	## Suma a `res` los lugares que valen la pena para ese nombre.
	var p: Vector2 = x["p"]
	for d in puestos:
		var caja := Rect2(p + d, medida)
		if not Rect2(Vector2.ZERO, tam).encloses(caja):
			continue
		var lejos := distancia(p, caja)
		var costo := float(fo[2]) + maxf(0.0, lejos - a) * PESO_LEJOS + choque(caja, ocupados) * PESO_AREA + float(tapa_vias(caja)) * PESO_VIA
		var guia := lejos > a * 1.5
		if guia:
			costo += PESO_GUIA + _cruza(p, p.clamp(caja.position, caja.end))
		if costo >= float(x["omitir"]):
			continue
		for m in _en(_marcas, caja.grow(maxf(lejos, a) + 1.0)):
			if (m[0] as Vector2).distance_to(p) > 4.0 * e and distancia(m[0], caja) < lejos + 1.5:
				costo += float(m[1]) * (CON_GUIA if guia else 1.0)
		if costo < float(x["omitir"]):
			res.append({"caja": caja, "texto": String(fo[0]), "letra": int(fo[1]), "costo": costo, "guia": guia})
