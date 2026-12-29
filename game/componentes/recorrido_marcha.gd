class_name RecorridoMarcha
## Cómo avanza el tren en la inauguración: va a la cabeza de la línea nueva, de estación en estación, y se detiene un
## momento en cada andén, antes del aro, sin taparlo.

const PARADA := 0.16  # parte de cada tramo que el tren pasa detenido en el andén
const PARADA_FIN := 0.45  # en el último tramo (octavo repaso: en la terminal no se lo veía detenido)
const POR_ESTACION_S := 1.9  # segundos de cámara por tramo entre estaciones
const MIN_S := 10.0  # una línea de dos estaciones no se ve en menos
const MAX_S := 37.0  # el largo del video de referencia


static func paradas(estaciones: Array, largo: float, aro: float, coches: int, aros: Array = []) -> Array[float]:
	## Dónde está la cabeza del tren (fracción del recorrido) al partir y en cada parada: antes del aro de cada estación.
	## largo es lo que ocupa un coche y aro el radio de la estación (o aros, uno por estación), en fracción del recorrido.
	var s: Array[Vector2] = []
	for i in range(estaciones.size()):
		s.append(Vector2(float(estaciones[i]), float(aros[i]) if i < aros.size() else aro))
	s.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var res: Array[float] = []
	if s.is_empty():
		return [0.0, 1.0] as Array[float]
	res.append(clampf(s[0].x + s[0].y + largo * (float(coches) - 0.5), 0.0, 1.0))  # parte con el último coche saliendo del andén
	for i in range(1, s.size()):
		res.append(maxf(res[-1], s[i].x - s[i].y - largo * 0.5))
	if res.size() < 2:
		res.append(res[0])
	return res


static func cabeza(u: float, p: Array[float]) -> float:
	## La cabeza del tren en el instante u (0..1) del tramo que sigue la cámara: arranca suave, frena y espera en cada andén.
	if p.size() < 2:
		return 1.0 if p.is_empty() else p[0]
	var total := maxf(p[-1] - p[0], 0.000001)
	var n := p.size() - 1
	var v := clampf(u, 0.0, 1.0)
	for i in range(n):
		var peso := 0.5 / float(n) + 0.5 * (p[i + 1] - p[i]) / total  # mitad igual para cada tramo, mitad según su largo
		if v <= peso or i == n - 1:
			var local := clampf(v / maxf(peso, 0.000001), 0.0, 1.0)
			var espera := PARADA_FIN if i == n - 1 else PARADA  # en la terminal espera más: el tren se ve detenido antes de subir
			return lerpf(p[i], p[i + 1], smoothstep(0.0, 1.0, local / (1.0 - espera)))
		v -= peso
	return p[-1]


static func duracion(tramos: int) -> float:
	## Cuánto dura la animación para que la cámara pase por una estación cada ~2 s, sin tiempos muertos.
	return clampf(POR_ESTACION_S * float(maxi(tramos, 1)) / (RecorridoObra3D.T_SALIDA - RecorridoObra3D.T_ENTRADA), MIN_S, MAX_S)


static func en(s: float, camino: Array[Vector3], largos: Array[float]) -> Vector3:
	## El punto del camino en la fracción s del recorrido (largos: largo acumulado hasta cada punto).
	var objetivo := clampf(s, 0.0, 1.0) * largos[-1]
	var i := largos.bsearch(objetivo)
	if i <= 0:
		return camino[0]
	if i >= camino.size():
		return camino[-1]
	var tramo := largos[i] - largos[i - 1]
	return camino[i - 1].lerp(camino[i], 0.0 if tramo <= 0.0 else (objetivo - largos[i - 1]) / tramo)


static func camara(u: float, p: Array[float]) -> float:
	## Dónde mira la cámara: la cabeza del tren promediada alrededor de u. Sigue al tren sin detenerse en seco en cada andén y
	## empieza a moverse un poco antes de que termine la bajada, así no frena al llegar abajo.
	var suma := 0.0
	for k in range(-4, 5):
		suma += cabeza(u + float(k) * 0.012, p)
	var n := p.size() - 1  # en la terminal, mientras el tren espera, la cámara sigue avanzando despacio (noveno repaso: parecía trabada)
	var avanza := 0.0 if n < 1 else smoothstep(1.0 - PARADA_FIN * (0.5 / n + 0.5 * (p[-1] - p[-2]) / maxf(p[-1] - p[0], 0.000001)), 1.0, u)
	return suma / 9.0 + avanza * 0.003


static func cercano(q: Vector3, camino: Array[Vector3], largos: Array[float], ramales: Array) -> Array:
	## [punto del dibujo más cercano a q (en planta), fracción del recorrido en que la línea llega ahí].
	var mejor := INF
	var res: Array = [q, 0.0]
	for k in range(camino.size()):
		var d := Vector2(camino[k].x - q.x, camino[k].z - q.z).length()
		if d < mejor:
			mejor = d
			res = [camino[k], largos[k] / maxf(largos[-1], 0.001)]
	for r in ramales:
		for p in r["puntos"]:
			var d := Vector2(p.x - q.x, p.z - q.z).length()
			if d < mejor:
				mejor = d
				res = [p, r["s"]]
	return res
