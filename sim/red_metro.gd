class_name RedMetro
extends RefCounted
## Pasajeros en tus líneas (dueño, 26-dic-2026: «Prepara las cinco», idea 1; docs/DECISIONES.md «Pasajeros en tu línea»). Desde que abre
## una línea del Comité (completa o su primer tramo), cada semana se calcula UNA cifra por línea: los viajes del día, qué tan llenos van los
## vehículos en la hora punta y cuánto cuesta operarla. Sin simular personas (CLAUDE.md §2). Tú decides cada cuánto pasan, cuántos trenes
## hay y si abre de noche; eso mueve un poco la aprobación de su región y la caja. Las cifras son ilustrativas y el juego lo dice.
##
## Datos: data/red_metro.json (leyes › red_metro). Decisiones: entradas «ext» (módulo «metro»). Sin azar de m.rng: el reparto entre
## estaciones sale de la semilla. Estado: estado.extra["metro"] = {id de línea: {pob: miles de habitantes, km, ab: semana en que abrió
## (-1 en obras), p: parte abierta (0 a 1), f: vehículos, i: índice de la frecuencia, n: de noche, ped: [[semana, cantidad]], ult: semana de
## la última decisión, oc: ocupación en hora punta, v: viajes al día}}. Las líneas aprobadas antes de este módulo se rearman al cargar.

const MODULO := "metro"
const _NADA := {}
const _SIN := []

var _ref: WeakRef
var _modos := {}  # propuesta + variante, o id de la línea -> cómo funciona (se lee muchas veces por semana)


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func cfg() -> Dictionary:
	## data/red_metro.json, dentro de leyes ({} si no existe: el módulo queda apagado).
	return (_ref.get_ref() as MotorTurno).catalogo_leyes.get("red_metro", _NADA)


func modo(prop: String) -> Dictionary:
	## Cómo funciona esa propuesta (capacidad, velocidad, frecuencias); {} si no lleva pasajeros en el juego.
	return cfg().get("modos", _NADA).get(prop, _NADA)


func de_linea(id: String) -> Dictionary:
	## Lo mismo para una línea tuya: con lo que cambia la variante elegida (el «Bus rápido» del tren a Valparaíso lleva buses, no trenes) y, en
	## una trazada a mano, cuánta gente cabe en los vehículos y andenes que elegiste (DecisionesLinea › cupo).
	if not _modos.has(id):
		var ln := _linea(id)
		var mo := _con_variante(String(ln.get("prop", "")), String(estado(id).get("vr", "")))
		if ln.is_empty() or not estado(id).has("vr"):
			return mo
		if ln.get("libre", false) and not (ln.get("dec", _NADA) as Dictionary).is_empty():
			mo = mo.merged({"capacidad": float(mo["capacidad"]) * DecisionesLinea.cupo((_ref.get_ref() as MotorTurno).mod.lineas, ln["dec"])}, true)
		_modos[id] = mo
	return _modos[id]


func _con_variante(prop: String, variante: String) -> Dictionary:
	var clave := prop + variante
	if not _modos.has(clave):
		var mo := modo(prop)
		var cambia: Dictionary = mo.get("variantes", _NADA).get(variante, _NADA)
		_modos[clave] = mo if cambia.is_empty() else mo.merged(cambia, true)
	return _modos[clave]


func estado(id: String) -> Dictionary:
	## Estado de la línea (solo lectura); {} si no tiene.
	return (_ref.get_ref() as MotorTurno).estado.extra.get(MODULO, _NADA).get(id, _NADA)


func _linea(id: String) -> Dictionary:
	for ln in (_ref.get_ref() as MotorTurno).estado.lineas_jugador:
		if String(ln["id"]) == id:
			return ln
	return _NADA


func funciona(id: String) -> bool:
	## ¿Ya lleva pasajeros?
	return int(estado(id).get("ab", -1)) >= 0


func al_aprobar(ln: Dictionary, variante: Dictionary) -> void:
	## La línea recién aprobada: guarda la población que atenderá y su largo.
	var c := cfg()
	var mo := _con_variante(String(ln["prop"]), String(variante.get("base", variante["id"])))
	if c.is_empty() or mo.is_empty() or not bool(c["reglas"]["activo"]):
		return
	var e := (_ref.get_ref() as MotorTurno).estado
	if not e.extra.has(MODULO):
		e.extra[MODULO] = {}
	var km := float(mo.get("km", ln.get("km", 0.0) if ln.get("libre", false) else 0.0))  # una trazada a mano ya midió su recorrido por las calles
	if km <= 0.0:
		var t: Array = ln["estaciones"]  # de estación a estación: el trazado guardado puede ir y volver por la misma calle
		var plano: Array = c["reglas"]["plano_km"]  # kilómetros del plano de Gran Santiago
		for i in range(1, t.size()):
			km += Vector2((float(t[i][0]) - float(t[i - 1][0])) * float(plano[0]), (float(t[i][1]) - float(t[i - 1][1])) * float(plano[1])).length()
	e.extra[MODULO][String(ln["id"])] = {"vr": String(variante.get("base", variante["id"])), "pob": float(variante["poblacion_miles"]), "km": snappedf(km, 0.1), "ab": -1, "p": 0.0, "f": 0,
			"i": (mo["minutos"] as Array).find(mo.get("abre_desde", mo["apertura"])), "n": false, "ped": [], "ult": -1000, "oc": 0.0, "v": 0}


# ---------------------------------------------------------------- cálculo
func trenes_para(id: String, idx: int, parte: float = -1.0) -> int:
	## Vehículos que hacen falta para pasar cada `minutos[idx]`: los que caben en una vuelta completa, más la reserva.
	var s := estado(id)
	var mo := de_linea(id)
	var vuelta := 2.0 * float(s["km"]) * (float(s["p"]) if parte < 0.0 else parte) / float(mo["velocidad"]) * float(cfg()["reglas"]["minutos_hora"])
	return maxi(1, ceili(vuelta / float(mo["minutos"][idx]) * (1.0 + float(cfg()["reglas"]["reserva_trenes"]))))


func reserva(id: String, idx: int = -1) -> int:
	## Vehículos libres hoy: los que tienes menos los que están corriendo (o los que correrían con la frecuencia `idx`).
	var s := estado(id)
	return maxi(0, int(s["f"]) - en_taller(id) - corriendo(id, int(s["i"]) if idx < 0 else idx, float(s["p"])))


func en_taller(id: String) -> int:
	## Vehículos de reserva en revisión después de usarlos en un día difícil: la línea sigue igual, pero no se puede contar con ellos.
	var t: Array = estado(id).get("t", _SIN)
	return 0 if t.is_empty() or _semana() >= int(t[0]) else int(t[1])


func usar_reserva(id: String, n: int, semanas: int) -> void:
	## Se usaron `n` vehículos de reserva: pasan a revisión esas semanas (se suman a los que ya estaban).
	var s: Dictionary = (_ref.get_ref() as MotorTurno).estado.extra[MODULO][id]
	s["t"] = [_semana() + semanas, en_taller(id) + n]


func corriendo(id: String, idx: int, parte: float) -> int:
	## Vehículos en la calle para pasar cada `minutos[idx]`, sin la reserva.
	var mo := de_linea(id)
	return maxi(1, ceili(2.0 * float(estado(id)["km"]) * parte / float(mo["velocidad"]) * float(cfg()["reglas"]["minutos_hora"]) / float(mo["minutos"][idx])))


func tamano(id: String) -> float:
	## Tamaño (0 a 1) que tendrá la línea completa y madura, con su frecuencia de hoy: con eso se multiplican la caja y la aprobación de sus estaciones.
	var s := estado(id)
	if s.is_empty():
		return 0.0
	return minf(1.0, _demanda(id, int(s["i"]), int(cfg()["reglas"]["semanas_madurez"]), 1.0) / float(cfg()["reglas"]["tamano_referencia"]))


func _demanda(id: String, idx: int, semanas: int, parte: float = -1.0) -> float:
	## Viajes al día que la gente querría hacer con esa frecuencia, `semanas` después de abrir, sin contar los de noche.
	var s := estado(id)
	var r: Dictionary = cfg()["reglas"]
	var mo := de_linea(id)
	var mins: Array = mo["minutos"]
	var base := float(s["pob"]) * float(r["habitantes_mil"]) * float(mo["viajes_por_habitante"]) * pow(float(s["p"]) if parte < 0.0 else parte, float(r["viajes_primer_tramo"]))
	base = minf(base, float(r["tope_demanda"]) * _cabe(mo, mins.size() - 1) / (float(r["hora_punta"]) * float(r["carga_tramo"]) * _atrae(mo, mins.size() - 1, s)))
	var madura := lerpf(float(r["madurez_inicial"]), 1.0, clampf(float(semanas) / float(r["semanas_madurez"]), 0.0, 1.0))
	madura *= minf(float(r["tope_crece"]), 1.0 + float(r["crece_anual"]) * maxf(0.0, float(semanas - int(r["semanas_madurez"])) / float(r["semanas_anio"])))
	return base * madura * _atrae(mo, idx, s)


func _cabe(mo: Dictionary, idx: int) -> float:
	## Personas por hora que caben en un sentido con esa frecuencia.
	return float(cfg()["reglas"]["minutos_hora"]) / float(mo["minutos"][idx]) * float(mo["capacidad"])


func _atrae(mo: Dictionary, idx: int, s: Dictionary) -> float:
	## Cuánta gente más (o menos) atrae pasar más (o menos) seguido que la frecuencia de referencia: la de su tipo o, si abrió pasando menos
	## seguido porque lleva poca gente, la de su apertura (`s.ref`, en minutos).
	var r: Dictionary = cfg()["reglas"]
	return clampf(pow(float(s.get("ref", mo["apertura"])) / float(mo["minutos"][idx]), float(r["elasticidad"])), float(r["elasticidad_min"]), float(r["elasticidad_max"]))


func _llenura(mo: Dictionary, idx: int, demanda: float) -> float:
	## Ocupación en hora punta si todos los que quieren viajar (`demanda`) pudieran subir.
	var r: Dictionary = cfg()["reglas"]
	return demanda * float(r["hora_punta"]) * float(r["carga_tramo"]) / _cabe(mo, idx)


func apertura(id: String) -> int:
	## Índice de la frecuencia con que la obra deja andando la línea: la de referencia (o `abre_desde`, si su tipo la trae) o la primera más
	## seguida que no se llena al madurar.
	var mo := de_linea(id)
	var mins: Array = mo["minutos"]
	var k := mins.find(mo.get("abre_desde", mo["apertura"]))
	var madura := int(cfg()["reglas"]["semanas_madurez"])
	var neutra := mo.has("abre_desde")  # esa frecuencia será la de referencia: la gente que viaja con ella es la del análisis
	while k < mins.size() - 1 and _llenura(mo, k, _demanda(id, k, madura) / (_atrae(mo, k, estado(id)) if neutra else 1.0)) > float(cfg()["reglas"]["ocupacion_apertura"]):
		k += 1
	return k


func calcular(id: String, idx: int, noche: bool, semanas: int) -> Dictionary:
	## La línea con esa frecuencia y horario, `semanas` después de abrir: {viajes, ocupacion, capacidad_hora, trenes, caja, aprobacion, clave}.
	## `caja` y `aprobacion` son por semana. Lo usan la semana del motor y la vista previa de la pantalla: una sola cuenta.
	var s := estado(id)
	var r: Dictionary = cfg()["reglas"]
	var mo := de_linea(id)
	var viajes := _demanda(id, idx, semanas)
	var oc := _llenura(mo, idx, viajes)
	if oc > 1.0:  # con los vehículos repletos, parte de la gente busca otra forma de viajar
		var pierde := 1.0 - float(r["saturacion_castigo"]) * (oc - 1.0) / oc
		viajes *= pierde
		oc *= pierde
	var ident: Dictionary = (_ref.get_ref() as MotorTurno).mod.estaciones.aporta(id)  # el acceso, el comercio y las bibliotecas de sus estaciones
	viajes *= 1.0 + (float(r["nocturno_viajes"]) if noche else 0.0) + float(ident.get("atrae", 0.0))  # los de noche y los que atrae cada estación no llenan la hora punta
	var tam := minf(1.0, viajes / float(r["tamano_referencia"]))
	var caja: Dictionary = r["caja"]
	var servicio := float(mo["apertura"]) / float(mo["minutos"][idx]) * float(s["p"])
	return {"viajes": snappedi(viajes, 100), "ocupacion": snappedf(oc, 0.001), "capacidad_hora": roundi(_cabe(mo, idx)), "trenes": trenes_para(id, idx),
			"caja": viajes * float(caja["ingreso_por_viaje"]) * float(mo["tarifa"]) - servicio * float(caja["servicio"]) * float(mo["costo"]) - (float(caja["nocturno"]) if noche else 0.0) + float(ident.get("ingreso", 0.0)) * tam,
			"aprobacion": (_segun(r["aprobacion"], oc) + (float(r["aprobacion_nocturno"]) if noche else 0.0) + float(ident.get("ap", 0.0))) * tam, "clave": nivel(oc)}


static func _segun(puntos: Array, x: float) -> float:
	## Valor en `x` de la curva hecha de rectas entre puntos [x, y]; plana fuera de los extremos.
	for k in range(1, puntos.size()):
		if x <= float(puntos[k][0]):
			return lerpf(float(puntos[k - 1][1]), float(puntos[k][1]), clampf(inverse_lerp(float(puntos[k - 1][0]), float(puntos[k][0]), x), 0.0, 1.0))
	return float(puntos[-1][1])


func nivel(oc: float) -> String:
	## Clave de cómo va la línea con esa ocupación: vacia, comoda, llena, apretada o saturada.
	for x in cfg()["reglas"]["niveles"]:
		if oc <= float(x["hasta"]):
			return String(x["clave"])
	return ""


func ahora(id: String) -> Dictionary:
	## calcular() con lo que la línea tiene hoy; {} si todavía no funciona.
	var s := estado(id)
	return calcular(id, int(s["i"]), bool(s["n"]), _semana() - int(s["ab"])) if funciona(id) else {}


func estaciones_abiertas(id: String) -> int:
	## Cuántas estaciones funcionan, contadas desde el primer terminal: todas, o las del primer tramo.
	var n := (_linea(id)["estaciones"] as Array).size()
	var p := float(estado(id).get("p", 0.0))
	return n if p >= 1.0 else (0 if p <= 0.0 else mini(n, clampi(roundi(p * float(n - 1)), 1, maxi(1, n - 2)) + 1))


func por_estacion(id: String, viajes: int) -> Array[int]:
	## Reparto de los viajes del día entre las estaciones abiertas (subidas), una cifra fija por estación: pesan más las del centro. En un tren
	## que sale de Santiago, la parte del resto del recorrido no entra aquí (fuera_de_santiago).
	var ln := _linea(id)
	viajes -= fuera_de_santiago(id, viajes)
	var r: Dictionary = cfg()["reglas"]
	var c := Vector2(float(r["centro"][0]), float(r["centro"][1]))
	var pesos: Array[float] = []
	var total := 0.0
	for i in range(estaciones_abiertas(id)):
		var q: Array = ln["estaciones"][i]
		var d := Vector2(float(q[0]), float(q[1])).distance_to(c)
		var p := 1.0 + float(r["peso_centro"]) * maxf(0.0, 1.0 - d / float(r["radio_centro"])) + float(r["azar_estacion"]) * _azar("%s:%d" % [id, i - int(ln.get("corrido", 0))])
		pesos.append(p)
		total += p
	var res: Array[int] = []
	for p in pesos:
		res.append(snappedi(float(viajes) * p / total, 10))
	return res


func fuera_de_santiago(id: String, viajes: int) -> int:
	## De los viajes del día, los que suben fuera del plano de Gran Santiago (0 en las líneas urbanas).
	return snappedi(float(viajes) * float(de_linea(id).get("parte_fuera", 0.0)), 10)


func _azar(sal: String) -> float:
	return float(Huella.fnv32("%d:%s:%s" % [(_ref.get_ref() as MotorTurno).estado.semilla, MODULO, sal]) % 10000) / 10000.0


func _semana() -> int:
	return (_ref.get_ref() as MotorTurno).eventos.semana_abs()


# ---------------------------------------------------------------- semana
func amanecer() -> void:
	## Cada semana de gobierno: abre lo que se inauguró, llegan los trenes pedidos y la línea mueve la aprobación de su región y la caja.
	var _m: MotorTurno = _ref.get_ref()
	if not _m.estado.extra.has(MODULO):
		return  # sin líneas propias (casi siempre): nada que calcular
	var todo: Dictionary = _m.estado.extra[MODULO]
	var sem := _semana()
	for ln in _m.estado.lineas_jugador:
		var id := String(ln["id"])
		if not todo.has(id):
			continue
		var s: Dictionary = todo[id]
		_abrir(_m, ln, s, sem)
		if int(s["ab"]) < 0:
			continue
		if s.has("crece"):
			s.erase("crece")
			if int(s["ult"]) < 0:  # todavía no la has cambiado tú: pasa tan seguido como pide la gente que se suma
				s["i"] = maxi(int(s["i"]), apertura(id))
			s["f"] = maxi(int(s["f"]), trenes_para(id, int(s["i"])))
		for x in (s["ped"] as Array).duplicate():
			if sem >= int(x[0]):
				(s["ped"] as Array).erase(x)
				s["f"] = int(s["f"]) + int(x[1])
				_m.estado.registrar_accion("metro", {"fase": "llegan", "id": id, "n": int(x[1])}, true)
		var c := calcular(id, int(s["i"]), bool(s["n"]), sem - int(s["ab"]))
		s["oc"] = c["ocupacion"]
		s["v"] = c["viajes"]
		_m.fx.causa_en_curso = String(cfg()["reglas"]["texto_motivo"])
		_m.fx.aplicar_efecto({"ind": "fiscal", "delta": c["caja"]}, 1.0, "")
		if float(c["aprobacion"]) != 0.0:
			_m.fx.aplicar_efecto({"ind": "aprobacion", "delta": c["aprobacion"]}, 1.0, region(_m, String(ln["prop"])))
		_m.fx.causa_en_curso = ""


func gente_para(prop: String, viajes: float) -> float:
	## Miles de habitantes con que esa línea, ya madura, lleva esos viajes al día: así una trazada a mano mueve lo que prometió su análisis.
	return viajes / (float(cfg()["reglas"]["habitantes_mil"]) * float(modo(prop)["viajes_por_habitante"]))


static func crecer(e: EstadoSimulacion, id: String, pob: float, km: float) -> void:
	## Se terminó una ampliación: la línea atiende a más gente y es más larga. La obra trae los vehículos que eso pide (amanecer).
	var s: Dictionary = e.extra.get(MODULO, _NADA).get(id, _NADA)
	if s.is_empty():
		return
	s["pob"] = float(s["pob"]) + pob
	s["km"] = snappedf(float(s["km"]) + km, 0.1)
	s["crece"] = true


static func region(_m: MotorTurno, prop: String) -> String:
	## La región donde está esa propuesta del Comité, o la de las líneas trazadas a mano.
	if prop.begins_with("libre_"):
		return String(_m.catalogo_leyes["lineas_libres"]["region"])
	return String(_m.catalogo_propuestas.get(prop, _NADA).get("region", ""))


func _abrir(_m: MotorTurno, ln: Dictionary, s: Dictionary, sem: int) -> void:
	## Pasa la línea a funcionar: con su primer tramo o completa. Los trenes de la apertura vienen con la obra.
	if float(s["p"]) >= 1.0:
		return
	var parte := 1.0 if String(ln["estado"]) == "operativa" else 0.0
	if parte == 0.0 and float(s["p"]) == 0.0:
		for o in _m.estado.obras_en_curso:
			if String(o.get("linea", "")) == String(ln["id"]) and o.has("tramo"):
				parte = float(_m.catalogo_leyes["obras"]["tramos"]["umbral"])
	if parte <= float(s["p"]):
		return
	if int(s["ab"]) < 0:
		s["ab"] = sem
	var id := String(ln["id"])
	var antes := trenes_para(id, apertura(id)) if float(s["p"]) > 0.0 else 0
	s["p"] = parte
	if de_linea(id).has("abre_desde") and not s.has("ref"):  # la gente que calculó el análisis es la que viaja con la frecuencia que le toca
		s["ref"] = maxf(float(de_linea(id)["apertura"]), float(de_linea(id)["minutos"][apertura(id)]))
	if int(s["ult"]) < 0:  # todavía no la has cambiado tú
		s["i"] = maxi(int(s["i"]), apertura(id))
	s["f"] = maxi(int(s["f"]) + maxi(0, trenes_para(id, apertura(id)) - antes), trenes_para(id, int(s["i"])))  # al alargarse, la obra trae los que hacen falta para no bajar tu frecuencia


# ---------------------------------------------------------------- decisiones
func espera(id: String) -> int:
	## Semanas que faltan para volver a cambiar la frecuencia o el horario de esa línea.
	return maxi(0, int(estado(id)["ult"]) + int(cfg()["reglas"]["espera_semanas"]) - _semana())


func decidir(accion: String, id: String, valor: String) -> Dictionary:
	## Tu decisión sobre una línea que ya funciona: «servicio» (índice de minutos × 2, más 1 si abre de noche) o «trenes» (pide un lote). {ok} o {ok: false, razon}.
	var r := _revisar(accion, id, valor)
	if not bool(r["ok"]):
		return r
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": MODULO, "accion": accion, "a": id, "b": valor})
	_aplicar(accion, id, valor)
	return r


func reproducir(ent: Dictionary) -> void:
	## Replay de una decisión.
	if bool(_revisar(String(ent["accion"]), String(ent["a"]), String(ent["b"]))["ok"]):
		_aplicar(String(ent["accion"]), String(ent["a"]), String(ent["b"]))


func lote(id: String) -> Dictionary:
	## El pedido de trenes que se puede hacer: {n, fiscal, semanas}. n es 0 si ya tiene los que sirven para la frecuencia más seguida.
	var c: Dictionary = cfg()["reglas"]["compra"]
	var tope := ceili(float(corriendo(id, (de_linea(id)["minutos"] as Array).size() - 1, 1.0)) * (1.0 + float(c["reserva_max"])))
	var n := clampi(roundi(float(estado(id)["f"]) * float(c["parte"])), int(c["minimo"]), maxi(int(c["minimo"]), tope))
	n = mini(n, maxi(0, tope - int(estado(id)["f"])))
	return {"n": n, "fiscal": snappedf(float(n) * float(c["fiscal_por_tren"]) * float(de_linea(id)["capacidad"]) / float(c["capacidad_referencia"]), 0.1), "semanas": int(c["semanas"])}


func _revisar(accion: String, id: String, valor: String) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	if _m.estado.etapa != "gobierno" or not funciona(id) or not valor.is_valid_int():
		return {"ok": false, "razon": "metro_no_funciona"}
	var s := estado(id)
	match accion:
		"servicio":
			var i := int(valor) / 2
			if int(valor) < 0 or i >= (de_linea(id)["minutos"] as Array).size() or (i == int(s["i"]) and (int(valor) % 2 == 1) == bool(s["n"])):
				return {"ok": false, "razon": "opcion_invalida"}
			if trenes_para(id, i) > int(s["f"]):
				return {"ok": false, "razon": "metro_faltan_trenes"}
		"trenes":
			if not (s["ped"] as Array).is_empty():
				return {"ok": false, "razon": "metro_pedido_en_camino"}
			if int(lote(id)["n"]) <= 0:
				return {"ok": false, "razon": "metro_flota_completa"}
			var caja := _m.legal.presupuesto([{"ind": "fiscal", "delta": -float(lote(id)["fiscal"])}], _m.estado)
			return {"ok": true} if caja.is_empty() else caja
		_:
			return {"ok": false, "razon": "opcion_invalida"}
	return {"ok": true} if espera(id) == 0 else {"ok": false, "razon": "metro_espera"}


func _aplicar(accion: String, id: String, valor: String) -> void:
	var _m: MotorTurno = _ref.get_ref()
	var s: Dictionary = _m.estado.extra[MODULO][id]
	match accion:
		"servicio":
			s["i"] = int(valor) / 2
			s["n"] = int(valor) % 2 == 1
			s["ult"] = _semana()
		"trenes":
			var l := lote(id)
			(s["ped"] as Array).append([_semana() + int(l["semanas"]), int(l["n"])])
			_m.fx.causa_en_curso = String(cfg()["reglas"]["texto_motivo"])
			_m.fx.aplicar_efecto({"ind": "fiscal", "delta": -float(l["fiscal"])}, 1.0, "")
			_m.fx.causa_en_curso = ""
	_m.estado.registrar_accion("metro", {"fase": accion, "id": id, "v": valor}, true)
