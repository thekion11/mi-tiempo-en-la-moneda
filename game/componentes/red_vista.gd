class_name RedVista
extends Control
## Plano esquemático de la red para mostrar y compartir (idea 3 de «Prepara las cinco», 26-dic-2026): la geometría es la de
## UrbanoEsquema; aquí tus líneas van más gruesas, con el nombre de todas sus estaciones, y las demás quedan de fondo a todo color.
## `lineas` y `fecha` dicen cómo estaba la red ese día (RedCrecimiento), así que también dibuja el pasado.

const PAPEL := Color("#FAF7ED")
const ORILLA := Vector2(22, 24)  # aire a los lados para los nombres de los terminales
const ESTIRE := 1.35
const PESO_VIA := 6.0  # lo que cuesta tapar cada punto de una línea, frente a tapar un nombre (por superficie)
const PESO_NOMBRE := 3.0
const PESO_LEJOS := 5.0
const PESO_CORTADO := 90.0  # un nombre cortado solo si entero taparía bastante
const LARGO := 14  # letras de un nombre acortado cuando no hay lugar

var lineas: Array = []
var cargas: Dictionary = {}  # {id de línea: [color de cada estación abierta]}: el centro de la estación dice qué tan llena está
var fecha: String = "2026-03-11"
var margen := Vector2(10, 10)
var tam_letra: int = 11
var _vias: Array[Vector2] = []  # puntos de todas las líneas dibujadas: un nombre prefiere no quedar encima


func poner(p_lineas: Array, p_fecha: String) -> void:
	lineas = p_lineas
	fecha = p_fecha
	queue_redraw()


func geometria() -> Dictionary:
	## Plano ya proyectado a este tamaño. UrbanoEsquema decide qué línea futura está abierta por la fecha común de los mapas: se pone la
	## de este plano mientras se calcula y se devuelve la anterior.
	var antes := UrbanoBase.fecha_iso
	UrbanoBase.fecha_iso = fecha
	var c := UrbanoEsquema.preparar(size, margen, lineas)
	UrbanoBase.fecha_iso = antes
	return _encajar(c)


func _encajar(c: Dictionary) -> Dictionary:
	## Agranda el plano hasta llenar este recuadro. El alto puede estirarse hasta ESTIRE veces el ancho (es un esquema): en el teléfono
	## el plano es más alto que Santiago y así no queda vacío.
	var mn := Vector2.INF
	var mx := -Vector2.INF
	for l in c["lineas"]:
		for p in l["estaciones"]:
			mn = mn.min(p)
			mx = mx.max(p)
	var hueco := size - ORILLA * 2.0
	var largo := (mx - mn).max(Vector2.ONE)
	var esc := minf(hueco.x / largo.x, hueco.y / largo.y)
	var k := Vector2(esc, clampf(hueco.y / largo.y, esc, esc * ESTIRE))
	var t := Transform2D(0.0, k, 0.0, size * 0.5 - (mn + mx) * 0.5 * k)
	var res := {"lineas": [], "rio": PackedVector2Array(), "combinaciones": {}}
	for l in c["lineas"]:
		var n: Dictionary = (l as Dictionary).duplicate()
		n["estaciones"] = t * (l["estaciones"] as PackedVector2Array)
		n["ruta"] = t * (l["ruta"] as PackedVector2Array)
		res["lineas"].append(n)
	for p in c["rio"]:
		res["rio"].append(p if p == Vector2.INF else t * p)
	res["combinaciones"] = UrbanoEsquema._combinaciones(res["lineas"])
	_separar(res["lineas"])
	return res


func _separar(ls: Array) -> void:
	## Donde una línea tuya corre encima de otra se aparta hacia un lado, con sus estaciones, para que se vean las dos (la misma cuenta que
	## usa la inauguración: RecorridoTrazado.separacion).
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
		var cerca: Array[Vector3] = []
		var usadas := {}
		for p in camino:
			for dx in [-1, 0, 1]:
				for dy in [-1, 0, 1]:
					var k := Vector2i((Vector2(p.x, p.z) / ancho).floor()) + Vector2i(dx, dy)
					if celdas.has(k) and not usadas.has(k):
						usadas[k] = true
						cerca.append_array(celdas[k])
		if not cerca.is_empty() and camino.size() > 1:
			var corre := RecorridoTrazado.separacion(camino, cerca, ancho * 0.85, ancho * 1.05)
			var est: PackedVector2Array = l["estaciones"]
			var puntas := Vector2i(camino.size() - 1, 0)
			for i in range(est.size()):
				var mejor := 0
				for j in range(camino.size()):
					if Vector2(camino[j].x, camino[j].z).distance_squared_to(est[i]) < Vector2(camino[mejor].x, camino[mejor].z).distance_squared_to(est[i]):
						mejor = j
				est[i] = Vector2(camino[mejor].x + corre[mejor].x, camino[mejor].z + corre[mejor].z)
				puntas = Vector2i(mini(puntas.x, mejor), maxi(puntas.y, mejor))
			l["estaciones"] = est
			var ruta := PackedVector2Array()
			for j in range(camino.size()):
				camino[j] += corre[j]
				var q := Vector2(camino[j].x, camino[j].z)
				if j < puntas.x or j > puntas.y or (not ruta.is_empty() and ruta[-1].distance_to(q) < paso * 0.6 and j < puntas.y):
					continue  # termina en sus estaciones, y sin los puntos que el corrimiento dejó amontonados (hacían un diente)
				ruta.append(q)
			l["ruta"] = ruta
		_sembrar(celdas, camino, ancho)


static func _puntos(ruta: PackedVector2Array, paso: float) -> Array[Vector3]:
	## La ruta en puntos seguidos cada `paso`, en el plano XZ.
	var res: Array[Vector3] = []
	for i in range(ruta.size() - 1):
		var n := maxi(1, ceili(ruta[i].distance_to(ruta[i + 1]) / paso))
		for j in range(n):
			var p := ruta[i].lerp(ruta[i + 1], float(j) / float(n))
			res.append(Vector3(p.x, 0.0, p.y))
	if not ruta.is_empty():
		res.append(Vector3(ruta[-1].x, 0.0, ruta[-1].y))
	return res


static func _sembrar(celdas: Dictionary, pts: Array[Vector3], lado: float) -> void:
	for p in pts:
		var k := Vector2i((Vector2(p.x, p.z) / lado).floor())
		if not celdas.has(k):
			celdas[k] = []
		(celdas[k] as Array).append(p)


func _escala() -> float:
	return clampf(minf(size.x, size.y * 1.2) / 420.0, 0.8, 1.6)


static func color_de(ln: Dictionary) -> Color:
	## Color de una línea del jugador: el que tenga guardado («#RRGGBB») o el que le toca por su número (los de la inauguración: distintos de
	## los de las líneas reales y entre sí).
	return Color(String(ln["color"])) if String(ln.get("color", "")).is_valid_html_color() else RecorridoTrazado.color_de(maxi(0, int(String(ln["id"]).trim_prefix("P")) - 1))


static func tinta(fondo: Color) -> Color:
	## Color del número sobre ese fondo: el que más contraste.
	var l := fondo.srgb_to_linear().get_luminance()
	return Color.WHITE if 1.05 / (l + 0.05) > (l + 0.05) / (Tema.TINTA.srgb_to_linear().get_luminance() + 0.05) else Tema.TINTA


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
	if parte <= 0.0 or est.size() < 3 or ruta.size() < 2:
		return PackedVector2Array()
	var meta := est[clampi(roundi(parte * float(est.size() - 1)), 1, est.size() - 2)]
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
				draw_polyline(tramo, Color("#CFE3EE"), 7.0 * e, true)
			tramo = PackedVector2Array()
		else:
			tramo.append(p)
	var propias: Array = []
	for l in c["lineas"]:
		if _es_propia(String(l["id"])):
			propias.append(l)
			continue
		if not bool(l["operativa"]):
			UrbanoTrazo.discontinua(self, l["ruta"], Color(l["color"], 0.45), 2.6 * e, 6.0 * e, 5.0 * e)
			continue
		UrbanoTrazo.trazo(self, l["ruta"], PAPEL, 7.0 * e)
		UrbanoTrazo.trazo(self, l["ruta"], l["color"], 4.4 * e)
	var puntos: Array = []
	for l in c["lineas"]:
		if _es_propia(String(l["id"])) or not bool(l["operativa"]):
			continue
		for p in l["estaciones"]:
			var comb: bool = int(c["combinaciones"].get(Vector2i((p as Vector2).round()), 1)) > 1
			puntos.append_array([[p, 4.6 * e, Tema.TINTA], [p, 3.0 * e, Color.WHITE]] if comb else [[p, 1.7 * e, Color.WHITE]])
	UrbanoTrazo.circulos(self, puntos)
	for l in propias:  # las tuyas, encima
		var col := _color(l)
		UrbanoTrazo.trazo(self, l["ruta"], PAPEL, 10.0 * e)
		if bool(l["operativa"]):
			UrbanoTrazo.trazo(self, l["ruta"], col, 6.8 * e)
		else:
			UrbanoTrazo.discontinua(self, l["ruta"], col, 6.0 * e, 12.0 * e, 6.0 * e)
			UrbanoTrazo.trazo(self, primer_tramo(l, _dato(String(l["id"]), "primer_tramo")), col, 6.8 * e)
	var mios: Array = []
	for l in propias:
		var cs: Array = cargas.get(String(l["id"]), [])
		var est: PackedVector2Array = l["estaciones"]
		for i in range(est.size()):
			mios.append_array([[est[i], 5.4 * e, Tema.TINTA], [est[i], 4.0 * e, Color.WHITE], [est[i], 3.0 * e if i < cs.size() else 0.0, cs[i] if i < cs.size() else Color.WHITE]])
	UrbanoTrazo.circulos(self, mios)
	_vias = []
	for l in c["lineas"]:
		if bool(l["operativa"]) or _es_propia(String(l["id"])):
			for v in _puntos(l["ruta"], 4.0):
				_vias.append(Vector2(v.x, v.z))
	_nombres(c, propias, e)


func _nombres(c: Dictionary, propias: Array, e: float) -> void:
	## Primero los nombres de tus estaciones y después, si caben, las combinaciones de la red.
	var f := Tema.fuente_texto(700)
	var ocupados: Array[Rect2] = []
	var vistos := {}
	for l in propias:
		var est: PackedVector2Array = l["estaciones"]
		for p in est:  # ningún nombre tapa una estación tuya
			ocupados.append(Rect2(p - Vector2.ONE * 5.0 * e, Vector2.ONE * 10.0 * e))
	for l in propias:
		var est: PackedVector2Array = l["estaciones"]
		var nom: Array = l["nombres"]
		var orden: Array = range(est.size())
		if est.size() > 2:  # los terminales eligen lugar primero
			orden.insert(1, orden.pop_back())
		for i in orden:
			var n := String(nom[i]) if i < nom.size() else ""
			if vistos.has(n) and (vistos[n] as Vector2).distance_to(est[i]) < 34.0 * e:
				continue  # dos líneas tuyas que combinan ahí: el nombre una sola vez
			_rotular(f, est[i], RedCrecimiento.estacion(n), tam_letra, ocupados, e, Tema.TINTA, true)
			vistos[n] = est[i]
	for l in propias:
		_ficha(l, propias.map(func(x: Dictionary) -> PackedVector2Array: return x["ruta"]), ocupados, e)
	for l in c["lineas"]:
		if _es_propia(String(l["id"])) or not bool(l["operativa"]):
			continue
		var est2: PackedVector2Array = l["estaciones"]
		for i in range(est2.size()):
			var n := String(l["nombres"][i]) if i < l["nombres"].size() else ""
			if int(c["combinaciones"].get(Vector2i(est2[i].round()), 1)) > 1 and not vistos.has(n):
				vistos[n] = est2[i]
				_rotular(f, est2[i], n, maxi(8, tam_letra - 3), ocupados, e, Tema.GRIS_CLARO)


func _ficha(l: Dictionary, rutas: Array, ocupados: Array[Rect2], e: float) -> void:
	## Número de la línea junto a uno de sus terminales, donde no tape nombres; si los dos están llenos, junto a otra estación.
	var est: PackedVector2Array = l["estaciones"]
	var r := 9.0 * e
	var orden: Array = range(est.size())
	if est.size() > 2:
		orden.push_front(orden.pop_back())
	for lejos in [8.0, 16.0]:
		for i in orden:
			for k in range(8):
				var p := est[i] + Vector2.from_angle(PI + float(k) * PI * 0.25) * (r + float(lejos) * e)
				var caja := Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0)
				if not Rect2(Vector2.ZERO, size).encloses(caja) or _choque(caja, ocupados) > 0.0 \
						or rutas.any(func(t: PackedVector2Array) -> bool: return UrbanoTrazo.mas_cercano(p, t).distance_to(p) < r + 3.0 * e):
					continue
				ocupados.append(caja)
				draw_circle(p, r, Color.WHITE)
				draw_circle(p, r - 1.4 * e, _color(l))
				var tam := roundi(10.0 * e)
				draw_string(Tema.fuente_titulo(), p + Vector2(-r, tam * 0.36), String(l["id"]), HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, tam, tinta(_color(l)))
				return


static func _choque(caja: Rect2, ocupados: Array[Rect2]) -> float:
	## Superficie de `caja` que tapa algo ya puesto.
	var s := 0.0
	for o in ocupados:
		s += caja.intersection(o).get_area()
	return s


func _rotular(f: Font, p: Vector2, nombre: String, tam: int, ocupados: Array[Rect2], e: float, color: Color, siempre: bool = false) -> void:
	## Nombre de una estación en la primera posición libre alrededor. `siempre` (las tuyas): si no cabe, prueba con letra más chica y
	## después acortado; si tampoco, queda donde menos tape.
	if nombre == "":
		return
	var formas: Array = [[nombre, tam]]
	if siempre:
		formas.append([nombre, tam - 2])
		formas.append([nombre.left(LARGO).strip_edges() + "…" if nombre.length() > LARGO + 1 else nombre, tam - 2])
	var mejor: Array = []
	for fo in formas:
		var r := _lugar(f, p, String(fo[0]), int(fo[1]), ocupados, e)
		if not r.is_empty() and String(fo[0]) != nombre:
			r[1] = float(r[1]) + PESO_CORTADO
		if not r.is_empty() and (mejor.is_empty() or float(r[1]) < float(mejor[1])):
			mejor = [r[0], r[1], fo[0], fo[1]]
		if not mejor.is_empty() and float(mejor[1]) <= 0.0:
			break
	if mejor.is_empty() or (float(mejor[1]) > PESO_VIA * 3.0 and not siempre):  # a los de fondo se les acepta apenas rozar una línea
		return
	var caja: Rect2 = mejor[0]
	var letra := int(mejor[3])
	ocupados.append(caja)
	var o := caja.position + Vector2(1.0, caja.size.y * 0.5 + float(letra) * 0.36)
	draw_string_outline(f, o, String(mejor[2]), HORIZONTAL_ALIGNMENT_LEFT, -1, letra, roundi(4.0 * e), PAPEL)
	draw_string(f, o, String(mejor[2]), HORIZONTAL_ALIGNMENT_LEFT, -1, letra, color)


func _lugar(f: Font, p: Vector2, nombre: String, tam: int, ocupados: Array[Rect2], e: float) -> Array:
	## [recuadro, superficie que tapa] del mejor lugar para el nombre alrededor de `p`, o [] si no cabe en el plano.
	var w := f.get_string_size(nombre, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	var h := float(tam) * 1.3
	var a := 8.0 * e
	var res: Array = []
	for d: Vector2 in [Vector2(a, -h * 0.5), Vector2(-a - w, -h * 0.5), Vector2(-w * 0.5, -h - a * 0.8), Vector2(-w * 0.5, a * 0.8), Vector2(a * 0.7, -h - a * 0.4), Vector2(a * 0.7, a * 0.4),
			Vector2(-a * 0.7 - w, -h - a * 0.4), Vector2(-a * 0.7 - w, a * 0.4), Vector2(-w * 0.5, -h * 2.0 - a * 0.8), Vector2(-w * 0.5, h + a * 0.8), Vector2(-w, h + a * 0.8)]:
		var caja := Rect2(p + d, Vector2(w, h)).grow(1.0)
		var tapa := _choque(caja, ocupados) * PESO_NOMBRE
		for v in _vias:
			if caja.has_point(v):
				tapa += PESO_VIA
		tapa += maxf(0.0, p.distance_to(p.clamp(caja.position, caja.end)) - a) * PESO_LEJOS  # lejos de su estación no se sabe de cuál es
		if not Rect2(Vector2.ZERO, size).encloses(caja) or (not res.is_empty() and tapa >= float(res[1])):
			continue
		res = [caja, tapa]
		if tapa <= 0.0:
			break
	return res
