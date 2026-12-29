class_name UrbanoBase
extends RefCounted
## Cartografía real de Gran Santiago (© colaboradores de OpenStreetMap, ODbL) lista para dibujar:
## calles por jerarquía, río, parques, líneas y estaciones de Metro. Se prepara una vez por tamaño y se dibuja con pocas llamadas.

const COLORES_CALLE: Array[Color] = [Color("#B9AE95"), Color("#B9AE95"), Color("#C9BFA8"), Color("#D6CDB8"), Color("#E0D9C8")]
const ANCHOS_CALLE: Array[float] = [3.2, 3.0, 2.3, 1.5, 0.9]

static var _relieve: Texture2D
static var _edif: PackedByteArray = PackedByteArray()
static var _elev: PackedByteArray = PackedByteArray()
static var _datos: Dictionary = {}
static var _cache_clave: String = ""
static var _cache: Dictionary = {}
static var _previa_clave: String = ""  # la vista anterior (otro tamaño): ver preparar
static var _previa: Dictionary = {}
const COLOR_PROPIA := Color("#00A99D")  # lo que es del jugador sin ser una línea en particular; cada línea suya tiene su color en ColoresLinea
static var propias: Array = []  # estado.lineas_jugador de la partida abierta (las pantallas lo asignan antes de dibujar)
static var por_tramo: Array = []  # ids de las que ya abrieron su primer tramo y siguen en obras (RedCrecimiento.con_tramo)
static var fecha_iso: String = "2026-03-11"  # fecha de la partida (la fija cada pantalla que dibuja el mapa)
static var aperturas: Dictionary = {}  # {id: AAAA-MM-DD} de las líneas reales en esta partida (LineasReales.aperturas): la carta las adelanta
static var ocultas: Dictionary = {}  # ids de líneas de Metro ocultas (se comparte entre los mapas de la partida)


static func datos() -> Dictionary:
	if _datos.is_empty():
		var d: Variant = Datos.leer_json("res://data/geo/urbano_real.json")
		_datos = d if d != null else {}
		if not _datos.is_empty():
			UrbanoDatos.fusionar_futuras(_datos)
	return _datos


static func abierta(l: Dictionary) -> bool:
	## Una línea futura se dibuja continua si la fecha de la partida ya pasó su apertura estimada; las reales siempre.
	return not bool(l.get("futuro", false)) or fecha_iso >= String(aperturas.get(String(l.get("id", "")), l["apertura_fecha"]))


static func edificios_total() -> int:
	if _edif.is_empty():
		_edif = FileAccess.get_file_as_bytes("res://data/geo/edificios_santiago.bin")
	return _edif.decode_u32(0) if _edif.size() >= 4 else 0


static func edificios_en(ventana: Rect2, maximo: int) -> Array:
	## Edificios reales (OSM) dentro de una ventana del plano. Devuelve [{x, y, w, d, ang, pisos}] (x,y en 0..1; w,d en metros).
	## Una sola pasada por los ~83.000 del archivo: se anotan los que caen en la ventana y el submuestreo determinista
	## recorre solo esos (antes eran dos pasadas completas; mismo resultado, la mitad de tiempo al encender el Comité 3D).
	var n := edificios_total()
	var res: Array = []
	var dentro := PackedInt32Array()
	for i in range(n):
		var o := 4 + 8 * i
		var x := float(_edif.decode_u16(o)) / 65535.0
		var y := float(_edif.decode_u16(o + 2)) / 65535.0
		if ventana.has_point(Vector2(x, y)):
			dentro.append(o)
	var paso := 1
	if dentro.size() > maximo:
		paso = int(ceil(float(dentro.size()) / float(maximo)))
	var k := 0
	for o in dentro:
		k += 1
		var pisos := _edif.decode_u8(o + 7)
		if paso > 1 and k % paso != 0 and pisos < 8:
			continue  # el submuestreo conserva los edificios altos
		res.append({"x": float(_edif.decode_u16(o)) / 65535.0, "y": float(_edif.decode_u16(o + 2)) / 65535.0, "w": _edif.decode_u8(o + 4), "d": _edif.decode_u8(o + 5), "ang": _edif.decode_u8(o + 6), "pisos": pisos})
	return res


static func elevacion_m(px: float, py: float) -> float:
	## Elevación real (m) con interpolación bilineal sobre la malla de 128×104. Las cuatro lecturas van en línea (antes,
	## una función anónima por llamada): el Comité 3D la llama ~15.000 veces al encenderse. Mismas operaciones, mismo valor.
	if _elev.is_empty():
		_elev = FileAccess.get_file_as_bytes("res://data/geo/elevacion_santiago.bin")
	if _elev.size() < 4:
		return 0.0
	var w := (_elev[0] << 8) | _elev[1]
	var h := (_elev[2] << 8) | _elev[3]
	var fx := clampf(px, 0.0, 1.0) * float(w - 1)
	var fy := clampf(py, 0.0, 1.0) * float(h - 1)
	var x0 := int(fx)
	var y0 := int(fy)
	var x1 := mini(x0 + 1, w - 1)
	var y1 := mini(y0 + 1, h - 1)
	var o00 := 4 + 2 * (y0 * w + x0)
	var o10 := 4 + 2 * (y0 * w + x1)
	var o01 := 4 + 2 * (y1 * w + x0)
	var o11 := 4 + 2 * (y1 * w + x1)
	var tx := fx - float(x0)
	var ty := fy - float(y0)
	var a := lerpf(float((_elev[o00] << 8) | _elev[o00 + 1]), float((_elev[o10] << 8) | _elev[o10 + 1]), tx)
	var b := lerpf(float((_elev[o01] << 8) | _elev[o01 + 1]), float((_elev[o11] << 8) | _elev[o11 + 1]), tx)
	return lerpf(a, b, ty)


static func relieve() -> Texture2D:
	if _relieve == null and ResourceLoader.exists("res://data/geo/relieve_santiago.png"):
		_relieve = load("res://data/geo/relieve_santiago.png")
	return _relieve


static func aspecto() -> float:
	return float(datos().get("aspecto", 1.2))


static func area(tam: Vector2, margen: Vector2) -> Rect2:
	## Rectángulo donde se dibuja el plano: conserva el aspecto real de Gran Santiago (1,229) centrado en el espacio disponible,
	## en vez de estirarlo al tamaño del control (con 358×250 se deformaba un 16 %).
	var libre := tam - margen * 2.0
	var w := libre.x
	var h := w / aspecto()
	if h > libre.y:
		h = libre.y
		w = h * aspecto()
	return Rect2(margen + (libre - Vector2(w, h)) * 0.5, Vector2(w, h))


static func a_px(p: Array, tam: Vector2, margen: Vector2) -> Vector2:
	var r := area(tam, margen)
	return r.position + Vector2(float(p[0]) * r.size.x, float(p[1]) * r.size.y)


static func preparar(tam: Vector2, margen: Vector2) -> Dictionary:
	var clave := "%d,%d,%d,%d,%s,%d" % [int(tam.x), int(tam.y), int(margen.x), int(margen.y), fecha_iso, aperturas.hash()]  # de ahí sale «abierta»
	if clave == _cache_clave:
		return _cache
	if clave == _previa_clave:  # al abrir, el mapa se dibuja primero con su alto mínimo y luego con el final: guardar los dos evita
		var t: Dictionary = _cache  # proyectar dos veces las ~23.000 calles en cada apertura (~90 ms cada vez)
		_cache = _previa
		_previa = t
		_previa_clave = _cache_clave
		_cache_clave = clave
		return _cache
	var d := datos()
	var c: Dictionary = {"calles": [], "metro": [], "rio": PackedVector2Array(), "parques": [], "estaciones": PackedVector2Array(), "est_lineas": []}
	if d.is_empty():
		return c
	var r := area(tam, margen)  # la cartografía normalizada (0..1) se lleva a píxeles con una sola transformación nativa por capa:
	var xf := Transform2D(Vector2(r.size.x, 0.0), Vector2(0.0, r.size.y), r.position)  # antes ~44.000 a_px por apertura (~50 ms)
	var nz: Dictionary = UrbanoDatos.normalizada(d)
	for cl in range(5):
		c["calles"].append(xf * (nz["calles"][cl] as PackedVector2Array))
	c["rio"] = xf * (nz["rio"] as PackedVector2Array)
	var xr := Transform2D(Vector2(r.size.y, 0.0), Vector2(0.0, r.size.y), r.position)  # plano isótropo (x·aspecto, y) -> px
	for l in nz["metro"]:  # trazados ya redondeados y estaciones ya ajustadas a su línea (UrbanoDatos.normalizada)
		var cabos: Array = []
		for cb in l["cabos"]:
			cabos.append({"p": xr * Vector2(cb["p"]), "d": cb["d"], "sigue": cb["sigue"]})
		var vias_px: Array = []
		for via in l["vias"]:
			vias_px.append(xr * (via as PackedVector2Array))
		c["metro"].append({"id": l["id"], "color": l["color"], "seg": xr * (l["seg"] as PackedVector2Array), "vias": vias_px, "cabos": cabos, "abierta": abierta(l["linea"])})
	for pk in nz["parques"]:  # la triangulación se hizo una vez en el plano normalizado (no cambia con la escala)
		c["parques"].append({"poly": xf * (pk["poly"] as PackedVector2Array), "tri": pk["tri"]})
	c["estaciones"] = xr * (nz["estaciones"] as PackedVector2Array)
	c["est_lineas"] = nz["est_lineas"]
	c["est_nombres"] = nz["est_nombres"]
	c["_tam"] = tam
	c["_margen"] = margen
	if _cache_clave != "":
		_previa_clave = _cache_clave
		_previa = _cache
	_cache_clave = clave
	_cache = c
	return c


static func dibujar(ci: CanvasItem, tam: Vector2, margen: Vector2 = Vector2(8, 8), con_metro: bool = true, escala_linea: float = 1.0, suave: float = 0.0, detalle: bool = true, zoom: float = 1.0) -> void:
	## `suave` (0..1) atenúa el mapa base (relieve, calles, parques) para que el Metro y la propuesta destaquen.
	## `zoom` decide si caben las estaciones intermedias (ver intermedias_visibles).
	var c := preparar(tam, margen)
	if c["calles"].is_empty():
		return
	var fondo := Color("#EFEADF")
	var limpio := suave >= 0.99  # modo "Metro": sin relieve (su imagen es de baja resolución) y solo avenidas principales, muy tenues
	var rel := relieve()
	if rel != null and not limpio:
		ci.draw_texture_rect(rel, area(tam, margen), false, Color(1, 1, 1, lerpf(0.75, 0.32, suave)))
	var color_parque := Color("#C4DDB8").lerp(fondo, suave * 0.5)
	for pk in c["parques"]:
		ci.draw_colored_polygon(pk["poly"], color_parque)
	if c["rio"].size() > 1:
		ci.draw_multiline(c["rio"], Color("#A9CFE4").lerp(fondo, suave * 0.4), 5.0 * escala_linea, true)
	for cl in [4, 3, 2, 1, 0]:
		if (limpio and cl > 2) or (not detalle and cl > 1):
			continue  # en modo limpio solo avenidas; mientras se arrastra o se hace zoom, solo las vías mayores (fluidez en el teléfono)
		if c["calles"][cl].size() > 1:
			ci.draw_multiline(c["calles"][cl], COLORES_CALLE[cl].lerp(fondo, suave * (0.62 if limpio else 0.6)), ANCHOS_CALLE[cl] * escala_linea * (0.8 if limpio else 1.0), cl <= 1)  # suavizado solo en avenidas: las ~18.600 calles menores con suavizado costaban ~150 MB de RAM (tests/medir_memoria.gd)
	if con_metro:
		_dibujar_metro(ci, c, escala_linea, intermedias_visibles(tam, margen, zoom))


static func dibujar_metro(ci: CanvasItem, tam: Vector2, margen: Vector2, escala_linea: float, zoom: float) -> void:
	## Solo las líneas y estaciones de Metro (primer cuadro de la apertura, antes de la capa base completa).
	_dibujar_metro(ci, preparar(tam, margen), escala_linea, intermedias_visibles(tam, margen, zoom))


static func reiniciar() -> void:
	## Estado de los mapas ligado a la partida: se limpia al empezar o cargar otra.
	ocultas.clear()
	propias = []
	_cache_clave = ""
	_previa_clave = ""
	_previa = {}


static func tinta_sobre(id: String) -> Color:
	## Color de texto legible (contraste ≥ 4,5) sobre la ficha de una línea: tinta sobre el amarillo de L2 y el celeste de L4A.
	for ln in propias:
		if String(ln["id"]) == id:
			return tinta_de(color_propia(ln))
	if id.begins_with("P"):
		return tinta_de(ColoresLinea.de(id))
	return Tema.TINTA if id in ["L2", "L4A", "L7", "L8", "L9"] else Color.WHITE


static func tinta_de(fondo: Color) -> Color:
	## Color del número sobre ese fondo: el que más contraste.
	var l := fondo.srgb_to_linear().get_luminance()
	return Color.WHITE if 1.05 / (l + 0.05) > (l + 0.05) / (Tema.TINTA.srgb_to_linear().get_luminance() + 0.05) else Tema.TINTA


static func color_propia(ln: Dictionary) -> Color:
	## Color de una línea del jugador en todos los mapas: el que tenga guardado («#RRGGBB») o el que le toca por su número.
	return Color(String(ln["color"])) if String(ln.get("color", "")).is_valid_html_color() else ColoresLinea.de(String(ln["id"]))


static func nombre_corto(id: String) -> String:
	return id.trim_prefix("L")


static func alternar_linea(id: String) -> void:
	if ocultas.has(id):
		ocultas.erase(id)
	else:
		ocultas[id] = true


static func ids_lineas() -> Array:
	var res: Array = []
	for l in datos().get("metro", []):
		res.append({"id": String(l["id"]), "color": Color(String(l["color"]))})
	for ln in propias:
		res.append({"id": String(ln["id"]), "color": color_propia(ln)})
	return res


static func _propias_px(c: Dictionary) -> Array:
	var res: Array = []
	for ln in propias:
		if ocultas.has(ln["id"]):
			continue
		var pts := PackedVector2Array()
		for q in ln["trazado"]:
			pts.append(a_px(q, c["_tam"], c["_margen"]))
		var sobre := PackedVector2Array()
		for q in ln["estaciones"]:
			sobre.append(a_px(q, c["_tam"], c["_margen"]))
		pts = UrbanoTrazo.redondear(pts, UrbanoTrazo.metros_a_px(300.0, c["_tam"], c["_margen"]), 5, sobre)
		var est := PackedVector2Array()
		for e0 in sobre:
			var e1 := UrbanoTrazo.mas_cercano(e0, pts)
			est.append(e1 if e1 != Vector2.INF and e1.distance_to(e0) < 14.0 else e0)
		res.append({"id": String(ln["id"]), "pts": pts, "est": est, "nombres": ln.get("nombres_estaciones", []), "operativa": String(ln["estado"]) == "operativa",
				"color": color_propia(ln), "amplia": _ampliaciones_px(ln, c)})
	return res


static func _ampliaciones_px(ln: Dictionary, c: Dictionary) -> Array:
	## Ampliaciones en obras de una línea ya abierta: [recorrido, estaciones] por cada una.
	var res: Array = []
	for am in ln.get("ampliaciones", []):
		var pts := PackedVector2Array()
		for q in am["trazado"]:
			pts.append(a_px(q, c["_tam"], c["_margen"]))
		var est := PackedVector2Array()
		for q in am["estaciones"]:
			est.append(a_px(q, c["_tam"], c["_margen"]))
		res.append([UrbanoTrazo.redondear(pts, UrbanoTrazo.metros_a_px(300.0, c["_tam"], c["_margen"]), 5, est), est])
	return res


const ANCHO_INTERMEDIAS := 440.0  # px de ancho del plano (con zoom) desde los que se dibujan las estaciones de una sola línea


static func intermedias_visibles(tam: Vector2, margen: Vector2, zoom: float) -> bool:
	## En el plano alejado (teléfono sin zoom: ~330-360 px de ancho; escritorio ~465) las ~130 estaciones intermedias quedan a 5-8 px y se
	## funden en una cadena de puntos sobre las líneas: solo se dibujan las combinaciones. Con zoom o en escritorio, todas.
	return area(tam, margen).size.x * zoom >= ANCHO_INTERMEDIAS


static func _dibujar_metro(ci: CanvasItem, c: Dictionary, esc: float, intermedias: bool = true) -> void:
	for l in c["metro"]:
		if ocultas.has(l["id"]):
			continue
		for via in l["vias"]:
			UrbanoTrazo.trazo(ci, via, Color(1, 1, 1, 0.92), 7.4 * esc)
	for l in c["metro"]:
		if ocultas.has(l["id"]):
			continue
		for via in l["vias"]:
			if bool(l["abierta"]):
				UrbanoTrazo.trazo(ci, via, l["color"], 4.6 * esc)
			else:  # línea en construcción o proyectada: trazo discontinuo
				UrbanoTrazo.discontinua(ci, via, l["color"], 4.6 * esc, 9.0 * esc, 6.0 * esc)
	var mias: Array = []
	for pl in _propias_px(c):
		var pts: PackedVector2Array = pl["pts"]
		if pts.size() < 2:
			continue
		var color: Color = pl["color"]
		UrbanoTrazo.trazo(ci, pts, Color(1, 1, 1, 0.95), 8.0 * esc)
		if pl["operativa"]:
			UrbanoTrazo.trazo(ci, pts, color, 4.8 * esc)
		else:  # en construcción: trazo discontinuo
			UrbanoTrazo.discontinua(ci, pts, color, 4.8 * esc, 10.0 * esc, 7.0 * esc)
		var est: PackedVector2Array = pl["est"].duplicate()
		for am in pl["amplia"]:
			UrbanoTrazo.trazo(ci, am[0], Color(1, 1, 1, 0.95), 8.0 * esc)
			UrbanoTrazo.discontinua(ci, am[0], color, 4.8 * esc, 10.0 * esc, 7.0 * esc)
			est.append_array(am[1])
		var r := 4.4 if intermedias else 3.2  # alejado, más chicas: con muchas líneas se fundían en una cadena de puntos
		for e in est:
			mias.append_array([[e, r * esc, color.darkened(0.25)], [e, (r - 1.6) * esc, Color.WHITE]])
	UrbanoTrazo.circulos(ci, mias)
	var puntos: Array = []  # todas las estaciones en una sola llamada de dibujo (antes 2 por estación)
	for i in range(c["estaciones"].size()):
		var lineas: Array = c["est_lineas"][i]
		var visibles := 0
		for lid in lineas:
			if not ocultas.has(lid):
				visibles += 1
		if not lineas.is_empty() and visibles == 0:
			continue
		var p: Vector2 = c["estaciones"][i]
		if lineas.size() > 1:  # combinación: círculo más grande con anillo oscuro
			puntos.append_array([[p, 5.4 * esc, Tema.TINTA], [p, 3.8 * esc, Color.WHITE]])
		elif intermedias:
			puntos.append_array([[p, 3.4 * esc, Tema.TINTA], [p, 2.2 * esc, Color.WHITE]])
	UrbanoTrazo.circulos(ci, puntos)


static func linea_en(pos: Vector2, tam: Vector2, margen: Vector2, umbral: float = 14.0) -> String:
	## Id de la línea visible de Metro más cercana al punto tocado (dentro del umbral en px) o "" si no hay.
	var c := preparar(tam, margen)
	var mejor := umbral
	var res := ""
	for pl in _propias_px(c):
		var pp: PackedVector2Array = pl["pts"]
		for i in range(pp.size() - 1):
			var qq := Geometry2D.get_closest_point_to_segment(pos, pp[i], pp[i + 1])
			if qq.distance_to(pos) < mejor:
				mejor = qq.distance_to(pos)
				res = String(pl["id"])
	for l in c.get("metro", []):
		if ocultas.has(l["id"]):
			continue
		var seg: PackedVector2Array = l["seg"]
		for i in range(0, seg.size() - 1, 2):
			var q := Geometry2D.get_closest_point_to_segment(pos, seg[i], seg[i + 1])
			var d := q.distance_to(pos)
			if d < mejor:
				mejor = d
				res = l["id"]
	return res


static func estacion_en(pos: Vector2, tam: Vector2, margen: Vector2, umbral: float = 14.0) -> Dictionary:
	## Estación visible más cercana al punto (px locales): {"n": nombre, "l": [líneas], "p": posición local} o {} si no hay.
	var c := preparar(tam, margen)
	var mejor := umbral
	var res: Dictionary = {}
	var puntos: Array = []  # todas las estaciones en una sola llamada de dibujo (antes 2 por estación)
	for i in range(c["estaciones"].size()):
		var lineas: Array = c["est_lineas"][i]
		var visibles: Array = []
		for lid in lineas:
			if not ocultas.has(lid):
				visibles.append(lid)
		if visibles.is_empty():
			continue
		var d := (c["estaciones"][i] as Vector2).distance_to(pos)
		if d < mejor:
			mejor = d
			res = {"n": c["est_nombres"][i], "l": lineas, "p": c["estaciones"][i]}
	for pl in _propias_px(c):  # estaciones de las líneas del jugador (con el nombre que les puso)
		for i in range(pl["est"].size()):
			var d2 := (pl["est"][i] as Vector2).distance_to(pos)
			if d2 < mejor:
				mejor = d2
				res = {"n": String(pl["nombres"][i]) if i < pl["nombres"].size() else Idioma.t("Estación %d") % (i + 1), "l": [pl["id"]], "p": pl["est"][i]}
	return res


static func color_linea(id: String) -> Color:
	for l in ids_lineas():
		if l["id"] == id:
			return l["color"]
	return Tema.TINTA


static func solo_linea(id: String) -> void:
	## Deja visible únicamente esta línea (enfoque rápido).
	ocultas.clear()
	for l in ids_lineas():
		if l["id"] != id:
			ocultas[l["id"]] = true
