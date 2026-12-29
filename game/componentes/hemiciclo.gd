class_name Hemiciclo
extends Control
## Hemiciclo parlamentario (Senado de 50 o Cámara de 155). Se dibuja por bloques de color de izquierda a derecha,
## con total central opcional y animación de llenado.

var bloques: Array = []  # [[cantidad, Color], ...] en orden de izquierda a derecha
var total: int = 50
var numero: int = -1  # número grande al centro (-1 = ninguno)
var texto_central: String = ""
var progreso: float = 1.0:
	set(v):
		progreso = v
		queue_redraw()
var minimo: int = -1  # votación: línea del mínimo y contador sincronizado con los votos que caen (dirección visual v4)
var _cruzado: bool = false
var oficialismo: int = 0  # §FB #65: asientos del gobierno (bancada propia + aliados) que llevan un anillo dorado al votar, desde la izquierda
var oficialismo_derecha: bool = false  # el anillo va en los últimos asientos (en la acusación el gobierno es el bloque de la derecha)
var cruce_malo: bool = false  # la cifra que cruza el mínimo es mala para el jugador (acusación constitucional): se pinta en rojo

const CAIDA := 4.0  # cuántos «puestos» tarda un voto en posarse
const REMATE := 0.95  # segundos del remate: la onda que recorre los asientos cuando el resultado ya está dicho

var remate: float = 1.0:  # 0..1 mientras corre el remate; en 1 (reposo) no se dibuja nada extra
	set(v):
		remate = v
		queue_redraw()
var _apaga: bool = false  # el remate apaga el primer bloque un instante (no alcanzó) en vez de encenderlo
var _sacude: bool = false  # mala noticia para el jugador: leve sacudida
var _tono: Color = Tema.ORO  # luz de la onda
var _tw: Tween
var _tw_remate: Tween


func configurar_votos(p_total: int, favor: int, abst: int, contra: int, mostrar_numero: bool = true) -> void:
	total = p_total
	bloques = [[favor, Tema.bien()], [abst, Color("#9AA9C0")], [contra, Tema.mal()]]
	numero = favor if mostrar_numero else -1
	texto_central = tr("votos a favor")
	accessibility_name = tr("Votación: %d a favor, %d abstenciones y %d en contra, de %d" if abst != 1 else "Votación: %d a favor, %d abstención y %d en contra, de %d") % [favor, abst, contra, p_total]  # §R11: el lector de pantalla
	_sucio = true
	queue_redraw()


func configurar_bloques(p_total: int, p_bloques: Array, p_numero: int = -1, p_texto: String = "") -> void:
	total = p_total
	bloques = p_bloques
	numero = p_numero
	texto_central = p_texto
	Accesible.hemiciclo(self, p_total, p_bloques, p_texto)  # §R11: escaños por bloque para el lector de pantalla
	_sucio = true
	queue_redraw()


func animar_votacion(p_minimo: int, favor: int, demora: float = 0.0) -> float:
	## Votos que caen uno a uno de izquierda a derecha; si la votación es ajustada (±3 del mínimo), el tramo final
	## va lento para dar suspenso. Devuelve cuánto dura (el sello cae después). Sin animaciones, todo al instante.
	minimo = p_minimo
	_sucio = true  # la marca del mínimo cambia el radio (_preparar)
	_cruzado = false
	_detener()
	if not Movimiento.activo():
		progreso = 1.0
		_cruzado = favor >= minimo
		return 0.0
	progreso = 0.0
	var n := float(maxi(1, total)) + CAIDA
	var tw := create_tween()
	_tw = tw
	if demora > 0.0:  # la segunda cámara espera a la primera (VotacionJunta)
		tw.tween_interval(demora)
	if absi(favor - minimo) <= 3 and minimo > 6:
		tw.tween_property(self, "progreso", float(minimo - 5) / n, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(self, "progreso", float(maxi(favor, minimo) + 2) / n, 1.5)
		tw.tween_property(self, "progreso", 1.0, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		return demora + 2.75
	tw.tween_property(self, "progreso", 1.0, 1.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	return demora + 1.3


func _contados() -> int:
	## Votos a favor ya posados (los a favor son los primeros de izquierda a derecha).
	var favor := int(bloques[0][0]) if not bloques.is_empty() else 0
	return clampi(int((float(total) + CAIDA) * progreso - CAIDA * 0.5), 0, favor)


func rematar(demora: float) -> void:
	## Remate del recuento, junto con el golpe del sello: si se alcanzó el mínimo, una onda de luz recorre los asientos que lo lograron;
	## si no, esos asientos se apagan un instante desde la línea del mínimo hacia atrás. Si es mala noticia, el hemiciclo se sacude.
	## Con «Reducir movimiento» solo cambia la luz. Termina siempre en el mismo dibujo que sin animaciones.
	var favor := int(bloques[0][0]) if not bloques.is_empty() else 0
	var alcanzo := favor >= minimo
	_apaga = not alcanzo
	_sacude = alcanzo == cruce_malo
	_tono = Tema.mal() if cruce_malo else Tema.ORO
	_onda(demora)


func _onda(demora: float) -> void:
	if _tw_remate != null:
		_tw_remate.kill()
	remate = 1.0
	if not Movimiento.activo():
		return
	_tw_remate = create_tween()
	_tw_remate.tween_interval(maxf(0.01, demora))
	_tw_remate.tween_property(self, "remate", 1.0, REMATE).from(0.0)


func _detener() -> void:
	for t: Tween in [_tw, _tw_remate]:
		if t != null:
			t.kill()
	remate = 1.0


func animar(duracion: float = 1.3, celebrar: bool = false) -> void:
	## Los asientos se ocupan por bloques, con una pausa breve entre uno y otro. Con `celebrar`, al final brilla el primer bloque (tu bancada).
	## Sin animaciones (o en las capturas), todo al instante (§R13: la captura de la elección parlamentaria mostraba «9» con el título en 59).
	_detener()
	if not Movimiento.activo():
		progreso = 1.0
		return
	progreso = 0.0
	_tw = create_tween()
	_tw.tween_property(self, "progreso", 1.0, duracion).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if celebrar:
		_apaga = false
		_sacude = false
		_tono = Tema.ORO
		_onda(duracion)


var _puntos: Array[Vector2] = []  # geometría precalculada: la animación solo redibuja círculos
var _colores: Array[Color] = []
var _radio_punto: float = 4.0
var _centro: Vector2 = Vector2.ZERO
var _grande: bool = false
var _sucio: bool = true
var _escala: float = 1.0
var _tam_prep: Vector2 = Vector2.ZERO
var _angulos: Array[float] = []
var _r_int: float = 0.0
var _r_ext: float = 0.0


func _preparar() -> void:
	_grande = total <= 60
	var filas := 4 if _grande else 6  # así la distancia entre asientos de una fila ≈ la distancia entre filas (anillos parejos, como la maqueta)
	_centro = Vector2(size.x * 0.5, size.y - 14.0)
	var r_ext := minf(size.x * (0.41 if _grande else 0.46), size.y - 24.0)  # Senado más compacto, como en la maqueta
	if minimo >= 0:  # la marca «mín. N» va por fuera del arco: deja su sitio dentro del rectángulo (antes tapaba «Requiere…» en 390×693)
		r_ext = minf(r_ext, size.y - 48.0)
	var r_int := r_ext * (0.46 if _grande else 0.50)
	var radios: Array[float] = []
	var suma := 0.0
	for f in range(filas):
		var r := r_int + (r_ext - r_int) * float(f) / float(filas - 1)
		radios.append(r)
		suma += r
	_r_int = r_int
	_r_ext = r_ext
	var puntos: Array[Vector3] = []
	for f in range(filas):
		var cuantos := roundi(float(total) * radios[f] / suma)
		if f == filas - 1:
			cuantos = total - puntos.size()
		for k in range(cuantos):
			var ang := PI + PI * (float(k) + 0.5) / float(cuantos)
			puntos.append(Vector3(_centro.x + cos(ang) * radios[f], _centro.y + sin(ang) * radios[f], ang))
	puntos.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.z < b.z)
	_puntos.clear()
	_angulos.clear()
	for q in puntos:
		_puntos.append(Vector2(q.x, q.y))
		_angulos.append(q.z)
	_escala = clampf(r_ext / 146.0, 0.6, 1.0)  # hemiciclo achicado (teléfono bajo): cifra y asientos en proporción, sin chocar
	_radio_punto = 8.0 * _escala if _grande else clampf((r_ext - r_int) / float(filas) * 0.40, 2.2, 3.8)
	_colores.clear()
	for b in bloques:
		for _k in range(int(b[0])):
			_colores.append(b[1])
	_sucio = false
	_tam_prep = size


func _pie_cifra() -> float:
	## Base de la cifra central: sobre su texto o, si no lleva (VotacionJunta), al pie del arco, donde no pisa asientos.
	return _centro.y - (20.0 if texto_central != "" else 0.0)


func _tam_cifra() -> int:
	return roundi((54.0 if _grande and texto_central != "" else 36.0) * _escala)


func _draw() -> void:
	if _sucio or _tam_prep != size:
		_preparar()
	if minimo > 0:
		_dibujar_votacion()
		return
	var pausa := float(total) * 0.08  # «puestos» de espera entre un bloque y el siguiente
	var vf := (float(total) + CAIDA + pausa * float(maxi(0, bloques.size() - 1))) * progreso
	var intenso := Movimiento.intenso()
	var bloque := 0
	var fin_bloque := int(bloques[0][0]) if not bloques.is_empty() else total
	for i in range(_puntos.size()):
		while i >= fin_bloque and bloque < bloques.size() - 1:
			bloque += 1
			fin_bloque += int(bloques[bloque][0])
		var t := 1.0 if progreso >= 1.0 else clampf((vf - float(i) - pausa * float(bloque)) / CAIDA, 0.0, 1.0)
		if t <= 0.0:
			break
		_asiento(i, t, intenso)
	if numero >= 0:
		draw_string(Tema.fuente_titulo(), Vector2(_centro.x - 60.0, _centro.y - 20.0), str(roundi(float(numero) * progreso)), HORIZONTAL_ALIGNMENT_CENTER, 120.0, _tam_cifra(), Tema.TEXTO)
		draw_string(Tema.fuente_texto(500), Vector2(_centro.x - 60.0, _centro.y), tr(texto_central), HORIZONTAL_ALIGNMENT_CENTER, 120.0, 12, Tema.TEXTO_SUAVE)


func _asiento(i: int, t: float, intenso: bool) -> void:
	## Un asiento con el voto a medio caer (`t` de 0 a 1) y, durante el remate, su parte de la onda.
	var col: Color = _colores[i] if i < _colores.size() else Color("#9AA9C0")
	var radio := _radio_punto
	var pos := _puntos[i]
	if t < 1.0:
		if intenso:
			radio *= (1.0 + 0.35 * sin(t * PI) * (1.0 - t)) * (0.35 + 0.65 * t)
			pos.y -= 14.0 * (1.0 - t) * (1.0 - t)
		col = Color(col, t)
	elif remate < 1.0:
		var luz := _luz(i)
		if luz > 0.0 and _apaga:
			col = Color(col, 1.0 - 0.78 * luz)
		elif luz > 0.0:
			draw_circle(pos, radio * (1.0 + (0.9 * luz if intenso else 0.5)), Color(_tono, 0.45 * luz))
			col = col.lerp(Tema.CREMA, 0.6 * luz)
			radio *= 1.0 + (0.22 * luz if intenso else 0.0)
	draw_circle(pos, radio, col)


func _luz(i: int) -> float:
	## Cuánto toca la onda del remate al asiento `i` (0 a 1): recorre el primer bloque de izquierda a derecha, o al revés si se apaga.
	var n := int(bloques[0][0]) if not bloques.is_empty() else 0
	if i >= n:
		return 0.0
	var lugar := float(i) / float(maxi(1, n - 1))
	if _apaga:
		lugar = 1.0 - lugar
	return minf(1.0, 1.5 * sin(PI * clampf((remate * 1.6 - lugar) / 0.6, 0.0, 1.0)))


func _dibujar_votacion() -> void:
	## Cada voto cae desde arriba y se posa con un leve rebote; la línea dorada del mínimo se enciende al cruzarla.
	var vf := (float(total) + CAIDA) * progreso
	var intenso := Movimiento.intenso()
	var vaiven := 0.0
	if _sacude and intenso and remate < 0.5:
		vaiven = 6.0 * sin(remate * TAU * 7.0) * (1.0 - remate * 2.0)
	draw_set_transform(Vector2(vaiven, 0.0))
	for i in range(_puntos.size()):
		var t := clampf((vf - float(i)) / CAIDA, 0.0, 1.0)
		if t <= 0.0:
			break
		_asiento(i, t, intenso)
		if t >= 1.0 and (i >= _puntos.size() - oficialismo if oficialismo_derecha else i < oficialismo):  # §FB #65: el anillo dorado marca los asientos del oficialismo cuando el voto ya se posó
			draw_arc(_puntos[i], _radio_punto + 1.6, 0.0, TAU, 12, Color(Tema.ORO, 0.95), 1.2, true)
	var cuenta := _contados()
	var cruzo := cuenta >= minimo
	if cruzo and not _cruzado:
		_cruzado = true
		Feedback.sonar("toque")
		Feedback.vibrar(25)
	if minimo <= _angulos.size():
		var a := _angulos[minimo - 1] if minimo >= _angulos.size() else (_angulos[minimo - 1] + _angulos[minimo]) * 0.5
		var dir := Vector2(cos(a), sin(a))
		var p0 := _centro + dir * (_r_int - _radio_punto * 0.4)  # sin tocar la cifra central
		var p1 := _centro + dir * (_r_ext + _radio_punto + 6.0)
		if cruzo:
			draw_line(p0, p1, Color(Tema.ORO, 0.25 + 0.4 * sin(PI * remate)), 9.0, true)
		draw_line(p0, p1, Color(Tema.ORO, 1.0 if cruzo else 0.5), 3.0 if cruzo else 2.0, true)
		var f := Tema.fuente_texto(600)
		var et := tr("mín. %d") % minimo
		var w := f.get_string_size(et, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var pe := _centro + dir * (_r_ext + _radio_punto + 16.0)
		draw_string(f, pe - Vector2(w * 0.5, -4.0), tr(et), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Tema.ORO if cruzo else Tema.TEXTO_SUAVE)
	if cruzo and intenso and remate < 1.0:  # la cifra late con el golpe del sello (escala desde su centro)
		var e := 1.0 + 0.22 * sin(PI * minf(1.0, remate * 2.5))
		var eje := Vector2(_centro.x, _pie_cifra() - float(_tam_cifra()) * 0.35)
		draw_set_transform(eje * (1.0 - e) + Vector2(vaiven, 0.0), 0.0, Vector2.ONE * e)
	draw_string(Tema.fuente_titulo(), Vector2(_centro.x - 60.0, _pie_cifra()), str(cuenta), HORIZONTAL_ALIGNMENT_CENTER, 120.0, _tam_cifra(), (Tema.mal() if cruce_malo else Tema.bien()) if cruzo else Tema.TEXTO)
	draw_set_transform(Vector2(vaiven, 0.0))
	draw_string(Tema.fuente_texto(500), Vector2(_centro.x - 60.0, _centro.y), tr(texto_central), HORIZONTAL_ALIGNMENT_CENTER, 120.0, 12, Tema.TEXTO_SUAVE)


func _notification(que: int) -> void:
	if que == NOTIFICATION_ACCESSIBILITY_UPDATE:  # sin rol, el lector de pantalla se salta un control dibujado aunque tenga nombre
		AccessibilityServer.update_set_role(get_accessibility_element(), AccessibilityServer.ROLE_IMAGE)
