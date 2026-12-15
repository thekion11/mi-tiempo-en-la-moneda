class_name ComiteMapa3D
extends SubViewportContainer
## Vista 3D real del Comité sobre Gran Santiago: terreno con elevaciones reales, calles, río, parques, líneas de Metro y
## edificios de OpenStreetMap. Solo se construye la ventana que rodea al trazado (presupuesto móvil: MultiMesh, sin sombras).
## Exageraciones visuales (documentadas): relieve ×1.8; edificios ×1.6 en planta y ×1.8 en altura, y hasta ×2 más en ventanas grandes.

const FACTOR_LUZ_MOBILE := 0.78  # medido con capturas de los dos renderizadores (docs/QA_VISUAL.md)
const M_POR_U := 100.0  # 1 unidad 3D = 100 m
const REAL_W_M := 26003.0
const REAL_H_M := 21128.0
const EXAG_RELIEVE := 1.8
const MAX_EDIFICIOS := 4500  # menos edificios: el trazado debe destacar sobre el relieve
const LOTES := 3  # edificios en 3×3 bloques: recorte por frustum al acercar, sin multiplicar las llamadas de dibujo
const ALCANCE_BAJOS := 1.8  # los edificios bajos dejan de dibujarse más allá de 1,8 × la distancia inicial de la cámara

var semilla: int = 7
var _vp: SubViewport
var _raiz: Node3D
var _cam: Camera3D
var _trazado_nodo: Node3D
var _escena: Node3D
var _ventana: Rect2 = Rect2()
var _centro: Vector2 = Vector2(0.5, 0.5)
var _base_m: float = 500.0
var _angulo: float = 0.7
var _elevacion: float = 1.05
var _distancia: float = 60.0
var _lod: float = 1.0
var _arrastrando: bool = false
var _auto: bool = true
var _acum: float = 0.0  # tiempo desde el último cuadro 3D dibujado durante el giro automático
var _crece: Tween


func _init() -> void:
	ProcesoVisible.atar(self)  # #228: oculta no gira
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_vp = SubViewport.new()
	_vp.msaa_3d = Viewport.MSAA_2X
	add_child(_vp)
	VigiaCalidad.poner(self, _vp)  # bajo 45 fps sostenidos apaga el MSAA (teléfonos lentos)
	_raiz = Node3D.new()
	_vp.add_child(_raiz)
	_cam = Camera3D.new()
	_cam.fov = 36.0
	_cam.near = 0.5
	_cam.far = 800.0
	_vp.add_child(_cam)
	_poner_luz(_vp)
	_trazado_nodo = Node3D.new()
	_raiz.add_child(_trazado_nodo)


static func _poner_luz(vp: SubViewport) -> void:
	## Fondo, luz ambiente y sol de la escena. Lo usan la vista y el precalentado, que debe compilar las mismas variantes.
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#0B2236")  # océano de la paleta del juego (antes celeste, fuera de paleta)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#C9D6E4")
	var k := luz_renderizador()
	env.ambient_light_energy = 0.75 * k
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-48.0, -35.0, 0.0)
	sol.light_energy = 1.05 * k
	sol.light_color = Color("#FFE8C2")
	vp.add_child(sol)


static func precalentar(padre: Node) -> void:
	## Primer cuadro del Comité 3D: ~0,9 s compilando shaders (docs/AUDITORIA_08DIC.md §4). Se dibuja una vez, fuera de
	## pantalla y al arrancar, una miniescena con las mismas combinaciones de malla, material, luz y MSAA; el driver deja
	## los shaders compilados y en la caché de disco, y abrir la vista 3D ya no se traba.
	if DisplayServer.get_name() == "headless":
		return  # sin GPU no hay nada que compilar
	var vp := SubViewport.new()
	vp.size = Vector2i(16, 16)
	vp.own_world_3d = true  # no se mezcla con ninguna otra escena 3D abierta
	vp.msaa_3d = Viewport.MSAA_2X
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_poner_luz(vp)
	var cam := Camera3D.new()
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0, 6, 6), Vector3.ZERO, Vector3.UP)
	var st := SurfaceTool.new()  # el terreno: colores por vértice y normales
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(0, 0, 1)]:
		st.set_color(Color.WHITE)
		st.add_vertex(q)
	st.generate_normals()
	var ter := MeshInstance3D.new()
	ter.mesh = st.commit()
	ter.material_override = _material(Color.WHITE, 0.0, true)
	vp.add_child(ter)
	var uno: Array[Transform3D] = [Transform3D.IDENTITY]
	var col: Array[Color] = [Color.WHITE]
	vp.add_child(_multi(uno, _material(Color.WHITE, 0.0, true), col, true))  # calles y Metro
	vp.add_child(_multi(uno, _material(Color.WHITE), [], true))  # río
	vp.add_child(_multi(uno, _material(Color.WHITE, 0.0, true), col))  # edificios
	vp.add_child(_multi(uno, _material(Color.WHITE, 0.4)))  # trazado, estaciones y pilares
	padre.add_child(vp)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if is_instance_valid(vp):
		vp.queue_free()


static func luz_renderizador() -> float:
	## El teléfono usa el renderizador Mobile (Vulkan), que ilumina más fuerte que Compatibility (con el que se afinó la
	## escena y se capturan las pruebas): con la misma luz el terreno crema quedaba casi blanco. Se compensa aquí.
	return 1.0 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else FACTOR_LUZ_MOBILE


func _xz(p: Array) -> Vector2:
	return Vector2((float(p[0]) - _centro.x) * REAL_W_M / M_POR_U, (float(p[1]) - _centro.y) * REAL_H_M / M_POR_U)


func _alto(px: float, py: float) -> float:
	return (UrbanoBase.elevacion_m(px, py) - _base_m) / M_POR_U * EXAG_RELIEVE


func _pos(p: Array, extra: float = 0.0) -> Vector3:
	var q := _xz(p)
	return Vector3(q.x, _alto(float(p[0]), float(p[1])) + extra, q.y)


static func _material(color: Color, emision: float = 0.0, vertex: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.95
	m.vertex_color_use_as_albedo = vertex
	if emision > 0.0:
		m.no_depth_test = true  # el trazado se ve siempre, aunque sea subterráneo o quede tras un edificio
		m.render_priority = 5
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emision
	return m


static func _multi(trans: Array[Transform3D], material: Material, colores: Array[Color] = [], plano: bool = false) -> MultiMeshInstance3D:
	## `plano`: calles, río y Metro son cintas finas de las que solo se ve la cara de arriba: un plano (2 triángulos)
	## en vez de una caja (12) quita ~4/5 de los triángulos de la escena sin cambiar lo que se ve.
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not colores.is_empty()
	if plano:
		var pl := PlaneMesh.new()
		pl.size = Vector2.ONE
		mm.mesh = pl
	else:
		mm.mesh = _caja_sin_piso()
	mm.instance_count = trans.size()
	for k in range(trans.size()):
		mm.set_instance_transform(k, trans[k])
		if not colores.is_empty():
			mm.set_instance_color(k, colores[k])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = material
	return mi


static var _caja: ArrayMesh


static func _caja_sin_piso() -> ArrayMesh:
	## Caja unitaria sin la cara de abajo, que nunca se ve (la cámara está siempre sobre el terreno): 10 triángulos en
	## vez de 12 por edificio. Se comparte entre todas las vistas.
	if _caja != null:
		return _caja
	var caja := BoxMesh.new()
	caja.size = Vector3.ONE
	var arr := caja.get_mesh_arrays()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ind: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var quedan := PackedInt32Array()
	for t in range(0, ind.size(), 3):
		if v[ind[t]].y < 0.0 and v[ind[t + 1]].y < 0.0 and v[ind[t + 2]].y < 0.0:
			continue  # triángulo de la cara de abajo
		quedan.append_array([ind[t], ind[t + 1], ind[t + 2]])
	arr[Mesh.ARRAY_INDEX] = quedan
	_caja = ArrayMesh.new()
	_caja.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return _caja


func _tramo(a: Vector3, b: Vector3, ancho: float, alto: float) -> Transform3D:
	var dir := b - a
	if dir.length() < 0.0005:
		return Transform3D(Basis().scaled(Vector3(0.0001, 0.0001, 0.0001)), a)
	return Transform3D(Basis.looking_at(dir.normalized(), Vector3.UP).scaled(Vector3(ancho, alto, dir.length())), (a + b) * 0.5)


func _en_ventana(p: Array) -> bool:
	return _ventana.has_point(Vector2(float(p[0]), float(p[1])))


func _terreno() -> MeshInstance3D:
	var nx := 72
	var nz := 58
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var verts: Array[Vector3] = []
	var cols: Array[Color] = []
	for j in range(nz + 1):
		for i in range(nx + 1):
			var px := _ventana.position.x + _ventana.size.x * float(i) / nx
			var py := _ventana.position.y + _ventana.size.y * float(j) / nz
			var q := _xz([px, py])
			var e := UrbanoBase.elevacion_m(px, py)
			verts.append(Vector3(q.x, _alto(px, py) - 0.03, q.y))
			cols.append(Color("#DCD3B8").lerp(Color("#B9A98A"), clampf((e - 600.0) / 500.0, 0.0, 1.0)))
	for j in range(nz):
		for i in range(nx):
			var a := j * (nx + 1) + i
			for t in [a, a + 1, a + nx + 1, a + 1, a + nx + 2, a + nx + 1]:
				st.set_color(cols[t])
				st.add_vertex(verts[t])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _material(Color.WHITE, 0.0, true)
	return mi


func _construir(ventana: Rect2) -> void:
	if _escena != null:
		_escena.queue_free()
	_escena = Node3D.new()
	_raiz.add_child(_escena)
	_ventana = ventana
	_centro = ventana.get_center()
	_base_m = UrbanoBase.elevacion_m(_centro.x, _centro.y)
	var d := UrbanoBase.datos()
	var dim_km := maxf(ventana.size.x * REAL_W_M, ventana.size.y * REAL_H_M) / 1000.0
	var lod := clampf(dim_km / 6.0, 1.0, 2.0)  # a mayor ventana, mayor exageración de edificios y menos calles menores
	_lod = lod
	var max_cl := 3 if dim_km <= 8.0 else 2
	_escena.add_child(_terreno())
	var calles: Array[Transform3D] = []
	var col_c: Array[Color] = []
	var ancho: Array[float] = [0.30, 0.30, 0.22, 0.14, 0.0]
	var color_cl: Array[Color] = [Color("#8E846E"), Color("#8E846E"), Color("#A89E86"), Color("#BDB49B"), Color("#CFC7B3")]
	for k in d.get("calles", []):
		var cl := int(k["c"])
		if cl > max_cl:
			continue
		var pl: Array = k["p"]
		for i in range(pl.size() - 1):
			if _en_ventana(pl[i]) or _en_ventana(pl[i + 1]):
				calles.append(_tramo(_pos(pl[i], 0.04), _pos(pl[i + 1], 0.04), ancho[cl], 0.04))
				col_c.append(color_cl[cl])
	_escena.add_child(_multi(calles, _material(Color.WHITE, 0.0, true), col_c, true))
	var rio: Array[Transform3D] = []
	for pl in d.get("rio", []):
		for i in range(pl.size() - 1):
			if _en_ventana(pl[i]) or _en_ventana(pl[i + 1]):
				rio.append(_tramo(_pos(pl[i], 0.05), _pos(pl[i + 1], 0.05), 0.55, 0.06))
	_escena.add_child(_multi(rio, _material(Color("#7FB5D6")), [], true))
	var metro: Array[Transform3D] = []
	var col_m: Array[Color] = []
	for l in d.get("metro", []):
		for via in l["vias"]:
			for i in range(via.size() - 1):
				if _en_ventana(via[i]) or _en_ventana(via[i + 1]):
					metro.append(_tramo(_pos(via[i], 0.09), _pos(via[i + 1], 0.09), 0.32 * _lod, 0.05))
					col_m.append(Color(String(l["color"])))
	_escena.add_child(_multi(metro, _material(Color.WHITE, 0.0, true), col_m, true))
	# Edificios en una grilla de LOTES×LOTES bloques, cada uno un MultiMesh (mismo material y malla): al acercar la cámara
	# el recorte por frustum descarta los bloques fuera de cuadro, y los edificios bajos de un bloque lejano dejan de
	# dibujarse (visibility_range) solo al alejar la cámara bastante más que la distancia inicial, donde miden menos de
	# un píxel. Los altos (≥ 10 pisos, en azul) se ven siempre: son la silueta de la ciudad.
	var blds: Array = []  # [bloque][0 = bajos, 1 = altos] -> Array[Transform3D]
	var cols: Array = []
	for b in range(LOTES * LOTES):
		blds.append([[] as Array[Transform3D], [] as Array[Transform3D]])
		cols.append([[] as Array[Color], [] as Array[Color]])
	for e in UrbanoBase.edificios_en(ventana, MAX_EDIFICIOS):
		var pisos := int(e["pisos"])
		var h := absi(hash("%d:%d:%d" % [semilla, int(float(e["x"]) * 65535.0), int(float(e["y"]) * 65535.0)])) % 100
		var metros_alto := float(pisos if pisos > 0 else 2 + h % 4) * 3.2
		var alto := metros_alto / M_POR_U * 1.8 * lod
		var w := maxf(float(e["w"]), 6.0) / M_POR_U * 1.6 * lod
		var dd := maxf(float(e["d"]), 6.0) / M_POR_U * 1.6 * lod
		var base := Basis(Vector3.UP, deg_to_rad(float(e["ang"]))).scaled(Vector3(w, alto, dd))
		var rel := (Vector2(float(e["x"]), float(e["y"])) - ventana.position) / ventana.size
		var bloque := clampi(int(rel.x * LOTES), 0, LOTES - 1) + LOTES * clampi(int(rel.y * LOTES), 0, LOTES - 1)
		var alto_i := 1 if pisos >= 10 else 0
		blds[bloque][alto_i].append(Transform3D(base, _pos([e["x"], e["y"]], alto * 0.5)))
		if pisos >= 10:
			cols[bloque][alto_i].append(Color("#A9BBCE"))
		else:
			cols[bloque][alto_i].append(Color("#CFC7B3") if h % 3 != 0 else Color("#C4B999"))  # tonos apagados para no competir con el trazado
	_distancia = maxf(ventana.size.x * REAL_W_M, ventana.size.y * REAL_H_M) / M_POR_U * 1.05
	var mat_b := _material(Color.WHITE, 0.0, true)  # un solo material: el renderizador no cambia de estado entre bloques
	var altos: Array[Transform3D] = []
	var col_altos: Array[Color] = []
	for b in range(LOTES * LOTES):
		altos.append_array(blds[b][1])
		col_altos.append_array(cols[b][1])
		if blds[b][0].is_empty():
			continue
		var mi := _multi(blds[b][0], mat_b, cols[b][0])
		# Desde la cámara inicial el centro del bloque más lejano queda a ≤ 1,45 × _distancia: con 1,8 × (y margen de 0,1) nada cambia a la distancia normal.
		mi.visibility_range_end = _distancia * ALCANCE_BAJOS
		mi.visibility_range_end_margin = _distancia * 0.1
		_escena.add_child(mi)
	if not altos.is_empty():
		_escena.add_child(_multi(altos, mat_b, col_altos))
	_actualizar_camara()


func poner_trazado(trazado: Array, elevada: bool) -> void:
	for h in _trazado_nodo.get_children():
		h.queue_free()
	if trazado.size() < 2:
		return
	var mn := Vector2(1, 1)
	var mx := Vector2.ZERO
	for q in trazado:
		mn = mn.min(Vector2(q[0], q[1]))
		mx = mx.max(Vector2(q[0], q[1]))
	# Ventana cuadrada (en metros) centrada en el trazado: un trazado largo y delgado ya no deja un terreno en cinta.
	var lado_m := maxf((mx.x - mn.x) * REAL_W_M, (mx.y - mn.y) * REAL_H_M) * 1.25 + 3000.0
	var tam := Vector2(lado_m / REAL_W_M, lado_m / REAL_H_M)
	var ven := Rect2((mn + mx) * 0.5 - tam * 0.5, tam).intersection(Rect2(0, 0, 1, 1))
	if _escena == null or not _ventana.encloses(Rect2(mn, mx - mn)):
		_construir(ven)
	var extra := 0.9 if elevada else 0.35
	var tramos: Array[Transform3D] = []
	for k in range(trazado.size() - 1):
		tramos.append(_tramo(_pos(trazado[k], extra), _pos(trazado[k + 1], extra), 1.0 * _lod, 0.4 * _lod))
	_trazado_nodo.add_child(_multi(tramos, _material(Tema.ROJO, 0.4)))
	var estaciones: Array[Transform3D] = []
	for k in range(0, trazado.size(), maxi(1, trazado.size() / 6)):
		estaciones.append(Transform3D(Basis().scaled(Vector3(1.9, 0.7, 1.9) * _lod), _pos(trazado[k], extra + 0.1)))
	_trazado_nodo.add_child(_multi(estaciones, _material(Color("#FBF7EC"), 0.3)))
	if elevada:
		var pil: Array[Transform3D] = []
		for k in range(0, trazado.size(), 3):
			var p := _pos(trazado[k], 0.0)
			pil.append(Transform3D(Basis().scaled(Vector3(0.3, extra, 0.3)), p + Vector3(0, extra * 0.5, 0)))
		_trazado_nodo.add_child(_multi(pil, _material(Color("#8C99A6"))))
	_trazado_nodo.position = Vector3.ZERO
	if Movimiento.activo():  # el trazado crece desde el suelo; sin animaciones aparece entero
		_trazado_nodo.scale = Vector3(1, 0.01, 1)
		_crece = create_tween()
		_crece.tween_property(_trazado_nodo, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_trazado_nodo.scale = Vector3.ONE
	_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if not _auto else SubViewport.UPDATE_ONCE


func _actualizar_camara() -> void:
	var y := sin(_elevacion) * _distancia
	var r := cos(_elevacion) * _distancia
	_cam.position = Vector3(sin(_angulo) * r, y, cos(_angulo) * r)
	_cam.look_at_from_position(_cam.position, Vector3(0, 0, 0), Vector3.UP)


const HZ_GIRO := 30.0  # el giro automático es lento (0,15 rad/s): basta dibujar el 3D a 30 Hz y la GPU queda libre


func _process(delta: float) -> void:
	if not (_auto and not _arrastrando and is_visible_in_tree() and _escena != null):
		return
	if _crece != null and _crece.is_running():  # el trazado está creciendo: cuadro a cuadro
		_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
		_angulo += delta * 0.15
		_actualizar_camara()
		return
	_acum += delta
	if _acum + 0.002 < 1.0 / HZ_GIRO:
		return
	_angulo += _acum * 0.15
	_acum = 0.0
	_actualizar_camara()
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE  # un cuadro y vuelve a quedar quieto


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_arrastrando = event.pressed
			_auto = false
			_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE  # el dedo manda: todos los cuadros
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_distancia = maxf(8.0, _distancia * 0.9)
			_actualizar_camara()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_distancia = minf(300.0, _distancia * 1.1)
			_actualizar_camara()
	elif event is InputEventMagnifyGesture:
		_distancia = clampf(_distancia / event.factor, 8.0, 300.0)
		_actualizar_camara()
	elif event is InputEventMouseMotion and _arrastrando:
		_angulo -= event.relative.x * 0.01
		_elevacion = clampf(_elevacion + event.relative.y * 0.006, 0.25, 1.35)
		_actualizar_camara()
