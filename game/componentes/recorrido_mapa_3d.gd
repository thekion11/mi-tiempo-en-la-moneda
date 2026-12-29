class_name RecorridoMapa3D
extends ComiteMapa3D
## Mapa claro de la inauguración de una línea (base de RecorridoObra3D): relieve, parques, calles, río, el Metro abierto a la fecha
## de la partida con su número, y las comunas. Estilo del video de la Línea 9 que mandó el dueño. No cambia ComiteMapa3D ni el mapa
## de lo construido: solo redefine qué se dibuja en esta vista. Los letreros (rotulos) los dibuja RecorridoCapa encima, en 2D.

const ANCHO_NUEVA := 0.42
const ANCHO_EXISTENTE := 0.45
const ALTO_EXISTENTE := 0.2  # líneas existentes sobre las calles (hasta 0,07) sin tocarlas: a 0,12 las calles las atravesaban
const BAJA_RELIEVE := 1.0  # unidades bajo las calles y líneas (que siguen el alto exacto de cada punto)
const CERRO_SUAVE_M := 900.0  # metros sobre el mar desde los que el relieve se aplana (los cerros de la ciudad quedan enteros)
const APLANA_CORDILLERA := 0.1
var rotulos: Array[Dictionary] = []  # {p: Vector3, texto, tipo: estacion|linea|previa|comuna|calle|existente|lugar, color, visible, banos, combina}
var _est_existentes: Array[Vector3] = []  # estaciones abiertas dibujadas (para que los nombres de calle no las tapen)
var comunas: Array[Label3D] = []  # nombres en el suelo: RecorridoObra3D los gira con la cámara para que nunca se lean al revés
const COMUNA_ALTO := 2.4  # alto de las letras del nombre de comuna en el suelo (unidades: 240 m)
var grosor := RecorridoGrosor.new()  # ancho de líneas y estaciones que sigue a la cámara (1 de cerca, grosor_final de lejos)
var grosor_final := 1.0
var otras_lineas: Array[Vector3] = []  # puntos (cada ~30 m) del Metro abierto y de las líneas previas del jugador  # el de antes (_lod): las líneas se leen en la vista de la ciudad y en la final
var cerca_ruta: Array = []  # trazado de la línea nueva (0..1): junto a ella se dibujan todas las calles, aunque la ciudad sea grande
const CELDA := 0.025  # ~650 m: con las vecinas, una franja de ~2 km a cada lado de la línea nueva
var _celdas := {}
var _metro_cerca: Array[Vector3] = []  # puntos de las líneas existentes, para separar la nueva cuando corre encima


func _tramo(a: Vector3, b: Vector3, ancho: float, alto: float) -> Transform3D:
	## Como en ComiteMapa3D, pero escalando en los ejes del propio tramo (scaled_local): con scaled, que escala en los ejes del
	## mundo, un tramo en diagonal queda torcido como un rombo y la línea se ve cortada en pedazos.
	var dir := b - a
	if dir.length() < 0.0005:
		return Transform3D(Basis().scaled(Vector3(0.0001, 0.0001, 0.0001)), a)
	return Transform3D(Basis.looking_at(dir.normalized(), Vector3.UP).scaled_local(Vector3(ancho, alto, dir.length())), (a + b) * 0.5)


func _discos(puntos: Array[Vector3], radio: float, alto: float, material: Material) -> MultiMeshInstance3D:
	## Uniones redondas entre tramos (sin ellas, en cada curva quedan cortes y puntas) y estaciones.
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var cil := CylinderMesh.new()
	cil.top_radius = 1.0
	cil.bottom_radius = 1.0
	cil.height = 1.0
	cil.radial_segments = 32  # con 16 un andén grande se veía octágono
	cil.rings = 1
	mm.mesh = cil
	mm.instance_count = puntos.size()
	for k in range(puntos.size()):
		mm.set_instance_transform(k, Transform3D(Basis().scaled(Vector3(radio, alto, radio)), puntos[k]))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = material
	return mi


func _construir(ventana: Rect2) -> void:
	## Mapa claro: relieve, parques, calles, río y el Metro abierto a la fecha de la partida, sin edificios.
	if _escena != null:
		_escena.queue_free()
	_escena = Node3D.new()
	_raiz.add_child(_escena)
	comunas.clear()
	_ventana = ventana
	_centro = ventana.get_center()
	_base_m = UrbanoBase.elevacion_m(_centro.x, _centro.y)
	var d := UrbanoBase.datos()
	var dim_km := maxf(ventana.size.x * REAL_W_M, ventana.size.y * REAL_H_M) / 1000.0
	grosor.olvidar()
	grosor_final = clampf(dim_km / 6.0, 1.0, 2.4)
	_lod = 1.0  # medidas reales en la geometría; el sombreador las ensancha de lejos (RecorridoGrosor)
	_escena.add_child(_relieve())
	_escena.add_child(_parques(d.get("parques", [])))
	_marcar_ruta()
	var max_cl := 4 if dim_km <= 14.0 else (3 if dim_km <= 22.0 else 2)  # más calles que el mapa del Comité: el video muestra la trama
	var anchos := [0.34, 0.26, 0.2, 0.14, 0.1]  # autopista, troncal, avenida, calle, pasaje
	var por_clase: Array = [[], [], [], [], []]
	for k in d.get("calles", []):
		var cl := clampi(int(k["c"]), 0, 4)
		var lejos := cl > max_cl  # calle chica en una ciudad grande: solo cerca de la línea nueva, donde baja la cámara
		if lejos and _celdas.is_empty():
			continue
		var pl: Array = k["p"]
		for i in range(pl.size() - 1):
			if lejos and not _celdas.has(Vector2i(floori(float(pl[i][0]) / CELDA), floori(float(pl[i][1]) / CELDA))):
				continue
			if _en_ventana(pl[i]) or _en_ventana(pl[i + 1]):
				(por_clase[cl] as Array).append(_tramo(_pos(pl[i], 0.04 + 0.004 * (4 - cl)), _pos(pl[i + 1], 0.04 + 0.004 * (4 - cl)), anchos[cl] * _lod, 0.02))
	for cl in range(5):
		var tr: Array[Transform3D] = []
		tr.assign(por_clase[cl])
		if not tr.is_empty():
			_escena.add_child(_multi(tr, grosor.material(Tema.BORDE_CLARO.darkened(0.16 if cl <= 1 else 0.08), false), [], true))  # trama visible, no pálida
	var rio: Array[Transform3D] = []
	for pl in d.get("rio", []):
		for i in range(pl.size() - 1):
			if _en_ventana(pl[i]) or _en_ventana(pl[i + 1]):
				rio.append(_tramo(_pos(pl[i], 0.05), _pos(pl[i + 1], 0.05), 0.5 * _lod, 0.04))
	_escena.add_child(_multi(rio, grosor.material(Tema.CELESTE.lightened(0.35), false), [], true))
	_metro_existente(d)
	_nombres_calles(d)
	_distancia = maxf(ventana.size.x * REAL_W_M, ventana.size.y * REAL_H_M) / M_POR_U * 1.05


func _relieve() -> MeshInstance3D:
	## El terreno de ComiteMapa3D, en tonos claros: claro en el llano y beige en los cerros, como en el video de referencia.
	var mi := _terreno()
	var arr: Array = (mi.mesh as ArrayMesh).surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var c := PackedColorArray()
	c.resize(v.size())
	var techo := (CERRO_SUAVE_M - _base_m) / M_POR_U * EXAG_RELIEVE - 0.03  # alto 3D desde el que la cordillera se aplana
	for i in range(v.size()):
		var alto_m := (v[i].y + 0.03) / EXAG_RELIEVE * M_POR_U + _base_m
		c[i] = Tema.CREMA.lerp(Tema.BORDE_CLARO, 0.7 * clampf((alto_m - 650.0) / 600.0, 0.0, 1.0))  # cerros apenas beige: sin la mancha café de la cordillera
		if v[i].y > techo:  # la cordillera sube suave: a todo su alto era un muro con una sombra dura en el borde del mapa
			v[i].y = techo + (v[i].y - techo) * APLANA_CORDILLERA
		v[i].y -= BAJA_RELIEVE  # la malla es más gruesa que el alto de cada punto: junto al Mapocho tapaba calles y líneas de cerca
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_COLOR] = c
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var st := SurfaceTool.new()  # normales de nuevo, con el alto aplanado
	st.create_from(m, 0)
	st.generate_normals()
	mi.mesh = st.commit()
	return mi


func _parques(lista: Array) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hay := false
	for pl in lista:
		var poli := PackedVector2Array()
		var dentro := false
		for q in pl:
			poli.append(_xz(q))
			dentro = dentro or _en_ventana(q)
		if not dentro or poli.size() < 3:
			continue
		var tri := Geometry2D.triangulate_polygon(poli)
		for i in tri:
			st.add_vertex(_pos(pl[i], 0.03))
			hay = true
	var mi := MeshInstance3D.new()
	if hay:
		st.generate_normals()
		mi.mesh = st.commit()
	mi.material_override = _material(Tema.SUBE.lerp(Tema.FONDO_CLARO, 0.55))
	return mi


func _metro_existente(d: Dictionary) -> void:
	## Solo las líneas abiertas a la fecha de la partida (misma regla que el mapa urbano: L7, L8 y L9 según su apertura estimada).
	var abiertas := {}
	var metro: Array[Transform3D] = []
	var col_m: Array[Color] = []
	_metro_cerca.clear()
	for l in d.get("metro", []):
		if not UrbanoBase.abierta(l):
			continue
		abiertas[String(l["id"])] = true
		var mejor := Vector3.INF
		var uni: Array[Vector3] = []
		for via in l["vias"]:
			for i in range(via.size() - 1):
				if _en_ventana(via[i]) or _en_ventana(via[i + 1]):
					var a := _pos(via[i], ALTO_EXISTENTE)
					metro.append(_tramo(a, _pos(via[i + 1], ALTO_EXISTENTE), ANCHO_EXISTENTE * _lod, 0.12))
					col_m.append(Color(String(l["color"])))
					uni.append(a)
					var b := _pos(via[i + 1], ALTO_EXISTENTE)
					var pasos := maxi(1, ceili(a.distance_to(b) / 0.3))  # puntos cada ~30 m para medir bien la cercanía
					for k in range(pasos):
						_metro_cerca.append(a.lerp(b, float(k) / pasos))
					if Vector2(a.x, a.z).length() < Vector2(mejor.x, mejor.z).length():
						mejor = a
		_escena.add_child(_discos(uni, ANCHO_EXISTENTE * _lod * 0.5, 0.02, grosor.material(Color(String(l["color"])), true, 0.0, false, "previa")))
		if mejor != Vector3.INF:  # el número, sobre su propia línea: el punto más central y otros a lo largo de ella, si ese está ocupado
			rotulos.append({"p": mejor, "texto": String(l["id"]).substr(1), "tipo": "linea", "color": Color(String(l["color"])), "visible": true,
					"cands": [mejor] + RecorridoTrazado.repartidos(uni, 6.0)})
	_escena.add_child(_multi(metro, grosor.material(Color.WHITE, false, 0.0, true, "previa"), col_m, true))
	var est: Array[Vector3] = []
	var por_color := {}  # como en el video: el cuerpo de la estación del color de su línea; las combinaciones, negras y más grandes
	var comb: Array[Vector3] = []
	for e in d.get("estaciones", []):
		var suyas: Array = e.get("l", []).filter(func(id: Variant) -> bool: return abiertas.has(String(id)))
		if not suyas.is_empty() and _en_ventana(e["p"]):
			est.append(_pos(e["p"], 0.3))
			if suyas.size() > 1:
				comb.append(est[-1])
			else:
				var c := Color(String(_linea_metro(String(suyas[0])).get("color", "#888888")))
				if not por_color.has(c):
					por_color[c] = Array([], TYPE_VECTOR3, "", null)
				por_color[c].append(est[-1])
			rotulos.append({"p": _pos(e["p"], 0.3), "texto": String(e["n"]), "tipo": "existente", "color": Tema.GRIS_CLARO, "visible": true})
	for l in d.get("lugares", []):  # lugares conocidos (Cementerio General, Mercado Central…): detalle en el seguimiento
		if _en_ventana(l["p"]):
			rotulos.append({"p": _pos(l["p"], 0.05), "texto": String(l["n"]), "tipo": "lugar", "color": Tema.GRIS_CLARO, "visible": true})
			if String(l["n"]).begins_with("Parque") or String(l["n"]).begins_with("Cerro"):  # como en el video: el parque con su nombre en el pasto
				comunas.append(_en_suelo(String(l["n"]), _pos(l["p"], 0.05), COMUNA_ALTO * 0.4, Tema.SUBE.darkened(0.45)))
	_est_existentes = est
	for c in por_color:  # alto fijo (hasta 0,38): no asoman sobre la línea nueva
		_escena.add_child(_discos(por_color[c], 0.34 * _lod, 0.16, grosor.material((c as Color).darkened(0.25), true)))
	_escena.add_child(_discos(comb, 0.46 * _lod, 0.18, grosor.material(Tema.TINTA, true)))
	_escena.add_child(_discos(est, 0.27 * _lod, 0.2, grosor.material(Tema.CREMA, true)))
	var bb: Array = d.get("bbox", [-70.8, -33.57, -70.52, -33.38])
	for c in RecorridoTrazado.COMUNAS:
		var q := [(float(c[2]) - float(bb[0])) / (float(bb[2]) - float(bb[0])), (float(bb[3]) - float(c[1])) / (float(bb[3]) - float(bb[1]))]
		if _en_ventana(q):  # como en el video: el nombre grande, escrito en el suelo, que se ve en perspectiva al bajar
			comunas.append(_en_suelo(String(c[0]).to_upper(), _pos(q, 0.04), COMUNA_ALTO, Tema.CREMA.lerp(Tema.GRIS_CLARO, 0.35)))


func girar_comunas(cam: Camera3D) -> void:
	## Los nombres tendidos en el suelo (comunas y parques), con la parte de arriba hacia donde mira la cámara; de cerca, tenues (en
	## la toma baja las letras gigantes tapaban la escena).
	for et in comunas:
		if is_instance_valid(et):
			et.rotation.y = cam.global_rotation.y
			et.modulate.a = clampf((cam.global_position.y - et.position.y) / 25.0, 0.2, 1.0)


func _en_suelo(texto: String, p: Vector3, alto: float, color: Color) -> Label3D:
	## Un nombre tendido en el suelo (comuna o parque); RecorridoObra3D lo gira con la cámara para que nunca se lea al revés.
	var et := Label3D.new()
	et.text = texto
	et.font_size = 64
	et.pixel_size = alto / 64.0
	et.outline_size = 0
	et.modulate = color
	et.render_priority = -20  # antes que las líneas y las calles (transparentes): quedan encima del nombre, como en el video
	et.shaded = false
	et.rotation_degrees.x = -90.0
	et.position = p
	_escena.add_child(et)
	return et


func _marcar_ruta() -> void:
	## Las celdas (y sus vecinas) por donde pasa la línea nueva, cada ~100 m del trazado.
	_celdas.clear()
	for i in range(cerca_ruta.size() - 1):
		var a := Vector2(float(cerca_ruta[i][0]), float(cerca_ruta[i][1]))
		var b := Vector2(float(cerca_ruta[i + 1][0]), float(cerca_ruta[i + 1][1]))
		var n := ceili(a.distance_to(b) / 0.004) + 1
		for k in range(n + 1):
			var q := a.lerp(b, float(k) / n)
			for dx in range(-1, 2):
				for dy in range(-1, 2):
					_celdas[Vector2i(floori(q.x / CELDA) + dx, floori(q.y / CELDA) + dy)] = true


func _nombres_calles(d: Dictionary) -> void:
	## Nombres de avenidas (data/geo/nombres_calles.json, de OpenStreetMap por nombre, ODbL como el resto del mapa): cada punto se
	## pega a la calle del juego más cercana y el letrero va a lo largo de ella (lo dibuja RecorridoCapa, sin tapar estaciones).
	var crudo: Variant = Datos.leer_json("res://data/geo/nombres_calles.json")
	if not crudo is Dictionary:
		return
	for c in crudo.get("calles", []):
		var nombre := String(c["n"]).replace("Avenida Libertador Bernardo O'Higgins", "Alameda").replace("Avenida ", "Av. ")
		for punto in c.get("puntos", []):
			var q: Array = punto["p"]
			if not _en_ventana(q):
				continue
			var mejor := INF
			var dir := Vector2.RIGHT
			for k in d.get("calles", []):
				var pl: Array = k["p"]
				for i in range(pl.size() - 1):
					var a := Vector2(pl[i][0], pl[i][1])
					var b := Vector2(pl[i + 1][0], pl[i + 1][1])
					var dist := Geometry2D.get_closest_point_to_segment(Vector2(q[0], q[1]), a, b).distance_to(Vector2(q[0], q[1]))
					if dist < mejor and a.distance_to(b) > 0.00005:
						mejor = dist
						dir = (b - a).normalized()
			var p2 := [float(q[0]) + dir.x * 0.002, float(q[1]) + dir.y * 0.002]
			rotulos.append({"p": _pos(q, 0.05), "q": _pos(p2, 0.05), "texto": nombre, "tipo": "calle", "color": Tema.GRIS_CLARO, "visible": true})


func alta_calidad() -> void:
	## Para grabar: suavizado 4× fijo. En el juego va 2× y VigiaCalidad lo apaga si el teléfono no sostiene 45 cuadros por
	## segundo. Las sombras y el FXAA se probaron y se descartaron: con el renderizador de
	## compatibilidad lavaban los colores y borraban las calles.
	_vp.msaa_3d = Viewport.MSAA_4X
	for c in get_children():  # sin el vigía: al grabar cuadro a cuadro los FPS son bajos y apagaba el suavizado a los 2 s
		if c is VigiaCalidad:
			c.queue_free()


func _linea_metro(id: String) -> Dictionary:
	for l in UrbanoBase.datos().get("metro", []):
		if String(l["id"]) == id:
			return l
	return {}
