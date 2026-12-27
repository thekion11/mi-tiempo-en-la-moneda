class_name RedVista
extends Control
## Plano esquemático de la red para mostrar y compartir (idea 3 de «Prepara las cinco», 26-dic-2026): la geometría es la de
## UrbanoEsquema; aquí tus líneas van más gruesas, con el nombre de todas sus estaciones, y las demás quedan de fondo a todo color.
## `lineas` y `fecha` dicen cómo estaba la red ese día (RedCrecimiento), así que también dibuja el pasado.

const PAPEL := Color("#FAF7ED")
const ORILLA := Vector2(22, 24)  # aire a los lados para los nombres de los terminales
const ESTIRE := 1.35
const LARGO := 14  # letras de un nombre acortado cuando no hay lugar

var lineas: Array = []
var cargas: Dictionary = {}  # {id de línea: [color de cada estación abierta]}: el centro de la estación dice qué tan llena está
var fecha: String = "2026-03-11"
var margen := Vector2(10, 10)
var tam_letra: int = 11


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
	return res


static func color_de(ln: Dictionary) -> Color:
	## Color de una línea del jugador: el que tenga guardado («#RRGGBB») o el de siempre.
	return Color(String(ln["color"])) if String(ln.get("color", "")).is_valid_html_color() else UrbanoBase.COLOR_PROPIA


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
	var e := clampf(minf(size.x, size.y * 1.2) / 420.0, 0.8, 1.6)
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
			_rotular(f, est[i], RedCrecimiento.estacion(String(nom[i])) if i < nom.size() else "", tam_letra, ocupados, e, Tema.TINTA, true)
			vistos[String(nom[i]) if i < nom.size() else ""] = true
	for l in propias:
		_ficha(l, propias.map(func(x: Dictionary) -> PackedVector2Array: return x["ruta"]), ocupados, e)
	for l in c["lineas"]:
		if _es_propia(String(l["id"])) or not bool(l["operativa"]):
			continue
		var est2: PackedVector2Array = l["estaciones"]
		for i in range(est2.size()):
			var n := String(l["nombres"][i]) if i < l["nombres"].size() else ""
			if int(c["combinaciones"].get(Vector2i(est2[i].round()), 1)) > 1 and not vistos.has(n):
				vistos[n] = true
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
				draw_string(Tema.fuente_titulo(), p + Vector2(-r, tam * 0.36), String(l["id"]), HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, tam, UrbanoBase.tinta_sobre(String(l["id"])))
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
		if not r.is_empty() and (mejor.is_empty() or float(r[1]) < float(mejor[1])):
			mejor = [r[0], r[1], fo[0], fo[1]]
		if not mejor.is_empty() and float(mejor[1]) <= 0.0:
			break
	if mejor.is_empty() or (float(mejor[1]) > 0.0 and not siempre):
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
		var tapa := _choque(caja, ocupados)
		if not Rect2(Vector2.ZERO, size).encloses(caja) or (not res.is_empty() and tapa >= float(res[1])):
			continue
		res = [caja, tapa]
		if tapa <= 0.0:
			break
	return res
