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
const COLORES_JUGADOR: Array[Color] = [Color("#D24BC9"), Color("#00D681"), Color("#1F4BFF"), Color("#B8AD14"), Color("#B8146B"), Color("#5F00CC")]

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

const BANOS := ["Baños universales en todas las estaciones", "Baños tradicionales, de mujeres y de hombres", "Baños postergados: sin baños al abrir"]


static func color_de(indice: int) -> Color:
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
	var res: Array[Vector3] = []
	for i in range(n):
		var suma := 0.0
		var signo := 0.0
		for j in range(maxi(0, i - 3), mini(n, i + 4)):
			suma += cuanto[j]
			signo += lado[j]
		var a := suma / float(mini(n, i + 4) - maxi(0, i - 3))
		res.append(normal[i] * (1.0 if signo >= 0.0 else -1.0) * a * corrimiento)
	return res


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


static func ficha(n_estaciones: int, tipo: String, costo_musd: float, plazo: float, banos: int) -> Array[String]:
	## Las tres líneas de la ficha final; `tipo` como «Metro subterráneo» o «Metro en viaducto».
	return ["%s · %d estaciones" % [tipo, n_estaciones],
		"US$ %s millones · %s años de obra" % [miles(roundi(costo_musd)), decimal(plazo)], BANOS[clampi(banos, 0, BANOS.size() - 1)]]
