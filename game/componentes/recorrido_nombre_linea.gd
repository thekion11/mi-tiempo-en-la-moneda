class_name RecorridoNombreLinea
extends RefCounted
## Nombres de líneas en la inauguración (número del Metro o nombre de una línea del jugador ya abierta): van sobre su propia
## línea, en el primer punto libre de sus candidatos, sin pisar otra etiqueta ni el conector de una estación. No saltan: siguen
## en el punto que tenían mientras quepa; si ahí ya no cabe, desaparecen ese cuadro y reaparecen de a poco en otro punto (antes
## cruzaban la pantalla en un cuadro). Sirve para cualquier trazado: los candidatos vienen repartidos a lo largo de cada línea.

const CORRIDOS: Array[Vector2] = [Vector2.ZERO, Vector2(-0.35, 0), Vector2(0.35, 0), Vector2(0, 20), Vector2(0, -20)]
const APARECE := 0.15  # segundos de la animación en que un nombre aparece del todo
const ESPERA := 0.15  # segundos que un nombre queda oculto antes de reaparecer en otro punto (así nunca se ve saltar)

var _cand := {}  # texto -> índice del candidato que lleva el nombre (-1: ninguno)
var _alfa := {}  # texto -> opacidad con que se dibujó
var _espera := {}  # texto -> segundos que aún debe quedar oculto
var _corre := {}  # texto -> cuál de CORRIDOS usa
var _antes_cand := {}  # lo mismo al terminar el cuadro anterior: si la capa se dibuja dos veces en un cuadro, decide igual
var _antes_alfa := {}
var _antes_espera := {}
var _antes_corre := {}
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


func poner(capa: RecorridoCapa, f: Font, r: Dictionary, zona: Rect2, guias: Array) -> void:
	var texto: String = r["texto"]
	var w := maxf(f.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, RecorridoCapa.TAM_COMBINA).x, 9.0) + 9.0
	var cands: Array = r.get("cands", [r["p"]])
	_nuevo_cuadro(capa)
	var previo := int(_antes_cand.get(texto, -1))
	var visto := float(_antes_alfa.get(texto, 0.0)) > 0.0
	var espera := maxf(0.0, float(_antes_espera.get(texto, 0.0)) - _seg)
	var orden: Array[int] = []
	if visto and previo >= 0 and previo < cands.size():  # a la vista: solo donde estaba
		orden.append(previo)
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
		for k in corridos:  # centrado en su punto, corrido a un lado o justo arriba o abajo de él (dos líneas que comparten vía
			# en un borde, como el tren a Valparaíso y el Corredor Pajaritos, llevan ambas su nombre)
			var rc := Rect2(p - Vector2(w * (0.5 + CORRIDOS[k].x), 8.5 + CORRIDOS[k].y), Vector2(w, 17.0))
			rc.position = rc.position.clamp(zona.position, zona.end - rc.size)
			if rc.grow(12.0).has_point(p) and capa._libre(rc.grow(3.0)) and not cruza(rc.grow(2.0), guias):  # siempre sobre su línea
				var pisa := float(capa._sobre_linea(rc)) + float(k) * 0.5
				if pisa < menos:
					menos = pisa
					mejor = i
					mejor_rc = rc
					mejor_corre = k
				break
	if mejor >= 0:
		var alfa := minf(1.0, (float(_antes_alfa.get(texto, 0.0)) if mejor == previo else 0.0) + _seg / APARECE)
		_cand[texto] = mejor
		_corre[texto] = mejor_corre
		_alfa[texto] = alfa
		_espera[texto] = 0.0
		capa._insignia(f, mejor_rc.position, texto, r["color"], alfa)
		capa._ocupado.append(mejor_rc)
		capa.colocados.append({"r": mejor_rc, "tipo": "linea", "texto": texto, "cand": mejor, "alfa": alfa})
		return
	_cand[texto] = previo
	_alfa[texto] = 0.0
	_espera[texto] = ESPERA if visto else espera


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
	var res := rotulos.duplicate()
	res.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(cuenta[a["texto"]]) < int(cuenta[b["texto"]]))
	return res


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
