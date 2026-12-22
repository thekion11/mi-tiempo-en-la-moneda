class_name EscenarioCartas
extends RefCounted
## Mazo de un escenario (§FD, motor de épocas: «Mazo por época», docs/EPOCAS.md y docs/ESCENARIOS.md). Campo opcional de la raíz:
## - `quitar_cartas`: lista de ids de cartas del juego (data/cartas.json, cartas_reales.json y cartas_curadas.json) que no entran en la
##   partida. Las épocas quitan así las cartas que nombran cosas posteriores al inicio del gobierno (tools/epocas_cartas.json, copiada en
##   indice.json › escenario.cartas; Epoca.cartas_fuera); un escenario de la comunidad también puede usarlo.
## Se aplica en Escenario.aplicar sobre una COPIA de la lista de cartas (las cartas son las mismas, de solo lectura; el catálogo y los
## índices compartidos de Datos no cambian) con sus propios índices (IndicesCartas), armados una vez por lista y reutilizados mientras
## sea la misma (las reproducciones de un guardado). El campo viaja en partido.escenario del guardado: si la clasificación o
## data/epocas cambian, la partida se reproduce igual.
## Piso del mazo (para que la partida nunca se atasque): la mano pide `mano.tamano` cartas. Las que siempre pueden circular son las de uso
## libre (no únicas: sin ley, obra, propuesta del Comité ni proyecto real, como FichasCartas) y sin condición de evento, caja o meta, de
## las categorías que habilita cualquier gabinete (`gabinete.categorias_siempre`, con sus alias) y, en la oposición, las de «oposicion».
## Lo que quede tras `quitar_cartas` debe tener al menos `mano.tamano` de esas cartas en cada año del mandato (por su ventana de años) y
## en la oposición: si no, el escenario no es válido (seguridad: no depende de reglas.json). `reservar` devuelve una lista que cumple el
## piso dejando de quitar las cartas más antiguas («desde» menor) que hagan falta; es lo que usa Epoca.a_escenario.

const CAMPO := "quitar_cartas"
const OPOSICION := "oposicion"  # la categoría que circula en la oposición (MotorGabinete.disponible)
const RARAS := ["evento", "fiscal_min", "meta"]  # condiciones de disponibilidad que pueden no cumplirse nunca

static var _cache: Array = []  # [cartas de los datos, ids quitados, lista resultante, sus índices]: la última lista armada


static func hay(e: Dictionary) -> bool:
	## true si el escenario quita cartas.
	return e.get(CAMPO) is Array and not (e[CAMPO] as Array).is_empty()


static func forma_valida(e: Dictionary) -> bool:
	## Tipo del campo (la usa Escenario.forma_valida, que no tiene los catálogos).
	return not e.has(CAMPO) or e[CAMPO] is Array


static func errores(e: Dictionary, datos: Dictionary, out: Array[String]) -> void:
	## Errores de `quitar_cartas` (seguridad, sin reglas.json): lista de ids de cartas del juego, sin repetir, a lo más tantos como cartas
	## tiene el juego, y que deje el piso del mazo (ver la cabecera).
	if not e.has(CAMPO):
		return
	var q: Variant = e[CAMPO]
	if not (q is Array):
		out.append("«quitar_cartas» debe ser una lista de ids de cartas del juego.")
		return
	var cartas: Array = datos.get("cartas", [])
	if (q as Array).size() > cartas.size():
		out.append("«quitar_cartas» trae %d cartas y el juego tiene %d." % [(q as Array).size(), cartas.size()])
		return
	var del_juego := {}
	for c in cartas:
		del_juego[String(c["id"])] = true
	var vistos := {}
	for x in q:
		if not (x is String) or not del_juego.has(String(x)) or vistos.has(String(x)):
			out.append("No se puede quitar la carta «%s»: no es una carta del juego o está repetida." % str(x))
			return  # una basta: la lista puede ser larga
		vistos[String(x)] = true
	for f in faltan(datos, q):
		if int(f[0]) > 0:
			out.append("«quitar_cartas» deja %d cartas siempre disponibles para el año %d del mandato y la mano necesita %d." % [int(f[1]), int(f[0]), int(f[2])])
		else:
			out.append("«quitar_cartas» deja %d cartas para la oposición y la mano necesita %d." % [int(f[1]), int(f[2])])


static func libre(c: Dictionary) -> bool:
	## ¿Carta de uso libre que siempre puede volver a la mano? No única (= FichasCartas: sin «unica», ley, obra, propuesta del Comité ni
	## tipo real) y sin condiciones de evento, caja o meta.
	var ley: Variant = (c.get("requisitos", {}) as Dictionary).get("ley")
	if bool(c.get("unica", false)) or ley != null or c.has("obra") or c.get("abre_propuesta_comite") != null or IndicesCartas.tipo_real(c):
		return false
	var d: Variant = c.get("disponibilidad")
	if d is Dictionary:
		for k in RARAS:
			if (d as Dictionary).get(k) != null:
				return false
	return true


static func _pozos(c: Dictionary, leyes: Dictionary) -> Array:
	## Pozos del piso a los que suma la carta: los años del mandato (1..N) en que circula con cualquier gabinete, o 0 si es de la oposición.
	var out: Array = []
	if not libre(c):
		return out
	var cat := String(c.get("categoria", ""))
	if cat == OPOSICION:
		return [0]
	var gab: Dictionary = leyes["gabinete"]
	if not (gab["categorias_siempre"] as Array).has(String((gab["categorias_alias"] as Dictionary).get(cat, cat))):
		return out
	var d: Dictionary = c["disponibilidad"] if c.get("disponibilidad") is Dictionary else {}
	for a in range(1, int(gab["anios_mandato"]) + 1):
		if (d.get("anio_desde") == null or a >= int(d["anio_desde"])) and (d.get("anio_hasta") == null or a <= int(d["anio_hasta"])):
			out.append(a)
	return out


static func faltan(datos: Dictionary, quitar: Array) -> Array:
	## Pozos bajo el piso tras quitar `quitar`: [[año (0 = oposición), cartas que quedan, mínimo]], en orden (años y luego la oposición).
	var leyes: Dictionary = datos["leyes"]
	var minimo := int(leyes["mano"]["tamano"])
	var fuera := {}
	for x in quitar:
		fuera[str(x)] = true
	var cuenta := {}
	for c in datos.get("cartas", []):
		if not fuera.has(String(c["id"])):
			for p in _pozos(c, leyes):
				cuenta[p] = int(cuenta.get(p, 0)) + 1
	var out: Array = []
	var orden: Array = range(1, int(leyes["gabinete"]["anios_mandato"]) + 1)
	orden.append(0)
	for p in orden:
		if int(cuenta.get(p, 0)) < minimo:
			out.append([p, int(cuenta.get(p, 0)), minimo])
	return out


static func reservar(datos: Dictionary, quitar: Array, desde: Dictionary) -> Array:
	## `quitar` sin las cartas que hacen falta para el piso: para el primer pozo corto, las cartas quitadas de ese pozo de «desde» menor (las
	## más cercanas a la época; empates por orden del catálogo) hasta llegar al mínimo, y otra vez con el pozo siguiente que siga corto (una
	## carta que vuelve suma en todos sus pozos). Conserva el orden de `quitar`. Determinista. Si el juego no tiene cartas suficientes, deja
	## el pozo como quede (Escenario.errores lo dirá).
	var leyes: Dictionary = datos["leyes"]
	var actual: Array = quitar
	for _v in range(int(leyes["gabinete"]["anios_mandato"]) + 1):  # a lo más una vuelta por pozo
		var fl := faltan(datos, actual)
		if fl.is_empty():
			break
		var f: Array = fl[0]
		var fuera := {}
		for x in actual:
			fuera[str(x)] = true
		var cand: Array = []
		var i := 0
		for c in datos.get("cartas", []):
			var id := String(c["id"])
			if fuera.has(id) and _pozos(c, leyes).has(f[0]):
				cand.append([int(desde.get(id, 0)), i, id])
			i += 1
		cand.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]) or (int(a[0]) == int(b[0]) and int(a[1]) < int(b[1])))
		var vuelven := {}
		for k in range(mini(int(f[2]) - int(f[1]), cand.size())):
			vuelven[cand[k][2]] = true
		if vuelven.is_empty():
			break
		var sigue: Array = []
		for x in actual:
			if not vuelven.has(str(x)):
				sigue.append(x)
		actual = sigue
	return actual


static func armar(datos: Dictionary, e: Dictionary) -> Array:
	## [cartas, índices] de la partida con el escenario (supone el escenario ya validado): copia de la lista sin las de `quitar_cartas`, en
	## el orden del catálogo, y sus índices. Se reutiliza si la lista de datos y los ids quitados son los mismos que la última vez.
	var base: Array = datos.get("cartas", [])
	var q: Array = e[CAMPO]
	if _cache.size() == 4 and is_same(_cache[0], base) and _cache[1] == q:
		return [_cache[2], _cache[3]]
	var fuera := {}
	for x in q:
		fuera[String(x)] = true
	var lista: Array = []
	for c in base:
		if not fuera.has(String(c["id"])):
			lista.append(c)
	var ix := IndicesCartas.construir(lista)
	_cache = [base, q.duplicate(), lista, ix]
	return [lista, ix]
