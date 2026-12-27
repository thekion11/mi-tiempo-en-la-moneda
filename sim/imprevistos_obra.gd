class_name ImprevistosObra
extends RefCounted
## Imprevistos en la obra de tus líneas (dueño, 26-dic-2026: «Prepara las cinco», idea 4; docs/DECISIONES.md «Imprevistos en la obra»). Al
## excavar aparecen vasijas o un muro antiguo; al construir en la calle, el barrio reclama. La obra se detiene mientras decides y después las
## semanas que pida tu salida: eliges entre plazo, costo y patrimonio. Lo que rescatas queda en una vitrina de la estación y se nota al abrir.
##
## Datos: data/imprevistos_obra.json (leyes › imprevistos_obra). Decisión: entrada «ext» (módulo «imprevistos»). Azar propio (semilla + obra): no
## gasta m.rng. La obra detenida lleva obra["pausa"] = semanas que faltan (MotorObras.avanzar). Estado: estado.extra["imprevistos"] = {o: {id de
## obra: [avances en que llega cada imprevisto que falta]}, act: {id, ob, lin, est: índice de la estación, sem, c: ciclo}, h: [{id, ob, lin, est,
## op (-1: decidió el equipo), bien, sem, s: semanas detenida, ap, v: 1 si dejó vitrina, 2 si ya abrió}]}.

const MODULO := "imprevistos"
const _NADA := {}

var _ref: WeakRef


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func cfg() -> Dictionary:
	## data/imprevistos_obra.json, dentro de leyes ({} si no existe: el módulo queda apagado).
	return (_ref.get_ref() as MotorTurno).catalogo_leyes.get("imprevistos_obra", _NADA)


func estado() -> Dictionary:
	## Estado del módulo (solo lectura; {} si todavía no hay).
	return (_ref.get_ref() as MotorTurno).estado.extra.get(MODULO, _NADA)


func abierto() -> Dictionary:
	## El imprevisto que espera respuesta: {id, ob, lin, est, sem, datos, linea, obra} o {} si no hay.
	var _m: MotorTurno = _ref.get_ref()
	var a: Dictionary = estado().get("act", _NADA)
	if a.is_empty() or _m.estado.etapa != "gobierno" or int(a["c"]) != _m.estado.ciclo or not cfg()["casos"].has(a["id"]):
		return {}
	var ob := _obra(_m, String(a["ob"]))
	var ln := _linea(_m, String(a["lin"]))
	return {} if ob.is_empty() or ln.is_empty() else a.merged({"datos": cfg()["casos"][a["id"]], "obra": ob, "linea": ln})


static func _obra(_m: MotorTurno, id: String) -> Dictionary:
	for ob in _m.estado.obras_en_curso:
		if String(ob["id"]) == id:
			return ob
	return {}


static func _linea(_m: MotorTurno, id: String) -> Dictionary:
	for ln in _m.estado.lineas_jugador:
		if String(ln["id"]) == id:
			return ln
	return {}


func faltan() -> int:
	## Semanas que te quedan para responder el que está abierto antes de que decida el equipo.
	var _m: MotorTurno = _ref.get_ref()
	return int(abierto()["sem"]) + int(cfg()["reglas"]["espera_semanas"]) - _m.eventos.semana_abs()


func resuelto_solo() -> Dictionary:
	## El que esta semana resolvió el equipo porque no respondiste: {id, lin, s, datos}, o {}.
	var _m: MotorTurno = _ref.get_ref()
	var h: Array = estado().get("h", [])
	if h.is_empty() or int(h[-1]["op"]) >= 0 or _m.estado.etapa != "gobierno" or int(h[-1]["sem"]) != _m.eventos.semana_abs() or not cfg()["casos"].has(h[-1]["id"]):
		return {}
	return (h[-1] as Dictionary).merged({"datos": cfg()["casos"][h[-1]["id"]]})


func de_linea(lin: String) -> Dictionary:
	## Lo que pasó en la obra de esa línea: {total, semanas, vitrinas: [{id, est, abierta}]}.
	var res := {"total": 0, "semanas": 0, "vitrinas": []}
	for x in estado().get("h", []):
		if String(x["lin"]) == lin:
			res["total"] += 1
			res["semanas"] += int(x["s"])
			if int(x["v"]) > 0:
				(res["vitrinas"] as Array).append({"id": x["id"], "est": int(x["est"]), "abierta": int(x["v"]) > 1})
	return res


func _azar(sal: String) -> float:
	return float(Huella.fnv32("%d:%s:%s" % [(_ref.get_ref() as MotorTurno).estado.semilla, MODULO, sal]) % 10000) / 10000.0


# ---------------------------------------------------------------- semana
func amanecer() -> void:
	## Cada semana de gobierno: abren las vitrinas de las estaciones nuevas, el equipo resuelve lo que no respondiste y, si toca, llega un
	## imprevisto a una de tus obras. Sin líneas propias no hace nada.
	var _m: MotorTurno = _ref.get_ref()
	if _m.estado.lineas_jugador.is_empty() or cfg().is_empty() or not bool(cfg()["reglas"]["activo"]):
		return
	if not _m.estado.extra.has(MODULO):
		_m.estado.extra[MODULO] = {"o": {}, "act": {}, "h": []}
	var s: Dictionary = _m.estado.extra[MODULO]
	_vitrinas(_m, s)
	if not (s["act"] as Dictionary).is_empty():
		if abierto().is_empty():
			s["act"] = {}  # quedó de otro gobierno o la obra ya no está: no se cobra
		elif faltan() <= 0:
			_cerrar(_m, s, -1)
		return
	for ob in _m.estado.obras_en_curso:
		var lin := String(ob.get("linea", ""))
		if lin == "":
			continue
		var av := float(ob["dias_avanzados"]) / maxf(1.0, float(ob["dias_totales"]))
		var id := String(ob["id"])
		if not (s["o"] as Dictionary).has(id):
			s["o"][id] = _momentos(id).filter(func(u: float) -> bool: return u > av)  # una obra que ya iba avanzada no recibe de golpe los que se saltó
		var faltantes: Array = s["o"][id]
		if faltantes.is_empty() or av < float(faltantes[0]) or not _m.mod.dias_red.abierto().is_empty():
			continue
		faltantes.pop_front()
		if _llega(_m, s, ob, lin):
			return


func _momentos(id: String) -> Array:
	## En qué parte de la obra llega cada imprevisto (0 a 1): uno seguro y otro que puede no llegar.
	var res := []
	for k in range((cfg()["reglas"]["momentos"] as Array).size()):
		var x: Dictionary = cfg()["reglas"]["momentos"][k]
		if _azar("hay:%s:%d" % [id, k]) < float(x["prob"]):
			res.append(snappedf(lerpf(float(x["desde"]), float(x["hasta"]), _azar("mom:%s:%d" % [id, k])), 0.001))
	return res


func _donde(_m: MotorTurno, ln: Dictionary) -> Array:
	## Por dónde va la obra: subterranea, superficie o elevada (una mixta tiene dos).
	var vr := String(_m.mod.metro.estado(String(ln["id"])).get("vr", ln["variante"]))
	return cfg()["donde"].get(String(ln["prop"]), _NADA).get(vr, ["superficie"])


func _llega(_m: MotorTurno, s: Dictionary, ob: Dictionary, lin: String) -> bool:
	var ln := _linea(_m, lin)
	if ln.is_empty() or (ln["estaciones"] as Array).is_empty():
		return false
	var donde := _donde(_m, ln)
	var expro := 0
	for v in _m.catalogo_propuestas.get(String(ln["prop"]), _NADA).get("variantes", []):
		if String(v["id"]) == String(_m.mod.metro.estado(lin).get("vr", ln["variante"])):
			expro = int(v["expropiaciones"])
	var usados: Array = (s["h"] as Array).filter(func(x: Dictionary) -> bool: return String(x["lin"]) == lin).map(func(x: Dictionary) -> String: return String(x["id"]))
	var ultimos: Array = (s["h"] as Array).slice(-int(cfg()["reglas"]["sin_repetir"])).map(func(x: Dictionary) -> String: return String(x["id"]))
	var lista: Array[String] = []
	for id in cfg()["casos"]:
		var c: Dictionary = cfg()["casos"][id]
		if not usados.has(id) and not ultimos.has(id) and expro >= int(c.get("expropiaciones", 0)) and (c["donde"] as Array).any(func(x: Variant) -> bool: return donde.has(x)):
			for _k in range(int(c.get("peso", 1))):
				lista.append(String(id))
	if lista.is_empty():
		return false
	var sal := "%s:%d" % [ob["id"], ob["dias_avanzados"]]
	var desde := _m.mod.metro.estaciones_abiertas(lin) if _m.mod.metro.funciona(lin) else 0  # con el primer tramo abierto, solo donde sigue la obra
	var n := (ln["estaciones"] as Array).size()
	s["act"] = {"id": lista[int(_azar("caso:" + sal) * float(lista.size()))], "ob": String(ob["id"]), "lin": lin, "est": mini(n - 1, desde + int(_azar("est:" + sal) * float(n - desde))),
			"sem": _m.eventos.semana_abs(), "c": _m.estado.ciclo}
	ob["pausa"] = int(cfg()["reglas"]["espera_semanas"])
	_m.estado.registrar_accion("imprevisto", {"fase": "llega", "id": s["act"]["id"], "lin": lin}, true)
	return true


func _vitrinas(_m: MotorTurno, s: Dictionary) -> void:
	## Lo rescatado se muestra cuando abre su estación: la región lo celebra una vez.
	for x in s["h"]:
		if int(x["v"]) == 1 and _m.mod.metro.funciona(String(x["lin"])) and _m.mod.metro.estaciones_abiertas(String(x["lin"])) > int(x["est"]):
			x["v"] = 2
			_m.fx.causa_en_curso = String(cfg()["reglas"]["texto_vitrina"])
			_m.fx.aplicar_efecto({"ind": "aprobacion", "delta": float(cfg()["reglas"]["vitrina_ap"])}, 1.0, RedMetro.region(_m, String(_linea(_m, String(x["lin"])).get("prop", ""))))
			_m.fx.causa_en_curso = ""
			_m.estado.registrar_accion("imprevisto", {"fase": "vitrina", "id": x["id"], "lin": x["lin"], "est": x["est"]}, true)


# ---------------------------------------------------------------- opciones
func _tamano(ob: Dictionary) -> float:
	## Una obra chica se detiene menos y cuesta menos resolverla.
	var t: Dictionary = cfg()["reglas"]["tamano"]
	return clampf(float(ob["dias_totales"]) / float(t["dias_referencia"]), float(t["min"]), float(t["max"]))


func prever(k: int) -> Dictionary:
	## Lo que implica la opción `k`: {puede, razon, caja (puntos, negativo = gasto), semanas (que se detiene), prob_mal (0 a 1; -1 si no hay azar),
	## semanas_mal, ap, ap_mal (aprobación en la región), vitrina (aprobación el día que abra la estación; 0 si no deja nada)}.
	var a := abierto()
	var _m: MotorTurno = _ref.get_ref()
	var o: Dictionary = a["datos"]["opciones"][k]
	var t := _tamano(a["obra"])
	var res := {"puede": true, "razon": "", "caja": float(o.get("caja", 0.0)) * t, "semanas": roundi(float(o.get("semanas", 0)) * t), "prob_mal": float(o.get("prob_mal", -1.0)),
			"semanas_mal": roundi(float(o.get("semanas_mal", 0)) * t), "ap": float(o["ap"]) * (_m.fx.rendimiento() if float(o["ap"]) > 0.0 else 1.0), "ap_mal": float(o.get("ap_mal", 0.0)),
			"vitrina": float(cfg()["reglas"]["vitrina_ap"]) * _m.fx.rendimiento() if bool(o.get("vitrina", false)) else 0.0}
	if float(res["caja"]) < 0.0:
		var caja := _m.legal.presupuesto([{"ind": "fiscal", "delta": res["caja"]}], _m.estado)
		if not caja.is_empty():
			res["puede"] = false
			res["razon"] = String(caja["razon"])
	return res


# ---------------------------------------------------------------- decisión
func decidir(k: int) -> Dictionary:
	## Tu respuesta al imprevisto abierto: {ok, bien, texto, ap, caja, semanas, vitrina} o {ok: false, razon}.
	var a := abierto()
	if a.is_empty():
		return {"ok": false, "razon": "imprevisto_cerrado"}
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
	## Cierra el imprevisto con la opción `k` (-1: no respondiste; el equipo toma la salida más lenta, sin costo ni aplauso).
	var a := abierto()
	var p := prever(k if k >= 0 else int(a["datos"]["calma"]))
	var bien := k < 0 or float(p["prob_mal"]) <= 0.0 or _azar("sale:%s:%d" % [a["ob"], a["sem"]]) >= float(p["prob_mal"])
	var ap := 0.0 if k < 0 else float(p["ap"] if bien else p["ap_mal"])
	var caja := float(p["caja"]) if k >= 0 else 0.0
	var semanas := int(p["semanas"] if bien else p["semanas_mal"])
	var texto := String(cfg()["reglas"]["sin_respuesta"])
	if k >= 0:
		texto = String(a["datos"]["opciones"][k]["bien" if bien else "mal"])
	(a["obra"] as Dictionary)["pausa"] = semanas
	var vitrina: bool = k >= 0 and bien and float(p["vitrina"]) > 0.0
	s["act"] = {}
	(s["h"] as Array).append({"id": a["id"], "ob": a["ob"], "lin": a["lin"], "est": a["est"], "op": k, "bien": bien, "sem": _m.eventos.semana_abs(), "s": semanas, "ap": snappedf(ap, 0.001), "v": 1 if vitrina else 0})
	_m.fx.causa_en_curso = String(cfg()["reglas"]["texto_motivo"])
	if caja != 0.0:
		_m.fx.aplicar_efecto({"ind": "fiscal", "delta": caja}, 1.0, "")
	if ap != 0.0:
		_m.fx.aplicar_efecto({"ind": "aprobacion", "delta": ap / (_m.fx.rendimiento() if ap > 0.0 else 1.0)}, 1.0, RedMetro.region(_m, String(a["linea"]["prop"])))
	_m.fx.causa_en_curso = ""
	_m.estado.registrar_accion("imprevisto", {"fase": "cierra", "id": a["id"], "lin": a["lin"], "op": k, "bien": bien}, true)
	return {"ok": true, "bien": bien, "texto": texto, "ap": ap, "caja": caja, "semanas": semanas, "vitrina": vitrina}
