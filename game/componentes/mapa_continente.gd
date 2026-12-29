class_name MapaContinente
extends Control
## Sudamérica en 2D (Natural Earth, mapa ilustrativo): cada país coloreado por su relación con Chile; las potencias van como íconos fuera del mapa.

signal pais_tocado(iso: String)
signal carta_soltada(idx: int, iso: String)  # §EE: carta de relaciones exteriores soltada sobre un país

var _geo: Dictionary = {}
var _vec: Dictionary = {}
var seleccion: String = ""
var relaciones: Dictionary = {}  # iso -> relación actual (base + eventos de la partida)
var pines: Dictionary = {}  # iso -> texto de la gestión exterior (PR-06: cartas de política exterior jugadas)
var tensiones: Dictionary = {}  # iso -> tensión con el vecino (MotorExterior, 15-dic-2026): anillo rojo desde «Tensión»
var rutas: Array[Dictionary] = []  # exportaciones por destino (RutasComercio); vacío: sin líneas
var _relieve: Texture2D  # se guarda: si no, se suelta al terminar de dibujar
var _tri: Dictionary = {}  # iso -> Array[PackedVector2Array] ya limpios
var margen_sup: float = 0.0  # alto de la franja de fichas exteriores (§EE), si hay
var ancho_lateral: float = 0.0  # formato horizontal: ancho del panel lateral (las potencias van ahí, no dibujadas)
var acepta_cartas: bool = false  # §EE: el panel escucha carta_soltada
const RELIEVE := "res://data/geo/relieve_sudamerica.png"  # sombreado real (tools/geo/relieve_sudamerica.py), sobre el color de cada país
## Capitales de los países que se dibujan (§FB, mejora #122): nombre, latitud, longitud, lado del rótulo (-1 izquierda,
## 1 derecha) y, si hace falta, cuánto baja el rótulo para no tocar a otro. Coordenadas reales (fuente: data/fuentes.json › capitales_sudamerica_2026); La Paz es la sede de gobierno de
## Bolivia (la capital constitucional es Sucre).
const CAPITALES := [
	["Santiago", -33.449, -70.669, -1], ["Lima", -12.046, -77.043, -1], ["La Paz", -16.495, -68.133, 1],
	["Buenos Aires", -34.604, -58.382, -1, 11.0], ["Montevideo", -34.901, -56.165, 1], ["Asunción", -25.264, -57.576, 1],
	["Brasilia", -15.794, -47.882, 1], ["Quito", -0.180, -78.468, -1], ["Bogotá", 4.711, -74.072, 1],
	["Caracas", 10.480, -66.904, 1], ["Georgetown", 6.801, -58.155, -1], ["Paramaribo", 5.852, -55.204, 1],
]


func cargar(geo: Dictionary, vecinos: Dictionary) -> void:
	_geo = geo
	_vec = vecinos
	_relieve = load(RELIEVE)
	for iso in geo["paises"].keys():
		var lista: Array[PackedVector2Array] = []
		for c in geo["paises"][iso]["contornos"]:
			var pv := PackedVector2Array()
			for p in c:
				pv.append(Vector2(float(p[0]), float(p[1])))
			for limpio in Geometry2D.offset_polygon(pv, 0.0):
				lista.append(limpio)
		_tri[iso] = lista
	queue_redraw()


func _area() -> Rect2:
	## Mapa a la izquierda y columna de potencias a la derecha; conserva la proporción. Con `ancho_lateral` (formato horizontal),
	## la columna es un panel aparte (LateralContinente) y el mapa se centra en el ancho que queda.
	var libre := size.x - ancho_lateral
	var ancho := libre * 0.72 if ancho_lateral <= 0.0 else libre - 24.0
	var alto := minf(size.y - 12.0 - margen_sup, ancho / float(_geo["ancho_rel"]))
	var ancho_real := alto * float(_geo["ancho_rel"])
	var x0 := 6.0 if ancho_lateral <= 0.0 else (libre - ancho_real) * 0.5
	return Rect2(Vector2(x0, margen_sup + (size.y - margen_sup - alto) * 0.5), Vector2(ancho_real, alto))


func poner_lateral(p: Control, ancho: float) -> void:
	## Formato horizontal: la columna de leyenda, potencias y vecinos ocupa el borde derecho del mapa.
	ancho_lateral = ancho
	add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	p.offset_left = -ancho
	p.offset_top = margen_sup + 4.0
	p.offset_bottom = -4.0
	queue_redraw()


func poner_fichas(f: Control) -> void:
	## Franja de cartas exteriores arriba del mapa (§EE «3 a»); el mapa se corre hacia abajo para no quedar tapado.
	add_child(f)
	f.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	f.offset_left = 6.0
	f.offset_right = -6.0
	margen_sup = 50.0 if f.visible else 0.0
	queue_redraw()


func _a_pantalla(p: Vector2, r: Rect2) -> Vector2:
	return r.position + Vector2(p.x / float(_geo["ancho_rel"]) * r.size.x, p.y * r.size.y)


func _draw() -> void:
	if _geo.is_empty():
		return
	var r := _area()
	var rel: Dictionary = _vec["paises"]
	RutasComercio.lineas(self, rutas, r)
	var bordes: Array = []  # los contornos van sobre el relieve
	for iso in _tri.keys():
		var col := Tema.color_aprobacion(float(relaciones.get(iso, rel.get(iso, {}).get("relacion", 50.0))))
		if iso == "CHL":
			col = Tema.ORO
		for pieza in _tri[iso]:
			var pts := PackedVector2Array()
			for p in pieza:
				pts.append(_a_pantalla(p, r))
			draw_colored_polygon(pts, col.darkened(0.15 if iso != seleccion else 0.0))
			pts.append(pts[0])
			bordes.append([pts, iso == seleccion])
	if _relieve != null:
		draw_texture_rect(_relieve, r, false)
	for b: Array in bordes:
		draw_polyline(b[0], Color(0.04, 0.13, 0.21) if not b[1] else Tema.CREMA, 1.2 if not b[1] else 2.2, true)
	var f := Tema.fuente_texto(600)
	_capitales(r, f)
	RutasComercio.rotulos(self, rutas, r, f)
	for iso in tensiones.keys():  # tensión alta con un vecino: anillo de alerta sobre el país (más grueso en crisis)
		if _tri.has(iso) and float(tensiones[iso]) >= 55.0:
			var c := _centro(String(iso), r) + Vector2(14.0, -16.0)  # al costado del centro: no tapa la capital
			draw_circle(c, 9.0, Tema.ROJO)
			draw_arc(c, 9.0, 0.0, TAU, 24, Tema.CREMA, 2.0 if float(tensiones[iso]) >= 75.0 else 1.0, true)
			draw_string(f, c + Vector2(-2.5, 4.5), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Tema.CREMA)
	for iso in pines.keys():  # pines internacionales: un alfiler oro sobre cada país con una gestión tuya
		if _tri.has(iso):
			_pin(_centro(String(iso), r))
	if ancho_lateral > 0.0:
		return
	var x := r.end.x + 14.0
	var y := 40.0
	draw_string(f, Vector2(x, y - 14.0), tr("Potencias"), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Tema.TEXTO_SUAVE)
	for pt in _vec["potencias"]:
		draw_circle(Vector2(x + 14.0, y + 12.0), 14.0, Tema.color_aprobacion(float(pt["relacion"])).darkened(0.1))
		var nom := Idioma.t(String(pt["nombre"]))
		var w := size.x - x - 36.0
		if f.get_string_size(nom, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x <= w:
			draw_string(f, Vector2(x + 34.0, y + 17.0), tr(nom), HORIZONTAL_ALIGNMENT_LEFT, w, 11, Tema.TEXTO)
		else:  # «Unión Europea» no cabe en una línea junto al círculo: va en dos en vez de cortarse
			draw_multiline_string(f, Vector2(x + 34.0, y + 10.0), tr(nom), HORIZONTAL_ALIGNMENT_LEFT, w, 11, 2, Tema.TEXTO)
		y += 56.0


func iso_en(pos: Vector2) -> String:
	## País bajo ese punto (coordenadas locales) o "".
	if _geo.is_empty():
		return ""
	var r := _area()
	for iso in _tri.keys():
		for pieza in _tri[iso]:
			var pts := PackedVector2Array()
			for p in pieza:
				pts.append(_a_pantalla(p, r))
			if Geometry2D.is_point_in_polygon(pos, pts):
				return String(iso)
	return ""


func _gui_input(ev: InputEvent) -> void:
	if not (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT):
		return
	var iso := iso_en(ev.position)
	if iso != "":
		seleccion = iso
		pais_tocado.emit(seleccion)
		queue_redraw()


func _can_drop_data(pos: Vector2, data: Variant) -> bool:
	## Solo cartas de relaciones exteriores (FichasExteriores) y sobre un país que no sea Chile; resalta el país bajo el dedo.
	if not (data is Dictionary and bool(data.get("carta_exterior", false)) and acepta_cartas):
		return false
	var iso := iso_en(pos)
	if iso != seleccion and iso != "":
		seleccion = iso
		queue_redraw()
	return iso != "" and iso != "CHL"


func _drop_data(pos: Vector2, data: Variant) -> void:
	carta_soltada.emit(int(data["idx"]), iso_en(pos))


func _centro(iso: String, r: Rect2) -> Vector2:
	## Centro (promedio de vértices) de la pieza más grande del país, en pantalla.
	var mayor := PackedVector2Array()
	for pieza in _tri[iso]:
		if pieza.size() > mayor.size():
			mayor = pieza
	var suma := Vector2.ZERO
	for p in mayor:
		suma += p
	return _a_pantalla(suma / float(maxi(mayor.size(), 1)), r)


func _pin(c: Vector2) -> void:
	## Alfiler: palo corto y cabeza oro con borde océano.
	draw_line(c, c - Vector2(0.0, 12.0), Tema.OCEANO, 2.0, true)
	draw_circle(c - Vector2(0.0, 15.0), 6.5, Tema.OCEANO)
	draw_circle(c - Vector2(0.0, 15.0), 5.0, Tema.ORO)


func punto_geo(lat: float, lon: float, r: Rect2) -> Vector2:
	## Latitud y longitud reales a pantalla, con la proyección de tools/geo/sudamerica.py (INF si el JSON no la trae).
	var pr: Dictionary = _geo.get("proy", {})
	if pr.is_empty():
		return Vector2.INF
	var alto := float(pr["alto"])
	return _a_pantalla(Vector2((lon * float(pr["coslat"]) - float(pr["x0"])) / alto, (float(pr["y1"]) - lat) / alto), r)


func _capitales(r: Rect2, f: Font) -> void:
	## Punto y nombre de cada capital (letra 10, con halo oscuro para leerse sobre cualquier color de país).
	for c: Array in CAPITALES:
		var p := punto_geo(float(c[1]), float(c[2]), r)
		if p == Vector2.INF:
			return
		draw_circle(p, 3.4, Tema.OCEANO)
		draw_circle(p, 2.2, Tema.CREMA)
		var nombre := String(c[0])
		var w := f.get_string_size(nombre, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var en := Vector2(p.x + 6.0 if int(c[3]) > 0 else p.x - 6.0 - w, p.y + 3.5 + (float(c[4]) if c.size() > 4 else 0.0))
		draw_string_outline(f, en, nombre, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, 3, Color(Tema.OCEANO, 0.85))
		draw_string(f, en, tr(nombre), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Tema.CREMA)
