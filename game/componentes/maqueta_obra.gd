class_name MaquetaObra
extends SubViewportContainer
## Maqueta 3D de una obra que se inaugura (docs/DECISIONES.md § Inauguraciones con detalle): las piezas de su familia (MaquetaPiezas)
## en una malla horneada (MaquetaHorneada: lo quieto y la obra que se levanta), una MultiMesh con las luces y otra con lo que se
## mueve (trenes, buses, cabinas), sin sombras y con un solo SubViewport. La
## ceremonia la muestra quieta, girando despacio; «Ver a detalle» la gira y la acerca; la cinemática (CinematicaObra) mueve el avance
## `t` y la cámara toma por toma. Se arma al abrir y se libera con el nodo. Arrastrar gira y la rueda o el pellizco acercan.

var piezas: MaquetaPiezas
var girar_solo := false  # en la ceremonia, con animaciones, gira despacio
## Pantalla de la obra en curso: el SubViewport se pinta solo cuando algo cambia (cámara, fase, avance, tamaño), no en cada cuadro.
var a_pedido := false:
	set(v):
		a_pedido = v
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED if v else SubViewport.UPDATE_WHEN_VISIBLE
		_repintar()
var _vp: SubViewport
var _cam: Camera3D
var _env: Environment
var _fija: MultiMesh
var _movil: MultiMesh
var _t := -1.0
var _giro := 0.7
var _alzada := 0.5
var _dist := 18.0
var _arrastre := false
var _libre := true  # la cámara la mueve el jugador (ceremonia); false en la cinemática
## Obra en curso (pantalla de la obra): fase 1 a 5 como Obra3D. Las cajas se levantan de abajo hacia arriba según la fase; la que se
## está construyendo crece en alto; trenes, buses y luces aparecen recién al terminar (fase 5).
var fase: float = 5.0:
	set(v):
		fase = v
		_levantar()
var _base: Array[Transform3D] = []
var _orden: PackedInt32Array = []  # turno de cada caja de la obra (0 = la más baja); -1 = lo que ya existía, siempre a la vista
var _n_obra := 0  # cajas de la obra (las que se levantan)
var _hechas := -1.0  # cajas de la obra que se ven (enteras o a medias) a la fase actual; -1 sin calcular
var _vol := 1.0  # parte de la obra ya construida (0 a 1), pesada por el alto de cada caja
var _inicio := PackedFloat32Array()  # por caja de la obra: desde qué parte del total empieza a levantarse
var _peso := PackedFloat32Array()  # y cuánto toma (su alto: un edificio alto sube piso a piso)
var _total := 0.0  # suma de los pesos de la obra
var _slot := PackedInt32Array()  # por caja: su lugar en `_fija` (las luces) o -1 si va horneada
var _horno: ShaderMaterial  # el de la malla horneada: recibe `hecho` (MaquetaHorneada)


static func crear(fid: String, p_color: Color = UrbanoBase.COLOR_PROPIA) -> MaquetaObra:
	## La maqueta de la familia `fid` (null si la familia no trae piezas: «generica»).
	var p := MaquetaPiezas.construir(fid, p_color)
	if p.vacia():
		return null
	var m := MaquetaObra.new()
	m.name = "Maqueta_" + fid
	m.armar(p)
	return m


func _init() -> void:
	ProcesoVisible.atar(self)
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_vp = SubViewport.new()
	_vp.msaa_3d = Viewport.MSAA_2X
	_vp.own_world_3d = true
	add_child(_vp)
	VigiaCalidad.poner(self, _vp)  # bajo 45 fps sostenidos apaga el MSAA (teléfonos lentos)
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Tema.TEXTO_SUAVE.lightened(0.3)
	var k := ComiteMapa3D.luz_renderizador()
	_env.ambient_light_energy = 0.8 * k
	var we := WorldEnvironment.new()
	we.environment = _env
	_vp.add_child(we)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-50.0, -35.0, 0.0)
	sol.light_energy = 1.0 * k
	sol.light_color = Tema.CREMA.lerp(Tema.ORO, 0.25)
	sol.shadow_enabled = false
	_vp.add_child(sol)
	_cam = Camera3D.new()
	_cam.fov = 48.0
	_cam.near = 0.1
	_cam.far = 400.0
	_vp.add_child(_cam)
	resized.connect(_repintar)
	visibility_changed.connect(_repintar)


func _repintar() -> void:
	if a_pedido:
		_vp.render_target_update_mode = SubViewport.UPDATE_ONCE  # Godot lo vuelve a UPDATE_DISABLED tras pintarlo


func armar(p: MaquetaPiezas) -> void:
	## Las cajas van horneadas en una sola malla (MaquetaHorneada) que levanta la obra con un número; las luces, en la MultiMesh `_fija`.
	piezas = p
	_env.background_color = p.cielo
	var n := 0
	for m in p.moviles:
		n += (m["cajas"] as Array).size()
	if n > 0:
		_movil = _malla(n)
		var i := 0
		for m in p.moviles:
			for c in m["cajas"]:
				_movil.set_instance_color(i, c[1])
				i += 1
	_base.clear()
	var bajos: Array = []  # solo la obra: el suelo, las calles y la ciudad que ya existían quedan siempre (MaquetaPiezas.contexto)
	for i in p.cajas.size():
		var tr: Transform3D = p.cajas[i][0]
		_base.append(tr)
		if i < p.contexto.size() and p.contexto[i] == 1:
			continue
		bajos.append([tr.origin.y - 0.5 * tr.basis.get_scale().y, i])
	bajos.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	_orden.resize(p.cajas.size())
	_orden.fill(-1)
	for k in bajos.size():
		_orden[int(bajos[k][1])] = k
	_n_obra = bajos.size()
	_inicio.resize(p.cajas.size())
	_peso.resize(p.cajas.size())
	_total = 0.0
	for k in bajos.size():  # turno por altura: lo plano se hace rápido; un edificio alto toma su parte de la obra, piso a piso
		var i := int(bajos[k][1])
		var tr: Transform3D = p.cajas[i][0]
		_inicio[i] = _total
		_peso[i] = maxf(tr.basis.get_scale().y, 0.3)
		_total += _peso[i]
	var luz := {}  # las luces cambian de color con la cinemática: van en `_fija`; el resto, horneado en una malla
	for l in p.luces:
		luz[int(l[0])] = true
	var en_fija: Array[int] = []
	var horno: Array[int] = []
	for i in p.cajas.size():
		(en_fija if luz.has(i) else horno).append(i)
	_slot.resize(p.cajas.size())
	_slot.fill(-1)
	_fija = _malla(en_fija.size())
	for k in en_fija.size():
		_slot[en_fija[k]] = k
		_fija.set_instance_transform(k, _base[en_fija[k]])
		_fija.set_instance_color(k, p.cajas[en_fija[k]][1])
	_horno = MaquetaHorneada.poner(_vp, p, horno, _inicio, _peso, _orden)
	_dist = p.radio
	_alzada = p.alzada
	_poner_orbita()
	poner_t(p.t_ceremonia)


func _material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.85
	return mat


func _malla(n: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = BoxMesh.new()
	mm.instance_count = n
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vp.add_child(mi)
	return mm


func llamadas() -> int:
	## Llamadas de dibujo de la maqueta (una por malla): la ceremonia y las pruebas cuidan el tope de 12.
	var n := 0
	for h in _vp.get_children():
		if h is GeometryInstance3D:
			n += 1
	return n


func poner_t(t: float) -> void:
	## Lleva trenes, buses y luces al avance `t` (0 a 1) y pinta el cielo que corresponde.
	if piezas == null or is_equal_approx(t, _t):
		return
	_t = t
	if _movil != null:
		var i := 0
		for m in piezas.moviles:
			var pose := MaquetaPiezas.pose(m, t)
			for c in m["cajas"]:
				_movil.set_instance_transform(i, pose * (c[0] as Transform3D))
				i += 1
	for l in piezas.luces:
		_fija.set_instance_color(_slot[int(l[0])], l[2] if t >= float(l[1]) else MaquetaPiezas.APAGADA)
	if piezas.cielo_fin.a > 0.0:
		var f := clampf((t - piezas.t_cielo.x) / maxf(0.001, piezas.t_cielo.y - piezas.t_cielo.x), 0.0, 1.0)
		_env.background_color = piezas.cielo.lerp(Color(piezas.cielo_fin, 1.0), f)
	_repintar()


func camara_toma(clave: String, f: float) -> void:
	## Cámara de la toma `clave` en su avance `f` (0 a 1), suave al partir y al llegar; si la toma sigue a un móvil, va con él.
	if piezas == null:
		return
	_libre = false
	var c: Dictionary = piezas.camaras.get(clave, {})
	if c.is_empty():
		_poner_orbita()
		return
	var s := f * f * (3.0 - 2.0 * f)
	var pos: Vector3 = (c["de"][0] as Vector3).lerp(c["a"][0], s)
	var mira: Vector3 = (c["de"][1] as Vector3).lerp(c["a"][1], s)
	var sigue := int(c.get("sigue", -1))
	if sigue >= 0 and sigue < piezas.moviles.size():
		var base := MaquetaPiezas.pose(piezas.moviles[sigue], maxf(_t, 0.0)).origin
		pos += base
		mira += base
	if pos.is_equal_approx(mira):
		mira += Vector3(0.0, 0.0, -1.0)
	_cam.look_at_from_position(pos, mira, Vector3.UP)
	_repintar()


func detalle(dur := 4.0) -> void:
	## «Ver a detalle»: una vuelta completa acercándose a la maqueta (sin animaciones, solo se acerca).
	_libre = true
	if not Movimiento.activo():
		_dist = piezas.radio * 0.62 if piezas != null else _dist
		_poner_orbita()
		return
	var desde := _giro
	var d0 := _dist
	var a0 := _alzada
	var d1 := (piezas.radio if piezas != null else _dist) * 0.62
	create_tween().tween_method(func(f: float) -> void:
		var s := f * f * (3.0 - 2.0 * f)
		_giro = desde + TAU * s
		_alzada = lerpf(a0, a0 * 0.64, sin(PI * s))
		_dist = lerpf(d0, d1, s)
		_poner_orbita(), 0.0, 1.0, dur)


func _poner_orbita() -> void:
	if piezas == null:
		return
	var dir := Vector3(sin(_giro) * cos(_alzada), sin(_alzada), cos(_giro) * cos(_alzada))
	_cam.look_at_from_position(piezas.centro + dir * _dist, piezas.centro, Vector3.UP)
	_repintar()


func _process(delta: float) -> void:
	if girar_solo and _libre and not _arrastre and Movimiento.activo():
		_giro += delta * 0.18
		_poner_orbita()


func _gui_input(ev: InputEvent) -> void:
	if not _libre:
		return
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_arrastre = mb.pressed
			if a_pedido:
				girar_solo = false  # como Obra3D en main: tras el primer toque la maqueta queda donde la dejó el jugador
		elif mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_acercar(0.9 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.1)
		accept_event()
	elif ev is InputEventMouseMotion and _arrastre:
		_girar((ev as InputEventMouseMotion).relative)
		accept_event()
	elif ev is InputEventScreenDrag and (ev as InputEventScreenDrag).index == 0:
		girar_solo = girar_solo and not a_pedido
		_girar((ev as InputEventScreenDrag).relative)
		accept_event()
	elif ev is InputEventMagnifyGesture:
		_acercar(1.0 / maxf((ev as InputEventMagnifyGesture).factor, 0.01))
		accept_event()


func _girar(rel: Vector2) -> void:
	_giro -= rel.x * 0.008
	_alzada = clampf(_alzada + rel.y * 0.006, 0.1, 1.45)
	_poner_orbita()


func _acercar(f: float) -> void:
	var r := piezas.radio if piezas != null else 18.0
	_dist = clampf(_dist * f, r * 0.3, r * 1.6)
	_poner_orbita()


func ir_a(f: int) -> void:
	## Como Obra3D: salta o pasa suave a la fase `f` (1 a 5).
	if not Movimiento.activo():
		fase = float(f)
		return
	create_tween().tween_property(self, "fase", float(f), 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func reproducir() -> void:
	fase = 1.0
	create_tween().tween_property(self, "fase", 5.0, 5.0).set_trans(Tween.TRANS_LINEAR)


func _levantar() -> void:
	## Muestra lo construido a la fase actual: las cajas de la obra se levantan de la más baja a la más alta, cada una desde su base y
	## en un tiempo según su alto (un edificio sube piso a piso). Lo que ya existía se ve siempre. Fase 5: la obra entera, en
	## movimiento y con luces.
	if piezas == null or _fija == null:
		return
	var hecho := (0.05 + 0.95 * clampf((fase - 1.0) / 4.0, 0.0, 1.0)) * _total if fase < 4.99 else INF
	_hechas = 0.0
	_vol = 0.0
	var vol_total := 0.0
	for i in _base.size():
		if _orden[i] < 0:  # lo que ya existía no cambia
			continue
		var f := clampf((hecho - _inicio[i]) / _peso[i], 0.0, 1.0)
		vol_total += _peso[i]
		_vol += _peso[i] * f
		if f > 0.0:
			_hechas += 1.0
		if _slot[i] >= 0:  # una luz de la obra: crece desde su base; la que falta no se ve (el resto lo hace el sombreador)
			var tr := _base[i]
			var alto := maxf(tr.basis.get_scale().y, 0.001)
			if f < 1.0:
				tr.basis = tr.basis.scaled_local(Vector3(1.0, f, 1.0)) if f > 0.0 else Basis.from_scale(Vector3(0.0001, 0.0001, 0.0001))
				tr.origin.y -= 0.5 * alto * (1.0 - f)
			_fija.set_instance_transform(_slot[i], tr)
	_horno.set_shader_parameter("hecho", minf(hecho, 1e30))
	_vol = _vol / vol_total if vol_total > 0.0 else 1.0
	if _movil != null:
		_movil.visible_instance_count = -1 if fase >= 4.99 else 0
	if fase < 4.99:
		for l in piezas.luces:
			_fija.set_instance_color(_slot[int(l[0])], MaquetaPiezas.APAGADA)
	elif _t >= 0.0:  # terminada: vuelven las luces y los móviles a su avance
		var t := _t
		_t = -1.0
		poner_t(t)
	_repintar()


func levantadas() -> int:
	## Cajas de la obra que se ven (enteras o a medio levantar) a la fase actual (las pruebas: el dibujo sin pantalla no guarda las
	## posiciones). Lo que ya existía no cuenta: se ve siempre.
	return _n_obra if _hechas < 0.0 else mini(ceili(_hechas), _n_obra)


func construido() -> float:
	## Parte de la obra que se ve construida (0 a 1, pesada por el alto de cada caja) a la fase actual.
	return _vol


func de_obra() -> int:
	return _n_obra

