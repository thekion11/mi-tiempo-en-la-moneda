class_name DiasRed
extends RefCounted
## Días difíciles en tus líneas (dueño, 26-dic-2026: «Prepara las cinco», idea 5; docs/DECISIONES.md «Días difíciles en tu red»). Cada unos
## meses, una línea tuya que ya lleva pasajeros tiene un problema (se corta la energía, hay clásico, llueve) y tú respondes esa misma semana.
## Lo que puedes hacer depende de cómo la cuidas: los trenes de reserva, qué tan llena va y si abre de noche (RedMetro). La pantalla
## dice antes qué cuesta, qué necesita y qué riesgo tiene cada salida.
##
## Datos: data/dias_red.json (leyes › dias_red). Decisión: entrada «ext» (módulo «dias_red»). Azar propio (semilla + semana): no gasta m.rng.
## Estado: estado.extra["dias_red"] = {prox: semana del próximo, c: ciclo, act: {id, lin, sem, c: ciclo, i, n: frecuencia y horario que tenía la línea al llegar}, h: [{id, lin, op, bien, sem, ap}]} (op -1: sin respuesta; bien: salió bien y no costó aprobación).

const MODULO := "dias_red"
const _NADA := {}

var _ref: WeakRef


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func cfg() -> Dictionary:
	## data/dias_red.json, dentro de leyes ({} si no existe: el módulo queda apagado).
	return (_ref.get_ref() as MotorTurno).catalogo_leyes.get(MODULO, _NADA)


func estado() -> Dictionary:
	## Estado del módulo (solo lectura; {} si todavía no hay).
	return (_ref.get_ref() as MotorTurno).estado.extra.get(MODULO, _NADA)


func abierto() -> Dictionary:
	## El día que espera respuesta: {id, lin, sem, datos, linea} o {} si no hay.
	var _m: MotorTurno = _ref.get_ref()
	var a: Dictionary = estado().get("act", _NADA)
	if a.is_empty() or _m.estado.etapa != "gobierno" or int(a["c"]) != _m.estado.ciclo or not cfg()["dias"].has(a["id"]) or not _m.mod.metro.funciona(String(a["lin"])):
		return {}
	var r := a.duplicate()
	r["datos"] = cfg()["dias"][a["id"]]
	for ln in _m.estado.lineas_jugador:
		if String(ln["id"]) == String(a["lin"]):
			r["linea"] = ln
	return r


func sin_responder() -> Dictionary:
	## El día que se cerró solo esta semana porque nadie respondió: {id, lin, sem, ap, datos}, o {}.
	var _m: MotorTurno = _ref.get_ref()
	var h: Array = estado().get("h", [])
	if h.is_empty() or int(h[-1]["op"]) >= 0 or _m.estado.etapa != "gobierno" or int(h[-1]["sem"]) + int(cfg()["reglas"]["plazo_semanas"]) != _m.eventos.semana_abs() or not cfg()["dias"].has(h[-1]["id"]):
		return {}
	return (h[-1] as Dictionary).merged({"datos": cfg()["dias"][h[-1]["id"]]})


func historia(linea: String) -> Dictionary:
	## Cómo le ha ido a esa línea en sus días difíciles: {total, bien}.
	var res := {"total": 0, "bien": 0}
	for x in estado().get("h", []):
		if String(x["lin"]) == linea:
			res["total"] += 1
			res["bien"] += 1 if bool(x["bien"]) else 0
	return res


func _azar(sal: String) -> float:
	return float(Huella.fnv32("%d:%s:%s" % [(_ref.get_ref() as MotorTurno).estado.semilla, MODULO, sal]) % 10000) / 10000.0


# ---------------------------------------------------------------- semana
func amanecer() -> void:
	## Cada semana de gobierno: se cierra el día sin respuesta y, si toca, llega uno nuevo. Sin líneas propias no hace nada.
	var _m: MotorTurno = _ref.get_ref()
	if not _m.estado.extra.has(RedMetro.MODULO) or cfg().is_empty() or not bool(cfg()["reglas"]["activo"]):
		return
	var r: Dictionary = cfg()["reglas"]
	var sem := _m.eventos.semana_abs()
	var s: Dictionary = _m.estado.extra.get(MODULO, _NADA)
	if s.is_empty():
		var abiertas := _abiertas(_m)
		if abiertas.is_empty():
			return
		s = {"c": _m.estado.ciclo, "prox": sem + _primera(sem), "act": {}, "h": []}
		_m.estado.extra[MODULO] = s
	if int(s["c"]) != _m.estado.ciclo:  # gobierno nuevo: unas semanas de margen
		s["c"] = _m.estado.ciclo
		s["prox"] = maxi(int(s["prox"]), sem + _primera(sem))
	var act: Dictionary = s["act"]
	if not act.is_empty() and sem >= int(act["sem"]) + int(r["plazo_semanas"]):
		if abierto().is_empty():
			s["act"] = {}  # quedó de otro gobierno: no se te cobra
		else:
			_cerrar(_m, s, -1)
	if sem >= int(s["prox"]) and (s["act"] as Dictionary).is_empty() and _m.mod.imprevistos.abierto().is_empty() and _m.estado.turno_actual + int(r["plazo_semanas"]) <= _m.turnos_mandato():  # en la última semana ya no alcanzarías a responder
		_llega(_m, s, sem)


func _primera(sem: int) -> int:
	## Semanas hasta el primer día difícil: poco después de abrir la primera línea o de volver a gobernar.
	var r: Dictionary = cfg()["reglas"]
	return int(r["primera_semana"]) + roundi(_azar("inicio:%d" % sem) * float(r["azar_primera"]))


func _abiertas(_m: MotorTurno) -> Array[Dictionary]:
	var res: Array[Dictionary] = []
	for ln in _m.estado.lineas_jugador:
		if _m.mod.metro.funciona(String(ln["id"])):
			res.append(ln)
	return res


func _posibles(ultimos: Array, mo: Dictionary, de_noche: bool, mes: int) -> Array:
	## Los días que le pueden tocar a esa línea: [los de la temporada, los de siempre].
	var de_mes: Array[String] = []
	var libres: Array[String] = []
	for id in cfg()["dias"]:
		var d: Dictionary = cfg()["dias"][id]
		if ultimos.has(id) or not ((d["vehiculos"] as Array).is_empty() or (d["vehiculos"] as Array).has(String(mo["vehiculo"]))):
			continue
		if (d.has("horario") and (String(d["horario"]) == "noche") != de_noche) or (bool(d.get("urbano", false)) and mo.has("parte_fuera")) \
				or (d.get("sin_meses", []) as Array).any(func(x: Variant) -> bool: return int(x) == mes):
			continue
		if (d["meses"] as Array).is_empty():
			libres.append(String(id))
		elif (d["meses"] as Array).any(func(x: Variant) -> bool: return int(x) == mes):
			de_mes.append(String(id))
	return [de_mes, libres]


func _llega(_m: MotorTurno, s: Dictionary, sem: int) -> void:
	var r: Dictionary = cfg()["reglas"]
	s["prox"] = sem + int(r["separacion_semanas"]) + roundi(_azar("sep:%d" % sem) * float(r["azar_semanas"]))
	var lineas := _abiertas(_m)
	if lineas.is_empty():
		return
	var ln: Dictionary = lineas[int(_azar("linea:%d" % sem) * float(lineas.size()))]
	var mo := _m.mod.metro.de_linea(String(ln["id"]))
	var de_noche := bool(_m.mod.metro.estado(String(ln["id"]))["n"])
	var mes := _m.eventos.director.mes_actual()
	var lista: Array[String] = []
	for sin in [int(r["sin_repetir"]), 1]:  # sin repetir los últimos; si así no queda ninguno, basta con no repetir el anterior
		var p := _posibles((s["h"] as Array).slice(-sin).map(func(x: Dictionary) -> String: return String(x["id"])), mo, de_noche, mes)
		lista = p[0] if not p[0].is_empty() and (p[1].is_empty() or _azar("temporada:%d" % sem) < float(r["temporada"])) else p[1]
		if not lista.is_empty():
			break
	if lista.is_empty():
		return
	s["act"] = {"id": lista[int(_azar("dia:%d" % sem) * float(lista.size()))], "lin": String(ln["id"]), "sem": sem, "c": _m.estado.ciclo,
			"i": _m.mod.metro.estado(String(ln["id"]))["i"], "n": _m.mod.metro.estado(String(ln["id"]))["n"]}
	_m.estado.registrar_accion("dia_red", {"fase": "llega", "id": s["act"]["id"], "lin": s["act"]["lin"]}, true)


# ---------------------------------------------------------------- opciones
func prever(k: int) -> Dictionary:
	## Lo que implica la opción `k` hoy: {puede, razon, caja (puntos, negativo = gasto), reserva (vehículos que pide), libres (los que tienes),
	## prob_mal (0 a 1; -1 si no hay azar), ocupacion y aguanta (0 si no depende de eso), ap, ap_mal (aprobación en la región si sale bien o mal)}.
	var a := abierto()
	var _m: MotorTurno = _ref.get_ref()
	var o: Dictionary = a["datos"]["opciones"][k]
	var lin := String(a["lin"])
	var mt := _m.mod.metro
	var hoy := como_llego()
	var res := {"puede": true, "razon": "", "caja": float(o.get("caja", 0.0)) * maxf(float(cfg()["reglas"]["caja_min"]), _tamano(hoy)),
			"reserva": 0, "libres": mt.reserva(lin, int(a["i"])), "prob_mal": float(o.get("prob_mal", -1.0)), "ocupacion": float(hoy["ocupacion"]), "aguanta": float(o.get("aguanta", 0.0)),
			"ap": _entera(_m, float(o["ap"]) * _tamano(hoy)), "ap_mal": _grave(o, hoy)}
	if o.has("reserva"):
		res["reserva"] = maxi(1, ceili(float(mt.corriendo(lin, int(a["i"]), float(mt.estado(lin)["p"]))) * float(o["reserva"])))
		if int(res["reserva"]) > int(res["libres"]):
			res["puede"] = false
			res["razon"] = "dia_red_sin_reserva"
	if bool(res["puede"]) and float(res["caja"]) < 0.0:
		var caja := _m.legal.presupuesto([{"ind": "fiscal", "delta": res["caja"]}], _m.estado)
		if not caja.is_empty():
			res["puede"] = false
			res["razon"] = String(caja["razon"])
	return res


func como_llego() -> Dictionary:
	## La línea con la frecuencia y el horario que tenía cuando llegó el día: cambiarlos esa misma semana no arregla lo que ya pasó.
	var a := abierto()
	var _m: MotorTurno = _ref.get_ref()
	return _m.mod.metro.calcular(String(a["lin"]), int(a["i"]), bool(a["n"]), _m.eventos.semana_abs() - int(_m.mod.metro.estado(String(a["lin"]))["ab"]))


static func _entera(_m: MotorTurno, ap: float) -> float:
	## Lo que de verdad se suma: con la aprobación alta, una subida rinde menos.
	return ap * _m.fx.rendimiento() if ap > 0.0 else ap


func sin_respuesta() -> float:
	## Lo que baja la aprobación de la región si no respondes.
	return _grave(cfg()["reglas"]["sin_respuesta"], como_llego())


func _tamano(hoy: Dictionary) -> float:
	## Una línea chica pesa menos en su región: la misma escala que usa RedMetro para la semana.
	return minf(1.0, float(hoy["viajes"]) / float((_ref.get_ref() as MotorTurno).mod.metro.cfg()["reglas"]["tamano_referencia"]))


func _grave(o: Dictionary, hoy: Dictionary) -> float:
	## Lo que baja la aprobación si sale mal: más mientras más llena va la línea.
	var g: Dictionary = cfg()["reglas"]["gravedad"]
	return float(o.get("ap_mal", 0.0)) * _tamano(hoy) * clampf(float(hoy["ocupacion"]) / float(g["referencia"]), float(g["min"]), float(g["max"]))


func personas() -> int:
	## Cuánta gente toca el día que está abierto (una parte de los viajes del día).
	return maxi(100, snappedi(float(como_llego()["viajes"]) * float(abierto()["datos"].get("personas", cfg()["reglas"]["personas"])), 100))


# ---------------------------------------------------------------- decisión
func decidir(k: int) -> Dictionary:
	## Tu respuesta al día abierto: {ok, bien, texto, ap, caja} o {ok: false, razon}.
	var a := abierto()
	if a.is_empty():
		return {"ok": false, "razon": "dia_red_cerrado"}
	if k < 0 or k >= (a["datos"]["opciones"] as Array).size():
		return {"ok": false, "razon": "opcion_invalida"}
	var p := prever(k)
	if not bool(p["puede"]):
		return {"ok": false, "razon": p["razon"]}
	var _m: MotorTurno = _ref.get_ref()
	_m.estado.registrar_entrada("ext", {"modulo": MODULO, "accion": "decidir", "a": String(a["id"]), "b": str(k)})
	return _cerrar(_m, _m.estado.extra[MODULO], k)


func reproducir(ent: Dictionary) -> void:
	## Replay de una respuesta.
	var a := abierto()
	if String(ent["accion"]) == "decidir" and not a.is_empty() and String(a["id"]) == String(ent["a"]) and String(ent["b"]).is_valid_int() \
			and int(ent["b"]) >= 0 and int(ent["b"]) < (a["datos"]["opciones"] as Array).size() and bool(prever(int(ent["b"]))["puede"]):
		var _m: MotorTurno = _ref.get_ref()
		_cerrar(_m, _m.estado.extra[MODULO], int(ent["b"]))


func _cerrar(_m: MotorTurno, s: Dictionary, k: int) -> Dictionary:
	## Cierra el día con la opción `k` (-1: nadie respondió).
	var a := abierto()
	var r: Dictionary = cfg()["reglas"]
	var bien := false
	var ap := sin_respuesta()
	var caja := 0.0
	var texto := String(r["sin_respuesta"]["mal"])
	if k >= 0:
		var p := prever(k)
		var o: Dictionary = a["datos"]["opciones"][k]
		bien = float(p["ocupacion"]) <= float(p["aguanta"]) if float(p["aguanta"]) > 0.0 else _azar("sale:%d" % int(a["sem"])) >= float(p["prob_mal"])
		ap = float(p["ap"] if bien else p["ap_mal"])
		caja = float(p["caja"])
		texto = String(o["bien"] if bien else o["mal"])
		if int(p["reserva"]) > 0:
			_m.mod.metro.usar_reserva(String(a["lin"]), int(p["reserva"]), int(r["taller_semanas"]))
	s["act"] = {}
	(s["h"] as Array).append({"id": a["id"], "lin": a["lin"], "op": k, "bien": bien and ap >= 0.0, "sem": a["sem"], "ap": snappedf(ap, 0.01)})
	_m.fx.causa_en_curso = String(r["texto_motivo"])
	if caja != 0.0:
		_m.fx.aplicar_efecto({"ind": "fiscal", "delta": caja}, 1.0, "")
	if ap != 0.0:
		_m.fx.aplicar_efecto({"ind": "aprobacion", "delta": ap / (_m.fx.rendimiento() if ap > 0.0 else 1.0)}, 1.0, RedMetro.region(_m, String(a["linea"]["prop"])))
	_m.fx.causa_en_curso = ""
	_m.estado.registrar_accion("dia_red", {"fase": "cierra", "id": a["id"], "lin": a["lin"], "op": k, "bien": bien}, true)
	return {"ok": true, "bien": bien, "texto": texto, "ap": ap, "caja": caja}
