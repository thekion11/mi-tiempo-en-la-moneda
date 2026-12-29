class_name RedVista
extends Control
## Plano esquemático de la red para mostrar y compartir (idea 3 de «Prepara las cinco», 26-dic-2026): la geometría es la de
## UrbanoEsquema; aquí tus líneas van más gruesas, con el nombre de todas sus estaciones, y las demás quedan de fondo a todo color.
## `lineas` y `fecha` dicen cómo estaba la red ese día (RedCrecimiento), así que también dibuja el pasado.

const PAPEL := Color("#FAF7ED")
const ORILLA := Vector2(22, 24)  # aire a los lados para los nombres de los terminales
const ESTIRE := 1.35
const LARGO_JUNTAS := 8  # puntos seguidos (cerca de 40 px) que corre junto a otra línea antes de apartarse: en un cruce no se aparta
const CARRILES := [1.0, -1.0, 2.0, -2.0, 3.0, -3.0]
const IMPORTA := {"terminal": 800.0, "combina": 240.0, "propia": 280.0, "fondo": 24.0}  # cuánto cuesta dejar sin nombre a cada estación
const SIEMPRE := 6000.0  # con_todos: mejor muy apartado que sin nombre
const RIO := Color("#CFE3EE")

var lineas: Array = []
var cargas: Dictionary = {}  # {id de línea: [color de cada estación abierta]}: el centro de la estación dice qué tan llena está
var fecha: String = "2026-03-11"
var margen := Vector2(10, 10)
var tam_letra: int = 11
var marco: Array = []  # líneas que siempre deben caber: con las de hoy, la película no cambia de tamaño
var con_todos: bool = false  # la imagen para compartir: cada estación tuya lleva su nombre completo, aunque quede apartado con una guía
var solo_tuyas: bool = false  # en otra época: la red real de 2026 no existía y no se dibuja
var _rot: RedRotulos


func poner(p_lineas: Array, p_fecha: String) -> void:
	lineas = p_lineas
	fecha = p_fecha
	queue_redraw()


func geometria() -> Dictionary:
	## Plano ya proyectado a este tamaño. UrbanoEsquema decide qué línea futura está abierta por la fecha común de los mapas: se pone la
	## de este plano mientras se calcula y se devuelve la anterior.
	var antes := UrbanoBase.fecha_iso
	UrbanoBase.fecha_iso = fecha
	var todo := _visibles(UrbanoEsquema.preparar(size, margen, marco)["lineas"]) if not marco.is_empty() else []
	var c := UrbanoEsquema.preparar(size, margen, lineas)
	UrbanoBase.fecha_iso = antes
	var ls := _visibles(c["lineas"])
	return _encajar(ls, c["rio"], ls + todo)


func _visibles(ls: Array) -> Array:
	return ls if not solo_tuyas else ls.filter(func(l: Dictionary) -> bool: return String(l["id"]).begins_with("P"))


func _encajar(ls: Array, rio: PackedVector2Array, caben: Array) -> Dictionary:
	## Agranda el plano hasta llenar este recuadro. El alto puede estirarse hasta ESTIRE veces el ancho (es un esquema): en el teléfono
	## el plano es más alto que Santiago y así no queda vacío.
	var mn := Vector2.INF
	var mx := -Vector2.INF
	for l in caben:
		for p in l["estaciones"]:
			mn = mn.min(p)
			mx = mx.max(p)
	var res := {"lineas": [], "rio": PackedVector2Array(), "combinaciones": {}}
	if mn == Vector2.INF:
		return res
	var hueco := size - ORILLA * 2.0
	var largo := (mx - mn).max(Vector2.ONE)
	var esc := minf(hueco.x / largo.x, hueco.y / largo.y)
	var k := Vector2(esc, clampf(hueco.y / largo.y, esc, esc * ESTIRE))
	var t := Transform2D(0.0, k, 0.0, size * 0.5 - (mn + mx) * 0.5 * k)
	for l in ls:
		var n: Dictionary = (l as Dictionary).duplicate()
		n["estaciones"] = t * (l["estaciones"] as PackedVector2Array)
		n["ruta"] = t * (l["ruta"] as PackedVector2Array)
		res["lineas"].append(n)
	for p in rio:
		res["rio"].append(p if p == Vector2.INF else t * p)
	res["combinaciones"] = UrbanoEsquema._combinaciones(res["lineas"].filter(func(l: Dictionary) -> bool: return bool(l["operativa"]) and not _es_propia(String(l["id"]))))
	_separar(res["lineas"])
	return res


func _separar(ls: Array) -> void:
	## Donde una línea tuya corre encima de otra pasa a un carril al lado, con sus estaciones, para que se vean todas: el más cercano que
	## esté libre.
	var ancho := 6.8 * _escala()
	var paso := ancho * 0.7
	var celdas := {}
	for l in ls:
		if bool(l["operativa"]) and not _es_propia(String(l["id"])):
			_sembrar(celdas, _puntos(l["ruta"], paso), ancho)
	for l in ls:
		if not _es_propia(String(l["id"])):
			continue
		var camino := _puntos(l["ruta"], paso)
		var corre := _carriles(camino, celdas, ancho)
		if not corre.is_empty():
			var est: PackedVector2Array = l["estaciones"]
			var puntas := Vector2i(camino.size() - 1, 0)
			for i in range(est.size()):
				var mejor := 0
				for j in range(camino.size()):
					if camino[j].distance_squared_to(est[i]) < camino[mejor].distance_squared_to(est[i]):
						mejor = j
				est[i] = camino[mejor] + corre[mejor]
				puntas = Vector2i(mini(puntas.x, mejor), maxi(puntas.y, mejor))
			l["estaciones"] = est
			var ruta := PackedVector2Array()
			for j in range(camino.size()):
				camino[j] += corre[j]
				if j < puntas.x or j > puntas.y or (not ruta.is_empty() and ruta[-1].distance_to(camino[j]) < paso * 0.6 and j < puntas.y):
					continue  # termina en sus estaciones, y sin los puntos que el corrimiento dejó amontonados (hacían un diente)
				ruta.append(camino[j])
			l["ruta"] = ruta
		_sembrar(celdas, camino, ancho)


static func _carriles(camino: PackedVector2Array, celdas: Dictionary, ancho: float) -> PackedVector2Array:
	## Cuánto se corre cada punto del camino para no ir encima de otra línea ([] si no hace falta), suavizado para que no zigzaguee.
	var n := camino.size()
	var lado := PackedFloat32Array()
	lado.resize(n)
	var normal := PackedVector2Array()
	for i in range(n):
		normal.append((camino[mini(i + 1, n - 1)] - camino[maxi(i - 1, 0)]).orthogonal().normalized())
	var hubo := false
	var i := 0
	while i < n:
		if not _junto(camino[i], celdas, ancho):
			i += 1
			continue
		var j := i
		var hueco := 0
		while j + hueco < n and hueco < 4:  # un hueco corto no corta el tramo
			if _junto(camino[j + hueco], celdas, ancho):
				j += hueco + 1
				hueco = 0
			else:
				hueco += 1
		if j - i >= LARGO_JUNTAS:
			var mejor := INF
			var carril := 0.0
			for c: float in CARRILES:
				var topa := 0
				for k in range(i, j):
					topa += 1 if _junto(camino[k] + normal[k] * c * ancho * 1.05, celdas, ancho) else 0
				if float(topa) < mejor:
					mejor = float(topa)
					carril = c
				if topa * 10 <= j - i:
					break
			for k in range(i, j):
				lado[k] = carril
			hubo = true
		i = j + 1
	if not hubo:
		return PackedVector2Array()
	var res := PackedVector2Array()
	for k in range(n):
		var suma := 0.0
		var m := 0
		for q in range(maxi(0, k - 7), mini(n, k + 8)):
			suma += lado[q]
			m += 1
		res.append(normal[k] * suma / float(m) * ancho * 1.05)
	return res


static func _junto(p: Vector2, celdas: Dictionary, ancho: float) -> bool:
	var k := Vector2i((p / ancho).floor())
	for dx in [-1, 0, 1]:
		for dy in [-1, 0, 1]:
			for q: Vector2 in celdas.get(k + Vector2i(dx, dy), []):
				if q.distance_to(p) < ancho * 0.85:
					return true
	return false


static func _puntos(ruta: PackedVector2Array, paso: float) -> PackedVector2Array:
	## La ruta en puntos seguidos cada `paso`.
	var res := PackedVector2Array()
	for i in range(ruta.size() - 1):
		var n := maxi(1, ceili(ruta[i].distance_to(ruta[i + 1]) / paso))
		for j in range(n):
			res.append(ruta[i].lerp(ruta[i + 1], float(j) / float(n)))
	if not ruta.is_empty():
		res.append(ruta[-1])
	return res


static func _sembrar(celdas: Dictionary, pts: PackedVector2Array, lado: float) -> void:
	for p in pts:
		var k := Vector2i((p / lado).floor())
		if not celdas.has(k):
			celdas[k] = []
		(celdas[k] as Array).append(p)


func _escala() -> float:
	return clampf(minf(size.x, size.y * 1.2) / 420.0, 0.8, 1.6)


static func color_de(ln: Dictionary) -> Color:
	## Color de una línea del jugador: el que tenga guardado («#RRGGBB») o el que le toca por su número (los de la inauguración: distintos de
	## los de las líneas reales y entre sí).
	return UrbanoBase.color_propia(ln)


static func tinta(fondo: Color) -> Color:
	## Color del número sobre ese fondo: el que más contraste.
	return UrbanoBase.tinta_de(fondo)


func _color(l: Dictionary) -> Color:
	for ln in lineas:
		if String(ln["id"]) == String(l["id"]):
			return color_de(ln)
	return l["color"]


func _dato(id: String, clave: String) -> float:
	for ln in lineas:
		if String(ln["id"]) == id:
			return float(ln.get(clave, 0.0))
	return 0.0


static func primer_tramo(l: Dictionary, parte: float) -> PackedVector2Array:
	## La parte de la ruta que ya funciona, desde el primer terminal hasta una estación (al menos la segunda, nunca la última).
	var est: PackedVector2Array = l["estaciones"]
	var ruta: PackedVector2Array = l["ruta"]
	var hasta := RedCrecimiento.ultima_abierta(parte, est.size())
	if hasta < 1 or ruta.size() < 2:
		return PackedVector2Array()
	var meta := est[hasta]
	var corte := 0
	for i in range(ruta.size()):  # los codos van redondeados: la estación queda cerca de un punto de la ruta, no encima
		if ruta[i].distance_to(meta) < ruta[corte].distance_to(meta):
			corte = i
	return ruta.slice(0, corte + 1)


func _es_propia(id: String) -> bool:
	return lineas.any(func(ln: Dictionary) -> bool: return String(ln["id"]) == id)


func _draw() -> void:
	if size.x < 40.0 or size.y < 40.0 or UrbanoBase.datos().is_empty():
		return
	var c := geometria()
	var e := _escala()
	var tramo := PackedVector2Array()
	for p in c["rio"]:
		if p == Vector2.INF:
			if tramo.size() > 1:
				draw_polyline(tramo, RIO, 7.0 * e, true)
			tramo = PackedVector2Array()
		else:
			tramo.append(p)
	var propias: Array = c["lineas"].filter(func(l: Dictionary) -> bool: return _es_propia(String(l["id"])))
	var reales: Array = c["lineas"].filter(func(l: Dictionary) -> bool: return not _es_propia(String(l["id"])))
	var puntos: Array = []
	var aros: Array = []  # combinaciones de la red real: van encima de todas las líneas
	for l in reales:
		if not bool(l["operativa"]):
			UrbanoTrazo.discontinua(self, l["ruta"], Color(l["color"], 0.45), 2.6 * e, 6.0 * e, 5.0 * e)
			continue
		UrbanoTrazo.trazo(self, l["ruta"], PAPEL, 7.0 * e)
		UrbanoTrazo.trazo(self, l["ruta"], l["color"], 4.4 * e)
		for p in l["estaciones"]:
			if int(c["combinaciones"].get(Vector2i((p as Vector2).round()), 1)) > 1:
				aros.append_array([[p, 4.6 * e, Tema.TINTA], [p, 3.0 * e, Color.WHITE]])
			else:
				puntos.append([p, 1.7 * e, Color.WHITE])
	UrbanoTrazo.circulos(self, puntos)
	for l in propias:  # las tuyas, encima
		var col := _color(l)
		UrbanoTrazo.trazo(self, l["ruta"], PAPEL, 10.0 * e)
		if bool(l["operativa"]):
			UrbanoTrazo.trazo(self, l["ruta"], col, 6.8 * e)
		else:
			UrbanoTrazo.discontinua(self, l["ruta"], col, 6.0 * e, 12.0 * e, 6.0 * e)
			UrbanoTrazo.trazo(self, primer_tramo(l, _dato(String(l["id"]), "primer_tramo")), col, 6.8 * e)
	UrbanoTrazo.circulos(self, aros)
	for par in _uniones(propias, e):  # dos líneas tuyas que combinan: sus estaciones van unidas
		draw_line(par[0], par[1], Tema.TINTA, 6.4 * e, true)
	var mios: Array = []
	for l in propias:
		mios.append_array(_mis_estaciones(l, e))
	UrbanoTrazo.circulos(self, mios)
	for par in _uniones(propias, e):
		draw_line(par[0], par[1], Color.WHITE, 3.0 * e, true)
	UrbanoTrazo.circulos(self, _llenas(propias, e))
	_escribir(rotular(c), e)


func _llenas(propias: Array, e: float) -> Array:
	## El centro de cada estación abierta: qué tan llena va. Las de una ampliación en obras no tienen (comparten el id de su línea).
	var res: Array = []
	for l in propias:
		var cs: Array = [] if l.has("ampliacion") else cargas.get(String(l["id"]), [])
		for i in range(cs.size()):
			res.append([l["estaciones"][i], 3.0 * e, cs[i]])
	return res


func _mis_estaciones(l: Dictionary, e: float) -> Array:
	var res: Array = []
	for p in l["estaciones"]:
		res.append_array([[p, 5.4 * e, Tema.TINTA], [p, 4.0 * e, Color.WHITE]])
	return res


static func _uniones(propias: Array, e: float) -> Array:
	## [[punto, punto]] de las estaciones de igual nombre que comparten dos líneas tuyas y quedaron una junto a otra.
	var res: Array = []
	for i in range(propias.size()):
		for j in range(i + 1, propias.size()):
			for a in range((propias[i]["estaciones"] as PackedVector2Array).size()):
				for b in range((propias[j]["estaciones"] as PackedVector2Array).size()):
					var p: Vector2 = propias[i]["estaciones"][a]
					var q: Vector2 = propias[j]["estaciones"][b]
					if _nombre(propias[i], a) == _nombre(propias[j], b) and p.distance_to(q) < 34.0 * e and p.distance_to(q) > 1.0:
						res.append([p, q])
	return res


static func _nombre(l: Dictionary, i: int) -> String:
	return String(l["nombres"][i]) if i < (l["nombres"] as Array).size() else ""


func _flechas(ls: Array, e: float) -> Array:
	## Una flecha donde la línea sigue más allá del plano: las reales cortadas y las tuyas que salen de Santiago: [[polígono, color]].
	var res: Array = []
	for l in ls:
		var est: PackedVector2Array = l["estaciones"]
		if est.size() < 2 or not bool(l["operativa"] or _es_propia(String(l["id"]))):
			continue
		var sigue: Array = (l["sigue"] as Array).duplicate()
		for ln in lineas:
			if String(ln["id"]) == String(l["id"]) and RedCrecimiento.sale_de_santiago(ln):
				sigue[0 if est[0].x < est[-1].x else 1] = true  # Valparaíso queda al poniente
		for fin in range(2):
			if bool(sigue[fin]):
				var p := est[0] if fin == 0 else est[-1]
				var d := (p - (est[1] if fin == 0 else est[-2])).normalized()
				var n := d.orthogonal() * 4.6 * e
				var b := p + d * 6.5 * e
				_rot.ocupados.append(Rect2(b, Vector2.ZERO).expand(b + d * 8.0 * e).grow(2.0 * e))
				res.append([PackedVector2Array([b + d * 8.0 * e, b + n, b - n]), _color(l)])
	return res


func rotular(c: Dictionary) -> Dictionary:
	## Dónde van las fichas con el número de cada línea y los nombres (los de tus estaciones y, donde quepan, las combinaciones de la red):
	## {fichas: [[punto, radio, color, texto, letra]], pedidos, puestos (RedRotulos.resolver), colores, flechas, mias: [estaciones tuyas]}.
	var e := _escala()
	var propias: Array = c["lineas"].filter(func(l: Dictionary) -> bool: return _es_propia(String(l["id"])))
	var reales: Array = c["lineas"].filter(func(l: Dictionary) -> bool: return not _es_propia(String(l["id"])))
	_rot = RedRotulos.new()
	var flechas := _flechas(c["lineas"], e)
	var fichas: Array = []
	var mias: Array = []
	_rot.tam = size
	_rot.e = e
	for l in c["lineas"]:
		var visible_: bool = bool(l["operativa"]) or _es_propia(String(l["id"]))
		if visible_:
			_rot.vias(Array(Array(_puntos(l["ruta"], 4.0)), TYPE_VECTOR2, "", null))
		for p in l["estaciones"]:
			var mia := _es_propia(String(l["id"]))
			var aro: bool = visible_ and int(c["combinaciones"].get(Vector2i((p as Vector2).round()), 1)) > 1
			if mia:
				mias.append(p)
				_rot.ocupados.append(Rect2(p - Vector2.ONE * 5.0 * e, Vector2.ONE * 10.0 * e))
			if visible_:
				_rot.marcas([[p, mia or aro]])
	for l in propias:
		fichas.append(_ficha(l, String(l["id"]), maxf(9.0 * e, 9.5), maxi(10, roundi(10.0 * e))))
	for l in reales:
		fichas.append(_ficha(l, UrbanoBase.nombre_corto(String(l["id"])), maxf(6.0 * e, 6.5), maxi(8, roundi(8.0 * e))))
	var pedidos: Array = []
	var colores: Array = []
	var vistos := {}
	for l in propias:
		var est: PackedVector2Array = l["estaciones"]
		for i in range(est.size()):
			var n := _nombre(l, i)
			if n == "" or (vistos.has(n) and (vistos[n] as Vector2).distance_to(est[i]) < 34.0 * e):
				continue  # dos líneas tuyas que combinan ahí: el nombre una sola vez
			vistos[n] = est[i]
			var clase := "terminal" if i == 0 or i == est.size() - 1 else "propia"
			pedidos.append({"p": est[i], "n": RedCrecimiento.estacion(n), "letra": tam_letra, "omitir": SIEMPRE if con_todos else IMPORTA[clase], "entero": con_todos})
			colores.append(Tema.TINTA)
	for l in reales:
		var est2: PackedVector2Array = l["estaciones"]
		for i in range(est2.size() if bool(l["operativa"]) else 0):
			var n := _nombre(l, i)
			if int(c["combinaciones"].get(Vector2i(est2[i].round()), 1)) > 1 and not vistos.has(n):
				vistos[n] = est2[i]
				pedidos.append({"p": est2[i], "n": n, "letra": maxi(9, tam_letra - 2), "omitir": IMPORTA["fondo"]})
				colores.append(Tema.GRIS_CLARO)
	return {"fichas": fichas.filter(func(x: Array) -> bool: return not x.is_empty()), "pedidos": pedidos, "puestos": _rot.resolver(Tema.fuente_texto(700), pedidos), "colores": colores, "flechas": flechas, "mias": mias}


func _escribir(r: Dictionary, e: float) -> void:
	for x in r["flechas"]:
		draw_colored_polygon(x[0], x[1])
	for x in r["fichas"]:
		draw_circle(x[0], x[1], Color.WHITE)
		draw_circle(x[0], float(x[1]) - 1.2 * e, x[2])
		draw_string(Tema.fuente_titulo(), x[0] + Vector2(-float(x[1]), float(x[4]) * 0.36), String(x[3]), HORIZONTAL_ALIGNMENT_CENTER, float(x[1]) * 2.0, int(x[4]), tinta(x[2]))
	var f := Tema.fuente_texto(700)
	var res: Array = r["puestos"]
	for i in range(res.size()):
		if (res[i] as Dictionary).is_empty():
			continue
		var caja: Rect2 = res[i]["caja"]
		var p: Vector2 = r["pedidos"][i]["p"]
		if bool(res[i]["guia"]):
			var q := p.clamp(caja.position, caja.end)
			draw_line(p + (q - p).normalized() * 5.0 * e, q, PAPEL, 3.0, true)
			draw_line(p + (q - p).normalized() * 5.0 * e, q, Tema.GRIS_CLARO, 1.0, true)
		var o := caja.position + Vector2(1.0, caja.size.y * 0.5 + float(res[i]["letra"]) * 0.36)
		draw_string_outline(f, o, String(res[i]["texto"]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(res[i]["letra"]), roundi(4.0 * e), PAPEL)
		draw_string(f, o, String(res[i]["texto"]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(res[i]["letra"]), r["colores"][i])


func _ficha(l: Dictionary, texto: String, r: float, letra: int) -> Array:
	## Número de la línea junto a uno de sus terminales, donde no tape nada; si los dos están llenos, junto a otra estación.
	var est: PackedVector2Array = l["estaciones"]
	var e := _escala()
	var orden: Array = range(est.size())
	if est.size() > 2:
		orden.push_front(orden.pop_back())
	for lejos in [7.0, 14.0]:
		for i in orden:
			for k in range(8):
				var p := est[i] + Vector2.from_angle(PI + float(k) * PI * 0.25) * (r + float(lejos) * e)
				var caja := Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0)
				if not Rect2(Vector2.ZERO, size).encloses(caja) or RedRotulos.choque(caja, _rot.ocupados) > 0.0 or _rot.tapa_vias(caja.grow(1.5 * e)) > 0:
					continue
				_rot.ocupados.append(caja)
				var col := _color(l) if bool(l["operativa"]) or _es_propia(String(l["id"])) else Color(l["color"]).lerp(PAPEL, 0.45)
				return [p, r, col, texto, letra]
	return []
