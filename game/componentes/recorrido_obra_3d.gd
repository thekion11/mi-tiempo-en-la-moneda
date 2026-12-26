class_name RecorridoObra3D
extends ComiteMapa3D
## Recorrido de inauguración de una línea hecha por el jugador (dueño, 26-dic-2026: «este modelo será el único de la inauguración,
## pero la idea es que se construya en base a lo real hecho por el usuario»: su trazado, los nombres de sus estaciones, los baños,
## el tipo de obra y el presupuesto, y las líneas ya inauguradas se ven en las siguientes). Estilo tomado del video de la Línea 9
## de Metro que mandó el dueño (sin copiar imágenes, marcas ni música): mapa claro sin edificios, calles grises, líneas existentes
## como cintas de color con estaciones cilíndricas, la línea nueva que crece mientras la cámara la sigue y, al final, la vista entera.
## No reemplaza ComiteMapa3D (el mapa de lo construido sigue igual): solo cambia lo que se dibuja en esta vista. Solo presentación.

const ALTURA_VUELO := 24.0  # unidades 3D sobre el trazado (con el relieve exagerado ×1,8)
const ATRAS := 16.0  # la cámara va detrás del punto de la línea que mira
const ADELANTE := 0.05  # fracción del recorrido que la cámara mira por delante
const T_ENTRADA := 0.13  # parte del tiempo en bajar desde la vista de la ciudad a la primera estación
const T_SALIDA := 0.84  # desde aquí, la cámara sube y se aleja para ver la línea entera
const ALTO_VIADUCTO := 3.0  # exagerado, como el relieve, para que el viaducto se note desde arriba
const FOV := 58.0  # más abierto que el mapa del Comité (36): en pantalla vertical, 36 deja ver muy poco a los lados
const CERCA_COMBINACION := 0.004  # distancia (normalizada, ~100 m) bajo la cual una estación nueva combina con una existente
const COLORES_JUGADOR: Array[Color] = [Tema.ROJO, Tema.ORO, Tema.SUBE, Tema.CELESTE]  # paleta congelada; la primera es la del Comité

var _camino: Array[Vector3] = []
var _largos: Array[float] = []
var _segmentos: MultiMesh
var _n_seg := 0
var _estaciones_nuevas: Array[Dictionary] = []  # {s, nodo, rotulo}
var _t := 0.0
var _altura := ALTURA_VUELO
var _duracion := 30.0
var _corriendo := false
var _vista_ciudad_pos: Vector3
var _vista_ciudad_mira: Vector3
var _vista_final_pos: Vector3
var _vista_final_mira: Vector3
var al_terminar: Callable


func _tramo(a: Vector3, b: Vector3, ancho: float, alto: float) -> Transform3D:
	## Igual que en ComiteMapa3D, pero escalando en los ejes del propio tramo (scaled_local): con scaled, que escala en los ejes
	## del mundo, un tramo en diagonal queda torcido como un rombo y la línea se ve cortada en pedazos.
	var dir := b - a
	if dir.length() < 0.0005:
		return Transform3D(Basis().scaled(Vector3(0.0001, 0.0001, 0.0001)), a)
	return Transform3D(Basis.looking_at(dir.normalized(), Vector3.UP).scaled_local(Vector3(ancho, alto, dir.length())), (a + b) * 0.5)


static func color_de(indice: int) -> Color:
	return COLORES_JUGADOR[indice % COLORES_JUGADOR.size()]


func _construir(ventana: Rect2) -> void:
	## Mapa claro: terreno, calles, río y Metro existente, sin edificios (estilo del video de referencia).
	if _escena != null:
		_escena.queue_free()
	_escena = Node3D.new()
	_raiz.add_child(_escena)
	_ventana = ventana
	_centro = ventana.get_center()
	_base_m = UrbanoBase.elevacion_m(_centro.x, _centro.y)
	var d := UrbanoBase.datos()
	var dim_km := maxf(ventana.size.x * REAL_W_M, ventana.size.y * REAL_H_M) / 1000.0
	_lod = clampf(dim_km / 6.0, 1.0, 2.0)
	var piso := _terreno()
	piso.material_override = _material(Tema.FONDO_CLARO)
	_escena.add_child(piso)
	var calles: Array[Transform3D] = []
	var max_cl := 3 if dim_km <= 8.0 else 2
	for k in d.get("calles", []):
		if int(k["c"]) > max_cl:
			continue
		var pl: Array = k["p"]
		for i in range(pl.size() - 1):
			if _en_ventana(pl[i]) or _en_ventana(pl[i + 1]):
				calles.append(_tramo(_pos(pl[i], 0.04), _pos(pl[i + 1], 0.04), 0.16 * _lod, 0.02))
	_escena.add_child(_multi(calles, _material(Tema.BORDE_CLARO), [], true))
	var rio: Array[Transform3D] = []
	for pl in d.get("rio", []):
		for i in range(pl.size() - 1):
			if _en_ventana(pl[i]) or _en_ventana(pl[i + 1]):
				rio.append(_tramo(_pos(pl[i], 0.05), _pos(pl[i + 1], 0.05), 0.5 * _lod, 0.04))
	_escena.add_child(_multi(rio, _material(Tema.CELESTE.lightened(0.35)), [], true))
	var metro: Array[Transform3D] = []
	var col_m: Array[Color] = []
	for l in d.get("metro", []):
		for via in l["vias"]:
			for i in range(via.size() - 1):
				if _en_ventana(via[i]) or _en_ventana(via[i + 1]):
					metro.append(_tramo(_pos(via[i], 0.12), _pos(via[i + 1], 0.12), 0.45 * _lod, 0.12))
					col_m.append(Color(String(l["color"])))
	_escena.add_child(_multi(metro, _material(Color.WHITE, 0.0, true), col_m))
	var est: Array[Transform3D] = []
	for e in d.get("estaciones", []):
		if _en_ventana(e["p"]):
			est.append(Transform3D(Basis().scaled(Vector3(0.55, 0.22, 0.55) * _lod), _pos(e["p"], 0.3)))
	_escena.add_child(_multi(est, _material(Tema.CREMA)))
	_distancia = maxf(ventana.size.x * REAL_W_M, ventana.size.y * REAL_H_M) / M_POR_U * 1.05


func poner_linea(linea: Dictionary, color: Color, elevada: bool, previas: Array = [], duracion := 30.0) -> void:
	## linea: registro de EstadoSimulacion.lineas_jugador (trazado, estaciones, nombres_estaciones). previas: líneas del jugador ya
	## inauguradas, con su color ({linea, color}): se dibujan quietas, como parte de la ciudad.
	_auto = false
	_duracion = duracion
	_cam.fov = FOV
	for we in _vp.find_children("*", "WorldEnvironment", true, false):
		(we as WorldEnvironment).environment.background_color = Tema.FONDO_CLARO  # el cielo, si asoma en un giro, del color del mapa
	var traz: Array = linea.get("trazado", [])
	if traz.size() < 2:
		return
	var mn := Vector2(1, 1)
	var mx := Vector2.ZERO
	var puntos: Array = traz.duplicate()
	for pv in previas:
		puntos.append_array(pv["linea"].get("trazado", []))
	for q in puntos:
		mn = mn.min(Vector2(q[0], q[1]))
		mx = mx.max(Vector2(q[0], q[1]))
	var lado_m := maxf((mx.x - mn.x) * REAL_W_M, (mx.y - mn.y) * REAL_H_M) * 1.35 + 3500.0
	var tam := Vector2(lado_m / REAL_W_M, lado_m / REAL_H_M)
	_construir(Rect2((mn + mx) * 0.5 - tam * 0.5, tam).intersection(Rect2(0, 0, 1, 1)))
	for h in _trazado_nodo.get_children():
		h.queue_free()
	for p in previas:
		_linea_quieta(p["linea"], p["color"])
	var alto := ALTO_VIADUCTO if elevada else 0.22
	_altura = ALTURA_VUELO * (0.5 if elevada else 1.0)  # el viaducto se ve de más cerca y más de lado, para que se noten los pilares
	_camino.clear()
	_largos.clear()
	var acum := 0.0
	for k in range(traz.size()):
		var p := _pos(traz[k], alto)
		if k > 0:
			acum += p.distance_to(_camino[k - 1])
		_camino.append(p)
		_largos.append(acum)
	var tramos: Array[Transform3D] = []
	for k in range(traz.size() - 1):
		tramos.append(_tramo(_camino[k], _camino[k + 1], 0.42 * _lod, 0.25 * _lod))
	var mm_nodo := _multi(tramos, _material(color, 0.25), [], not elevada)  # subterránea: cinta plana como las demás; viaducto: con alto
	_segmentos = mm_nodo.multimesh
	_n_seg = tramos.size()
	_segmentos.visible_instance_count = 0
	_trazado_nodo.add_child(mm_nodo)
	if elevada:  # pilares cada ~400 m bajo el viaducto
		var pil: Array[Transform3D] = []
		var paso := 4.0 * _lod
		var d := 0.0
		while d < _largos[-1]:
			var p := _en(d / _largos[-1])
			var suelo := _pos(_a_mapa(p), 0.0)
			var h := p.y - suelo.y
			pil.append(Transform3D(Basis().scaled(Vector3(0.4 * _lod, h, 0.4 * _lod)), Vector3(p.x, suelo.y + h * 0.5, p.z)))
			d += paso
		_trazado_nodo.add_child(_multi(pil, _material(Tema.GRIS_CLARO)))
		var sombra: Array[Transform3D] = []  # la huella del viaducto en el suelo
		for k in range(traz.size() - 1):
			sombra.append(_tramo(_pos(traz[k], 0.06), _pos(traz[k + 1], 0.06), 0.42 * _lod, 0.02))
		_trazado_nodo.add_child(_multi(sombra, _material(Tema.BORDE_CLARO.darkened(0.25)), [], true))
	_estaciones_de(linea, alto, previas)
	var centro := Vector3.ZERO
	for p in _camino:
		centro += p
	centro /= _camino.size()
	var extension := 0.0  # lo que la línea se aleja del centro: la vista final la encuadra entera aunque la pantalla sea vertical
	for p in _camino:
		extension = maxf(extension, Vector2(p.x - centro.x, p.z - centro.z).length())
	var final_c := centro  # la vista final muestra también las líneas que el jugador ya abrió
	var final_ext := extension
	if not previas.is_empty():
		var todos: Array[Vector3] = _camino.duplicate()
		for pv in previas:
			for q in pv["linea"].get("trazado", []):
				todos.append(_pos(q))
		var lo := todos[0]
		var hi := todos[0]
		for p in todos:
			lo = lo.min(p)
			hi = hi.max(p)
		final_c = (lo + hi) * 0.5
		final_ext = maxf(hi.x - lo.x, hi.z - lo.z) * 0.5
	_vista_final_mira = final_c + Vector3(0, 0, -final_ext * 0.12)  # un poco al norte: deja el título arriba sin tapar la primera estación
	_vista_final_pos = final_c + Vector3(0, final_ext * 1.75, final_ext * 0.55)
	_vista_ciudad_mira = centro
	_vista_ciudad_pos = centro + Vector3(0, extension * 2.2, extension * 0.1)
	ir_a(0.0)


func _linea_quieta(linea: Dictionary, color: Color) -> void:
	var traz: Array = linea.get("trazado", [])
	var tramos: Array[Transform3D] = []
	for k in range(traz.size() - 1):
		tramos.append(_tramo(_pos(traz[k], 0.2), _pos(traz[k + 1], 0.2), 0.5 * _lod, 0.16 * _lod))
	_trazado_nodo.add_child(_multi(tramos, _material(color.lightened(0.15))))
	var est: Array[Transform3D] = []
	for p in linea.get("estaciones", []):
		est.append(Transform3D(Basis().scaled(Vector3(0.55, 0.22, 0.55) * _lod), _pos(p, 0.38)))
	_trazado_nodo.add_child(_multi(est, _material(Tema.CREMA)))


func _estaciones_de(linea: Dictionary, alto: float, previas: Array) -> void:
	_estaciones_nuevas.clear()
	var existentes: Array = UrbanoBase.datos().get("estaciones", []).duplicate()
	for pv in previas:  # las líneas del jugador ya abiertas también combinan
		var pl: Dictionary = pv["linea"]
		for p in pl.get("estaciones", []):
			existentes.append({"p": p, "l": [String(pl.get("nombre", ""))]})
	var nombres: Array = linea.get("nombres_estaciones", [])
	var ests: Array = linea.get("estaciones", [])
	for i in range(ests.size()):
		var p: Array = ests[i]
		var pos := _pos(p, alto + 0.12)
		var combina: Array = []
		for e in existentes:
			if Vector2(p[0], p[1]).distance_to(Vector2(e["p"][0], e["p"][1])) < CERCA_COMBINACION:
				combina = e.get("l", [])
				break
		var nodo := MeshInstance3D.new()
		var cil := CylinderMesh.new()
		cil.top_radius = 1.0 * _lod
		cil.bottom_radius = cil.top_radius
		cil.height = 0.6 * _lod
		nodo.mesh = cil
		nodo.material_override = _material(Tema.CREMA if combina.is_empty() else Tema.TINTA)
		nodo.position = pos
		nodo.scale = Vector3(1, 0.01, 1)
		_trazado_nodo.add_child(nodo)
		var r := Label3D.new()
		var nom := String(nombres[i]) if i < nombres.size() else "Estación %d" % (i + 1)
		r.text = nom if combina.is_empty() else "%s\nCOMBINACIÓN %s" % [nom, " · ".join(combina)]
		r.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		r.no_depth_test = true
		r.fixed_size = true
		r.pixel_size = 0.0012
		r.font_size = 20
		r.outline_size = 8
		r.modulate = Tema.TINTA
		r.outline_modulate = Tema.CREMA
		r.position = pos + Vector3(0, 1.2 * _lod, 0)
		r.visible = false
		_trazado_nodo.add_child(r)
		_estaciones_nuevas.append({"s": _fraccion_mas_cercana(pos), "nodo": nodo, "rotulo": r})


func _a_mapa(p: Vector3) -> Array:
	## De vuelta a coordenadas normalizadas del mapa (inverso de _xz), para leer la altura del suelo bajo un punto.
	return [_centro.x + p.x * M_POR_U / REAL_W_M, _centro.y + p.z * M_POR_U / REAL_H_M]


func _fraccion_mas_cercana(p: Vector3) -> float:
	var mejor := 0
	for k in range(_camino.size()):
		if _camino[k].distance_squared_to(p) < _camino[mejor].distance_squared_to(p):
			mejor = k
	return _largos[mejor] / maxf(_largos[-1], 0.001)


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
	## [posición, mira] de la cámara que sigue la línea en la fracción s.
	var dir := _en(s + ADELANTE) - _en(s - ADELANTE)
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.001 else Vector3.FORWARD
	return [_en(s) - dir * ATRAS + Vector3(0, _altura, 0), _en(s + ADELANTE)]


func ir_a(t: float) -> void:
	## Deja la escena en el instante t (0..1): sirve para reproducir y para grabar cuadro a cuadro.
	if _camino.size() < 2:
		return
	_t = clampf(t, 0.0, 1.0)
	var s := 0.0  # cuánto de la línea está dibujado
	var pos: Vector3
	var mira: Vector3
	if _t < T_ENTRADA:
		var u := smoothstep(0.0, 1.0, _t / T_ENTRADA)
		var c: Array = _seguir(0.0)
		pos = _vista_ciudad_pos.lerp(c[0], u)
		mira = _vista_ciudad_mira.lerp(c[1], u)
	elif _t < T_SALIDA:
		s = smoothstep(0.0, 1.0, (_t - T_ENTRADA) / (T_SALIDA - T_ENTRADA))
		var c: Array = _seguir(s)
		pos = c[0]
		mira = c[1]
	else:
		s = 1.0
		var u := smoothstep(0.0, 1.0, (_t - T_SALIDA) / (1.0 - T_SALIDA))
		var c: Array = _seguir(1.0)
		pos = (c[0] as Vector3).lerp(_vista_final_pos, u)
		mira = (c[1] as Vector3).lerp(_vista_final_mira, u)
	var punta := 0.0 if _t < T_ENTRADA else minf(1.0, s + ADELANTE)  # la línea avanza un poco delante de la cámara
	_segmentos.visible_instance_count = mini(_largos.bsearch(punta * _largos[-1]), _n_seg)
	for e in _estaciones_nuevas:
		var llego := punta + 0.002 >= float(e["s"])
		(e["nodo"] as Node3D).scale = Vector3.ONE if llego else Vector3(1, 0.01, 1)
		var cerca := (e["nodo"] as Node3D).position.distance_to(pos) < ATRAS * 1.8
		(e["rotulo"] as Label3D).visible = llego and (cerca or (_t >= T_SALIDA and _estaciones_nuevas.size() <= 8))
	_cam.look_at_from_position(pos, mira, Vector3.UP)
	_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE


func empezar() -> void:
	_t = 0.0
	_corriendo = true


func saltar() -> void:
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
