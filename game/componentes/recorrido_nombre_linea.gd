class_name RecorridoNombreLinea
extends RefCounted
## Nombres de líneas en la inauguración (número del Metro o nombre de una línea del jugador ya abierta): van sobre su propia
## línea, en el primer punto libre de sus candidatos, sin pisar otra etiqueta ni el conector de una estación. No saltan: siguen
## en el punto que tenían mientras quepa; si ahí ya no cabe, desaparecen ese cuadro y reaparecen de a poco en otro punto (antes
## cruzaban la pantalla en un cuadro). Sirve para cualquier trazado: los candidatos vienen repartidos a lo largo de cada línea.
## También decide cuándo se ven las etiquetas de estación (aparecen de a poco y no saltan) y apaga todas mientras la cámara
## se aleja a la vista final.

const CORRIDOS: Array[Vector2] = [Vector2.ZERO, Vector2(-0.35, 0), Vector2(0.35, 0), Vector2(0, 20), Vector2(0, -20)]
const CERCA := 28.0  # px: a la vista, un nombre puede pasar a un punto así de cerca de donde estaba (se desliza, no salta)
const SALTO_ESTACION := 60.0  # px: más lejos que esto de donde estaba, la etiqueta de estación no salta: se oculta un momento
const ESPERA_ESTACION := 0.6  # segundos de animación que queda oculta antes de aparecer en su lugar nuevo
const APARECE := 0.15  # segundos de la animación en que un nombre aparece del todo
const ESPERA := 1.0  # segundos que un nombre queda oculto antes de reaparecer, con la cámara en movimiento: no salta ni parpadea
const ESPERA_QUIETA := 0.2  # en la vista final quieta nada se mueve: vuelve pronto, antes de que termine el video

var _cand := {}  # texto -> índice del candidato que lleva el nombre (-1: ninguno)
var _alfa := {}  # texto -> opacidad con que se dibujó
var _espera := {}  # texto -> segundos que aún debe quedar oculto
var _corre := {}  # texto -> cuál de CORRIDOS usa
var _centro := {}  # texto -> centro del rectángulo dibujado
var _rect := {}  # texto -> rectángulo dibujado (se apaga ahí si ya no cabe)
var _antes_centro := {}
var _antes_cand := {}  # lo mismo al terminar el cuadro anterior: si la capa se dibuja dos veces en un cuadro, decide igual
var _antes_alfa := {}
var _antes_espera := {}
var _antes_corre := {}
var estaciones := {}  # nombre de estación -> {cuadro, alfa, espera}
var _cuadro := -1
var _t := -1.0
var _seg := 0.0  # segundos de animación desde el cuadro anterior (al final, quieta, como a 60 cuadros por segundo)


func _nuevo_cuadro(capa: RecorridoCapa) -> void:
	var cuadro := Engine.get_process_frames()
	if cuadro == _cuadro:
		return
	_cuadro = cuadro
	var t: float = capa.mapa.get("_t")
	var dur: float = capa.mapa.get("_duracion")
	_seg = (t - _t) * dur if t > _t and _t >= 0.0 else 1.0 / 60.0
	_t = t
	_antes_cand = _cand.duplicate()
	_antes_alfa = _alfa.duplicate()
	_antes_espera = _espera.duplicate()
	_antes_corre = _corre.duplicate()
	_antes_centro = _centro.duplicate()


func poner(capa: RecorridoCapa, f: Font, r: Dictionary, zona: Rect2, guias: Array) -> void:
	var texto: String = r["texto"]
	var w := maxf(f.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, RecorridoCapa.TAM_COMBINA).x, 9.0) + 9.0
	var cands: Array = r.get("cands", [r["p"]])
	_nuevo_cuadro(capa)
	if capa.velo <= 0.0:  # la cámara se aleja: oculto, y al volver aparece de nuevo donde mejor quepa
		_cand[texto] = -1
		_alfa[texto] = 0.0
		_espera[texto] = 0.0
		return
	var previo := int(_antes_cand.get(texto, -1))
	var visto := float(_antes_alfa.get(texto, 0.0)) > 0.0
	var espera := maxf(0.0, float(_antes_espera.get(texto, 0.0)) - _seg)
	var orden: Array[int] = []
	if visto and previo >= 0 and previo < cands.size():  # a la vista: donde estaba o, si ahí ya no cabe, un punto vecino
		orden.append(previo)
		var c0: Vector2 = _antes_centro.get(texto, Vector2.INF)
		for i in range(cands.size()):
			if i != previo and c0 != Vector2.INF and capa._local(cands[i]).distance_to(c0) < CERCA:
				orden.append(i)
	elif espera <= 0.0:  # oculto el tiempo suficiente: el primer punto libre, empezando por el que tenía
		if previo >= 0 and previo < cands.size():
			orden.append(previo)
		for i in range(cands.size()):
			if i != previo:
				orden.append(i)
	var mejor := -1
	var mejor_rc := Rect2()
	var mejor_corre := 0
	var menos := INF
	for i in orden:  # de los lugares libres, el que menos pisa otras líneas (el nombre va sobre la suya, no sobre las demás)
		var p := capa._local(cands[i])
		if p == Vector2.INF or not zona.has_point(p):
			continue
		var corridos: Array = [int(_antes_corre.get(texto, 0))] if visto else range(CORRIDOS.size())  # a la vista, no se corre
		for k in corridos:
			if k >= 3 and mejor >= 0 and int(mejor_corre) < 3:
				break  # arriba o abajo de su línea, solo si en ningún punto cabe encima  # centrado en su punto, corrido a un lado o justo arriba o abajo de él (dos líneas que comparten vía
			# en un borde, como el tren a Valparaíso y el Corredor Pajaritos, llevan ambas su nombre)
			var rc := Rect2(p - Vector2(w * (0.5 + CORRIDOS[k].x), 8.5 + CORRIDOS[k].y), Vector2(w, 17.0))
			rc.position = rc.position.clamp(zona.position, zona.end - rc.size)
			if visto and i != previo and rc.get_center().distance_to(_antes_centro.get(texto, rc.get_center())) >= CERCA:
				continue
			if rc.grow(12.0).has_point(p) and capa._libre(rc.grow(3.0)) and not cruza(rc.grow(2.0), guias):  # siempre sobre su línea
				var pisa := -1.0 if visto and i == previo else float(capa._sobre_linea(rc)) + (1000.0 if k >= 3 else float(k) * 0.5)  # si cabe donde estaba, ahí
				if pisa < menos:
					menos = pisa
					mejor = i
					mejor_rc = rc
					mejor_corre = k
				break
	if mejor >= 0:
		var alfa := minf(1.0, (float(_antes_alfa.get(texto, 0.0)) if visto else 0.0) + _seg / APARECE)  # al deslizarse no se apaga
		_cand[texto] = mejor
		_corre[texto] = mejor_corre
		_centro[texto] = mejor_rc.get_center()
		_rect[texto] = mejor_rc
		_alfa[texto] = alfa
		_espera[texto] = 0.0
		capa._insignia(f, mejor_rc.position, texto, r["color"], alfa * capa.velo)
		capa._ocupado.append(mejor_rc)
		capa.colocados.append({"r": mejor_rc, "tipo": "linea", "texto": texto, "cand": mejor, "alfa": alfa})
		return
	var queda := float(_antes_alfa.get(texto, 0.0)) - _seg / APARECE
	if visto and queda > 0.0 and _rect.has(texto) and zona.encloses(_rect[texto]):  # se apaga de a poco donde estaba, no de golpe
		_cand[texto] = previo
		_alfa[texto] = queda
		capa._insignia(f, (_rect[texto] as Rect2).position, texto, r["color"], queda * capa.velo)
		capa._ocupado.append(_rect[texto])
		capa.colocados.append({"r": _rect[texto], "tipo": "linea", "texto": texto, "cand": previo, "alfa": queda, "apagando": true})
		return
	_cand[texto] = previo
	_alfa[texto] = 0.0
	_espera[texto] = (ESPERA_QUIETA if capa.mapa.vista_quieta else ESPERA) if visto else espera


func orden(capa: RecorridoCapa, rotulos: Array, zona: Rect2) -> Array:
	## Primero las líneas con menos lugares en pantalla (el tren a Valparaíso entra apenas por un borde): si otra con más lugares
	## tomara el suyo, se quedaría sin nombre.
	var cuenta := {}
	for r in rotulos:
		var n := 0
		for q in r.get("cands", [r["p"]]):
			if n < 8 and zona.has_point(capa._local(q)):
				n += 1
		cuenta[r["texto"]] = n
	_nuevo_cuadro(capa)
	var res := rotulos.duplicate()  # los que ya se ven van primero y conservan su lugar (si no, otro se lo quitaba y parpadeaban)
	res.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var va := float(_antes_alfa.get(a["texto"], 0.0)) > 0.0
		var vb := float(_antes_alfa.get(b["texto"], 0.0)) > 0.0
		return va and not vb or va == vb and int(cuenta[a["texto"]]) < int(cuenta[b["texto"]]))
	return res


func alfa_estacion(texto: String, off: Vector2, antes: Dictionary) -> float:
	## Opacidad de la etiqueta de una estación (RecorridoCapa) en este cuadro: aparece de a poco; la que iba a saltar lejos de su lugar se oculta
	## ESPERA_ESTACION y aparece en el nuevo. Decide una vez por cuadro, aunque la capa se dibuje dos veces.
	var st: Dictionary = estaciones.get(texto, {"cuadro": -1, "alfa": 0.0, "espera": 0.0})
	var cuadro := Engine.get_process_frames()
	if int(st["cuadro"]) != cuadro:
		var lejos := antes.has(texto) and off.distance_to(Vector2(antes[texto])) > SALTO_ESTACION
		var espera := maxf(0.0, float(st["espera"]) - _seg)
		if float(st["alfa"]) > 0.0 and lejos:
			espera = ESPERA_ESTACION
			antes.erase(texto)  # al volver busca el mejor lugar, no el que dejó
		var alfa := 0.0 if espera > 0.0 else minf(1.0, float(st["alfa"]) + _seg / APARECE)
		st = {"cuadro": cuadro, "alfa": alfa, "espera": espera}
		estaciones[texto] = st
	return float(st["alfa"])


static func velo(mapa: RecorridoObra3D) -> float:
	## 1 = etiquetas a la vista. Al empezar a alejarse la cámara se apagan en ~0,15 s y vuelven en ~0,3 s poco después de
	## llegar a la vista final: así ninguna salta ni parpadea mientras todo se mueve.
	var t: float = mapa.get("_t")
	var dur: float = maxf(float(mapa.get("_duracion")), 0.001)
	if t < RecorridoObra3D.T_SALIDA:
		return 1.0
	if t < RecorridoObra3D.T_TREN + 0.3 / dur:
		return clampf(1.0 - (t - RecorridoObra3D.T_SALIDA) * dur / 0.15, 0.0, 1.0)
	return clampf((t - RecorridoObra3D.T_TREN - 0.3 / dur) * dur / 0.3, 0.0, 1.0)


static func cruza(rc: Rect2, guias: Array) -> bool:
	## Si algún conector [a, b] (de una etiqueta de estación a su aro) pasa por el rectángulo.
	for g in guias:
		var a: Vector2 = g[0]
		var b: Vector2 = g[1]
		if rc.has_point(a) or rc.has_point(b):
			return true
		var e := [rc.position, Vector2(rc.end.x, rc.position.y), rc.end, Vector2(rc.position.x, rc.end.y)]
		for k in range(4):
			if Geometry2D.segment_intersects_segment(a, b, e[k], e[(k + 1) % 4]) != null:
				return true
	return false
