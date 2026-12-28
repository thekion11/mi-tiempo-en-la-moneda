class_name RecorridoTrazado
extends RefCounted
## Cálculos de la inauguración de una línea del jugador (RecorridoObra3D), sin nodos: ramales de ida y vuelta, separación de las
## líneas que corren juntas, colores y formato de cifras. Solo presentación: no lee ni cambia la partida.

## Colores de las líneas del jugador: tonalidades elegidas para quedar lejos de L1 a L9 y L4A y entre sí, también con daltonismo
## (dueño, 26-dic-2026: «los colores deben ser sí o sí distintos a los de las demás líneas, usa tonalidades»). Distancia mínima
## medida en OKLab: 0,124 con visión normal (el par más cercano entre las líneas reales del Metro está a 0,085) y 0,063 simulando
## deuteranopía, protanopía y tritanopía (Machado 2009); el verde queda a 0,33 de la L5. Hay 5 propuestas en el Comité: sobran
## colores. Son la única excepción de diseño a la paleta congelada (tests/test_paleta.gd): con solo tonos de la paleta la
## distancia a las líneas del Metro baja a 0,079 (0,049 con daltonismo), y el dueño pidió que se distingan «sí o sí».
const GIRO_VUELTA := 115.0  # grados: un giro mayor en una estación es entrar y salir por la misma calle (un brazo)
const LARGO_RUMBO := 0.008  # ~800 m en el plano 0..1 para medir el rumbo con que se llega o se sale de una estación
const VENTANA := 14  # puntos (~700 m) a cada lado con que entra y sale el corrimiento: con 8 hacía un gancho al girar
const COLORES_JUGADOR: Array[Color] = [Color("#D24BC9"), Color("#00D681"), Color("#FF7A1A"), Color("#B8AD14"), Color("#B8146B"), Color("#5F00CC")]

## Comunas del Gran Santiago dentro del mapa: centros aproximados, puestos a mano, solo para rotular (no son límites).
const COMUNAS := [
	["Santiago", -33.449, -70.669], ["Providencia", -33.431, -70.609], ["Las Condes", -33.412, -70.556], ["Vitacura", -33.390, -70.590],
	["Ñuñoa", -33.457, -70.597], ["La Reina", -33.446, -70.542], ["Macul", -33.492, -70.598], ["Peñalolén", -33.487, -70.540],
	["La Florida", -33.540, -70.580], ["San Joaquín", -33.495, -70.628], ["San Miguel", -33.497, -70.651],
	["Pedro Aguirre Cerda", -33.490, -70.675], ["Estación Central", -33.458, -70.698], ["Quinta Normal", -33.425, -70.700],
	["Recoleta", -33.410, -70.642], ["Independencia", -33.417, -70.663], ["Renca", -33.404, -70.728], ["Cerro Navia", -33.425, -70.740],
	["Lo Prado", -33.444, -70.725], ["Pudahuel", -33.440, -70.770], ["Maipú", -33.510, -70.757], ["Cerrillos", -33.497, -70.715],
	["Lo Espejo", -33.520, -70.690], ["La Cisterna", -33.530, -70.664], ["San Ramón", -33.538, -70.643], ["La Granja", -33.536, -70.620],
	["El Bosque", -33.560, -70.675], ["Conchalí", -33.385, -70.675]]

const SIGUE_FUERA := {"prop_tren_valparaiso": "Se ve el tramo en Santiago; la vía sigue hasta Valparaíso"}
const BANOS := ["Baños universales en todas las estaciones", "Baños tradicionales, de mujeres y de hombres", "Baños postergados: sin baños al abrir"]


static func color_de(indice: int) -> Color:
	## Color de la línea número `indice` del jugador, de la lista de tonos distintos de las líneas existentes.
	return COLORES_JUGADOR[indice % COLORES_JUGADOR.size()]


static func _clave(q: Variant) -> String:
	return "%.5f,%.5f" % [float(q[0]), float(q[1])]


static func sin_ida_y_vuelta(traz: Array) -> Dictionary:
	## El juego guarda el trazado como el camino más corto entre cada par de estaciones seguidas: si una estación queda fuera del
	## camino natural, el trazado entra por unas calles y vuelve por las mismas. Separa el recorrido principal (sin puntos
	## repetidos) de esos ramales, que se dibujan como brazos cuando la línea pasa por donde salen.
	## Devuelve {principal: Array de puntos, ramales: Array de {ancla: índice en principal, puntos: Array}}.
	var pila: Array = []
	var indice := {}
	var ramales: Array = []
	for q in traz:
		var k := _clave(q)
		if indice.has(k):
			var ancla: int = indice[k]
			if ancla == pila.size() - 1:
				continue  # el mismo punto dos veces seguidas
			var fuera: Array = pila.slice(ancla)
			for p in pila.slice(ancla + 1):
				indice.erase(_clave(p))
			pila.resize(ancla + 1)
			for r in ramales:
				r["ancla"] = mini(int(r["ancla"]), ancla)
			ramales.append({"ancla": ancla, "puntos": fuera})
		else:
			indice[k] = pila.size()
			pila.append(q)
	return {"principal": pila, "ramales": _fuera_del_principal(pila, ramales)}


static func _fuera_del_principal(pila: Array, ramales: Array) -> Array:
	## Un ramal puede pasar por calles que el recorrido principal vuelve a usar después: esos pedazos ya se dibujan en el principal
	## (dibujarlos dos veces dejaba una línea doble). Quedan solo los tramos propios del ramal, unidos a su punto vecino.
	var en_principal := {}
	for i in range(pila.size()):
		en_principal[_clave(pila[i])] = i
	var res: Array = []
	for r in ramales:
		var pts: Array = r["puntos"]
		var actual: Array = []
		var ancla: int = r["ancla"]
		for k in range(pts.size()):
			var clave := _clave(pts[k])
			if en_principal.has(clave):
				if actual.size() > 0:
					actual.append(pts[k])
					res.append({"ancla": ancla, "puntos": actual})
					actual = []
				ancla = int(en_principal[clave])  # el ramal aparece cuando la línea llega al punto donde se separa
			else:
				if actual.is_empty() and k > 0:
					actual.append(pts[k - 1])
				actual.append(pts[k])
		if actual.size() > 1:
			res.append({"ancla": ancla, "puntos": actual})
	return res


static func separacion(camino: Array[Vector3], otras: Array[Vector3], cerca: float, corrimiento: float) -> Array[Vector3]:
	## Corrimiento lateral de cada punto del recorrido donde la línea nueva corre encima de otra (a menos de `cerca`): se aparta
	## hacia el lado contrario, suavizado para que no zigzaguee, y así se ven las dos.
	var n := camino.size()
	var cuanto: Array[float] = []
	var lado: Array[float] = []
	var normal: Array[Vector3] = []
	for i in range(n):
		var t := camino[mini(i + 1, n - 1)] - camino[maxi(i - 1, 0)]
		t.y = 0.0
		var nv := Vector3(-t.z, 0.0, t.x).normalized() if t.length() > 0.0001 else Vector3.RIGHT
		normal.append(nv)
		var mejor := INF
		var hacia := Vector3.ZERO
		for o in otras:
			var d := Vector2(o.x - camino[i].x, o.z - camino[i].z).length()
			if d < mejor:
				mejor = d
				hacia = o - camino[i]
		cuanto.append(1.0 if mejor < cerca else 0.0)
		lado.append(-signf(nv.dot(hacia)) if mejor < cerca else 0.0)
	# solo donde corre junto a otra un buen trecho (≥ 8 puntos, ~400 m): en un cruce no se aparta, porque al cambiar de lado haría un rulo
	var tramo_lado: Array[float] = []
	tramo_lado.resize(n)
	var i := 0
	while i < n:
		if cuanto[i] == 0.0:
			tramo_lado[i] = 0.0
			i += 1
			continue
		var j := i
		while j < n and cuanto[j] > 0.0:
			j += 1
		var cortes: Array[int] = [i]  # la otra línea cruza de lado de verdad (y sigue del otro lado hasta que se separan): ahí se parte
		for k in range(i + 1, j - 5):
			if lado[k] != lado[k - 1] and range(k, j).all(func(v: int) -> bool: return lado[v] == lado[k]):
				cortes.append(k)
				break
		cortes.append(j)
		for c in range(cortes.size() - 1):  # cada parte, un solo lado (el de su mayoría): cambiar a cada rato dibujaba eses
			var voto := 0.0
			for v in range(cortes[c], cortes[c + 1]):
				voto += lado[v]
			for k in range(cortes[c], cortes[c + 1]):
				tramo_lado[k] = (1.0 if voto >= 0.0 else -1.0) if j - i >= 8 else 0.0
		i = j
	var res: Array[Vector3] = []
	for k in range(n):
		var suma := 0.0
		var m := 0
		var nv := Vector3.ZERO  # la normal promediada (±6 puntos): en una curva cerrada no da vuelta de golpe
		for j2 in range(maxi(0, k - VENTANA), mini(n, k + VENTANA + 1)):
			suma += tramo_lado[j2]
			m += 1
			if absi(j2 - k) <= 6:
				nv += normal[j2]
		nv = nv.normalized() if nv.length() > 0.0001 else normal[k]
		var u := clampf(absf(suma / m) * 1.4, 0.0, 1.0)
		res.append(nv * signf(suma) * u * u * (3.0 - 2.0 * u) * corrimiento)  # entra y sale suave en ~400 m, sin escalón
	return res


static func redondear(base: Array[Vector3], corr: Array[Vector3], sigma: float) -> Array[Vector3]:
	## base + corr con los codos redondeados: cada punto pasa a ser el promedio de sus vecinos, pesados por la distancia a lo largo
	## de la línea (campana de ancho sigma). Por distancia y no por cantidad de puntos: donde el trazado trae puntos muy juntos (una
	## estación dibujada a mano) el codo se redondea igual. Cerca de los extremos se redondea menos, para que no se acorte.
	var pts: Array[Vector3] = []
	var s: Array[float] = []
	for k in range(base.size()):
		pts.append(base[k] + corr[k])
		s.append(0.0 if k == 0 else s[k - 1] + pts[k].distance_to(pts[k - 1]))
	if pts.size() < 3 or sigma <= 0.0:
		return pts
	var res: Array[Vector3] = []
	var lo := 0
	var hi := 0
	for k in range(pts.size()):
		while s[k] - s[lo] > 3.0 * sigma:
			lo += 1
		while hi + 1 < pts.size() and s[hi + 1] - s[k] <= 3.0 * sigma:
			hi += 1
		var suma := Vector3.ZERO
		var peso := 0.0
		for j in range(lo, hi + 1):
			var d := (s[j] - s[k]) / sigma
			var w := exp(-0.5 * d * d) * (pts[j].distance_to(pts[maxi(j - 1, 0)]) + pts[j].distance_to(pts[mini(j + 1, pts.size() - 1)]) + 0.001)  # cada punto pesa lo que cubre
			suma += pts[j] * w
			peso += w
		var borde := clampf(minf(s[k], s[-1] - s[k]) / (2.0 * sigma), 0.0, 1.0)
		res.append(pts[k].lerp(suma / peso, borde))
	return res

static func repartidos(pts: Array[Vector3], cada: float, tope := 80) -> Array[Vector3]:
	## Puntos de una línea cada `cada` unidades de largo, primero los del medio: dónde puede ir su nombre. Por largo y no por
	## fracción, así una línea que sale lejos de la ciudad (el tren a Valparaíso) igual tiene varios dentro de la vista.
	var res: Array[Vector3] = []
	var largo := 0.0
	for k in range(1, pts.size()):
		largo += pts[k].distance_to(pts[k - 1])
	var acum := cada
	var recorrido := 0.0
	for k in range(pts.size()):
		var tramo := 0.0 if k == 0 else pts[k].distance_to(pts[k - 1])
		acum += tramo
		recorrido += tramo
		if acum >= cada and (largo < 4.0 * cada or recorrido >= cada * 0.5 and recorrido <= largo - cada * 0.5):  # no en la punta
			res.append(pts[k])
			acum = 0.0
	var medio := res.size() / 2
	var orden := range(res.size())
	orden.sort_custom(func(x: int, y: int) -> bool: return absi(x - medio) < absi(y - medio))
	return Array(orden.slice(0, tope).map(func(i: int) -> Vector3: return res[i]), TYPE_VECTOR3, "", null)


static func miles(n: int) -> String:
	## 1900 -> «1.900» (como se escriben las cifras en Chile).
	var s := str(absi(n))
	var res := ""
	while s.length() > 3:
		res = "." + s.right(3) + res
		s = s.left(s.length() - 3)
	return ("-" if n < 0 else "") + s + res


static func decimal(x: float) -> String:
	## 7.5 -> «7,5»; 6.0 -> «6».
	return str(roundi(x)) if is_equal_approx(x, roundf(x)) else ("%.1f" % x).replace(".", ",")


static func ficha(n_estaciones: int, tipo: String, costo_musd: float, anios: float, banos: int, prop_id := "") -> Array[String]:
	## Las líneas de la ficha final; `tipo` como «Metro subterráneo» o «Metro en viaducto». `anios`: lo que la obra tardó de verdad
	## en la partida (sus días, con retrasos), no el plazo del Comité. Si la obra sigue fuera del mapa, una línea más lo dice.
	var res: Array[String] = ["%s · %d estaciones" % [tipo, n_estaciones],
		"US$ %s millones · %s años de obra" % [miles(roundi(costo_musd)), decimal(anios)], BANOS[clampi(banos, 0, BANOS.size() - 1)]]
	if SIGUE_FUERA.has(prop_id):
		res.append(String(SIGUE_FUERA[prop_id]))
	return res


static func ruta_limpia(grafo: GrafoTrazado, ids: Array) -> Dictionary:
	## Trazado limpio para dibujar y propuesta para las variantes del Comité. El juego guarda el camino más corto por calles entre
	## cada par de estaciones; cuando una estación queda fuera del camino natural, el tramo siguiente vuelve por las mismas calles
	## (brazos de ida y vuelta). Aquí cada tramo se simplifica (se quitan los puntos a menos de ~300 m de la recta entre estaciones):
	## una estación a un lado queda como una V suave en vez de un brazo, y la línea pasa por todas en orden con curvas suaves.
	## Si dos estaciones seguidas no se conectan por el grafo (la última de la Suroriente está fuera de la red), van en recta.
	## Devuelve {puntos, sin_conexion: Array de índices de estación}.
	var tramos: Array = []
	var sin_conexion: Array = []
	for k in range(ids.size() - 1):
		var a := String(ids[k])
		var b := String(ids[k + 1])
		var camino := grafo.ruta(a, b)
		var pts: Array = []
		if camino.size() < 2:
			sin_conexion.append(k + 1)
		for i in range(camino.size() - 1):
			for e in grafo.ady[camino[i]]:
				if e["a"] == camino[i + 1]:
					pts.append_array(e["poly"] if pts.is_empty() else e["poly"].slice(1))
					break
		if grafo.pos.has(a) and grafo.pos.has(b):
			# las geometrías de algunas calles del grafo no llegan hasta el nodo (en la Suroriente quedan a más de 2 km de su última
			# estación): el tramo empieza y termina justo en las estaciones, aunque eso sume una recta
			var pa := [grafo.pos[a].x, grafo.pos[a].y]
			var pb := [grafo.pos[b].x, grafo.pos[b].y]
			if pts.is_empty() or Vector2(pts[0][0], pts[0][1]).distance_to(grafo.pos[a]) > 0.0005:
				pts.push_front(pa)
			if Vector2(pts[-1][0], pts[-1][1]).distance_to(grafo.pos[b]) > 0.0005:
				pts.append(pb)
		var t := simplificar(pts, 0.012)
		tramos.append([t[0], t[-1]] if _se_devuelve(t) else t)  # un tramo que vuelve sobre sus pasos (un lazo) va en recta
	for k in range(1, tramos.size()):  # estación a la que se entra y se sale por la misma calle (giro de más de GIRO_VUELTA): en recta
		var entra := _rumbo(tramos[k - 1], true)
		var sale := _rumbo(tramos[k], false)
		if entra != Vector2.ZERO and sale != Vector2.ZERO and entra.dot(sale) < cos(deg_to_rad(GIRO_VUELTA)):
			tramos[k - 1] = [tramos[k - 1][0], tramos[k - 1][-1]]
			tramos[k] = [tramos[k][0], tramos[k][-1]]
	var puntos: Array = []
	var fijos := {}  # las estaciones: la curva pasa justo por ellas
	for t in tramos:
		puntos.append_array(t if puntos.is_empty() else t.slice(1))
		fijos[_clave(t[-1])] = true
	return {"puntos": suavizar(puntos, 3, fijos), "sin_conexion": sin_conexion}


static func _se_devuelve(t: Array) -> bool:
	## Si el camino gira más de GIRO_VUELTA en algún punto entre sus estaciones: entra a una calle y vuelve por ella.
	for i in range(1, t.size() - 1):
		var a := Vector2(float(t[i][0]) - float(t[i - 1][0]), float(t[i][1]) - float(t[i - 1][1]))
		var b := Vector2(float(t[i + 1][0]) - float(t[i][0]), float(t[i + 1][1]) - float(t[i][1]))
		if a.length() > 0.0001 and b.length() > 0.0001 and a.normalized().dot(b.normalized()) < cos(deg_to_rad(GIRO_VUELTA)):
			return true
	return false


static func _rumbo(t: Array, al_final: bool) -> Vector2:
	## Rumbo del tramo al llegar a su estación final (o al salir de la inicial), medido sobre los últimos (primeros) ~800 m.
	if t.size() < 2:
		return Vector2.ZERO
	var orden := range(t.size() - 1, -1, -1) if al_final else range(t.size())
	var base := Vector2(float(t[orden[0]][0]), float(t[orden[0]][1]))
	var otro := base
	for i in orden:
		otro = Vector2(float(t[i][0]), float(t[i][1]))
		if otro.distance_to(base) >= LARGO_RUMBO:
			break
	var d := (base - otro) if al_final else (otro - base)
	return d.normalized() if d.length() > 0.0001 else Vector2.ZERO


static func simplificar(pts: Array, tol: float) -> Array:
	## Douglas-Peucker: quita los puntos que se apartan menos de `tol` de la recta entre sus vecinos conservados.
	if pts.size() < 3:
		return pts.duplicate()
	var a := Vector2(float(pts[0][0]), float(pts[0][1]))
	var b := Vector2(float(pts[-1][0]), float(pts[-1][1]))
	var peor := 0
	var dmax := -1.0
	for i in range(1, pts.size() - 1):
		var p := Vector2(float(pts[i][0]), float(pts[i][1]))
		var d := Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p)
		if d > dmax:
			dmax = d
			peor = i
	if dmax <= tol:
		return [pts[0], pts[-1]]
	var izq := simplificar(pts.slice(0, peor + 1), tol)
	var der := simplificar(pts.slice(peor), tol)
	return izq.slice(0, izq.size() - 1) + der


static func suavizar(puntos: Array, vueltas: int, fijos: Dictionary = {}) -> Array:
	## Esquinas redondeadas (Chaikin): cada vuelta corta las esquinas a un cuarto. Los extremos y los puntos `fijos` (por clave) se
	## conservan, para que la línea siga pasando por sus estaciones.
	var p := puntos.duplicate()
	for _v in range(vueltas):
		if p.size() < 3:
			return p
		var q: Array = [p[0]]
		for i in range(p.size() - 1):
			var a := Vector2(float(p[i][0]), float(p[i][1]))
			var b := Vector2(float(p[i + 1][0]), float(p[i + 1][1]))
			if a.distance_to(b) < 0.00001:
				continue
			var c := a.lerp(b, 0.25)
			var d := a.lerp(b, 0.75)
			q.append([c.x, c.y])
			q.append([d.x, d.y])
			if i + 1 < p.size() - 1 and fijos.has(_clave(p[i + 1])):
				q.append(p[i + 1])
		q.append(p[-1])
		p = q
	return p
