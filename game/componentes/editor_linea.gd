class_name EditorLinea
extends UrbanoVista
## Mapa donde se traza una línea desde cero: un toque pone una estación (o la intercala, si cae sobre el recorrido), arrastrarla la mueve y
## tocarla la selecciona para quitarla. Muestra las líneas reales de la fecha, todas las del jugador y, si se pide, las zonas con gente
## lejos del Metro. Las estaciones quedan sobre las calles y, cerca de una existente, en su combinación. No aprueba nada: avisa con
## `cambiado` y la pantalla pide el análisis.

signal cambiado  # cambiaron las estaciones: hay que analizar de nuevo
signal elegida(i: int)  # estación seleccionada (-1: ninguna)

const RADIO_TOQUE := 26.0  # px para tomar una estación propia o caer en una existente
const RADIO_MIN := 11.0
const TOMAR_M := 420.0  # con el mapa alejado, un toque a más de esto de una estación propia pone otra en vez de tomarla
const ZOOM_INICIAL := 1.7
const PX_POR_KM := 17.0  # con menos, dos estaciones seguidas de Metro no se distinguen con el dedo
const RADIO_RECORRIDO := 14.0  # px para intercalar una estación en el recorrido…
const RECORRIDO_M := 260.0  # …y no más que esto en metros, para que con el mapa alejado un toque al lado siga la línea y no la corte
const DURA_AVISO := 3.2

var lineas: LineasLibres
var est := PackedVector2Array()  # estaciones nuevas, en orden (al ampliar, sin la punta existente)
var ids := PackedInt32Array()  # número propio de cada estación, que no cambia al moverla ni al deshacer: a él va atado su nombre
var punta := Vector2.INF  # punta de la línea que se amplía; INF si es una línea nueva
var puntas := PackedVector2Array()  # las dos puntas entre las que se elige al ampliar
var recorrido := PackedVector2Array()  # lo que devolvió el análisis: se dibuja mientras no se mueva nada
var combina: Dictionary = {}  # estación -> nombre de la existente con que combina
var color := Tema.ROJO
var elevada := false
var seleccion := -1
var ver_zonas := true
var _arrastre := -1
var _antes := PackedVector2Array()
var _historial: Array[Array] = []  # [estaciones, punta, números] antes de cada cambio
static var _otro_id := 1  # no vuelve atrás al reabrir la pantalla: un número nunca pasa a otra estación
var _existentes: Array = []
var _calor: ImageTexture
var _aviso: Label
var _reloj: Timer


func _init(p_lineas: LineasLibres) -> void:
	lineas = p_lineas
	clip_contents = true
	_existentes = lineas.mapa().red(lineas.propias())["est"]


func _ready() -> void:
	_iniciar_vista()
	resized.connect(_acomodar)
	_aviso = Tema.etiqueta("", 12, Tema.TEXTO, false, 700)
	_aviso.name = "AvisoMapa"
	_aviso.add_theme_stylebox_override("normal", Tema.caja(Tema.TINTA, 12))
	_aviso.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_aviso.offset_left = 10.0
	_aviso.offset_right = -10.0
	_aviso.offset_bottom = -28.0
	_aviso.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_aviso.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aviso.visible = false
	add_child(_aviso)
	_reloj = Timer.new()
	_reloj.one_shot = true
	_reloj.timeout.connect(func() -> void: _aviso.visible = false)
	add_child(_reloj)


func avisar(texto: String) -> void:
	## Frase breve sobre el mapa: por qué un toque no puso nada.
	if _aviso == null:
		return
	_aviso.text = texto
	_aviso.visible = texto != ""
	_reloj.start(DURA_AVISO)


func _acomodar() -> void:
	## En el teléfono el plano es más ancho que alto y dejaba media pantalla vacía: se abre acercado hasta llenar el alto, al centro.
	if _historial.is_empty() and est.is_empty() and size.y > 0.0:
		var r := UrbanoBase.area(size, MARGEN)
		var llena := (size.y - MARGEN.y * 2.0) / maxf(1.0, r.size.y)
		var tocable := PX_POR_KM / maxf(0.1, UrbanoTrazo.metros_a_px(1000.0, size, MARGEN))
		zoom = clampf(maxf(llena, tocable), 1.0, ZOOM_INICIAL)
		pan = size * 0.5 * (1.0 - zoom)
		queue_redraw()


# ---------------------------------------------------------------- estaciones
func vaciar(p_puntas := PackedVector2Array()) -> void:
	## Empieza de cero: una línea nueva o la ampliación de la que tiene esas dos puntas.
	puntas = p_puntas
	punta = Vector2.INF
	est = PackedVector2Array()
	ids = PackedInt32Array()
	_historial.clear()
	_avisar()


func restaurar(p_est: PackedVector2Array, p_punta: Vector2, p_ids := PackedInt32Array()) -> void:
	## Vuelve a un trazado que quedó a medias.
	est = p_est.duplicate()
	ids = p_ids.duplicate()
	for x in ids:
		_otro_id = maxi(_otro_id, x + 1)
	punta = p_punta
	_avisar()


func deshacer() -> void:
	## Vuelve al trazado anterior al último cambio.
	if _historial.is_empty():
		return
	var paso: Array = _historial.pop_back()
	est = paso[0]
	punta = paso[1]
	ids = paso[2]
	_avisar()


func id_de(i: int) -> int:  # el número propio de la estación i
	_numerar()
	return ids[i]


func _numerar() -> void:
	ids.resize(mini(ids.size(), est.size()))
	while ids.size() < est.size():
		ids.append(_otro_id)
		_otro_id += 1


func _meter(i: int, q: Vector2) -> void:
	est.insert(i, q)
	ids.insert(i, _otro_id)
	_otro_id += 1


func _bajo_lineas() -> int:
	## Líneas del jugador que se están dibujando bajo el trazado (las pruebas revisan que estén todas).
	return UrbanoBase._propias_px(UrbanoBase.preparar(size, MARGEN)).size()


func puede_deshacer() -> bool:
	return not _historial.is_empty()


func quitar() -> void:
	## Quita la estación seleccionada o, si no hay, la última.
	if est.is_empty():
		return
	_guardar_paso()
	var i := seleccion if seleccion >= 0 else est.size() - 1
	est.remove_at(i)
	ids.remove_at(i)
	if est.is_empty():
		punta = Vector2.INF  # sin estaciones se puede volver a elegir desde qué punta seguir
	_avisar()


func borrar() -> void:
	## Quita todas las estaciones; se puede deshacer.
	if est.is_empty():
		return
	_guardar_paso()
	est = PackedVector2Array()
	ids = PackedInt32Array()
	punta = Vector2.INF
	_avisar()


func _guardar_paso() -> void:
	_numerar()
	_historial.append([est.duplicate(), punta, ids.duplicate()])


func _avisar() -> void:
	avisar("")
	seleccion = -1
	recorrido = PackedVector2Array()
	combina = {}
	queue_redraw()
	elegida.emit(-1)
	cambiado.emit()


func ajustada(p: Vector2, radio_px: float) -> Vector2:
	## Dónde queda una estación tocada en `p`: junto a una existente si el toque cae a su lado, y si no en la calle más cercana.
	var tope := float(lineas.cfg()["reglas"]["combina_m"]) * 1.2
	var mejor := radio_px
	var res := p
	for e in _existentes:
		var d := _px(e["p"]).distance_to(_px(p))
		if d < mejor and lineas.mapa().metros(e["p"], p) < tope:
			mejor = d
			res = e["p"]
	return LineasLibres.ajustar(res if res != p else CallesCerca.punto(p))


func poner(p: Vector2) -> bool:
	## Pone una estación en el punto del plano: en la punta más cercana de la línea. false si queda encima de otra.
	var q := ajustada(p, RADIO_TOQUE * 0.8)
	var desde := punta
	if punta == Vector2.INF and not puntas.is_empty():
		desde = puntas[0] if lineas.mapa().metros(q, puntas[0]) < lineas.mapa().metros(q, puntas[1]) else puntas[1]
	if not _cabe_otra() or _choca(q, -1, desde):
		return false
	_guardar_paso()
	punta = desde
	if est.size() >= 2 and punta == Vector2.INF and lineas.mapa().metros(q, est[0]) < 0.5 * lineas.mapa().metros(q, est[est.size() - 1]):
		_meter(0, q)
	else:
		_meter(est.size(), q)
	_avisar()
	return true


func _cabe_otra() -> bool:
	var tope := int(lineas.cfg()["reglas"]["max_estaciones"])
	if est.size() >= tope:
		avisar(tr("Una línea lleva hasta %d estaciones: apruébala y sigue con una ampliación.") % tope)
	return est.size() < tope


func _choca(q: Vector2, menos: int, desde: Vector2 = punta) -> bool:
	## ¿Queda demasiado cerca de otra estación de la línea? Si choca, lo avisa.
	var minimo := float(lineas.cfg()["reglas"]["min_distancia_m"])
	var otras := est.duplicate()
	if menos >= 0:
		otras.remove_at(menos)
	if desde != Vector2.INF:
		otras.append(desde)
	for o in otras:
		if lineas.mapa().metros(q, o) < minimo:
			avisar(tr("Ahí queda a menos de %d m de otra estación. Acerca el mapa con dos dedos o toca más lejos.") % int(minimo))
			return true
	return false


func _tramo_en(pos: Vector2) -> int:
	## Índice donde intercalar una estación tocada sobre el recorrido; -1 si el toque no cae sobre él.
	var completo := _completo()
	if recorrido.size() < 2 or completo.size() < 2:
		return -1
	var pr := _pantalla(recorrido)
	var cerca := UrbanoTrazo.mas_cercano(pos, pr)
	if cerca.distance_to(pos) > minf(RADIO_RECORRIDO, _metros_px(RECORRIDO_M)):
		return -1
	var mi := _avance(cerca, pr)
	var pasos := PackedFloat32Array()  # avance de cada estación a lo largo del recorrido
	for q in _pantalla(completo):
		pasos.append(_avance(q, pr))
	for i in range(1, pasos.size()):
		if mi > pasos[i - 1] + 1.0 and mi < pasos[i] - 1.0:  # entre dos estaciones: más allá de la última, el toque la continúa
			return i - (0 if punta == Vector2.INF else 1)
	return -1


func _metros_px(m: float) -> float:
	return UrbanoTrazo.metros_a_px(m, size, MARGEN) * zoom


static func _avance(p: Vector2, pts: PackedVector2Array) -> float:
	var mejor := INF
	var res := 0.0
	var acum := 0.0
	for i in range(pts.size() - 1):
		var q := Geometry2D.get_closest_point_to_segment(p, pts[i], pts[i + 1])
		if q.distance_to(p) < mejor - 0.01:
			mejor = q.distance_to(p)
			res = acum + pts[i].distance_to(q)
		acum += pts[i].distance_to(pts[i + 1])
	return res


func _completo() -> PackedVector2Array:
	var r := PackedVector2Array() if punta == Vector2.INF else PackedVector2Array([punta])
	r.append_array(est)
	return r


# ---------------------------------------------------------------- toque y arrastre
func _px(p: Vector2) -> Vector2:
	return UrbanoBase.a_px([p.x, p.y], size, MARGEN) * zoom + pan


func _pantalla(pts: PackedVector2Array) -> PackedVector2Array:
	var r := UrbanoBase.area(size, MARGEN)
	return Transform2D(Vector2(r.size.x * zoom, 0.0), Vector2(0.0, r.size.y * zoom), r.position * zoom + pan) * pts


func plano(px: Vector2) -> Vector2:
	## Punto de la pantalla → plano 0..1.
	var r := UrbanoBase.area(size, MARGEN)
	return ((a_local(px) - r.position) / r.size).clamp(Vector2.ZERO, Vector2.ONE)


func _estacion_en(pos: Vector2) -> int:
	var mejor := clampf(_metros_px(TOMAR_M), RADIO_MIN, RADIO_TOQUE)
	var res := -1
	for i in range(est.size()):
		var d := _px(est[i]).distance_to(pos)
		if d < mejor:
			mejor = d
			res = i
	return res


func _vista_empieza(pos: Vector2) -> bool:
	_arrastre = _estacion_en(pos)
	_antes = est.duplicate()
	return _arrastre >= 0


func _vista_mueve(event: InputEventMouseMotion) -> void:
	if event.position.distance_to(_origen) < UMBRAL_ARRASTRE and est == _antes:
		return
	_movido = true
	est[_arrastre] = plano(event.position)
	recorrido = PackedVector2Array()  # mientras se arrastra, tramos rectos: el camino por las calles se busca al soltar
	queue_redraw()


func _vista_suelta(pos: Vector2) -> void:
	var i := _arrastre
	_arrastre = -1
	if i < 0:
		return
	if est == _antes and seleccion != i and _sigue(i, pos):
		poner(plano(pos))
		return
	if est == _antes:  # fue un toque: selecciona o deja de seleccionar
		seleccion = -1 if seleccion == i else i
		queue_redraw()
		elegida.emit(seleccion)
		return
	var q := ajustada(plano(pos), RADIO_TOQUE * 0.8)
	est = _antes
	var choca := _choca(q, i)
	var frase := _aviso.text if _aviso != null else ""
	if not choca:
		_guardar_paso()
		est[i] = q
	_avisar()
	if choca:
		avisar(frase)


func _sigue(i: int, pos: Vector2) -> bool:
	## Con el mapa alejado, un toque al lado de la última estación (o la primera) puede ser la siguiente: si cabe otra ahí, la pone.
	return (i == est.size() - 1 or (i == 0 and punta == Vector2.INF)) and lineas.mapa().metros(plano(pos), est[i]) >= 1.15 * float(lineas.cfg()["reglas"]["min_distancia_m"])


func _toque(pos: Vector2) -> void:  # sin doble toque para acercar: dos estaciones seguidas se ponen con dos toques rápidos
	var i := _tramo_en(pos)
	if i >= 0 and i < est.size() + 1:
		var q := ajustada(plano(pos), RADIO_RECORRIDO)
		if _cabe_otra() and not _choca(q, -1):
			_guardar_paso()
			_meter(i, q)
			_avisar()
		return
	if UrbanoBase.area(size, MARGEN).grow(6.0).has_point(a_local(pos)):
		poner(plano(pos))


# ---------------------------------------------------------------- dibujo
func _textura_calor() -> ImageTexture:
	## Mapa de calor de la gente y los destinos sin Metro cerca, con las líneas de hoy y las del jugador.
	if _calor != null:
		return _calor
	var geo := lineas.mapa().geo
	var c := lineas.cfg()["reglas"] as Dictionary
	var cubre: PackedFloat32Array = lineas.mapa().red(lineas.propias())["cubre"]
	var col := int(geo["columnas"])
	var valores := PackedFloat32Array()
	var tope := 1.0
	for k in range(cubre.size()):
		var v := (float(geo["hab"][k]) * float(c["viajes_hab"]) + float(geo["dest"][k]) * float(c["viajes_dest"])) * (1.0 - minf(1.0, cubre[k]))
		valores.append(v)
	var orden := valores.duplicate()
	orden.sort()
	tope = maxf(1.0, orden[int(orden.size() * 0.97)])
	var img := Image.create(col, int(geo["filas"]), false, Image.FORMAT_RGBA8)
	for k in range(valores.size()):
		var f := clampf(valores[k] / tope, 0.0, 1.0)
		img.set_pixel(k % col, k / col, Color(Tema.ORO.lerp(Tema.ROJO, f), 0.62 * f))
	_calor = ImageTexture.create_from_image(img)
	return _calor


func _draw() -> void:
	draw_style_box(Tema.caja(Color("#EFEADF"), 16, Tema.BORDE_CLARO, 1), Rect2(Vector2.ZERO, size))
	var esc := (1.0 + 0.35 * (zoom - 1.0)) / zoom
	_dibujar_base(not ver_zonas, esc, 0.8, 16)
	if ver_zonas:  # el color de las zonas va bajo las líneas
		draw_texture_rect(_textura_calor(), UrbanoBase.area(size, MARGEN), false)
		UrbanoBase.dibujar_metro(self, size, MARGEN, esc, zoom)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var ocupado: Array[Rect2] = [Rect2(4, 4, 52, 100)]
	var propio := _pantalla(_completo())
	for q in propio:
		ocupado.append(Rect2(q - Vector2(13, 13), Vector2(26, 26)))
	var fichas := UrbanoRotulos.fichas(self, size, MARGEN, zoom, pan, ocupado)
	_dibujar_linea(propio)
	if not _en_movimiento and _arrastre < 0:
		ocupado.append_array(fichas)
		ocupado.append(Rect2(4, size.y - 24, 240, 20))
		UrbanoRotulos.etiquetas(self, size, MARGEN, zoom, pan, ocupado)
	draw_string(Tema.fuente_texto(400), Vector2(10, size.y - 8), tr("© colaboradores de OpenStreetMap (ODbL)"), HORIZONTAL_ALIGNMENT_LEFT, size.x - 20, 10, Tema.GRIS_CLARO)


func _dibujar_linea(propio: PackedVector2Array) -> void:
	if propio.is_empty():
		if punta == Vector2.INF:
			for q in _pantalla(puntas):  # al ampliar: las dos puntas desde donde se puede seguir
				draw_circle(q, 14.0, Color(color, 0.35))
				draw_circle(q, 7.0, color)
		return
	var pts := _pantalla(recorrido) if recorrido.size() >= 2 else propio
	if pts.size() >= 2:
		if recorrido.size() >= 2:
			pts = UrbanoTrazo.redondear(pts, UrbanoTrazo.metros_a_px(300.0, size, MARGEN) * zoom, 5, propio)
		UrbanoTrazo.trazo(self, pts, Color.WHITE, 11.0)
		if recorrido.size() >= 2:
			UrbanoTrazo.trazo(self, pts, color, 7.0)
			if elevada:  # en viaducto: una vía clara al centro
				UrbanoTrazo.trazo(self, pts, Color(1, 1, 1, 0.75), 1.6)
		else:
			UrbanoTrazo.discontinua(self, pts, color, 5.0, 8.0, 6.0)
	var f := Tema.fuente_titulo()
	var primera := 0 if punta == Vector2.INF else 1
	var hueco := INF  # px entre estaciones seguidas: muy juntas, el punto se achica y se numeran solo algunas
	for i in range(1, propio.size()):
		hueco = minf(hueco, propio[i].distance_to(propio[i - 1]))
	var chico := hueco < 21.0
	var numerado := Vector2.INF
	for i in range(propio.size()):
		var c := propio[i]
		var n := i - primera
		var sel := n >= 0 and n == seleccion
		var con_numero := n >= 0 and (sel or i == propio.size() - 1 or numerado == Vector2.INF or not chico or c.distance_to(numerado) >= 26.0)
		if con_numero and not sel and chico and i < propio.size() - 1 and c.distance_to(propio[propio.size() - 1]) < 22.0:
			con_numero = false  # deja lugar al número de la última
		var r := 12.0 if sel or n == _arrastre and n >= 0 else (9.5 if con_numero else 5.5)
		draw_circle(c, r + 2.0, Tema.TINTA if combina.has(i) else Color.WHITE)  # borde oscuro: combina con otra línea
		draw_circle(c, r, Tema.ORO if sel else color)
		draw_circle(c, r - (3.0 if con_numero else 2.5), Color.WHITE)
		if con_numero:
			numerado = c
			draw_string(f, c + Vector2(-9, 3.8), str(n + 1), HORIZONTAL_ALIGNMENT_CENTER, 18.0, 10, Tema.TINTA)
