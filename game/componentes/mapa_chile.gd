class_name MapaChile
extends Control
## Mapa nacional: regiones reales coloreadas por aprobación, mar y marcadores de obras.

signal region_tocada(id: String)

## Geometría triangulada una sola vez por ejecución (la geografía no cambia): abrir Día/Nación ya no la recalcula.
static var _cache: Dictionary = {}

var estirar_x: float = 2.3  # licencia gráfica: Chile es muy angosto para una pantalla vertical

var _piezas: Dictionary = {}  # id -> Array[PackedVector2Array] normalizadas (contornos)
var _mallas: Dictionary = {}  # id -> ArrayMesh pretriangulada
var _banda_y: Dictionary = {}  # id -> Vector2(y_min, y_max)
var _ancho_rel: float = 0.2
var valores: Dictionary = {}
var colores: Dictionary = {}  # id -> Color: otra capa sobre la aprobación (CapasPintura: obras, alcaldes o gobernadores); vacío, manda `valores`
var atenuadas: Dictionary = {}  # id -> true: región que no está en juego (segunda votación de gobernadores), en tono apagado
var seleccion: String = "":
	set(v):
		if v != seleccion:
			seleccion = v
			queue_redraw()
			MiniMapa.al_dia(self)
var obras: Dictionary = {}  # id -> cantidad de obras en curso
var obra_tipo: Dictionary = {}  # id -> ícono de la obra de la región (CapasMapa.tipo_obra, §FB #128)
var obra_avance: Dictionary = {}  # id -> fracción (0 a 1) de su obra más avanzada: anillo del marcador (ObrasVista, ronda 12)
var obra_hito: Dictionary = {}  # id -> true: una obra de la región cambió de etapa esta semana (onda dorada en el marcador)
var invierno: bool = false  # junio a agosto: nieve en la cordillera (MapaDecor.capa_base, §FB #130)
var islas: Dictionary = {}  # Rapa Nui y Juan Fernández (data/geo/regiones_mapa.json › islas): recuadros (#124)
var bastion: String = ""
var _ciudades: Array = []
var _proy: Dictionary = {}  # proyección de tools/geo/simplificar_regiones.py (coslat, x0, y1, alto): ubica puntos reales (puertos, #129)
var _este: PackedVector2Array = PackedVector2Array()  # borde oriental (Cordillera) por franjas de latitud
var propuestas: Dictionary = {}
var _decor: Control
var animar: bool = true
const RELIEVE_ALTA := "res://game/arte/relieve_2x.png"  # 1120×2400, generado con tools/geo/relieve.py 8 2 game/arte/relieve_2x.png
var _relieve: Texture2D
var x_centro_rel: float = 0.5
var leyenda: bool = true
var margen_leyenda: float = 0.0  # px libres a la derecha de la leyenda (p. ej. el riel de regiones)
var ciudades_visibles: bool = true
var zonas_rotulos: Array[Rect2] = []  # botones sobre el mapa (AccesosMapa, AccesosEquipo): ningún nombre de ciudad queda debajo
var _camara := Transform2D.IDENTITY  # golpe de cámara al recibir una carta (dirección visual v4); el fondo no se mueve
var _onda: Dictionary = {}  # {pos, t, color}: ondas del último impacto
var _destello_id: String = ""
var _destello: float = 0.0
var _reaccion: Tween
var _vivo: Control  # capa animada barata: tendencias, bastión, obras y propuestas (solo ella se redibuja cada cuadro)
var _previos: Dictionary = {}
var _tendencia: Dictionary = {}  # id -> +1 / -1 desde el último cambio de aprobación regional
var _t: float = 0.0
var _contornos_px: Dictionary = {}  # id -> contornos ya transformados y cerrados (caché por tamaño: la capa viva los dibuja cada cuadro)
var _centros_px: Dictionary = {}
var _tam_px: Vector4 = Vector4(-1, -1, -1, -1)  # tamaño, centro horizontal y estiramiento: lo que mueve los contornos
var enlace: Control:  # tarjeta de la región elegida: la maqueta la une con una línea punteada a su región
	set(v):
		enlace = v
		if v != null and not v.item_rect_changed.is_connected(queue_redraw):  # el riel lo reasigna en cada actualización
			v.item_rect_changed.connect(queue_redraw)
		queue_redraw()
var _trazos: Dictionary = {}  # signo -> TrazoTendencia: contornos de las regiones que suben (+1) o bajan (-1)
var _segs_pendientes: Dictionary = {}  # signo -> segmentos recién calculados que aún no pasan a la malla
var _segs_clave := Vector4(-2, -2, -2, -2)
var _segs_de: Dictionary = {}  # la tendencia con que se armó la caché (se reasigna al cambiar)
var _zoom := MapaZoom.new()  # acercar y desplazar (pedido del usuario del 27-nov); se compone con la cámara
var _ver_todo: Button
var _mini: MiniMapa  # Chile completo con el marco de lo que se ve, y «Ver todo» debajo
var nombres: Dictionary = {}  # id -> nombre de la región: se rotulan al acercar
var _rotulos: Array = []  # [[id, área de toque]] de los nombres dibujados
var _fuegos: Array[Dictionary] = []  # {pos, inicio, color}: obra terminada (dirección visual v4)


func cargar_geo(geo: Dictionary) -> void:
	_ancho_rel = float(geo["ancho_rel"])
	_ciudades = geo.get("ciudades", [])
	_proy = geo.get("proy", {})
	islas = geo.get("islas", {})
	_zoom.region_en = func(p: Vector2) -> String: return MapaGeometria.region_en(_banda_y, (p.y - 8.0) / maxf(1.0, size.y - 16.0))  # tope de zoom por región (#115)
	var ruta_relieve := "res://data/geo/relieve.png"
	if Disposicion.escritorio and ResourceLoader.exists(RELIEVE_ALTA):  # Windows: relieve al doble de resolución (E1); Android conserva la imagen de siempre
		ruta_relieve = RELIEVE_ALTA
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS  # la imagen se reduce al dibujarla: con mipmaps no se dentan los bordes
	if ResourceLoader.exists(ruta_relieve):
		_relieve = load(ruta_relieve)
	if _cache.has("piezas"):
		_piezas = _cache["piezas"]
		_mallas = _cache["mallas"]
		_banda_y = _cache["banda_y"]
	else:
		_cache = MapaGeometria.triangular(geo, _ancho_rel)
		_piezas = _cache["piezas"]
		_mallas = _cache["mallas"]
		_banda_y = _cache["banda_y"]
	_este = MapaGeometria.borde_este(_piezas)
	if _vivo == null:
		_vivo = Control.new()
		_vivo.set_anchors_preset(Control.PRESET_FULL_RECT)
		_vivo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_vivo.draw.connect(_dibujar_vivo)
		add_child(_vivo)
		ProcesoVisible.atar(self)  # #228: bajo un panel o el mapa urbano no procesa
	if animar and _decor == null:
		_decor = MapaDecor.new()
		_decor.mapa = self
		_decor.set_anchors_preset(Control.PRESET_FULL_RECT)
		_decor.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_decor)
	queue_redraw()


func actualizar(p_valores: Dictionary, p_obras: Dictionary = {}, p_propuestas: Dictionary = {}) -> void:
	accessibility_name = tr("Mapa de Chile por aprobación: toca una región o usa la lista de regiones") if mouse_filter != MOUSE_FILTER_IGNORE else accessibility_name  # §R11; la descripción la pone quien sabe el orden (PantallaDia), y el nombre de uno que solo se mira, quien lo crea
	var cambios := {}
	for id in p_valores.keys():
		if _previos.has(id) and absf(float(p_valores[id]) - float(_previos[id])) >= 0.3:
			cambios[id] = 1 if float(p_valores[id]) > float(_previos[id]) else -1
	if not cambios.is_empty():
		_tendencia = cambios  # laten las regiones que se movieron en el último cambio
	_previos = p_valores.duplicate()  # copia: el estado modifica el diccionario en su lugar
	for id in obras.keys():  # una obra salió de «en curso»: se terminó esta semana
		if int(p_obras.get(id, 0)) < int(obras[id]):
			lanzar_fuegos(id, 2.6)  # tras el telón de fin de semana
	valores = p_valores
	obras = p_obras
	propuestas = p_propuestas
	queue_redraw()
	MiniMapa.al_dia(self)


func _cam() -> Transform2D:
	## Vista del jugador (zoom y desplazamiento) sobre la cámara de las reacciones (golpe al recibir una carta).
	return _zoom.vista() * _camara


func a_pantalla(p: Vector2) -> Vector2:
	## Punto del mapa (centro(), contornos) a coordenadas del control, con el zoom y la cámara aplicados.
	return _cam() * p


func punto_geo(lat: float, lon: float) -> Vector2:
	## Latitud y longitud reales a píxeles del control (con zoom), con la misma proyección que las regiones; INF sin geografía.
	if _proy.is_empty():
		return Vector2.INF
	var alto := float(_proy["alto"])
	return _cam() * _transformar(Vector2((lon * float(_proy["coslat"]) - float(_proy["x0"])) / alto, (float(_proy["y1"]) - lat) / alto))


func ancho_natural() -> float:
	## Ancho de Chile en pantalla sin estirar, con el alto actual del mapa (para calcular `estirar_x` según el espacio libre).
	return maxf(1.0, _ancho_rel * (size.y - 16.0))


func _transformar(p: Vector2) -> Vector2:
	var h := size.y - 16.0
	var ancho := _ancho_rel * h * estirar_x
	return Vector2(size.x * x_centro_rel - ancho * 0.5 + p.x * h * estirar_x, 8.0 + p.y * h)


func _draw() -> void:
	## Quieto, la capa base (océano, regiones, contornos, Cordillera y ciudades) sale de una textura pintada una vez
	## (UrbanoCache): ~7,7 ms de CPU de render menos por cuadro (tests/medir_transiciones.gd). Mientras reacciona a una
	## carta (golpe de cámara, destello, ondas) se dibuja en vivo.
	var animando := _camara != Transform2D.IDENTITY or _onda.has("pos") or _destello > 0.0
	if animando:
		_pintar_base(self, Transform2D.IDENTITY, _cam())
	elif _zoom.moviendo and _textura_base != null:  # pellizco o arrastre: la caché anterior se mueve con el dedo y se repinta al soltar
		draw_rect(Rect2(Vector2.ZERO, size), Color("#0E2B45"))  # océano bajo lo que el arrastre deja al descubierto
		draw_set_transform_matrix(_zoom.vista() * _vista_cache.affine_inverse())
		draw_texture_rect(_textura_base.get_texture(), Rect2(Vector2.ZERO, size), false)
		draw_set_transform_matrix(_cam())
	else:
		_base_en_cache()
		draw_texture_rect(_textura_base.get_texture(), Rect2(Vector2.ZERO, size), false)
		draw_set_transform_matrix(_cam())
	if _onda.has("pos"):  # ondas del impacto de la carta en la región
		var o := _onda
		var t: float = o["t"]
		for k in range(2):
			var tk := clampf(t * 1.25 - 0.22 * float(k), 0.0, 1.0)
			if tk > 0.0:
				draw_arc(o["pos"], 6.0 + 54.0 * tk, 0.0, TAU, 48, Color(o["color"], (1.0 - tk) * 0.9), 3.0 - 1.5 * tk, true)
		draw_circle(o["pos"], 7.0 * (1.0 - t), Color(Tema.CREMA, 1.0 - t))
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if enlace != null and enlace.is_visible_in_tree() and _banda_y.has(seleccion):
		var desde := _cam() * centro(seleccion)
		var r := get_global_transform().affine_inverse() * enlace.get_global_rect()
		var hasta := Vector2(r.position.x - 2.0, clampf(desde.y, r.position.y + 14.0, r.end.y - 14.0))
		if hasta.x - desde.x > 16.0:
			draw_dashed_line(desde + (hasta - desde).normalized() * 7.0, hasta, Color(Tema.ORO, 0.85), 1.5, 5.0)
			draw_circle(desde, 3.0, Tema.ORO)
	if leyenda:
		MapaDecor.leyenda(self, self)
	var ids: Array = _banda_y.keys()
	if ids.has(seleccion):  # el nombre de la región elegida va primero: nunca lo tapa otro
		ids.erase(seleccion)
		ids.push_front(seleccion)
	_rotulos = MapaZoom.rotular(self, nombres, ids, _zoom.zoom, func(id: String) -> Vector2: return _cam() * centro(id))  # nombres al acercar
	if _vivo != null:
		_vivo.queue_redraw()  # obras y propuestas se dibujan en la capa viva (siguen al golpe de cámara)


func _pintar_base(ci: CanvasItem, base: Transform2D, cam: Transform2D) -> void:
	var fino := ci != self  # pintado a la caché (UrbanoCache): calidad alta sin costo por cuadro
	ci.draw_set_transform_matrix(base)
	var fondo := PackedColorArray([Color("#0E2B45"), Color("#0E2B45"), Color("#0A1E31"), Color("#0A1E31")])
	ci.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]), fondo)
	var reja := PackedVector2Array()  # cuadrícula y olas en una sola llamada de dibujo cada una (antes ~220 llamadas por cuadro)
	for gx in range(0, int(size.x), 26):
		reja.append_array([Vector2(gx, 0), Vector2(gx, size.y)])
	for gy in range(0, int(size.y), 26):
		reja.append_array([Vector2(0, gy), Vector2(size.x, gy)])
	ci.draw_multiline(reja, Color(1, 1, 1, 0.035), 1.0)
	var olas := PackedVector2Array()
	var fila := 0
	for gy in range(14, int(size.y), 20):
		for gx in range(int(fila % 2) * 15, int(size.x), 30):
			for k in range(5):  # arco de 6 puntos entre 0,15π y 0,85π, como draw_arc
				var a0 := PI * (0.15 + 0.14 * float(k))
				olas.append_array([Vector2(gx, gy) + Vector2(cos(a0), sin(a0)) * 4.5, Vector2(gx, gy) + Vector2(cos(a0 + PI * 0.14), sin(a0 + PI * 0.14)) * 4.5])
		fila += 1
	if not olas.is_empty():  # un mapa aún sin tamaño no tiene olas
		ci.draw_multiline(olas, Color(0.55, 0.78, 1.0, 0.10), 1.2)
	ci.draw_set_transform_matrix(base * cam)
	for id in _piezas.keys():
		var col := MapaDecor.color_en_juego(self, id)
		if id == seleccion:
			col = col.lightened(0.18)
		if id == _destello_id and _destello > 0.0:
			col = col.lerp(Tema.CREMA, 0.55 * _destello)
		if _mallas.has(id):
			var h := size.y - 16.0
			if fino:  # sombra en dos capas (lejana y tenue, cercana y más oscura): borde más suave que una sola sombra dura
				ci.draw_set_transform_matrix(base * cam * Transform2D(0.0, Vector2(h * estirar_x, h), 0.0, _transformar(Vector2.ZERO) + Vector2(7.0, 8.5)))
				ci.draw_mesh(_mallas[id], null, Transform2D.IDENTITY, Color(0, 0, 0, 0.16))
			ci.draw_set_transform_matrix(base * cam * Transform2D(0.0, Vector2(h * estirar_x, h), 0.0, _transformar(Vector2.ZERO) + (Vector2(3.5, 4.0) if fino else Vector2(5.0, 6.0))))
			ci.draw_mesh(_mallas[id], null, Transform2D.IDENTITY, Color(0, 0, 0, 0.30 if fino else 0.38))
			var origen := _transformar(Vector2.ZERO)
			ci.draw_set_transform_matrix(base * cam * Transform2D(0.0, Vector2(h * estirar_x, h), 0.0, origen))
			ci.draw_mesh(_mallas[id], null, Transform2D.IDENTITY, col)
			if _relieve != null:
				ci.draw_mesh(_mallas[id], _relieve, Transform2D.IDENTITY, Color(1, 1, 1, 0.7))
			ci.draw_set_transform_matrix(base * cam)
	var bordes := PackedVector2Array()  # contornos (116 piezas): uno solo draw_multiline tras los rellenos; la región elegida va encima
	for id in _piezas.keys():
		if id != seleccion:
			for pts in _contornos(id):
				bordes.append_array(_segmentos(pts))
	# suavizado solo al pintar la caché (una vez por cambio): en vivo (golpe de cámara) sigue sin suavizado, que triplicaba la CPU de render
	ci.draw_multiline(bordes, Color(1, 0.97, 0.9, 0.5), 1.0 if fino else 0.9, fino)
	for pts in (_contornos(seleccion) if _piezas.has(seleccion) else []):
		ci.draw_polyline(pts, Tema.ORO, 2.5, true)
	var cerros := PackedVector2Array()  # Cordillera: todos los cerros en un solo arreglo de triángulos (antes 3 llamadas por cerro)
	var tonos := PackedColorArray()
	for i in range(0, _este.size(), 2):
		var q := _transformar(_este[i] + Vector2(0.004, 0.0))
		var h := 5.0 + float((i * 7) % 4)
		var q2 := q + Vector2(9.0, 7.0)
		cerros.append_array([q + Vector2(-5, h * 0.6), q + Vector2(0, -h), q + Vector2(5, h * 0.6), q + Vector2(-2.2, -h * 0.35), q + Vector2(0, -h),
			q + Vector2(2.2, -h * 0.35), q2 + Vector2(-3.5, 3), q2 + Vector2(0, -3.5), q2 + Vector2(3.5, 3)])
		for c: Color in [Color("#2F6288", 0.65), Color(1, 1, 1, 0.55), Color("#2F6288", 0.35)]:
			tonos.append_array([c, c, c])
	if not cerros.is_empty():
		var idx := PackedInt32Array(range(cerros.size()))
		RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), idx, cerros, tonos)
	MapaDecor.capa_base(ci, self, base)  # nieve de invierno y recuadros de las islas: en la caché, sin costo por cuadro
	ci.draw_set_transform_matrix(base)  # ciudades: posición con zoom, pero letra y punto a tamaño fijo (nítidos a cualquier zoom)
	MapaDecor.rotulos_ciudades(ci, self, cam, fino)


var _textura_base: UrbanoCache
var _vista_cache := Transform2D.IDENTITY  # encuadre con que se pintó la caché (para moverla durante un gesto sin repintar)


func _base_en_cache() -> void:
	if _textura_base == null:
		_textura_base = UrbanoCache.new()
		add_child(_textura_base)
	var s := clampf(get_viewport().get_final_transform().get_scale().x, 1.0, 4.0)  # escala real de la pantalla: nítido en el teléfono
	var clave := "%d|%s|%.3f|%.3f|%s|%s|%.2f|%.3f|%s|%s|%s" % [hash([valores, colores]), seleccion, estirar_x, x_centro_rel, ciudades_visibles, _relieve != null, s, _zoom.zoom, _zoom.pan.round(), invierno, zonas_rotulos]
	var vista := _zoom.vista()  # la caché se repinta solo cuando cambian el zoom o el encuadre
	_vista_cache = vista
	_textura_base.pintar = func(ci: CanvasItem) -> void: _pintar_base(ci, Transform2D(0.0, Vector2(s, s), 0.0, Vector2.ZERO), vista)
	_textura_base.preparar(size, s, clave)


func reaccionar(id: String, color: Color) -> void:
	## El mapa recibe la carta: golpe de cámara hacia la región (acerca y rebota con un leve temblor), ondas y destello.
	if not Movimiento.activo():
		return
	var p := centro(id) if _banda_y.has(id) else size * 0.5
	var onda := {"pos": p, "t": 0.0, "color": color}  # propia de esta reacción: dos cartas seguidas no se pisan
	_onda = onda
	_destello_id = id
	if _reaccion != null and _reaccion.is_valid():
		_reaccion.kill()  # la reacción nueva reemplaza a la anterior (cámara, destello y ondas)
	var fuerza := 1.0 if Movimiento.intenso() else 0.0  # con «Reducir movimiento»: ondas y destello, sin golpe de cámara
	_reaccion = create_tween()
	_reaccion.tween_method(func(t: float) -> void:
		var s := 1.0 + 0.07 * fuerza * sin(t * 2.6 * PI) * exp(-3.2 * t)
		var temblor := Vector2(sin(t * 41.0), cos(t * 33.0)) * 3.0 * fuerza * pow(1.0 - t, 2.0)
		_camara = Transform2D(0.0, Vector2(s, s), 0.0, p * (1.0 - s) + temblor)
		_destello = 1.0 - t
		onda["t"] = t
		if t >= 1.0:
			_camara = Transform2D.IDENTITY
			_destello = 0.0
			if _onda == onda:
				_onda = {}
		queue_redraw(), 0.0, 1.0, 0.9)


func lanzar_fuegos(id: String, demora: float = 0.0, sonido: bool = true) -> void:
	## Tres fuegos artificiales (oro, crema y rojo) sobre la región de una obra terminada (o de Año Nuevo, sin sonido).
	if not Movimiento.intenso() or not _banda_y.has(id):
		return
	for k in range(3):
		_fuegos.append({"id": id, "dx": -18.0 + 18.0 * float(k), "inicio": _t + demora + 0.28 * float(k), "color": [Tema.ORO, Tema.CREMA, Tema.ROJO][k]})
	if sonido:
		get_tree().create_timer(demora).timeout.connect(func() -> void: Feedback.sonar("exito"))


func poner_fiesta(f: String) -> void:
	## Feriado de la semana para la capa decorada (Feriados.fiesta_semana, issue #112).
	if _decor != null:
		(_decor as MapaDecor).fiesta = f


func ids_regiones() -> Array:
	## Ids de las regiones dibujadas (para efectos que recorren el país, §FB).
	return _banda_y.keys()


func posicion_global(id: String) -> Vector2:
	## Punto de la región en coordenadas de pantalla (destino de la carta que vuela).
	return get_global_transform() * (_cam() * centro(id) if _banda_y.has(id) else size * 0.5)


func _contornos(id: String) -> Array:
	## Contornos de la región en píxeles, cerrados. Se recalculan solo si cambia el tamaño del mapa
	## (antes se transformaban ~3.000 puntos en cada cuadro de la capa viva: ~0,8 ms en escritorio).
	var clave := Vector4(size.x, size.y, x_centro_rel, estirar_x)
	if clave != _tam_px:
		_contornos_px.clear()
		_centros_px.clear()
		_tam_px = clave
	if not _contornos_px.has(id):
		var lista: Array = []
		for pieza in _piezas.get(id, []):
			var pts := PackedVector2Array()
			for p in pieza:
				pts.append(_transformar(p))
			if not pts.is_empty():
				pts.append(pts[0])
			lista.append(pts)
		_contornos_px[id] = lista
	return _contornos_px[id]


static func _segmentos(pts: PackedVector2Array) -> PackedVector2Array:
	## Polilínea como pares de puntos para draw_multiline (sin arreglos temporales por segmento).
	var r := PackedVector2Array()
	if pts.size() < 2:
		return r
	r.resize((pts.size() - 1) * 2)
	for i in range(pts.size() - 1):
		r[i * 2] = pts[i]
		r[i * 2 + 1] = pts[i + 1]
	return r


func centro(id: String) -> Vector2:
	## Centroide aproximado (en píxeles del control) de la pieza más grande de la región (en caché por tamaño).
	_contornos(id)  # valida la caché con la clave actual
	if not _centros_px.has(id):
		_centros_px[id] = _centro_calculado(id)
	return _centros_px[id]


func _centro_calculado(id: String) -> Vector2:
	var mejor: PackedVector2Array = PackedVector2Array()
	for pieza in _piezas.get(id, []):
		if pieza.size() > mejor.size():
			mejor = pieza
	if mejor.is_empty():
		return Vector2.ZERO
	var acc := Vector2.ZERO
	for p in mejor:
		acc += p
	return _transformar(acc / float(mejor.size()))


func _gui_input(event: InputEvent) -> void:
	## Pellizco, rueda, doble toque y arrastre van a MapaZoom; un toque simple (soltar sin arrastrar) elige la región.
	var r := _zoom.gestionar(event, size, self, _al_cambiar_vista)
	if r.get("consumido", false):
		accept_event()
	if r.has("toque"):
		for rt in _rotulos:  # tocar el nombre de una región la elige (área ≥ 44 px)
			if (rt[1] as Rect2).has_point(r["toque"]):
				seleccion = String(rt[0])
				queue_redraw()
				region_tocada.emit(seleccion)
				return
		_elegir_en(_cam().affine_inverse() * Vector2(r["toque"]))


func _notification(what: int) -> void:
	if what == NOTIFICATION_ACCESSIBILITY_UPDATE:  # sin rol, el lector de pantalla se salta un dibujo aunque tenga nombre
		AccessibilityServer.update_set_role(get_accessibility_element(), AccessibilityServer.ROLE_IMAGE)
	if what == NOTIFICATION_RESIZED and _zoom.acercado():  # el control cambió de tamaño con zoom: la vista vuelve a sus límites
		_zoom.limitar(size)
		_al_cambiar_vista()


func _al_cambiar_vista() -> void:
	if _mini == null:
		_mini = MiniMapa.crear(self)
		_ver_todo = _mini.ver_todo
		_ver_todo.pressed.connect(func() -> void: _zoom.ir_a(1.0, size * 0.5, size, self, _al_cambiar_vista))
	_mini.acomodar()
	queue_redraw()


func _elegir_en(pos: Vector2) -> void:
	var mejor := MapaGeometria.region_en(_banda_y, (pos.y - 8.0) / maxf(1.0, size.y - 16.0))
	if mejor != "":
		seleccion = mejor
		queue_redraw()
		region_tocada.emit(mejor)


func _process(delta: float) -> void:
	## Solo la capa viva se redibuja; con Animaciones apagado queda quieta (dibujada una vez por cambio).
	if _vivo == null or not Movimiento.activo() or not is_visible_in_tree():
		return
	_t += delta
	if Movimiento.toca_redibujar(self, delta):
		_vivo.queue_redraw()


func _dibujar_vivo() -> void:
	MapaVivo.dibujar(self, _vivo)


func acercar_a(id: String) -> void:
	## El riel elige una región: el mapa se acerca sobre ella (sin animación con «Reducir movimiento»).
	if _banda_y.has(id):
		_zoom.ir_a(2.0, _cam() * centro(id), size, self, _al_cambiar_vista)
