class_name EstacionesIdentidad
extends RefCounted
## Estaciones con identidad (dueño, 26-dic-2026: «Prepara las cinco», idea 2; docs/DECISIONES.md «Estaciones con identidad»). En cada
## estación de tus líneas eliges un mural, un comercio y cómo se entra. Se paga al elegirlo; la región lo celebra el día que esa estación
## abre y después atrae viajes o deja algo de caja (lo suma RedMetro). Ponerlo cuando ya funciona cuesta más y se nota menos.
##
## Para dibujarlas (la inauguración, las fichas): de_estacion(línea, índice) y de_linea(línea) dicen nombre, mural, comercio, acceso y la marca
## que dejó un imprevisto de la obra. Datos: data/estaciones_identidad.json (leyes › estaciones_identidad). Decisiones: entradas «ext» (módulo
## «estaciones»; a: «P1:2» una estación o «P1» todas las que no lo tienen; b: «m:barrio»). Sin azar. Estado: estado.extra["estaciones"] =
## {id de línea: {e: {índice: {m, c, a}}, ab: cuántas estaciones ya abrieron, g: {«índice:parte»: lo más que ya se celebró ahí, si se cambió}}}.

const MODULO := "estaciones"
const _NADA := {}
const _SIN := []

var _ref: WeakRef


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func cfg() -> Dictionary:
	## data/estaciones_identidad.json, dentro de leyes ({} si no existe: el módulo queda apagado).
	return (_ref.get_ref() as MotorTurno).catalogo_leyes.get("estaciones_identidad", _NADA)


func estado() -> Dictionary:
	## Estado del módulo (solo lectura; {} si todavía no hay).
	return (_ref.get_ref() as MotorTurno).estado.extra.get(MODULO, _NADA)


func _linea(id: String) -> Dictionary:
	for ln in (_ref.get_ref() as MotorTurno).estado.lineas_jugador:
		if String(ln["id"]) == id:
			return ln
	return _NADA


func elegido(lin: String, i: int) -> Dictionary:
	## Lo elegido para esa estación: {m: id del mural, c: id del comercio, a: id del acceso}; sin la clave, lo de siempre.
	return estado().get(lin, _NADA).get("e", _NADA).get(str(i), _NADA)


func de_estacion(lin: String, i: int) -> Dictionary:
	## Todo lo que se ve en esa estación: {i, nombre, abierta, mural, comercio, acceso (ids; "" si no tiene), marca: id del imprevisto que dejó
	## algo en ella o "", marca_texto (sin traducir)}. {} si no existe.
	var _m: MotorTurno = _ref.get_ref()
	var ln := _linea(lin)
	if ln.is_empty() or not indices(lin).has(i):
		return {}
	var x := elegido(lin, i)
	var res := {"i": i, "nombre": ImprevistosObra.nombre_estacion(ln, i), "abierta": abierta(lin, i),
			"mural": String(x.get("m", "")), "comercio": String(x.get("c", "")), "acceso": String(x.get("a", "")), "marca": "", "marca_texto": ""}
	for q in _m.mod.imprevistos.de_linea(lin)["marcas"]:
		if int(q["est"]) == i:
			res["marca"] = String(q["id"])
			res["marca_texto"] = String(q["texto"])
	return res


func de_linea(lin: String) -> Array[Dictionary]:
	## de_estacion() de cada estación de la línea, en orden.
	var res: Array[Dictionary] = []
	for i in indices(lin):
		res.append(de_estacion(lin, i))
	return res


func indices(lin: String) -> Array[int]:
	## Números de sus estaciones, de una punta a la otra, con las de una ampliación en obras: siguen después de la última o, si crece por el
	## inicio, van en negativo (como en ImprevistosObra.nombre_estacion).
	var ln := _linea(lin)
	var n := (ln.get("estaciones", _SIN) as Array).size()
	var res: Array[int] = []
	res.assign(range(n))
	for am in ln.get("ampliaciones", _SIN):
		var k := (am["estaciones"] as Array).size()
		res.assign(range(-k, n) if String(am["desde"]) == "ini" else range(n + k))
	return res


func abierta(lin: String, i: int) -> bool:
	## ¿Ya funciona esa estación?
	return i >= 0 and _abiertas(lin) > i


func _abiertas(lin: String) -> int:
	var mt := (_ref.get_ref() as MotorTurno).mod.metro
	return mt.estaciones_abiertas(lin) if mt.funciona(lin) else 0


func opcion(parte: String, id: String) -> Dictionary:
	## La ficha de esa opción (mural «barrio», comercio «cafe»…); {} si no existe.
	return cfg().get("partes", _NADA).get(parte, _NADA).get("opciones", _NADA).get(id, _NADA)


# ---------------------------------------------------------------- lo que aporta
func _suma(lin: String, clave: String, desde: int, hasta: int) -> float:
	## Suma de `clave` en las estaciones de `desde` a `hasta` (sin incluir).
	var t := 0.0
	var e: Dictionary = estado().get(lin, _NADA).get("e", _NADA)
	for i in range(desde, hasta):
		var x: Dictionary = e.get(str(i), _NADA)
		for parte in x:
			t += float(opcion(String(parte), String(x[parte])).get(clave, 0.0))
	return t


func aporta(lin: String) -> Dictionary:
	## Lo que suman las estaciones abiertas a la semana de esa línea: {atrae: parte de viajes de más, ingreso, ap}. Lo lee RedMetro.
	if not estado().has(lin):
		return _NADA
	var n := _abiertas(lin)
	if n <= 0:
		return _NADA
	return {"atrae": _suma(lin, "atrae", 0, n) / float(n), "ingreso": _suma(lin, "ingreso", 0, n) / float(n), "ap": _suma(lin, "ap_semana", 0, n) / float(n)}


# ---------------------------------------------------------------- semana
static func correr(e: EstadoSimulacion, lin: String, suma: int) -> void:
	## Se agregaron `suma` estaciones antes de la primera: lo elegido en cada una sigue en la suya.
	var s: Dictionary = e.extra.get(MODULO, _NADA).get(lin, _NADA)
	if s.is_empty():
		return
	for i in s["e"]:  # las que se prepararon durante la obra se celebran al abrir
		if int(i) < 0:
			s["nuevas"] = suma
	for k in ["e", "g"]:
		var nuevo := {}
		for i in s.get(k, _NADA):
			var partes := String(i).split(":")
			partes[0] = str(int(partes[0]) + suma)
			nuevo[":".join(partes)] = s[k][i]
		if s.has(k):
			s[k] = nuevo
	s["ab"] = int(s["ab"]) + suma


func amanecer() -> void:
	## Cada semana de gobierno: la región celebra las estaciones con identidad que acaban de abrir.
	var _m: MotorTurno = _ref.get_ref()
	if not _m.estado.extra.has(MODULO):
		return
	var todo: Dictionary = _m.estado.extra[MODULO]
	for lin in todo:
		var s: Dictionary = todo[lin]
		var n := _abiertas(String(lin))
		if s.has("nuevas"):
			var hasta := int(s["nuevas"])
			s.erase("nuevas")
			_celebrar(_m, String(lin), _suma(String(lin), "ap", 0, hasta) / float(n))
		if n <= int(s["ab"]):
			continue
		var ap := _suma(String(lin), "ap", int(s["ab"]), n) / float(maxi(1, (_linea(String(lin))["estaciones"] as Array).size()))
		s["ab"] = n
		_celebrar(_m, String(lin), ap)


func _celebrar(_m: MotorTurno, lin: String, ap: float) -> void:
	if ap <= 0.0:
		return
	_m.fx.causa_en_curso = String(cfg()["reglas"]["texto_motivo"])
	_m.fx.aplicar_efecto({"ind": "aprobacion", "delta": ap}, 1.0, ImprevistosObra.region_barrio(_m, String(_linea(lin)["prop"])))
	_m.fx.causa_en_curso = ""


# ---------------------------------------------------------------- decisión
func al_anio(lin: String, parte: String, id: String) -> Dictionary:
	## Lo que deja esa opción en un año si toda la línea la tiene y ya funciona completa: {caja, ap: aprobación en la región, sin rendimiento}.
	var mt := (_ref.get_ref() as MotorTurno).mod.metro
	var op := opcion(parte, id)
	var k := mt.tamano(lin) * float(mt.cfg()["reglas"]["semanas_anio"])
	return {"caja": float(op.get("ingreso", 0.0)) * k, "ap": float(op.get("ap_semana", 0.0)) * k * (_ref.get_ref() as MotorTurno).fx.rendimiento()}


func pierde_al_anio(lin: String, i: int, parte: String, id: String) -> Dictionary:
	## Lo que deja de ganar la línea en un año, ya completa, si en esa estación cambias lo que hay por `id`: {caja, ap, atrae: parte de los viajes} (0 si no se pierde).
	var hoy := String(elegido(lin, i).get(parte, ""))
	var n := float((_linea(lin).get("estaciones", []) as Array).size())
	if hoy == "" or n <= 0.0:
		return {"caja": 0.0, "ap": 0.0, "atrae": 0.0}
	var a := al_anio(lin, parte, hoy)
	var b := al_anio(lin, parte, id)
	return {"caja": maxf(0.0, float(a["caja"]) - float(b["caja"])) / n, "ap": maxf(0.0, float(a["ap"]) - float(b["ap"])) / n,
		"atrae": maxf(0.0, float(opcion(parte, hoy).get("atrae", 0.0)) - float(opcion(parte, id).get("atrae", 0.0))) / n}


func faltan(lin: String, parte: String) -> Array[int]:
	## Estaciones de esa línea que todavía no tienen esa parte.
	var res: Array[int] = []
	for i in indices(lin):
		if not elegido(lin, i).has(parte):
			res.append(i)
	return res


func _celebrado(lin: String, i: int, parte: String) -> float:
	## Aprobación que esa parte de la estación ya dio (o dará al abrir): cambiarla por otra solo celebra lo que la supere.
	var ya := float(opcion(parte, String(elegido(lin, i).get(parte, ""))).get("ap", 0.0))
	return maxf(ya, float(estado().get(lin, _NADA).get("g", _NADA).get("%d:%s" % [i, parte], 0.0)))


func prever(donde: String, que: String) -> Dictionary:
	## Lo que pasa si pones `que` («m:barrio») en `donde` («P1:2», o «P1»: todas las que no tienen esa parte): {puede, razon, caja (negativo),
	## ap: aprobación en la región del barrio (al abrir o ahora si ya funciona), ahora: la parte de ap que llega hoy, pierde: lo que ya no se celebrará al abrir
	## porque lo nuevo gusta menos, estaciones: [índices], abiertas: cuántas de ellas ya funcionan}.
	var _m: MotorTurno = _ref.get_ref()
	var p := donde.split(":")
	var q := que.split(":")
	var op := opcion(q[0], q[1]) if q.size() == 2 else {}
	var ln := _linea(p[0])
	var res := {"puede": false, "razon": "opcion_invalida", "caja": 0.0, "ap": 0.0, "ahora": 0.0, "pierde": 0.0, "estaciones": [], "abiertas": 0}
	if op.is_empty() or ln.is_empty() or _m.estado.etapa != "gobierno" or not bool(cfg()["reglas"]["activo"]):
		return res
	var todas := indices(p[0])
	if p.size() > 1 and (p.size() > 2 or p[1].length() > 3 or str(p[1].to_int()) != p[1] or not todas.has(int(p[1])) or String(elegido(p[0], int(p[1])).get(q[0], "")) == q[1]):
		return res
	var cuales: Array[int] = faltan(p[0], q[0]) if p.size() == 1 else ([int(p[1])] as Array[int])
	var abiertas := _abiertas(p[0])
	var tarde: Dictionary = cfg()["reglas"]["ya_abierta"]
	for i in cuales:
		var ya := i >= 0 and i < abiertas
		var n := (ln["estaciones"] as Array).size() if ya else todas.size()  # entre cuántas se reparte el día que se celebra
		res["abiertas"] += 1 if ya else 0
		res["caja"] += float(op["caja"]) * (float(tarde["caja"]) if ya else 1.0)
		if not ya:
			res["pierde"] += maxf(0.0, _celebrado(p[0], i, q[0]) - float(op["ap"])) / float(n) * _m.fx.rendimiento()
		var suma := maxf(0.0, float(op["ap"]) - _celebrado(p[0], i, q[0])) / float(n) * (float(tarde["ap"]) if ya else 1.0) * _m.fx.rendimiento()
		res["ap"] += suma
		res["ahora"] += suma if ya else 0.0
	res["estaciones"] = cuales
	if cuales.is_empty():
		return res
	var caja := _m.legal.presupuesto([{"ind": "fiscal", "delta": res["caja"]}], _m.estado)
	res["puede"] = caja.is_empty()
	res["razon"] = "" if caja.is_empty() else String(caja["razon"])
	return res


func decidir(donde: String, que: String) -> Dictionary:
	## Pone esa parte en la estación (o en todas las que no la tienen): {ok, caja, ap, estaciones} o {ok: false, razon}.
	var p := prever(donde, que)
	if not bool(p["puede"]):
		return {"ok": false, "razon": p["razon"]}
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": MODULO, "accion": "poner", "a": donde, "b": que})
	_aplicar(donde, que, p)
	return {"ok": true, "caja": p["caja"], "ap": p["ap"], "estaciones": p["estaciones"]}


func reproducir(ent: Dictionary) -> void:
	## Replay de una decisión.
	var p := prever(String(ent["a"]), String(ent["b"]))
	if String(ent["accion"]) == "poner" and bool(p["puede"]):
		_aplicar(String(ent["a"]), String(ent["b"]), p)


func _aplicar(donde: String, que: String, p: Dictionary) -> void:
	var _m: MotorTurno = _ref.get_ref()
	var lin := donde.get_slice(":", 0)
	var parte := que.get_slice(":", 0)
	if not _m.estado.extra.has(MODULO):
		_m.estado.extra[MODULO] = {}
	if not (_m.estado.extra[MODULO] as Dictionary).has(lin):
		_m.estado.extra[MODULO][lin] = {"e": {}, "ab": _abiertas(lin)}
	var s: Dictionary = _m.estado.extra[MODULO][lin]
	var ahora := 0.0
	for i: int in p["estaciones"]:
		if i >= 0 and i < int(s["ab"]):  # ya funciona: se celebra ahora, y menos
			var antes := _celebrado(lin, i, parte)
			ahora += maxf(0.0, float(opcion(parte, que.get_slice(":", 1))["ap"]) - antes)
			if antes > float(opcion(parte, que.get_slice(":", 1))["ap"]):  # baja: se recuerda, para no celebrar de nuevo si vuelve
				if not s.has("g"):
					s["g"] = {}
				s["g"]["%d:%s" % [i, parte]] = antes
		if not (s["e"] as Dictionary).has(str(i)):
			s["e"][str(i)] = {}
		s["e"][str(i)][parte] = que.get_slice(":", 1)
	_m.fx.causa_en_curso = String(cfg()["reglas"]["texto_motivo"])
	_m.fx.aplicar_efecto({"ind": "fiscal", "delta": p["caja"]}, 1.0, "")
	_m.fx.causa_en_curso = ""
	_celebrar(_m, lin, ahora / float(maxi(1, (_linea(lin)["estaciones"] as Array).size())) * float(cfg()["reglas"]["ya_abierta"]["ap"]))
	_m.estado.registrar_accion("estaciones", {"lin": lin, "que": que, "n": (p["estaciones"] as Array).size()}, true)
