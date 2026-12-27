class_name RecorridoObra3D
extends RecorridoMapa3D
## Recorrido de inauguración de una línea hecha por el jugador (dueño, 26-dic-2026: «este modelo será el único de la inauguración,
## pero la idea es que se construya en base a lo real hecho por el usuario»: su trazado, los nombres de sus estaciones, los baños,
## el tipo de obra y el presupuesto, y las líneas ya inauguradas se ven en las siguientes). Estilo tomado del video de la Línea 9
## que mandó el dueño (sin copiar imágenes, marcas ni música): mapa claro con relieve, parques y comunas, líneas existentes con su
## número, la línea nueva que crece mientras la cámara la sigue y, al final, la vista entera con un tren que la recorre.
## No reemplaza ComiteMapa3D (el mapa de lo construido sigue igual): solo cambia lo que se dibuja en esta vista. Solo presentación.
## Los letreros (estaciones, números de línea, comunas, título y ficha) los dibuja RecorridoCapa encima, en 2D.

const ALTURA_VUELO := 30.0  # unidades 3D sobre el trazado (1 unidad = 100 m; relieve ×1,8)
const ATRAS := 15.0  # la cámara va detrás del punto de la línea que mira (más cerca y más empinada: menos cielo al fondo)
const ADELANTE := 0.05  # fracción del recorrido que la cámara mira (y que la línea va dibujada) por delante
const T_ENTRADA := 0.11  # ritmo del video de referencia (37 s): ~4 s de ciudad y bajada, ~25 s siguiendo la línea, ~8 s de vista final
const T_SALIDA := 0.76  # desde aquí la cámara sube a la vista entera
const T_TREN := 0.86  # desde aquí un tren recorre la línea, ya terminada
const ALTO_VIADUCTO := 3.0  # exagerado, como el relieve, para que el viaducto se note desde arriba
const MARGEN_DATOS := 2.0  # unidades (200 m) de terreno sin calles que se aceptan al borde de la vista
const FOV := 58.0  # más abierto que el mapa del Comité (36): en pantalla vertical, 36 deja ver muy poco a los lados
const MIRA_DELANTE := 5.0  # unidades por delante del punto seguido que mira la cámara
const ANCHO_TREN := 1.5  # el vehículo, 1,5 veces el ancho de la línea: en proporción, y se distingue encima de ella
const TREN_EN_VISTA := 0.06  # en la vista final el vehículo mide esta fracción del alto visible (a 0,12 en vertical se veía como una mancha)

var titulo := ""
var subtitulo := ""
var color_linea := Color.WHITE
var ficha: Array[String] = []
var banos := -1
var mostrar_ficha := false
var detalle_cercano := true
var al_terminar: Callable
var tipo := "metro"  # metro | tren | tranvia | bus (RecorridoVehiculo)
var obstaculos := PackedVector3Array()  # puntos de líneas y estaciones que un nombre de calle no debe tapar (RecorridoCapa)

var _camino: Array[Vector3] = []  # recorrido principal (sin ida y vuelta), ya separado de las líneas con que corre junto
var _largos: Array[float] = []
var _segmentos: MultiMesh
var _uniones: MultiMesh
var _n_seg := 0
var _ramales: Array[Dictionary] = []  # {s, nodo, puntos}
var _estaciones_nuevas: Array[Dictionary] = []  # {s, rotulo, i, mm}
var _tren: Array[MeshInstance3D] = []
var _t := 0.0
var _duracion := 37.0
var _corriendo := false
var _altura := ALTURA_VUELO
var _camara := RecorridoCamara.new()
var _escala_tren := 1.0
var _vista_ciudad_pos: Vector3
var _vista_ciudad_mira: Vector3
var _vista_final_pos: Vector3
var _vista_final_mira: Vector3


func poner_linea(linea: Dictionary, color: Color, elevada: bool, previas: Array = [], info: Dictionary = {}, duracion := 37.0) -> void:
	## linea: registro de EstadoSimulacion.lineas_jugador (trazado, estaciones, nombres_estaciones, nombre). previas: líneas del
	## jugador ya inauguradas ({linea, color}), que se dibujan quietas. info: {subtitulo, ficha: Array[String], banos: int}.
	_auto = false
	_duracion = duracion
	_cam.fov = FOV
	for we in _vp.find_children("*", "WorldEnvironment", true, false):
		(we as WorldEnvironment).environment.background_color = Tema.CREMA  # si el cielo asoma en un giro, del color del mapa
	var traz: Array = linea.get("trazado", [])
	if traz.size() < 2:
		return
	titulo = String(linea.get("nombre", ""))
	subtitulo = String(info.get("subtitulo", ""))
	ficha.assign(info.get("ficha", []))
	banos = int(info.get("banos", -1))
	tipo = String(info.get("tipo", "metro"))
	color_linea = color
	rotulos.clear()
	var puntos: Array = traz.duplicate()
	for pv in previas:
		puntos.append_array(pv["linea"].get("trazado", []))
	var mn := Vector2(1, 1)
	var mx := Vector2.ZERO
	for q in puntos:
		mn = mn.min(Vector2(q[0], q[1]))
		mx = mx.max(Vector2(q[0], q[1]))
	var aspecto := size.x / size.y if size.y > 0.0 else 0.46
	var lado_m := (maxf((mx.x - mn.x) * REAL_W_M, (mx.y - mn.y) * REAL_H_M) * 1.9 + 5500.0) * maxf(1.25, aspecto * 1.2)  # que el mapa llene la vista final: en vertical quedaba una franja vacía arriba
	var tam := Vector2(lado_m / REAL_W_M, lado_m / REAL_H_M)
	_construir(Rect2((mn + mx) * 0.5 - tam * 0.5, tam))  # sin recortar al mapa: más allá del borde sigue el terreno, sin franja gris
	for h in _trazado_nodo.get_children():
		h.queue_free()
	var otras: Array[Vector3] = _metro_cerca.duplicate()
	for pv in previas:
		otras.append_array(_linea_quieta(pv["linea"], pv["color"]))
	var alto := ALTO_VIADUCTO if elevada else 0.55  # sobre las líneas existentes (0,2) y sus estaciones (hasta 0,44)
	_altura = ALTURA_VUELO * (0.5 if elevada else 1.0)  # el viaducto se ve de más cerca y más de lado, para que se noten los pilares
	var partes := RecorridoTrazado.sin_ida_y_vuelta(traz)
	var base: Array[Vector3] = []
	var prin: Array = partes["principal"]
	var indice_prin: Array[int] = []  # dónde quedó cada punto original del recorrido principal entre los puntos densificados
	for k in range(prin.size()):  # puntos cada ~50 m: la separación y el relieve se aplican también a mitad de cada tramo
		var a := _pos(prin[k], alto)
		if k > 0:
			var prev := base[-1]
			var pasos := ceili(prev.distance_to(a) / 0.5)
			for j in range(1, pasos):
				var u := float(j) / pasos
				var q := [lerpf(float(prin[k - 1][0]), float(prin[k][0]), u), lerpf(float(prin[k - 1][1]), float(prin[k][1]), u)]
				base.append(_pos(q, alto))
		indice_prin.append(base.size())
		base.append(a)
	var corr := RecorridoTrazado.separacion(base, otras, (ANCHO_EXISTENTE + ANCHO_NUEVA) * 0.6 * _lod, (ANCHO_EXISTENTE + ANCHO_NUEVA) * 0.62 * _lod)
	_camino.clear()
	_largos.clear()
	var acum := 0.0
	for k in range(base.size()):
		var p := base[k] + corr[k]
		if k > 0:
			acum += p.distance_to(_camino[k - 1])
		_camino.append(p)
		_largos.append(acum)
	var ancho := ANCHO_NUEVA * _lod
	var grueso := 0.25 * _lod if elevada else 0.02
	var mat := _material(color, 0.25)
	mat.no_depth_test = false  # con profundidad: sus estaciones y el tren van encima, y queda sobre las líneas viejas por altura
	mat.render_priority = 0
	var tramos: Array[Transform3D] = []
	for k in range(_camino.size() - 1):
		tramos.append(_tramo(_camino[k], _camino[k + 1], ancho, grueso))
	var nodo_seg := _multi(tramos, mat, [], not elevada)  # subterránea: cinta plana como las demás; viaducto: con alto
	_segmentos = nodo_seg.multimesh
	_n_seg = tramos.size()
	_trazado_nodo.add_child(nodo_seg)
	var nodo_uni := _discos(_camino, ancho * 0.5, maxf(grueso, 0.02), mat)
	_uniones = nodo_uni.multimesh
	_trazado_nodo.add_child(nodo_uni)
	_ramales_de(partes, indice_prin, corr, alto, ancho, grueso, mat)
	if elevada:
		_pilares(traz)
	_estaciones_de(linea, previas)
	_vistas(previas)
	var d_ini := _vista_ciudad_mira - _vista_ciudad_pos
	var d_fin := _vista_final_mira - _vista_final_pos
	_camara.preparar(_en, _largos[-1], atan2(d_ini.x, d_ini.z) if Vector2(d_ini.x, d_ini.z).length() > 0.01 else PI, atan2(d_fin.x, d_fin.z))
	var esq := _xz([0.0, 0.0])  # los datos del mapa en el mundo; un poco de terreno vacío en el borde se tolera
	_camara.preparar_borde(ATRAS, _altura, MIRA_DELANTE, Rect2(esq, _xz([1.0, 1.0]) - esq).abs().grow(MARGEN_DATOS), size.x / maxf(size.y, 1.0), FOV)
	var alto_final := _vista_final_pos.distance_to(_vista_final_mira) * 2.0 * tan(deg_to_rad(FOV) * 0.5)
	var coches := RecorridoVehiculo.largo_coche(tipo) * float(RecorridoVehiculo.FORMAS.get(tipo, RecorridoVehiculo.FORMAS["metro"])["coches"]) * _lod
	_escala_tren = minf(maxf(1.0, alto_final * TREN_EN_VISTA / coches), 0.4 * _largos[-1] / maxf(coches, 0.001))  # en una línea corta, a lo más el 40 % de ella
	_tren = RecorridoVehiculo.armar(_trazado_nodo, tipo, color, _lod * _escala_tren, _material, ANCHO_NUEVA * _lod * ANCHO_TREN)
	obstaculos.clear()
	for k in range(_camino.size() - 1):  # la línea nueva cada ~50 m: una etiqueta no la tapa entre dos puntos
		var pasos := maxi(1, ceili(_camino[k].distance_to(_camino[k + 1]) / 0.5))
		for j in range(pasos):
			obstaculos.append(_camino[k].lerp(_camino[k + 1], float(j) / pasos))
	for k in range(0, otras.size(), 3):
		obstaculos.append(otras[k])
	obstaculos.append_array(PackedVector3Array(_est_existentes))
	for e in _estaciones_nuevas:
		obstaculos.append(e["rotulo"]["p"])
	ir_a(0.0)


func _ramales_de(partes: Dictionary, indice_prin: Array[int], corr: Array[Vector3], alto: float, ancho: float, grueso: float, mat: Material) -> void:
	_ramales.clear()
	for r in partes["ramales"]:
		var ancla := indice_prin[clampi(int(r["ancla"]), 0, indice_prin.size() - 1)]
		var pts: Array[Vector3] = []
		for q in r["puntos"]:
			pts.append(_pos(q, alto) + corr[ancla])
		var tr: Array[Transform3D] = []
		for k in range(pts.size() - 1):
			tr.append(_tramo(pts[k], pts[k + 1], ancho, grueso))
		var n := Node3D.new()
		n.add_child(_multi(tr, mat, [], grueso <= 0.02))
		n.add_child(_discos(pts, ancho * 0.5, maxf(grueso, 0.02), mat))
		n.visible = false
		_trazado_nodo.add_child(n)
		_ramales.append({"s": _largos[ancla] / maxf(_largos[-1], 0.001), "nodo": n, "puntos": pts})


func _pilares(traz: Array) -> void:
	var pil: Array[Transform3D] = []
	var d := 0.0
	while d < _largos[-1]:
		var p := _en(d / _largos[-1])
		var suelo := _alto(_centro.x + p.x * M_POR_U / REAL_W_M, _centro.y + p.z * M_POR_U / REAL_H_M)
		var h := p.y - suelo
		pil.append(Transform3D(Basis().scaled(Vector3(0.4 * _lod, h, 0.4 * _lod)), Vector3(p.x, suelo + h * 0.5, p.z)))
		d += 4.0 * _lod
	_trazado_nodo.add_child(_multi(pil, _material(Tema.GRIS_CLARO)))
	var sombra: Array[Transform3D] = []  # la huella del viaducto en el suelo
	for k in range(traz.size() - 1):
		sombra.append(_tramo(_pos(traz[k], 0.1), _pos(traz[k + 1], 0.1), ANCHO_NUEVA * _lod, 0.02))
	_trazado_nodo.add_child(_multi(sombra, _material(Tema.BORDE_CLARO.darkened(0.25)), [], true))


func _linea_quieta(linea: Dictionary, color: Color) -> Array[Vector3]:
	## Una línea del jugador ya abierta: quieta, como parte de la ciudad, con su nombre. Devuelve sus puntos.
	var partes := RecorridoTrazado.sin_ida_y_vuelta(linea.get("trazado", []))
	var pts: Array[Vector3] = []
	for q in partes["principal"]:
		pts.append(_pos(q, 0.3))  # sobre las líneas de Metro (hasta 0,26)
	var tramos: Array[Transform3D] = []
	for k in range(pts.size() - 1):
		tramos.append(_tramo(pts[k], pts[k + 1], ANCHO_EXISTENTE * _lod, 0.02))
	var mat := _material(color)
	_trazado_nodo.add_child(_multi(tramos, mat, [], true))
	_trazado_nodo.add_child(_discos(pts, ANCHO_EXISTENTE * _lod * 0.5, 0.02, mat))
	var est: Array[Vector3] = []
	for p in linea.get("estaciones", []):
		est.append(_pos(p, 0.38))
	_trazado_nodo.add_child(_discos(est, 0.42 * _lod, 0.12, _material(Tema.CREMA)))  # hasta 0,44: bajo la línea nueva
	if not pts.is_empty():
		rotulos.append({"p": pts[pts.size() / 2], "texto": String(linea.get("nombre", "")), "tipo": "previa", "color": color, "visible": true})
	return pts


func _estaciones_de(linea: Dictionary, previas: Array) -> void:
	_estaciones_nuevas.clear()
	var existentes: Array = []
	for e in UrbanoBase.datos().get("estaciones", []):
		existentes.append({"p": e["p"], "l": e.get("l", [])})
	for pv in previas:  # las líneas del jugador ya abiertas también combinan
		for p in pv["linea"].get("estaciones", []):
			existentes.append({"p": p, "l": [String(pv["linea"].get("nombre", ""))], "color": pv["color"]})
	var nombres: Array = linea.get("nombres_estaciones", [])
	var ests: Array = linea.get("estaciones", [])
	var est_pos: Array[Vector3] = []
	var comb_pos: Array[Vector3] = []
	for i in range(ests.size()):
		var p: Array = ests[i]
		var combina: Array = []  # [{texto, color}] como los círculos con número de las combinaciones del video
		var destino: Array = []  # la estación existente más cercana con que combina: se une con un pasillo
		for e in existentes:
			if NombresEstacion.metros(p, e["p"]) >= NombresEstacion.COMBINA_M:  # la misma distancia con que el juego sugiere su nombre
				continue
			if destino.is_empty() or NombresEstacion.metros(p, e["p"]) < NombresEstacion.metros(p, destino):
				destino = e["p"]
			for id in e["l"]:
				var l := _linea_metro(String(id))
				if not l.is_empty() and UrbanoBase.abierta(l):
					combina.append({"texto": String(id).substr(1), "color": Color(String(l["color"]))})
				elif l.is_empty():
					combina.append({"texto": String(id), "color": e.get("color", Tema.GRIS_CLARO)})
		var vistos := {}
		var unicas: Array = []
		for c in combina:
			if not vistos.has(c["texto"]):
				vistos[c["texto"]] = true
				unicas.append(c)
		combina = unicas
		var cerca := _punto_cercano(_pos(p))
		(est_pos if combina.is_empty() else comb_pos).append(cerca[0] + Vector3(0, 0.15, 0))
		var nom := String(nombres[i]) if i < nombres.size() else "Estación %d" % (i + 1)
		var r := {"p": cerca[0], "texto": nom, "tipo": "estacion", "color": color_linea, "visible": false, "banos": banos, "combina": combina}
		rotulos.append(r)
		var pasillo: Node3D = null
		if not combina.is_empty() and not destino.is_empty():
			pasillo = _pasillo(cerca[0], _pos(destino, 0.3))
			if pasillo != null:
				_trazado_nodo.add_child(pasillo)
		_estaciones_nuevas.append({"s": cerca[1], "rotulo": r, "i": est_pos.size() - 1 if combina.is_empty() else comb_pos.size() - 1, "comb": not combina.is_empty(),
				"pasillo": pasillo})
	var nodo := _discos(est_pos, 0.62 * _lod, 0.3 * _lod, _material(Tema.CREMA))
	var nodo_c := _discos(comb_pos, 0.8 * _lod, 0.55 * _lod, _material(Tema.CREMA))  # combinación: más grande y con borde más grueso
	_trazado_nodo.add_child(nodo)
	_trazado_nodo.add_child(nodo_c)
	var aro := _discos(est_pos, 0.74 * _lod, 0.26 * _lod, _material(Tema.TINTA))  # borde oscuro: se despegan del fondo claro
	var aro_c := _discos(comb_pos, 1.02 * _lod, 0.5 * _lod, _material(Tema.TINTA))
	_trazado_nodo.add_child(aro)
	_trazado_nodo.add_child(aro_c)
	for e in _estaciones_nuevas:
		e["mm"] = nodo_c.multimesh if e["comb"] else nodo.multimesh
		e["aro"] = aro_c.multimesh if e["comb"] else aro.multimesh
		e["radio"] = 0.8 if e["comb"] else 0.62
		e["rotulo"]["radio"] = (1.02 if e["comb"] else 0.74) * _lod  # radio del aro en el mundo: la etiqueta se pone fuera de él
		e["alto"] = 0.45 if e["comb"] else 0.3


func _punto_cercano(q: Vector3) -> Array:
	## [punto del dibujo más cercano a q (en planta), fracción del recorrido en que la línea llega ahí].
	var mejor := INF
	var res: Array = [q, 0.0]
	for k in range(_camino.size()):
		var d := Vector2(_camino[k].x - q.x, _camino[k].z - q.z).length()
		if d < mejor:
			mejor = d
			res = [_camino[k], _largos[k] / maxf(_largos[-1], 0.001)]
	for r in _ramales:
		for p in r["puntos"]:
			var d := Vector2(p.x - q.x, p.z - q.z).length()
			if d < mejor:
				mejor = d
				res = [p, r["s"]]
	return res


func _vistas(previas: Array) -> void:
	## Vista de la ciudad (inicio) y vista final, que encuadra la línea entera y las del jugador ya abiertas, dejando sitio
	## arriba para el título y abajo para la ficha.
	var todos: Array[Vector3] = _camino.duplicate()
	for r in _ramales:
		todos.append_array(r["puntos"])
	var centro := Vector3.ZERO
	for p in _camino:
		centro += p
	centro /= _camino.size()
	_vista_ciudad_mira = centro
	_vista_ciudad_pos = centro + Vector3(0, _largos[-1] * 0.9, _largos[-1] * 0.05)
	for pv in previas:
		for q in pv["linea"].get("trazado", []):
			todos.append(_pos(q))
	var lo := todos[0]
	var hi := todos[0]
	for p in todos:
		lo = lo.min(p)
		hi = hi.max(p)
	var c := (lo + hi) * 0.5
	var aspecto := size.x / size.y if size.y > 0.0 else 0.46
	var tv := tan(deg_to_rad(FOV) * 0.5)
	var alto_vis := maxf((hi.z - lo.z) * 0.5 / (tv * 0.62), (hi.x - lo.x) * 0.5 / (tv * aspecto * 0.86)) * 1.08
	_vista_final_mira = c + Vector3(0, 0, (hi.z - lo.z) * 0.05)
	_vista_final_pos = _vista_final_mira + Vector3(0, alto_vis, alto_vis * 0.18)


func _en(s: float) -> Vector3:
	var objetivo := clampf(s, 0.0, 1.0) * _largos[-1]
	var i := _largos.bsearch(objetivo)
	if i <= 0:
		return _camino[0]
	if i >= _camino.size():
		return _camino[-1]
	var tramo := _largos[i] - _largos[i - 1]
	return _camino[i - 1].lerp(_camino[i], 0.0 if tramo <= 0.0 else (objetivo - _largos[i - 1]) / tramo)


func _seguir(s: float) -> Array:
	## [posición, mira] de la cámara que sigue la línea en la fracción s (RecorridoCamara: suavizada y sin giros bruscos).
	return _camara.en_borde(s, ATRAS, _altura, MIRA_DELANTE)


func ir_a(t: float) -> void:
	## Deja la escena en el instante t (0..1): sirve para reproducir y para grabar cuadro a cuadro.
	if _camino.size() < 2:
		return
	_t = clampf(t, 0.0, 1.0)
	var s := 0.0
	var pos: Vector3
	var mira: Vector3
	var giro := Quaternion.IDENTITY  # en las transiciones la cámara gira por el arco más corto (antes giraba hasta 100 °/s al subir)
	var con_giro := false
	if _t < T_ENTRADA:
		var u := smoothstep(0.0, 1.0, _t / T_ENTRADA)
		var c: Array = _seguir(0.0)
		pos = _vista_ciudad_pos.lerp(c[0], u)
		mira = _vista_ciudad_mira.lerp(c[1], u)
		giro = _mirar(_vista_ciudad_pos, _vista_ciudad_mira).slerp(_mirar(c[0], c[1]), u)
		con_giro = true
	elif _t < T_SALIDA:
		s = smoothstep(0.0, 1.0, (_t - T_ENTRADA) / (T_SALIDA - T_ENTRADA))
		var c: Array = _seguir(s)
		pos = c[0]
		mira = c[1]
	else:
		s = 1.0
		var u := smoothstep(0.0, 1.0, clampf((_t - T_SALIDA) / (T_TREN - T_SALIDA), 0.0, 1.0))
		var c: Array = _seguir(1.0)
		pos = (c[0] as Vector3).lerp(_vista_final_pos, u)
		mira = (c[1] as Vector3).lerp(_vista_final_mira, u)
		giro = _mirar(c[0], c[1]).slerp(_mirar(_vista_final_pos, _vista_final_mira), u)
		con_giro = true
	var punta := 0.0 if _t < T_ENTRADA else minf(1.0, s + ADELANTE)  # la línea avanza un poco delante de la cámara
	var n := mini(_largos.bsearch(punta * _largos[-1]), _n_seg)
	_segmentos.visible_instance_count = n
	_uniones.visible_instance_count = mini(n + 1, _camino.size()) if punta > 0.0 else 0
	for r in _ramales:
		(r["nodo"] as Node3D).visible = punta + 0.001 >= float(r["s"]) and punta > 0.0
	for e in _estaciones_nuevas:
		var llego := punta > 0.0 and punta + 0.002 >= float(e["s"])
		var i: int = e["i"]
		var mm: MultiMesh = e["mm"]
		var tr := mm.get_instance_transform(i)
		var radio: float = e["radio"]
		tr.basis = Basis().scaled(Vector3(radio, float(e["alto"]), radio) * _lod if llego else Vector3.ONE * 0.0001)  # oculta del todo hasta que llega la línea
		mm.set_instance_transform(i, tr)
		var am: MultiMesh = e["aro"]
		var ta := am.get_instance_transform(i)
		var borde := 0.22 if bool(e["comb"]) else 0.12
		ta.basis = Basis().scaled(Vector3(radio + borde, float(e["alto"]) - 0.04, radio + borde) * _lod if llego else Vector3.ONE * 0.0001)
		am.set_instance_transform(i, ta)
		e["rotulo"]["visible"] = llego
		if e["pasillo"] != null:
			(e["pasillo"] as Node3D).visible = llego
	_mover_tren()
	mostrar_ficha = _t >= T_SALIDA + 0.04
	detalle_cercano = _t < T_SALIDA  # nombres de estaciones existentes y lugares: solo de cerca, en la vista final sobran
	if con_giro:
		_cam.global_transform = Transform3D(Basis(giro), pos)
	else:
		_cam.look_at_from_position(pos, mira, Vector3.UP)
	_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE


static func _mirar(desde: Vector3, hacia: Vector3) -> Quaternion:
	return Basis.looking_at(hacia - desde, Vector3.UP).get_rotation_quaternion()


func _mover_tren() -> void:
	var u := clampf((_t - T_TREN) / (0.97 - T_TREN), -1.0, 1.0)  # llega a la última estación y se queda ahí
	var largo := RecorridoVehiculo.largo_coche(tipo) * _lod * _escala_tren / maxf(_largos[-1], 0.001)  # fracción del recorrido que ocupa un coche
	var ultima: float = 1.0 if _estaciones_nuevas.is_empty() else _estaciones_nuevas.reduce(func(m: float, e: Dictionary) -> float: return maxf(m, float(e["s"])), 0.0)
	var fin := maxf(ultima - (1.3 * _lod) / maxf(_largos[-1], 0.001) - largo * 0.5, largo * _tren.size())  # antes del aro de la última estación
	for k in range(_tren.size()):
		var v := _tren[k]
		var f := minf(u * (fin + largo * _tren.size()) - largo * k, fin - largo * k)
		v.visible = u >= 0.0 and f >= 0.0
		if v.visible:
			var a := _en(f)
			var b := _en(f + 0.004)
			if a.distance_to(b) > 0.001:
				var sobre := Vector3(0, ANCHO_NUEVA * _lod * ANCHO_TREN * 0.5 + 0.1, 0)
				v.look_at_from_position(a + sobre, b + sobre, Vector3.UP)


func empezar() -> void:
	## Reinicia la animación desde la vista de la ciudad.
	_t = 0.0
	_corriendo = true


func saltar() -> void:
	## Va directo al final: la línea entera y la vista final.
	ir_a(1.0)
	_corriendo = false
	if al_terminar.is_valid():
		al_terminar.call()


func _process(delta: float) -> void:
	if not _corriendo:
		return
	ir_a(_t + delta / _duracion)
	if _t >= 1.0:
		_corriendo = false
		if al_terminar.is_valid():
			al_terminar.call()


func pantalla(p: Vector3) -> Vector2:
	## Posición en pantalla (coordenadas globales) de un punto 3D, o INF si queda detrás de la cámara.
	if _cam.is_position_behind(p):
		return Vector2.INF
	var v := _cam.unproject_position(p)
	return get_global_transform() * (v * size / Vector2(_vp.size))
