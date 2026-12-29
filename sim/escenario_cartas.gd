class_name EscenarioCartas
extends RefCounted
## Mazo de un escenario (§FD, motor de épocas: «Mazo por época», docs/EPOCAS.md y docs/ESCENARIOS.md). Campos opcionales de la raíz, uno
## solo (nunca los dos):
## - `quitar_cartas`: lista de ids de cartas del juego (data/cartas.json, cartas_reales.json y cartas_curadas.json) que no entran en la
##   partida.
## - `conservar_cartas`: lista blanca, los ids de las únicas cartas del juego que entran. Las épocas antiguas dejan pocas cartas: la lista
##   de las que quedan es mucho más corta que la de las que se quitan (Prieto 1831: 2.013 quitadas, 24 que quedan), y así el escenario, el
##   guardado y la instantánea pesan menos. Una carta que el juego sume después no entra en un escenario con lista blanca.
## Las épocas quitan así las cartas que nombran cosas posteriores al inicio del gobierno (tools/epocas_cartas.json, copiada en
## indice.json › escenario.cartas; Epoca.cartas_fuera) y escriben la más corta de las dos listas (`lista_corta`); un escenario de la
## comunidad también puede usar cualquiera de las dos.
## Se aplica en Escenario.aplicar sobre una COPIA de la lista de cartas (las cartas son las mismas, de solo lectura; el catálogo y los
## índices compartidos de Datos no cambian) con sus propios índices (IndicesCartas, que comparten las fichas compiladas de los de Datos),
## armados una vez por lista y reutilizados mientras sea la misma (las reproducciones de un guardado). El campo viaja en partido.escenario
## del guardado: si la clasificación o data/epocas cambian, la partida se reproduce igual.
## Piso del mazo (para que la partida nunca se atasque): la mano pide `mano.tamano` cartas. Las que siempre pueden circular son las de uso
## libre (no únicas: sin ley, obra, propuesta del Comité ni proyecto real, como FichasCartas) y sin condición de evento, caja o meta, de
## las categorías que habilita cualquier gabinete (`gabinete.categorias_siempre`, con sus alias), que no sean de gasto (sin caja, el robo
## salta las que cuestan al menos `mano.sin_caja.costo_minimo` de fiscal: MotorMazo._omitir_caja) y, en la oposición, las de «oposicion»
## que circulan el año 1 (la oposición no mira los años: contar solo esas es lo prudente). Lo que quede debe tener al menos `mano.tamano`
## de esas cartas en cada año del mandato (por su ventana de años) y en la oposición: si no, el escenario no es válido (seguridad: no
## depende de reglas.json). `reservar` devuelve una lista que cumple el piso dejando de quitar las cartas más antiguas («desde» menor) que
## hagan falta; es lo que usa Epoca.a_escenario.
## Rendimiento: lo que el piso lee de cada carta (sus pozos) se calcula una vez por lista de cartas y por las secciones de leyes que lo
## deciden (`_tabla_de`), y la revisión de una lista ya revisada se reutiliza (`_memo`): Partida.crear revisa el escenario y
## Escenario.aplicar lo vuelve a revisar (la seguridad no se salta: misma respuesta, sin recalcular).

const CAMPO := "quitar_cartas"
const CONSERVAR := "conservar_cartas"
const OPOSICION := "oposicion"  # la categoría que circula en la oposición (MotorGabinete.disponible)
const RARAS := ["evento", "fiscal_min", "meta"]  # condiciones de disponibilidad que pueden no cumplirse nunca
static var _cache: Array = []  # [cartas de los datos, campo, ids de la lista, lista resultante, sus índices]: la última lista armada
static var _tabla: Array = []  # [cartas de los datos, cuántas, clave de las leyes, ids del juego, pozos de las cartas del piso]
static var _memo: Array = []  # [tabla, campo, ids de la lista, errores]: la última lista revisada


static func campo(e: Dictionary) -> String:
	## Campo del mazo que trae el escenario: CONSERVAR, CAMPO o "" (ninguno; con los dos, CAMPO: errores lo rechaza).
	return CAMPO if e.has(CAMPO) else (CONSERVAR if e.has(CONSERVAR) else "")


static func hay(e: Dictionary) -> bool:
	## true si el escenario cambia el mazo: quita cartas, trae una lista blanca (aunque traiga todas) o trae cartas propias.
	return (e.get(CAMPO) is Array and not (e[CAMPO] as Array).is_empty()) or e.get(CONSERVAR) is Array or EscenarioCartasPropias.hay(e)


static func forma_valida(e: Dictionary) -> bool:
	## Tipo de los campos y que no vengan los dos (la usa Escenario.forma_valida, que no tiene los catálogos).
	return (not e.has(CAMPO) or e[CAMPO] is Array) and (not e.has(CONSERVAR) or e[CONSERVAR] is Array) and not (e.has(CAMPO) and e.has(CONSERVAR))


static func errores(e: Dictionary, datos: Dictionary, out: Array[String], extra: Array = []) -> void:
	## Errores del mazo (seguridad, sin reglas.json): un solo campo, lista de ids de cartas del juego, sin repetir, a lo más tantos como
	## cartas tiene el juego, y que deje el piso del mazo (ver la cabecera). Cada mensaje va escrito entero (plantillas de
	## game/componentes/errores_escenario.gd, que tests/test_escenario_pulido.gd busca en el código). `extra`: los pozos de las cartas
	## propias del escenario (EscenarioCartasPropias.pozos, que llama a esta función), que también cuentan para el piso.
	var cp := campo(e)
	if cp == "":
		return
	if e.has(CAMPO) and e.has(CONSERVAR):
		out.append("«quitar_cartas» y «conservar_cartas» no pueden ir juntos: usa uno solo.")
		return
	var qc := cp == CAMPO
	var q: Variant = e[cp]
	if not (q is Array):
		if qc:
			out.append("«quitar_cartas» debe ser una lista de ids de cartas del juego.")
		else:
			out.append("«conservar_cartas» debe ser una lista de ids de cartas del juego.")
		return
	var t := _tabla_de(datos)
	if _memo.size() == 5 and is_same(_memo[0], t) and _memo[1] == cp and (is_same(_memo[2], q) or _memo[2] == q) and _memo[3] == extra:
		out.append_array(_memo[4])
		return
	var errs: Array[String] = []
	var n := int(t[1])
	var del_juego: Dictionary = t[3]
	var vistos := {}
	if (q as Array).size() > n:
		if qc:
			errs.append("«quitar_cartas» trae %d cartas y el juego tiene %d." % [(q as Array).size(), n])
		else:
			errs.append("«conservar_cartas» trae %d cartas y el juego tiene %d." % [(q as Array).size(), n])
	else:
		for x in q:
			if not (x is String) or not del_juego.has(x) or vistos.has(x):
				if qc:
					errs.append("No se puede quitar la carta «%s»: no es una carta del juego o está repetida." % str(x))
				else:
					errs.append("No se puede conservar la carta «%s»: no es una carta del juego o está repetida." % str(x))
				break  # una basta: la lista puede ser larga
			vistos[x] = true
	if errs.is_empty():
		for f in _faltan(datos, vistos, not qc, extra):
			var anio := int(f[0])
			if anio > 0 and qc:
				errs.append("«quitar_cartas» deja %d cartas siempre disponibles para el año %d del mandato y la mano necesita %d." % [int(f[1]), anio, int(f[2])])
			elif anio > 0:
				errs.append("«conservar_cartas» deja %d cartas siempre disponibles para el año %d del mandato y la mano necesita %d." % [int(f[1]), anio, int(f[2])])
			elif qc:
				errs.append("«quitar_cartas» deja %d cartas para la oposición y la mano necesita %d." % [int(f[1]), int(f[2])])
			else:
				errs.append("«conservar_cartas» deja %d cartas para la oposición y la mano necesita %d." % [int(f[1]), int(f[2])])
	_memo = [t, cp, (q as Array).duplicate(), extra.duplicate(true), errs]
	out.append_array(errs)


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


static func _gasto(c: Dictionary, leyes: Dictionary) -> bool:
	## ¿Carta que el robo puede saltar sin caja? = «es gasto» de MotorMazo._omitir_caja: su costo fiscal no es menor que
	## `mano.sin_caja.costo_minimo` (sin esa sección no se salta ninguna).
	var sc: Variant = (leyes["mano"] as Dictionary).get("sin_caja")
	return sc is Dictionary and not (sc as Dictionary).is_empty() and not (MotorLegal.costo_fiscal(c["efectos"]) < float(sc["costo_minimo"]))


static func _en_anio(d: Dictionary, a: int) -> bool:
	return (d.get("anio_desde") == null or a >= int(d["anio_desde"])) and (d.get("anio_hasta") == null or a <= int(d["anio_hasta"]))


static func _pozos(c: Dictionary, leyes: Dictionary) -> Array:
	## Pozos del piso a los que suma la carta: los años del mandato (1..N) en que circula con cualquier gabinete sin ser de gasto, o 0 si
	## es de la oposición y circula el año 1.
	var out: Array = []
	if not libre(c):
		return out
	var cat := String(c.get("categoria", ""))
	var d: Dictionary = c["disponibilidad"] if c.get("disponibilidad") is Dictionary else {}
	var gab: Dictionary = leyes["gabinete"]
	var primero := 1  # año 1 del mandato (los años de disponibilidad son años del mandato, de 1 a anios_mandato)
	if cat == OPOSICION:
		return [0] if _en_anio(d, primero) else out
	if not (gab["categorias_siempre"] as Array).has(String((gab["categorias_alias"] as Dictionary).get(cat, cat))) or _gasto(c, leyes):
		return out
	for a in range(primero, int(gab["anios_mandato"]) + 1):
		if _en_anio(d, a):
			out.append(a)
	return out


static func _tabla_de(datos: Dictionary) -> Array:
	## Ids del juego y pozos de las cartas que suman al piso, calculados una vez por lista de cartas (misma lista y mismo tamaño) y por los
	## valores de leyes que los deciden (la clave de texto se arma en cada llamada: una prueba que cambie las leyes en su lugar no lee una
	## tabla vieja).
	var cartas: Array = datos.get("cartas", [])
	var leyes: Dictionary = datos["leyes"]
	var gab: Dictionary = leyes["gabinete"]
	var mano: Dictionary = leyes["mano"]
	var clave := str([mano["tamano"], gab["anios_mandato"], gab["categorias_siempre"], gab["categorias_alias"], mano.get("sin_caja")])
	if _tabla.size() == 5 and is_same(_tabla[0], cartas) and int(_tabla[1]) == cartas.size() and String(_tabla[2]) == clave:
		return _tabla
	var ids := {}
	var piso: Array = []
	for c in cartas:
		var id := String(c["id"])
		ids[id] = true
		var p := _pozos(c, leyes)
		if not p.is_empty():
			piso.append([id, p])
	_tabla = [cartas, cartas.size(), clave, ids, piso]
	return _tabla


static func _faltan(datos: Dictionary, marcadas: Dictionary, conservar: bool, extra: Array = []) -> Array:
	## Pozos bajo el piso: quedan las cartas marcadas (`conservar`) o las no marcadas, más las propias del escenario (`extra`: sus pozos).
	## [[año (0 = oposición), cartas que quedan, mínimo]].
	var leyes: Dictionary = datos["leyes"]
	var minimo := int(leyes["mano"]["tamano"])
	var cuenta := {}
	for par in _tabla_de(datos)[4]:
		if marcadas.has(par[0]) == conservar:
			for p in par[1]:
				cuenta[p] = int(cuenta.get(p, 0)) + 1
	for ps in extra:
		for p in ps:
			cuenta[p] = int(cuenta.get(p, 0)) + 1
	var out: Array = []
	var orden: Array = range(1, int(leyes["gabinete"]["anios_mandato"]) + 1)
	orden.append(0)
	for p in orden:
		if int(cuenta.get(p, 0)) < minimo:
			out.append([p, int(cuenta.get(p, 0)), minimo])
	return out


static func faltan(datos: Dictionary, quitar: Array, extra: Array = []) -> Array:
	## Pozos bajo el piso tras quitar `quitar`: [[año (0 = oposición), cartas que quedan, mínimo]], en orden (años y luego la oposición).
	## `extra`: los pozos de las cartas propias del escenario (EscenarioCartasPropias.pozos), que también llenan la mano.
	var fuera := {}
	for x in quitar:
		fuera[str(x)] = true
	return _faltan(datos, fuera, false, extra)


static func quitadas(datos: Dictionary, e: Dictionary) -> Array:
	## Ids de las cartas del juego que el escenario deja fuera (con cualquiera de los dos campos), en el orden del catálogo.
	var cp := campo(e)
	var marcadas := {}
	for x in (e.get(cp, []) if cp != "" else []):
		marcadas[str(x)] = true
	var out: Array = []
	for c in datos.get("cartas", []):
		if cp != "" and marcadas.has(String(c["id"])) != (cp == CONSERVAR):
			out.append(String(c["id"]))
	return out


static func lista_corta(datos: Dictionary, quitar: Array) -> Array:
	## [campo, lista] más corta para quitar `quitar` (ids del juego, sin repetir): [CAMPO, quitar] o [CONSERVAR, las demás en el orden del
	## catálogo] si son menos (a igual largo, CAMPO). Lo usa Epoca.a_escenario.
	var fuera := {}
	for x in quitar:
		fuera[str(x)] = true
	var quedan: Array = []
	for c in datos.get("cartas", []):
		if not fuera.has(String(c["id"])):
			quedan.append(String(c["id"]))
	return [CONSERVAR, quedan] if quedan.size() < quitar.size() else [CAMPO, quitar]


static func reservar(datos: Dictionary, quitar: Array, desde: Dictionary, extra: Array = [], fijas: Dictionary = {}) -> Array:
	## `quitar` sin las cartas que hacen falta para el piso: para el primer pozo corto, las cartas quitadas de ese pozo de «desde» menor (las
	## más cercanas a la época; empates por orden del catálogo) hasta llegar al mínimo, y otra vez con el pozo siguiente que siga corto (una
	## carta que vuelve suma en todos sus pozos). Un pozo que no se puede llenar (el juego no tiene cartas suficientes) se salta y se sigue
	## con los demás; queda como quede (Escenario.errores lo dirá). Conserva el orden de `quitar`. Determinista. `extra`: pozos de las
	## cartas propias del escenario (ronda 2): cuentan antes de devolver cartas del juego, así una época con cartas propias suficientes no
	## recibe cartas de otra época (la Colonia recibía diez de 1818-1833). `fijas`: ids que no vuelven nunca (las cartas que suponen un
	## Congreso en un gobierno sin Congreso).
	var leyes: Dictionary = datos["leyes"]
	var actual: Array = quitar
	var imposibles := {}
	for _v in range(2 * (int(leyes["gabinete"]["anios_mandato"]) + 1)):  # cada vuelta llena un pozo o lo da por imposible
		var f: Array = []
		for x in faltan(datos, actual, extra):
			if not imposibles.has(x[0]):
				f = x
				break
		if f.is_empty():
			break
		var fuera := {}
		for x in actual:
			fuera[str(x)] = true
		var cand: Array = []
		var i := 0
		for c in datos.get("cartas", []):
			var id := String(c["id"])
			if fuera.has(id) and not fijas.has(id) and _pozos(c, leyes).has(f[0]):
				cand.append([int(desde.get(id, 0)), i, id])
			i += 1
		cand.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]) or (int(a[0]) == int(b[0]) and int(a[1]) < int(b[1])))
		var vuelven := {}
		for k in range(mini(int(f[2]) - int(f[1]), cand.size())):
			vuelven[cand[k][2]] = true
		if vuelven.is_empty():
			imposibles[f[0]] = true
			continue
		var sigue: Array = []
		for x in actual:
			if not vuelven.has(str(x)):
				sigue.append(x)
		actual = sigue
	return actual


static func temas(datos: Dictionary, e: Dictionary) -> Dictionary:
	## Temas (categorías) de las cartas que pueden circular en el gobierno con el escenario `e`: las del juego que deja su mazo y las
	## propias, sin las de la oposición. Es lo que un partido puede pedir como «cartas de» (Escenario._poner). Supone la forma ya revisada.
	var cp := campo(e)
	var marcadas := {}
	for x in (e[cp] if cp != "" and e[cp] is Array else []):
		marcadas[str(x)] = true  # str: _catalogo también corre con la forma sin revisar (quitar_cartas con null o números)
	var conservar := cp == CONSERVAR
	var out := {}
	for c in datos.get("cartas", []):
		if marcadas.has(String(c["id"])) == conservar:
			out[String(c["categoria"])] = true
	for c in e.get(EscenarioCartasPropias.CAMPO, []):  # sin normalizar: _catalogo también corre antes de revisar las cartas propias
		if c is Dictionary:
			out[str(c.get("categoria", ""))] = true
	out.erase(OPOSICION)
	return out


static func armar(datos: Dictionary, e: Dictionary) -> Array:
	## [cartas, índices] de la partida con el escenario (supone el escenario ya validado): copia de la lista sin las quitadas (o solo con
	## las conservadas), en el orden del catálogo, con las cartas propias del escenario al final (EscenarioCartasPropias), y sus índices, que comparten las fichas compiladas de los índices de `datos` (una ficha
	## vale para el mismo diccionario de carta: FichasCartas). Se reutiliza si la lista de datos, el campo y los ids son los de la última vez.
	var base: Array = datos.get("cartas", [])
	var cp := campo(e)
	var q: Array = e[cp] if cp != "" else []
	var propias := EscenarioCartasPropias.cartas(e)  # cartas propias del escenario (`cartas`), al final y en su orden
	if not _cache.is_empty() and is_same(_cache[0], base) and _cache[1] == cp and (is_same(_cache[2], q) or _cache[2] == q) and is_same(_cache[5], propias):
		return [_cache[3], _cache[4]]
	var marcadas := {}
	for x in q:
		marcadas[String(x)] = true
	var conservar := cp == CONSERVAR
	var lista: Array = []
	for c in base:
		if marcadas.has(String(c["id"])) == conservar:
			lista.append(c)
	lista.append_array(propias)
	var ix := IndicesCartas.construir(lista)
	if datos.get("indices_cartas") is IndicesCartas:
		ix.fichas = (datos["indices_cartas"] as IndicesCartas).fichas
	_cache = [base, cp, q.duplicate(), lista, ix, propias]
	return [lista, ix]
