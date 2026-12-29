class_name MapaDecor
extends Control
## Capa animada sobre el mapa: barcos que se mecen y pulso sobre la región elegida. Barata: solo redibuja ~20 fps.
## Con Ajustes › «Reducir movimiento» (o sin animaciones) se dibuja quieta: un solo dibujado y sin redibujar en _process.

var mapa: MapaChile
var _t: float = 0.0
var _acum: float = 0.0
var _animado: bool = true
var fiesta: String = "":  # Feriados.fiesta_semana(): luces en Navidad o fuegos de Año Nuevo (issue #112); Fiestas Patrias sin banderas en el mapa
	set(v):
		if v != fiesta:
			fiesta = v
			queue_redraw()
var _fuegos_prox: float = 0.0
var incendios: Array = []:  # §FB #132: regiones con un incendio forestal reciente en verano (CapasMapa.incendios)
	set(v):
		if v != incendios:
			incendios = v
			queue_redraw()
## Ítem 61 (29-dic-2026): barcos cargados que zarpan de los puertos cuando crece la economía (0 a 3, CapasMapa.barcos_carga) y un
## bus o un tren que llega a la región de una obra de transporte terminada la semana anterior (unos segundos al abrir el mapa).
var barcos: int = 0:
	set(v):
		if v != barcos:
			barcos = v
			queue_redraw()
var llegadas: Array = []:
	set(v):
		if v != llegadas:
			llegadas = v
			_llegada_desde = _t
			queue_redraw()
var _llegada_desde: float = 0.0
var _lote := LoteTrazos.new()  # puertos, barcos y vehículos: una llamada de dibujo por grupo
const LLEGADA_S := 9.0
## Salidas de carga: puerto (latitud y longitud, como en PUERTOS) y su carga (cobre, fruta, celulosa).
const CARGA := [["Antofagasta", -23.650, -70.400, "cobre"], ["San Antonio", -33.593, -71.616, "fruta"], ["Talcahuano", -36.715, -73.115, "celulosa"]]
var pulso: String = ""  # §FB #59: región de un evento regional recién llegado (late unos segundos)
var _pulso_desde: float = 0.0
const PULSO_S := 5.0  # cuánto late la región del evento (presentación)
const NIEVE_DESDE_LAT := -27.0  # #130: la nieve de invierno cubre la cordillera desde Atacama al sur
const RECUADRO := Vector2(80.0, 48.0)  # #124: recuadro de cada isla oceánica (Rapa Nui, Juan Fernández)
const ALTO_MIN_RECUADROS := 420.0  # en mapas más bajos (el día en el teléfono) no hay sitio: los recuadros no se dibujan
## Puertos reales (lista de bots #129): nombre, latitud y longitud de la ciudad puerto (fuente: data/fuentes.json › puertos_chile_2026).
## Se marcan con un ancla; un barco se mece frente a Valparaíso (antes dos, uno encima del otro y sobre el nombre).
const PUERTOS := [
	["Arica", -18.476, -70.321], ["Iquique", -20.204, -70.152], ["Antofagasta", -23.650, -70.400],
	["Coquimbo", -29.950, -71.339], ["Valparaíso", -33.036, -71.628], ["San Antonio", -33.593, -71.616],
	["Talcahuano", -36.715, -73.115], ["Puerto Montt", -41.486, -72.940], ["Punta Arenas", -53.163, -70.909],
]


func _ready() -> void:
	_actualizar_modo()
	ProcesoVisible.atar(self, null, _al_verse)  # #228: oculto (bajo un panel) no procesa


func _al_verse() -> bool:
	_actualizar_modo()
	return _animado


func _actualizar_modo() -> void:
	## Fija el modo según el ajuste; al pasar a estático se dibuja una última vez con la fase en cero.
	var nuevo := Movimiento.intenso()
	if nuevo == _animado and is_processing() == nuevo:
		return
	_animado = nuevo
	set_process(_animado)
	if not _animado:
		_llegada_desde = -LLEGADA_S  # la llegada ya pasó: al volver a animar no se repite
		_t = 0.0
		_acum = 0.0
		queue_redraw()


func _process(delta: float) -> void:
	if not Movimiento.intenso():
		_actualizar_modo()
		return
	_t += delta
	_acum += delta
	if _acum >= 0.05 and is_visible_in_tree():
		_acum = 0.0
		queue_redraw()
	if fiesta == "anio_nuevo" and mapa != null and _t >= _fuegos_prox and is_visible_in_tree():
		_fuegos_prox = _t + 2.4
		mapa.lanzar_fuegos("valparaiso", 0.0, false)  # Año Nuevo en Valparaíso, sin sonido para no cansar


func pulsar(id: String) -> void:
	## La región del evento late PULSO_S segundos (también con «Reducir movimiento», entonces como anillo quieto).
	pulso = id
	_pulso_desde = _t
	queue_redraw()
	if is_inside_tree():
		var ref: WeakRef = weakref(self)  # el temporizador sobrevive al mapa: si se cambió de pantalla, no toca nada
		get_tree().create_timer(PULSO_S).timeout.connect(func() -> void:
			var yo: MapaDecor = ref.get_ref()
			if yo != null and yo.pulso == id:
				yo.pulso = ""
				yo.queue_redraw())


func _barco(c: Vector2) -> void:
	var y := sin(_t * 1.6 + c.x) * 1.6
	var o := c + Vector2(0, y)
	_lote.cuad(o + Vector2(-9, 0), o + Vector2(9, 0), o + Vector2(6, 5), o + Vector2(-6, 5), Tema.CREMA)
	_lote.cuad(o + Vector2(-1, -1), o + Vector2(-1, -12), o + Vector2(7, -1), o + Vector2(7, -1), Tema.ROJO)
	_lote.linea(o + Vector2(-1, -1), o + Vector2(-1, -13), Tema.CREMA, 1.2)
	_lote.arco(o + Vector2(0, 7), 8.0, PI * 0.1, PI * 0.9, 8, Color(0.6, 0.85, 1.0, 0.35), 1.2)


func _carga() -> void:
	## Barcos que zarpan mar adentro desde los puertos de carga, de a uno por puerto; con «Reducir movimiento», quietos a media salida.
	for k in range(mini(barcos, CARGA.size())):
		var c := mapa.punto_geo(float(CARGA[k][1]), float(CARGA[k][2]))
		if c == Vector2.INF:
			continue
		var f := fmod(_t * 0.045 + 0.3 + 0.27 * float(k), 1.0) if _animado else 0.45
		var a := smoothstep(0.0, 0.08, f) * (1.0 - smoothstep(0.82, 1.0, f))  # aparece al salir y se pierde en el horizonte
		_carguero(c + Vector2(-16.0 - 70.0 * f, 14.0 + 10.0 * f), String(CARGA[k][3]), a)
	_lote.soltar(self)  # puertos, velero y barcos de carga en una sola llamada de dibujo


func _carguero(c: Vector2, carga: String, a: float) -> void:
	## Carguero claro (como el velero de Valparaíso, se lee sobre el mar oscuro) con tres contenedores del color de su carga.
	var o := c + Vector2(0, sin(_t * 1.4 + c.y) * 1.2)
	var col: Color = {"cobre": Tema.BAJA, "fruta": Tema.SUBE, "celulosa": Tema.ORO}[carga]
	_lote.cuad(o + Vector2(-15, 0), o + Vector2(14, 0), o + Vector2(10, 7), o + Vector2(-12, 7), Color(Tema.CREMA, a))
	_lote.linea(o + Vector2(-13, 3.5), o + Vector2(12, 3.5), Color(Tema.ROJO, a), 1.4)  # franja del casco
	for j in range(3):  # los contenedores: la economía que crece sale por el mar
		_lote.rect(Rect2(o + Vector2(-11.0 + 6.0 * float(j), -5.5), Vector2(5.2, 5.5)), Color(col if j != 1 else col.darkened(0.25), a))
	_lote.rect(Rect2(o + Vector2(8, -9), Vector2(4, 9)), Color(Tema.CREMA, a))  # puente de mando
	_lote.arco(o + Vector2(18, 4), 6.0, PI * 0.6, PI * 1.4, 6, Color(Tema.CELESTE, 0.5 * a), 1.2)  # estela


func _bus(c: Vector2, a: float) -> void:
	## Bus eléctrico que llega a la región: carrocería oro con borde oscuro (se lee sobre cualquier color de región), ventanas y ruedas.
	var r := Rect2(c + Vector2(-13, -7), Vector2(26, 12))
	_lote.rect(r.grow(1.2), Color(Tema.TINTA, a))
	_lote.rect(r, Color(Tema.ORO, a))
	for j in range(4):
		_lote.rect(Rect2(c + Vector2(-11.0 + 6.0 * float(j), -5.0), Vector2(4.4, 4.0)), Color(Tema.TINTA.lightened(0.35), a))
	_lote.disco(c + Vector2(-7, 5.5), 2.6, Color(Tema.TINTA, a))
	_lote.disco(c + Vector2(7, 5.5), 2.6, Color(Tema.TINTA, a))


func _tren(c: Vector2, a: float) -> void:
	## Tren de dos coches que llega a la región de un Metro, tranvía o tren terminado: mismos colores que el bus.
	for j in range(2):
		var r := Rect2(c + Vector2(-17.0 + 18.0 * float(j), -6.0), Vector2(16, 10))
		_lote.rect(r.grow(1.2), Color(Tema.TINTA, a))
		_lote.rect(r, Color(Tema.ORO, a))
		for w in range(2):
			_lote.rect(Rect2(r.position + Vector2(2.5 + 6.0 * float(w), 2.0), Vector2(4.4, 3.6)), Color(Tema.TINTA.lightened(0.35), a))
	_lote.linea(c + Vector2(-19, 6.5), c + Vector2(19, 6.5), Color(Tema.TINTA, a), 1.6)  # el riel


func _ancla(c: Vector2) -> void:
	## Puerto: punto crema con anillo oceánico y un ancla mínima (sin texto: los nombres de ciudad ya están en el mapa).
	_lote.disco(c, 4.2, Color(Tema.OCEANO, 0.85))
	_lote.linea(c + Vector2(0, -2.6), c + Vector2(0, 2.4), Tema.CREMA, 1.2)
	_lote.arco(c + Vector2(0, 0.6), 2.2, PI * 0.15, PI * 0.85, 6, Tema.CREMA, 1.2)


func _draw() -> void:
	if mapa == null:
		return
	for p in PUERTOS:
		var c := mapa.punto_geo(float(p[1]), float(p[2]))
		if c == Vector2.INF:
			break
		_ancla(c)
		if p[0] == "Valparaíso":
			_barco(c + Vector2(-20.0, 17.0))  # mar adentro, bajo el nombre de la ciudad (no lo tapa)
	_carga()
	# Fiestas Patrias: sin banderitas en el mapa («en el juego veo banderitas de chile por el mapa, sacalas», dueño, dic-2026)
	if fiesta == "navidad":
		var colores := [Tema.ORO, Tema.ROJO, Tema.CREMA, Color("#4CC38A")]
		var k := 0
		for id: String in mapa.valores.keys():
			var c0 := mapa.a_pantalla(mapa.centro(id))
			for j in range(4):  # guirnalda de cuatro luces sobre cada región
				var brillo := 0.6 + 0.4 * sin(_t * 4.0 + float(k * 3 + j))
				var pl := c0 + Vector2(-12.0 + 8.0 * float(j), -12.0 + 3.0 * float(j % 2))
				draw_circle(pl, 4.5, Color(colores[(k + j) % colores.size()], 0.25 * brillo))
				draw_circle(pl, 2.6, Color(colores[(k + j) % colores.size()], brillo))
			k += 1
	for id: String in incendios:  # §FB #132: llama sobre la región, con un leve parpadeo si hay animaciones
		if mapa.valores.has(id):
			_llama(mapa.a_pantalla(mapa.centro(id)) + Vector2(-16.0, 10.0), 1.0 + 0.08 * sin(_t * 9.0 + float(id.length())))
	for par in llegadas:  # [región, "bus" o "tren"]
		var id := String(par[0])
		if mapa.valores.has(id) and _animado and _t - _llegada_desde < LLEGADA_S:  # con «Reducir movimiento», no se queda toda la semana
			var f := clampf((_t - _llegada_desde) / LLEGADA_S, 0.0, 1.0)
			(_bus if String(par[1]) == "bus" else _tren).call(mapa.a_pantalla(mapa.centro(id)) + Vector2(-26.0 + 44.0 * smoothstep(0.0, 0.7, f), 14.0), 1.0 - smoothstep(0.85, 1.0, f))
	_lote.soltar(self)
	if pulso != "" and mapa.valores.has(pulso):  # §FB #59: evento regional
		var cp := mapa.a_pantalla(mapa.centro(pulso))
		for k in range(2):
			var fk := fmod((_t - _pulso_desde) * 0.8 + 0.5 * float(k), 1.0) if _animado else 0.35 + 0.4 * float(k)
			draw_arc(cp, 10.0 + fk * 30.0, 0.0, TAU, 32, Color(Tema.ROJO, 1.0 - fk), 3.0, true)
		draw_circle(cp, 5.0, Tema.ROJO)
	if mapa.seleccion != "" and mapa.valores.has(mapa.seleccion):
		var c := mapa.a_pantalla(mapa.centro(mapa.seleccion))  # con el zoom del jugador
		var f := fmod(_t * 0.9, 1.0)
		draw_arc(c, 8.0 + f * 18.0, 0.0, TAU, 28, Color(Tema.ORO, 1.0 - f), 2.0)
		draw_arc(c, 6.0, 0.0, TAU, 20, Tema.ORO, 2.0)



func _llama(c: Vector2, e: float) -> void:
	## Indicador de incendio: disco océano y llama roja con corazón oro (sin texto; el evento ya lo explicó).
	draw_circle(c, 9.0, Color(Tema.OCEANO, 0.85))
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -8) * e, c + Vector2(5, 0) * e, c + Vector2(3.5, 5) * e, c + Vector2(-3.5, 5) * e, c + Vector2(-5, 0) * e]), Tema.ROJO)
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -3) * e, c + Vector2(2.4, 2) * e, c + Vector2(0, 4.5) * e, c + Vector2(-2.4, 2) * e]), Tema.ORO)


static func rotulos_ciudades(ci: CanvasItem, m: MapaChile, cam: Transform2D, fino: bool) -> void:
	## Nombres de las ciudades a la izquierda de su punto (en el mar); si caerían bajo los botones del mapa (`zonas_rotulos`), en otro lugar libre (_lugar).
	var fuente := Tema.fuente_texto(600)
	for c in (m._ciudades if m.ciudades_visibles else []):
		if c["nombre"] == "Santiago":
			continue
		var pc := cam * m._transformar(Vector2(float(c["x"]), float(c["y"])))
		ci.draw_circle(pc, 3.6, Tema.CREMA)
		ci.draw_circle(pc, 2.0, Tema.OCEANO)
		var nombre := Idioma.t(String(c["nombre"]))
		var ancho_txt := fuente.get_string_size(nombre, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var pos := _lugar(m, pc, ancho_txt)
		if pos == Vector2.INF:  # ningún lugar libre de botones: solo el punto
			continue
		if fino:  # halo oscuro: el nombre se lee nítido sobre cualquier color de región
			ci.draw_string_outline(fuente, pos, nombre, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, 3, Color(Tema.OCEANO, 0.85))
		ci.draw_string(fuente, pos, Idioma.t(nombre), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Tema.TEXTO)


static func _lugar(m: MapaChile, pc: Vector2, ancho: float) -> Vector2:
	## Dónde va el nombre de una ciudad: a la izquierda del punto (en el mar), como siempre; si cae bajo los botones del mapa,
	## se prueba corrido, a la derecha, un poco más arriba o abajo y bajo el punto. INF si no cabe en ninguno.
	var izq := Vector2(pc.x - 8.0 - ancho, pc.y + 3.5)
	var cands: Array[Vector2] = [izq]
	for z: Rect2 in MiniMapa.zonas(m):
		if z.position.x < pc.x:
			cands.append(Vector2(maxf(izq.x, z.end.x + 2.0), izq.y))
	for dy in [0.0, 8.0, -8.0]:
		cands.append(Vector2(pc.x + 8.0, pc.y + 3.5 + dy))
	cands.append(Vector2(pc.x - ancho * 0.5, pc.y + 17.0))
	for z: Rect2 in MiniMapa.zonas(m):
		if z.position.x > pc.x:
			cands.append(Vector2(minf(pc.x - ancho * 0.5, z.position.x - ancho - 2.0), pc.y + 17.0))
	for c in cands:
		var choca_punto := c.x < pc.x + 5.0 and c.x + ancho > pc.x - 5.0 and absf(c.y - 3.5 - pc.y) < 8.0
		if not choca_punto and not _tapado(m, c, ancho):
			return c
	return Vector2.INF


static func _tapado(m: MapaChile, pos: Vector2, ancho: float) -> bool:
	var r := Rect2(pos.x - 1.0, pos.y - 10.0, ancho + 2.0, 13.0)
	if r.end.y > m.size.y:  # bajo el borde del mapa, sobre las cartas
		return true
	for z: Rect2 in MiniMapa.zonas(m):
		if z.intersects(r):
			return true
	return false


static func capa_base(ci: CanvasItem, m: MapaChile, base: Transform2D) -> void:
	## Lo estacional y fijo que va en la textura base del mapa (UrbanoCache): se pinta una vez por cambio, sin costo por cuadro.
	## Nieve en la cordillera en invierno (#130) y recuadros de Rapa Nui y Juan Fernández (#124).
	if m.invierno and not m._proy.is_empty():
		var tri := PackedVector2Array()
		var col := PackedColorArray()
		for i in range(0, m._este.size(), 2):  # los mismos cerros de la capa base, con la cumbre nevada y más ancha
			var lat := float(m._proy["y1"]) - m._este[i].y * float(m._proy["alto"])
			if lat > NIEVE_DESDE_LAT:
				continue
			var q := m._transformar(m._este[i] + Vector2(0.004, 0.0))
			var h := 5.0 + float((i * 7) % 4)
			tri.append_array([q + Vector2(-3.6, -h * 0.05), q + Vector2(0, -h - 1.0), q + Vector2(3.6, -h * 0.05)])
			var a := clampf(0.75 + (NIEVE_DESDE_LAT - lat) / 60.0, 0.75, 1.0)  # más blanca hacia el sur
			for k in range(3):
				col.append(Color(1, 1, 1, a))
			if i + 2 < m._este.size():  # franja nevada a lo largo del borde oriental
				var r := m._transformar(m._este[i + 2] + Vector2(0.004, 0.0))
				tri.append_array([q + Vector2(-6, 0), q + Vector2(1, 0), r + Vector2(1, 0), q + Vector2(-6, 0), r + Vector2(1, 0), r + Vector2(-6, 0)])
				for k in range(6):
					col.append(Color(1, 1, 1, 0.32))
		if not tri.is_empty():
			RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), PackedInt32Array(range(tri.size())), tri, col)
	var islas: Dictionary = m.islas
	if islas.is_empty() or m._zoom.acercado():
		return
	var sitio := sitio_recuadros(m)
	ci.draw_set_transform_matrix(base)  # tamaño fijo en pantalla: no son geográficos
	for iid: String in sitio.keys():
		_recuadro(ci, sitio[iid], islas[iid], color_region(m, String(islas[iid].get("region", ""))))


static var _sitios: Dictionary = {}  # memoria de sitio_recuadros por tamaño y disposición del mapa


static func sitio_recuadros(m: MapaChile) -> Dictionary:
	## Dónde van los recuadros de las islas: apilados (Rapa Nui arriba, como en el mapa) en el primer sitio libre desde
	## arriba, en el mar a la izquierda o, si no cabe, a la derecha de la cordillera: sin tapar tierra, el rótulo de una
	## ciudad ni un botón del mapa. Si no caben (el mapa bajo del día en el teléfono), no se dibujan. {id: Rect2} sin zoom.
	var ids := (["rapanui", "juanfernandez"] as Array).filter(func(i: String) -> bool: return m.islas.has(i))
	if ids.is_empty() or m._proy.is_empty() or m.size.y < ALTO_MIN_RECUADROS:
		return {}
	var obst: Array[Rect2] = []
	var fuente := Tema.fuente_texto(600)
	for c in (m._ciudades if m.ciudades_visibles else []):  # el rótulo de cada ciudad, como lo dibuja MapaChile (Santiago no se rotula)
		if c["nombre"] != "Santiago":
			var pc := m._transformar(Vector2(float(c["x"]), float(c["y"])))
			var w := fuente.get_string_size(Idioma.t(String(c["nombre"])), HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			obst.append(Rect2(pc.x - 8.0 - w, pc.y - 7.0, w + 12.0, 14.0))
	for h in m.get_children():
		if h is Control and (h as Control).visible and (h as Control).size.x < m.size.x * 0.9:
			obst.append((h as Control).get_rect())
	var clave := "%s|%.3f|%.3f|%s" % [m.size, m.x_centro_rel, m.estirar_x, obst]
	if _sitios.has(clave):
		return _sitios[clave]
	var filas := int(m.size.y) + 1
	var oeste := PackedFloat32Array()  # x de la tierra más al oeste y más al este en cada fila de píxeles
	var este := PackedFloat32Array()
	oeste.resize(filas)
	este.resize(filas)
	oeste.fill(m.size.x)
	este.fill(-1.0)
	for id in m._banda_y.keys():
		for pts: PackedVector2Array in m._contornos(id):
			for q in pts:
				var f := clampi(int(q.y), 0, filas - 1)
				oeste[f] = minf(oeste[f], q.x)
				este[f] = maxf(este[f], q.x)
	var res := {}
	for lado in ["oeste", "este"]:  # primero en el mar a la izquierda; si no hay sitio, a la derecha de la cordillera
		var y0 := 8.0
		while res.is_empty() and y0 + float(ids.size()) * (RECUADRO.y + 8.0) <= m.size.y - 4.0:  # el primer sitio libre desde arriba
			var f0 := clampi(int(y0) - 6, 0, filas - 1)
			var f1 := clampi(int(y0 + float(ids.size()) * (RECUADRO.y + 8.0)) + 6, 0, filas - 1)
			var x := 8.0
			if lado == "este":
				var ultimo := -1.0
				for f in range(f0, f1):
					ultimo = maxf(ultimo, este[f])
				x = ultimo + 22.0  # los cerros y la nieve se dibujan hasta ~15 px al este del borde
			var cand := {}
			for k in range(ids.size()):
				var r := Rect2(Vector2(x, y0 + float(k) * (RECUADRO.y + 8.0)), RECUADRO)
				var tierra := false
				for f in range(clampi(int(r.position.y) - 6, 0, filas - 1), clampi(int(r.end.y) + 6, 0, filas - 1)):
					tierra = tierra or (este[f] >= 0.0 and r.position.x - 8.0 <= este[f] + 14.0 and r.end.x + 8.0 >= oeste[f])
				if not tierra and Rect2(Vector2.ZERO, m.size).grow(-4.0).encloses(r) and not obst.any(func(o: Rect2) -> bool: return r.grow(4.0).intersects(o)):
					cand[ids[k]] = r
			if cand.size() == ids.size():
				res = cand
			y0 += 8.0
	if _sitios.size() > 16:
		_sitios.clear()
	_sitios[clave] = res
	return res


static func _recuadro(ci: CanvasItem, r: Rect2, isla: Dictionary, color: Color) -> void:
	## Recuadro de una isla oceánica: marco, la isla a su propia escala (más grande que en el mapa) y su nombre.
	ci.draw_style_box(CajasCompartidas.caja(Color(0.04, 0.13, 0.21, 0.88), 8), r)
	ci.draw_rect(r, Color(Tema.CREMA, 0.45), false, 1.0)
	var pts: Array = isla["lonlat"]
	var lo0 := INF
	var lo1 := -INF
	var la0 := INF
	var la1 := -INF
	for p: Array in pts:
		lo0 = minf(lo0, float(p[0]))
		lo1 = maxf(lo1, float(p[0]))
		la0 = minf(la0, float(p[1]))
		la1 = maxf(la1, float(p[1]))
	var k := cos(deg_to_rad((la0 + la1) * 0.5))
	var zona := Rect2(r.position + Vector2(8, 4), Vector2(r.size.x - 16.0, r.size.y - 20.0))
	var esc := minf(zona.size.x / maxf((lo1 - lo0) * k, 0.001), zona.size.y / maxf(la1 - la0, 0.001))
	var centro := zona.get_center()
	var poly := PackedVector2Array()
	for p: Array in pts:
		poly.append(centro + Vector2((float(p[0]) - (lo0 + lo1) * 0.5) * k, ((la0 + la1) * 0.5) - float(p[1])) * esc)
	ci.draw_colored_polygon(poly, color)
	poly.append(poly[0])
	ci.draw_polyline(poly, Color(Tema.CREMA, 0.7), 1.0, true)
	var f := Tema.fuente_texto(600)
	ci.draw_string(f, Vector2(r.position.x + 6.0, r.end.y - 5.0), Idioma.t(String(isla.get("corto", isla["nombre"]))), HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 12.0, 10, Tema.TEXTO)


static func color_region(m: MapaChile, id: String) -> Color:
	## El color de una región en la capa puesta: el suyo si hay otra capa, o el de su aprobación.
	return m.colores.get(id, Tema.color_aprobacion(float(m.valores.get(id, 50.0))))


static func color_en_juego(m: MapaChile, id: String) -> Color:
	## color_region, apagado si la región no está en juego (segunda votación, territorio de otra época).
	var c := color_region(m, id)
	if not m.atenuadas.has(id):
		return c
	return c.lerp(Color("#274A66"), 0.72) if m.colores.is_empty() else Color("#16405F")


static func leyenda(ci: CanvasItem, m: MapaChile) -> void:
	## Escala de color de la aprobación (abajo a la derecha del mapa), movida aquí desde MapaChile para hacerle sitio.
	if not m.colores.is_empty():  # otra capa: su leyenda va en el riel
		return
	var r := Rect2(m.size.x - 178.0 - m.margen_leyenda, m.size.y - 34.0, 168.0, 26.0)
	ci.draw_style_box(CajasCompartidas.caja(Color(0.04, 0.13, 0.21, 0.85), 10), r)
	ci.draw_string(Tema.fuente_texto(500), r.position + Vector2(8, 17), Idioma.t("Aprobación"), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Tema.TEXTO_SUAVE)
	for k in range(60):
		ci.draw_rect(Rect2(r.position.x + 74.0 + float(k) * 1.4, r.position.y + 9.0, 1.6, 8.0), Tema.color_aprobacion(30.0 + float(k) / 59.0 * 30.0))
