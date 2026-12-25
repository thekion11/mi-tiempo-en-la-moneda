class_name TrazadoTecnologias
extends RefCounted
## Dónde va cada nodo del árbol de tecnologías y por dónde pasa cada conexión (solo geometría; lo dibuja ArbolTecnologias).
## Todo sale del catálogo: la profundidad de una tecnología es 1 + la mayor de sus requisitos (de cualquier rama). Cada rama es un bloque con
## una fila por profundidad; en pantallas anchas los bloques van de a 2 o 3 por franja, con las filas a la misma altura. Las conexiones son
## rectas con esquinas: salen por debajo del requisito y entran por arriba de la tecnología. Las que saltan filas ocupadas o cruzan de rama
## bajan por el carril de la izquierda del bloque de destino, así ninguna pasa por encima de un nodo.

const COLUMNAS := 3  # nodos por fila como máximo; un nivel con más se parte en varias filas
const BLOQUES := 3  # ramas por franja como máximo
const SEPARA := 12.0  # entre bloques
const PASO := 5.0  # entre líneas paralelas
const ANCHO_NODO := 150.0
const CARRIL := 4.0  # entre líneas del carril de la izquierda
const AIRE := 3.0  # entre nodos vecinos

var ramas: Array[String] = []
var tecs: Dictionary = {}  # id -> {rama, req: Array[String]}
var orden: Array[String] = []  # ids en el orden del catálogo
var prof: Dictionary = {}  # id -> profundidad
var rects: Dictionary = {}  # id -> Rect2
var cajas: Dictionary = {}  # rama -> Rect2 (el bloque entero)
var aristas: Array[Dictionary] = []  # {de, a, cruza, puntos}
var alto := 0.0
var bloques := 1
var columnas := COLUMNAS
var _filas: Dictionary = {}  # rama -> Array de filas (Array de ids)
var _fila: Dictionary = {}  # id -> fila
var _col: Dictionary = {}  # id -> columna
var _cols_rama: Dictionary = {}
var _carriles: Dictionary = {}  # "bloque|origen" -> carril
var _n_carriles := 0
var _pistas: Dictionary = {}  # "franja|canal" -> {origen: pista}
var _vecinos: Dictionary = {}  # id -> ids de su misma rama con los que se conecta, en el orden del catálogo
var _cruces: Array[Dictionary] = [{}, {}]  # lo que responde `vecinas`: hacia afuera y hacia adentro
var _firma := 0  # del catálogo: distingue los repartos guardados de otro
static var _base: TrazadoTecnologias  # el último catálogo ya leído: lo que no depende del ancho se comparte (solo se lee)
static var _repartos: Dictionary = {}  # "firma|bloques|columnas" -> reparto ya hecho: depende solo del catálogo y se pide varias veces por apertura
static var _hecho: Dictionary = {}  # la última ubicación completa
static var _puestos: Dictionary = {}  # n * 10 + columnas -> formas de ubicar n nodos en una fila


static func de_catalogo(cfg: Dictionary) -> TrazadoTecnologias:
	var t := TrazadoTecnologias.new()
	t._firma = cfg.hash()
	if _base != null and _base._firma == t._firma:
		for p in ["ramas", "orden", "tecs", "prof", "_vecinos", "_cruces"]:
			t.set(p, _base.get(p))
		return t
	for r in cfg.get("ramas", {}):
		t.ramas.append(String(r))
	for d: Dictionary in cfg.get("catalogo", []):
		var id := String(d["id"])
		t.orden.append(id)
		t.tecs[id] = {"rama": String(d["rama"]), "req": [] as Array[String]}
		if not t.ramas.has(String(d["rama"])):  # rama nueva sin nombre en los datos: igual se ve
			t.ramas.append(String(d["rama"]))
	for d: Dictionary in cfg.get("catalogo", []):
		for r in d.get("requisitos", []):
			if t.tecs.has(String(r)):
				(t.tecs[String(d["id"])]["req"] as Array[String]).append(String(r))
	t.ramas = t.ramas.filter(func(r: String) -> bool: return t.orden.any(func(id: String) -> bool: return t.tecs[id]["rama"] == r))
	for id in t.orden:
		t._profundidad(id, [])
		t._vecinos[id] = t.orden.filter(func(o: String) -> bool:
			return t.tecs[o]["rama"] == t.tecs[id]["rama"] and ((t.tecs[o]["req"] as Array).has(id) or (t.tecs[id]["req"] as Array).has(o)))
		t._cruces[0][id] = t._ramas_vecinas(id, false)
		t._cruces[1][id] = t._ramas_vecinas(id, true)
	_base = t
	return t


func _profundidad(id: String, pila: Array) -> int:
	if prof.has(id):
		return prof[id]
	if pila.has(id):  # datos con un ciclo: se corta aquí en vez de colgarse
		return 0
	var p := 0
	for r in tecs[id]["req"]:
		p = maxi(p, 1 + _profundidad(r, pila + [id]))
	prof[id] = p
	return p


func vecinas(id: String, llegan: bool) -> Array[String]:
	## Otras ramas de las que `id` necesita algo (llegan) o a las que ayuda: una marca por cada una en el borde del nodo, en este orden.
	return _cruces[int(llegan)][id]


func _ramas_vecinas(id: String, llegan: bool) -> Array[String]:
	var r: Array[String] = []
	for o in orden:
		var une: bool = (tecs[id]["req"] as Array).has(o) if llegan else (tecs[o]["req"] as Array).has(id)
		if une and tecs[o]["rama"] != tecs[id]["rama"] and not r.has(tecs[o]["rama"]):
			r.append(tecs[o]["rama"])
	return r


static func marca_x(ancho: float, i: int, llegan: bool) -> float:
	## Centro de la marca `i`: las de llegada desde la izquierda del borde de arriba; las de salida desde la derecha del de abajo.
	return 13.0 + 18.0 * float(i) if llegan else ancho - 13.0 - 18.0 * float(i)


func cabe(ancho: float, min_nodo: float, cols: int) -> bool:
	## Reparte en `cols` columnas por rama y dice si cada nodo queda con al menos `min_nodo` de ancho (su palabra más larga).
	bloques = clampi(floori((ancho + SEPARA) / maxf(350.0, min_nodo * float(cols) + 60.0)), 1, mini(BLOQUES, maxi(1, ramas.size())))
	columnas = cols
	_reparto()
	return (_ancho_bloque(ancho) - margen() - AIRE) / float(cols) >= min_nodo + AIRE


func calcular(ancho: float, cabecera: float, medir: Callable) -> void:
	## Ubica todo con el reparto elegido por el último `cabe`. `medir`: (id, ancho) -> alto que pide el nodo.
	var altos: Dictionary = {}  # id -> alto que pide
	var w: Dictionary = {}
	for rama in ramas:
		w[rama] = _ancho_nodo(_ancho_bloque(ancho), rama)
	for id in orden:
		altos[id] = float(medir.call(id, w[tecs[id]["rama"]]))
	var k := [_firma, bloques, columnas, ancho, cabecera, altos].hash()
	if _hecho.get("k") != k:
		_ubicar(_ancho_bloque(ancho), cabecera, altos)
		_hecho = {"k": k, "rects": rects, "cajas": cajas, "aristas": aristas, "alto": alto}
		return
	rects = _hecho["rects"]  # al reabrir la hoja con lo mismo, lo ya ubicado (solo se lee)
	cajas = _hecho["cajas"]
	aristas = _hecho["aristas"]
	alto = _hecho["alto"]


func _ancho_bloque(ancho: float) -> float:
	return (ancho - SEPARA * float(bloques - 1)) / float(bloques)


func margen() -> float:
	## Ancho del carril de la izquierda de cada bloque.
	return 7.0 + CARRIL * float(_n_carriles)


# ------------------------------------------------------------------ filas y columnas
func _reparto() -> void:
	## Filas, columnas y rutas para `bloques` y `columnas`: se calculan la primera vez y después se copian.
	var k := "%d|%d|%d" % [_firma, bloques, columnas]
	if not _repartos.has(k):
		_repartir()
		_rutas()
		if _repartos.size() > 24:  # catálogos de prueba o escenarios distintos: que no crezca sin fin
			_repartos.clear()
		_repartos[k] = [_filas, _fila, _col, _cols_rama, _carriles, _n_carriles, _pistas, aristas].duplicate(true)
		return
	var r: Array = _repartos[k]
	_filas = r[0]  # solo se leen: `_repartir` y `_rutas` arman otros
	_fila = r[1]
	_col = r[2]
	_cols_rama = r[3]
	_carriles = r[4]
	_n_carriles = r[5]
	_pistas = r[6]
	aristas = (r[7] as Array[Dictionary]).duplicate(true)  # a cada una se le anotan sus puntos


func _repartir() -> void:
	_filas = {}
	_fila = {}
	_col = {}
	_cols_rama = {}
	for rama in ramas:
		var niveles: Dictionary = {}
		for id in orden:
			if tecs[id]["rama"] == rama:
				niveles.get_or_add(prof[id], []).append(id)
		var claves := niveles.keys()
		claves.sort()
		var filas: Array = []
		var mayor := 1
		for k in claves:
			var ids: Array = niveles[k]
			for i in range(0, ids.size(), columnas):
				filas.append(ids.slice(i, i + columnas))
				mayor = maxi(mayor, (filas.back() as Array).size())
		_filas[rama] = filas
		_cols_rama[rama] = mayor
		for f in range(filas.size()):
			for c in range((filas[f] as Array).size()):
				_fila[filas[f][c]] = f
				_col[filas[f][c]] = c
		for _pase in range(4):  # acerca cada nodo a sus requisitos y a lo que abre: menos cruces
			for f in range(filas.size()):
				_mejor_fila(filas[f], mayor)


func _mejor_fila(ids: Array, cols: int) -> void:
	var mejor: Array = []
	var costo := INF
	var kp := ids.size() * 10 + cols
	if not _puestos.has(kp):
		_puestos[kp] = _colocaciones(ids.size(), cols, [])
	for p in _puestos[kp]:
		var c := 0.0
		for i in range(ids.size()):
			c += absf(float(p[i]) - float(cols - 1) * 0.5) * 0.05  # a igualdad, al centro
			for o in _vecinos[ids[i]]:
				c += absf(float(p[i] - int(_col[o]))) / float(absi(int(_fila[o]) - int(_fila[ids[i]])))
		if c < costo - 0.001:
			costo = c
			mejor = p
	for i in range(ids.size()):
		_col[ids[i]] = mejor[i]


static func _colocaciones(n: int, cols: int, usadas: Array) -> Array:
	if n == 0:
		return [usadas]
	var res: Array = []
	for c in range(cols):
		if not usadas.has(c):
			res.append_array(_colocaciones(n - 1, cols, usadas + [c]))
	return res


# ------------------------------------------------------------------ por dónde va cada conexión
func _franja(id: String) -> int:
	return floori(float(ramas.find(tecs[id]["rama"])) / float(bloques))


func _bloque(id: String) -> int:
	return ramas.find(tecs[id]["rama"]) % bloques


func _rutas() -> void:
	aristas = []
	_carriles = {}
	_pistas = {}
	_n_carriles = 0
	var tramos: Dictionary = {}  # "bloque|origen|cruza" -> {desde, hasta, nodos}: lo que baja por el carril de la izquierda
	for cruza in [false, true]:  # primero las de la misma rama: quedan más cerca de sus nodos
		for id in orden:
			for r in tecs[id]["req"]:
				if (tecs[r]["rama"] != tecs[id]["rama"]) == cruza:
					_ruta(r, id, cruza, tramos)
	var fijos := 0  # carriles de las líneas que siempre se dibujan
	for cruza in [false, true]:
		var claves := tramos.keys().filter(func(k: String) -> bool: return k.ends_with("|x") == cruza)
		claves.sort_custom(func(a: String, b: String) -> bool: return tramos[a]["desde"] < tramos[b]["desde"] or (tramos[a]["desde"] == tramos[b]["desde"] and a < b))
		for k in claves:
			var carril := fijos
			while claves.any(func(o: String) -> bool: return _carriles.get(o, -1) == carril and _chocan(k, o, tramos, cruza)):
				carril += 1
			_carriles[k] = carril
			_n_carriles = maxi(_n_carriles, carril + 1)
		fijos = _n_carriles


func _ruta(r: String, id: String, cruza: bool, tramos: Dictionary) -> void:
	var e := {"de": r, "a": id, "cruza": cruza, "via": _via(r, id)}
	aristas.append(e)
	if int(e["via"]) != -2 or _col[r] != _col[id]:
		_pista(_franja(r), int(_fila[r]) + 1, r)
		_pista(_franja(id), int(_fila[id]), r)
	if int(e["via"]) >= 0:  # baja al costado del centro de la columna, que es de las líneas directas
		var d: Dictionary = _pistas.get_or_add("col|%s|%d" % [tecs[id]["rama"], int(e["via"])], {})
		e["lado"] = d.get_or_add(r, d.size())
	if int(e["via"]) == -1:
		var y1 := _franja(r) * 1000 + int(_fila[r]) + 1
		var y2 := _franja(id) * 1000 + int(_fila[id])
		var t: Dictionary = tramos.get_or_add(_clave(r, id), {"desde": y1, "hasta": y1, "nodos": [r]})
		t["desde"] = mini(t["desde"], y2)
		t["hasta"] = maxi(t["hasta"], y2)
		t["nodos"].append(id)


func _clave(r: String, id: String) -> String:
	return "%d|%s|%s" % [_bloque(id), r, "x" if tecs[r]["rama"] != tecs[id]["rama"] else "-"]


static func _chocan(k: String, o: String, tramos: Dictionary, cruza: bool) -> bool:
	## ¿Se verían a la vez en el mismo tramo del mismo bloque? Las que cruzan de rama solo se dibujan enteras con su nodo marcado, así que
	## comparten carril salvo que tengan un nodo en común.
	var a: Dictionary = tramos[k]
	var b: Dictionary = tramos[o]
	return k.get_slice("|", 0) == o.get_slice("|", 0) and a["desde"] <= b["hasta"] and b["desde"] <= a["hasta"] \
			and (not cruza or a["nodos"].any(func(n: String) -> bool: return b["nodos"].has(n)))


func _via(r: String, id: String) -> int:
	## -2: directa a la fila siguiente; 0 o más: baja por esa columna (libre entre las dos filas); -1: por el carril de la izquierda.
	if tecs[r]["rama"] != tecs[id]["rama"]:
		return -1
	var f1 := int(_fila[r])
	var f2 := int(_fila[id])
	if f2 == f1 + 1:
		return -2
	for c in [_col[r], _col[id]]:
		var libre := f2 > f1
		for f in range(f1 + 1, f2):
			for o in _filas[tecs[id]["rama"]][f]:
				libre = libre and _col[o] != c
		if libre:
			return c
	return -1


func _pista(franja: int, canal: int, origen: String) -> void:
	var d: Dictionary = _pistas.get_or_add("%d|%d" % [franja, canal], {})
	if not d.has(origen):
		d[origen] = d.size()


# ------------------------------------------------------------------ medidas finales
func _ubicar(ancho_b: float, cabecera: float, altos: Dictionary) -> void:
	rects = {}
	cajas = {}
	var y_canal: Dictionary = {}  # "franja|canal" -> y donde empieza
	var y := 0.0
	for franja in range(ceili(float(ramas.size()) / float(bloques))):
		var suyas := ramas.slice(franja * bloques, (franja + 1) * bloques)
		var techo := y
		var n := 0
		for rama in suyas:
			n = maxi(n, (_filas[rama] as Array).size())
		y += cabecera
		for f in range(n + 1):
			y_canal["%d|%d" % [franja, f]] = y
			var pistas := (_pistas.get("%d|%d" % [franja, f], {}) as Dictionary).size()
			y += 14.0 + PASO * float(maxi(pistas, 1)) if f < n or pistas > 0 else 8.0
			var alto_f := 0.0
			for rama in suyas:
				if f < (_filas[rama] as Array).size():
					for id in _filas[rama][f]:
						alto_f = maxf(alto_f, float(altos[id]))
			for i in range(suyas.size()):
				var rama: String = suyas[i]
				if f == (_filas[rama] as Array).size():  # aquí termina este bloque
					cajas[rama] = Rect2(float(i) * (ancho_b + SEPARA), techo, ancho_b, y - techo)
				elif f < (_filas[rama] as Array).size():
					var celda := (ancho_b - margen() - AIRE) / float(_cols_rama[rama])
					var w := _ancho_nodo(ancho_b, rama)
					for id in _filas[rama][f]:
						var cx := float(i) * (ancho_b + SEPARA) + margen() + celda * (float(_col[id]) + 0.5)
						rects[id] = Rect2(cx - w * 0.5, y, w, alto_f)
			y += alto_f
		y += SEPARA
	alto = maxf(0.0, y - SEPARA)
	_trazar(y_canal, ancho_b)


func _ancho_nodo(ancho_b: float, rama: String) -> float:
	return minf(ANCHO_NODO, (ancho_b - margen() - AIRE) / float(_cols_rama[rama]) - AIRE)


func _trazar(y_canal: Dictionary, ancho_b: float) -> void:
	var y_pista := func(franja: int, canal: int, origen: String) -> float:
		var k := "%d|%d" % [franja, canal]
		return float(y_canal[k]) + 8.0 + PASO * float((_pistas.get(k, {}) as Dictionary).get(origen, 0))
	for id in orden:
		var suyas := aristas.filter(func(e: Dictionary) -> bool: return e["a"] == id)
		var b: Rect2 = rects[id]
		var cx := b.get_center().x
		var x0 := float(_bloque(id)) * (ancho_b + SEPARA)
		for e in suyas:  # x por donde se acerca: decide por qué lado entra, para que dos líneas no lleguen al mismo punto
			var a: Rect2 = rects[e["de"]]
			var via := int(e["via"])
			e["x"] = a.get_center().x if via == -2 else (x0 + 6.0 + CARRIL * float(_carriles[_clave(e["de"], id)]) if via == -1 \
					else x0 + margen() + (ancho_b - margen() - AIRE) / float(_cols_rama[tecs[id]["rama"]]) * (float(via) + 0.5) - 13.5 - 9.0 * float(e.get("lado", 0)))
		suyas.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return absf(p["x"] - cx) < absf(q["x"] - cx))
		var izq := 0
		var der := 0
		for e in suyas:
			var ex := cx
			if e["cruza"]:
				pass  # llega a su marca, no al centro
			elif e["x"] < cx - 1.0:
				izq += 1
				ex = cx - minf(9.0 * float(izq), b.size.x * 0.5 - 14.0)
			elif e["x"] > cx + 1.0:
				der += 1
				ex = cx + minf(9.0 * float(der), b.size.x * 0.5 - 14.0)
			var a: Rect2 = rects[e["de"]]
			var ax := a.get_center().x
			if e["cruza"]:  # de marca a marca
				ax = a.position.x + marca_x(a.size.x, vecinas(e["de"], false).find(tecs[id]["rama"]), false)
				ex = b.position.x + marca_x(b.size.x, vecinas(id, true).find(tecs[e["de"]]["rama"]), true)
			var y1: float = y_pista.call(_franja(e["de"]), int(_fila[e["de"]]) + 1, e["de"])
			var y2: float = y_pista.call(_franja(id), int(_fila[id]), e["de"])
			var pts: Array[Vector2] = [Vector2(ax, a.end.y), Vector2(ax, y1), Vector2(e["x"], y1), Vector2(e["x"], y2), Vector2(ex, y2), Vector2(ex, b.position.y)]
			e["puntos"] = _limpiar(pts)


static func _limpiar(pts: Array[Vector2]) -> PackedVector2Array:
	## Quita puntos repetidos y los que quedan en medio de una recta.
	var r: Array[Vector2] = []
	for p in pts:
		if not r.is_empty() and r.back().distance_to(p) < 0.5:
			continue
		if r.size() >= 2 and absf((r[-1] - r[-2]).normalized().dot((p - r[-1]).normalized())) > 0.999:
			r[-1] = p
		else:
			r.append(p)
	return PackedVector2Array(r)


static func redondear(pts: PackedVector2Array, radio: float = 6.0) -> PackedVector2Array:
	## La misma ruta con las esquinas curvas, lista para draw_polyline.
	if pts.size() < 3:
		return pts
	var r := PackedVector2Array([pts[0]])
	for i in range(1, pts.size() - 1):
		var antes := pts[i - 1] - pts[i]
		var luego := pts[i + 1] - pts[i]
		var q := minf(radio, minf(antes.length(), luego.length()) * 0.5)
		var p1 := pts[i] + antes.normalized() * q
		var p2 := pts[i] + luego.normalized() * q
		for k in range(5):
			var t := float(k) / 4.0
			r.append(p1.lerp(pts[i], t).lerp(pts[i].lerp(p2, t), t))
	r.append(pts[-1])
	return r


static func hasta(pts: PackedVector2Array, t: float) -> PackedVector2Array:
	## El primer tramo de la ruta, hasta la fracción `t` de su largo (la línea que se enciende).
	if t >= 1.0:
		return pts
	var largo := 0.0
	for i in range(1, pts.size()):
		largo += pts[i - 1].distance_to(pts[i])
	var queda := largo * maxf(t, 0.0)
	var r := PackedVector2Array([pts[0]])
	for i in range(1, pts.size()):
		var d := pts[i - 1].distance_to(pts[i])
		if d >= queda:
			r.append(pts[i - 1].move_toward(pts[i], queda))
			break
		r.append(pts[i])
		queda -= d
	return r
