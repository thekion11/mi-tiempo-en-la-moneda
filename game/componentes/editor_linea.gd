class_name EditorLinea
extends VistaLinea
## Mapa donde se traza una línea desde cero: un toque pone una estación (o la intercala, si cae sobre el recorrido), arrastrarla la mueve y
## tocarla la selecciona para quitarla. Muestra las líneas reales de la fecha, todas las del jugador y, si se pide, las zonas con gente
## lejos del Metro. Las estaciones quedan sobre las calles y, cerca de una existente, en su combinación. No aprueba nada: avisa con
## `cambiado` y la pantalla pide el análisis.

signal cambiado  # cambiaron las estaciones: hay que analizar de nuevo
signal elegida(i: int)  # estación seleccionada (-1: ninguna)
signal repuesto(extra: Dictionary)  # al deshacer o rehacer: lo que la pantalla guardó con ese paso (el tipo de línea)
signal tocado(donde: Vector2)  # un toque con el mapa fijo (mientras se elige una carta)
signal arrastrando  # la estación que se arrastra cambió de lugar: la pantalla puede ir contando cómo queda

const RADIO_TOQUE := 26.0  # px para tomar una estación propia o caer en una existente
const RADIO_MIN := 11.0
const TOMAR_M := 420.0  # con el mapa alejado, un toque a más de esto de una estación propia pone otra en vez de tomarla
const RADIO_RECORRIDO := 14.0  # px para intercalar una estación en el recorrido…
const RECORRIDO_M := 260.0  # …y no más que esto en metros, para que con el mapa alejado un toque al lado siga la línea y no la corte
const ORILLA := 44.0  # px: arrastrando una estación hasta el borde, el mapa se corre solo
const CORRE := 330.0  # px por segundo
const CADA_MS := 90  # entre un estudio y otro mientras se arrastra

var lineas: LineasLibres
var est := PackedVector2Array()  # estaciones nuevas, en orden (al ampliar, sin la punta existente)
var ids := PackedInt32Array()  # número propio de cada estación, que no cambia al moverla ni al deshacer: a él va atado su nombre
var punta := Vector2.INF  # punta de la línea que se amplía; INF si es una línea nueva
var puntas := PackedVector2Array()  # las dos puntas entre las que se elige al ampliar
var recorrido := PackedVector2Array()  # lo que devolvió el análisis: se dibuja mientras no se mueva nada
var combina: Dictionary = {}  # estación -> nombre de la existente con que combina
var color := Tema.ROJO
var modo := "metro"  # tipo de línea: por dónde dobla el recorrido mientras se arrastra
var elevada := false
var pierde: Array = []  # estaciones existentes por las que pasa sin combinar (AnalisisLinea › pierde): se marcan con un «+»
var metas: Dictionary = {}  # las dos comunas del reto semanal (MarcaReto); vacío fuera de él
var gente: Dictionary = {}  # a quién le sirve lo dibujado (GenteLinea)
var trechos: Array[PackedVector2Array] = []  # por donde corre pegada a otra línea
var resalte: Dictionary = {}  # {p, quita}: dónde actúa la carta elegida
var globo := ""  # lo que se lee junto al dedo mientras se arrastra
var extra: Callable  # {…}: lo que la pantalla quiere recordar en cada paso
var seleccion := -1
var fijo := false  # mientras se elige una carta, el mapa solo se mueve y se acerca
var ver_zonas := true
var _arrastre := -1
var _antes := PackedVector2Array()
var _historial: Array[Array] = []  # [estaciones, punta, números, extra] antes de cada cambio
var _futuro: Array[Array] = []  # lo deshecho, para rehacer
var _ultimo_ms := 0
var _dedo := Vector2.ZERO  # dónde va el arrastre
static var _otro_id := 1  # no vuelve atrás al reabrir la pantalla: un número nunca pasa a otra estación
var _existentes: Array = []


func _init(p_lineas: LineasLibres) -> void:
	lineas = p_lineas
	clip_contents = true
	_existentes = lineas.mapa().red(lineas.propias())["est"]


# ---------------------------------------------------------------- estaciones
func vaciar(p_puntas := PackedVector2Array()) -> void:
	## Empieza de cero: una línea nueva o la ampliación de la que tiene esas dos puntas.
	puntas = p_puntas
	punta = Vector2.INF
	est = PackedVector2Array()
	ids = PackedInt32Array()
	_historial.clear()
	_futuro.clear()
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
	_volver(_historial, _futuro)


func rehacer() -> void:
	## Repone lo último que se deshizo.
	_volver(_futuro, _historial)


func _volver(de: Array[Array], a: Array[Array]) -> void:
	if de.is_empty():
		return
	a.append(_paso())
	var paso: Array = de.pop_back()
	est = paso[0]
	punta = paso[1]
	ids = paso[2]
	repuesto.emit(paso[3])
	_avisar()


func _paso() -> Array:
	_numerar()
	return [est.duplicate(), punta, ids.duplicate(), extra.call() if extra.is_valid() else {}]


func aplicar(nuevas: PackedVector2Array) -> void:
	## Cambia todas las estaciones de una vez (una carta de consejo); se puede deshacer. Las que siguen conservan su número y su nombre.
	guardar_paso()
	var num := PackedInt32Array()
	for i in range(nuevas.size()):
		var k := est.find(nuevas[i])
		if k < 0 and nuevas.size() == est.size() and not nuevas.has(est[i]):
			k = i  # la misma estación, corrida
		if k < 0:
			num.append(_otro_id)
			_otro_id += 1
		else:
			num.append(ids[k])
	est = nuevas.duplicate()
	ids = num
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


func olvidar() -> void:
	## Lo deshecho ya no se puede rehacer: era de una decisión que se soltó.
	_futuro.clear()


func puede_deshacer() -> bool:
	return not _historial.is_empty()


func puede_rehacer() -> bool:
	return not _futuro.is_empty()


func quitar() -> void:
	## Quita la estación seleccionada o, si no hay, la última.
	if est.is_empty():
		return
	guardar_paso()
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
	guardar_paso()
	est = PackedVector2Array()
	ids = PackedInt32Array()
	punta = Vector2.INF
	_avisar()


func guardar_paso() -> void:
	## Anota cómo está todo antes de un cambio.
	_historial.append(_paso())
	_futuro.clear()


func _avisar() -> void:
	avisar("")
	seleccion = -1
	recorrido = PackedVector2Array()
	combina = {}
	pierde = []
	trechos = []
	resalte = {}
	globo = ""
	queue_redraw()
	elegida.emit(-1)
	cambiado.emit()


func ajustada(p: Vector2, radio_px: float) -> Vector2:
	## Dónde queda una estación tocada en `p`: junto a una existente si el toque cae a su lado, y si no en la calle más cercana.
	var tope := float(lineas.cfg()["reglas"]["combina_m"]) * 1.2
	var mejor := radio_px
	var res := Vector2.INF
	for e in _existentes:
		var d := _px(e["p"]).distance_to(_px(p))
		if d < mejor and lineas.mapa().metros(e["p"], p) < tope:
			mejor = d
			res = e["p"]
	return LineasLibres.ajustar(res if res != Vector2.INF else CallesCerca.punto(p))


func nombre_en(q: Vector2) -> String:
	## Nombre de la estación existente que está justo en ese punto; vacío si no hay.
	for e in _existentes:
		if LineasLibres.ajustar(e["p"]) == q:
			return String(e["n"])
	return ""


func poner(p: Vector2) -> bool:
	## Pone una estación en el punto del plano: en la punta más cercana de la línea. false si queda encima de otra.
	var q := ajustada(p, RADIO_TOQUE * 0.8)
	var desde := punta
	if punta == Vector2.INF and not puntas.is_empty():
		desde = puntas[0] if lineas.mapa().metros(q, puntas[0]) < lineas.mapa().metros(q, puntas[1]) else puntas[1]
	if not _cabe_otra() or _choca(q, -1, desde):
		return false
	guardar_paso()
	punta = desde
	var medio := _al_paso(q)
	if medio >= 0:
		_meter(medio, q)
	elif est.size() >= 2 and punta == Vector2.INF and lineas.mapa().metros(q, est[0]) < 0.5 * lineas.mapa().metros(q, est[est.size() - 1]):
		_meter(0, q)
	else:
		_meter(est.size(), q)
	_avisar()
	return true


func _al_paso(q: Vector2) -> int:
	## Si se tocó una estación existente por la que la línea pasa cerca, entre cuáles va: combinar no manda la línea a volver sobre sí misma.
	for p in pierde:
		if LineasLibres.ajustar(p["p"]) == q and float(p["im"]) > float(lineas.cfg()["reglas"]["min_distancia_m"]):
			var ult := est.size() - (1 if punta == Vector2.INF else 0) - 1  # último tramo
			var t := int(p["tramo"])
			var ps := _completo()
			var fuera := t == ult and lineas.mapa().metros(q, ps[t + 1]) < lineas.mapa().metros(q, ps[t]) and Geometry2D.get_closest_point_to_segment(q, ps[t], ps[t + 1]) == ps[t + 1]
			return -1 if fuera else t + (1 if punta == Vector2.INF else 0)
	return -1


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
	if fijo:
		return false
	_arrastre = _estacion_en(pos)
	_movido = false
	_antes = est.duplicate()
	return _arrastre >= 0


func _vista_mueve(event: InputEventMouseMotion) -> void:
	if event.position.distance_to(_origen) < UMBRAL_ARRASTRE and est == _antes:
		return
	_movido = true
	_dedo = event.position
	_llevar()


func _process(delta: float) -> void:
	## Con el mapa acercado, llevar una estación hasta el borde corre el mapa: se puede dejar lejos sin soltarla.
	if _arrastre < 0 or not _movido:
		return
	var libre := _libre()
	var va := Vector2.ZERO
	for k in range(2):
		va[k] = clampf((libre.position[k] + ORILLA - _dedo[k]) / ORILLA, 0.0, 1.0) - clampf((_dedo[k] - libre.end[k] + ORILLA) / ORILLA, 0.0, 1.0)
	if va == Vector2.ZERO:
		return
	var antes := pan
	pan += va * CORRE * delta
	_limitar()
	if pan != antes:
		_llevar()


func _llevar() -> void:
	## La estación que se arrastra, bajo el dedo: ya se ve pegada a la calle o a la estación donde quedaría.
	est[_arrastre] = ajustada(plano(_dedo), RADIO_TOQUE * 0.8)
	var ahora := Time.get_ticks_msec()
	if ahora - _ultimo_ms >= CADA_MS:
		arrastrando.emit()
		_ultimo_ms = maxi(ahora, Time.get_ticks_msec() * 2 - ahora)  # en un equipo lento, descansa tanto como tardó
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
	globo = ""
	var choca := _choca(q, i)
	var frase := _aviso.text if _aviso != null else ""
	if not choca:
		guardar_paso()
		est[i] = q
	_avisar()
	if choca:
		avisar(frase)


func _sigue(i: int, pos: Vector2) -> bool:
	## Con el mapa alejado, un toque al lado de la última estación (o la primera) puede ser la siguiente: si cabe otra ahí, la pone.
	return (i == est.size() - 1 or (i == 0 and punta == Vector2.INF)) and lineas.mapa().metros(plano(pos), est[i]) >= 1.15 * float(lineas.cfg()["reglas"]["min_distancia_m"])


func _toque(pos: Vector2) -> void:  # sin doble toque para acercar: dos estaciones seguidas se ponen con dos toques rápidos
	if fijo:
		tocado.emit(pos)
		return
	var i := _tramo_en(pos)
	if i >= 0 and i < est.size() + 1:
		var q := ajustada(plano(pos), RADIO_RECORRIDO)
		if _cabe_otra() and not _choca(q, -1):
			guardar_paso()
			_meter(i, q)
			_avisar()
		return
	if UrbanoBase.area(size, MARGEN).grow(6.0).has_point(a_local(pos)):
		poner(plano(pos))


# ---------------------------------------------------------------- dibujo
func _draw() -> void:
	DibujoLinea.pintar(self)
