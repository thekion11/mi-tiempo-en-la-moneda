class_name GirasRegionales
extends RefCounted
## Giras regionales (dueño, 16-dic-2026, «Súmalas todas»: «Giras regionales: visitar regiones sube el apoyo local pero cuesta semanas de
## gestión en Santiago»). Cifras en leyes.json › giras. En gobierno eliges de 1 a `max_regiones` regiones (nunca la Metropolitana: es
## Santiago) y cuántas semanas estarás fuera (1 a `max_semanas`). La semana en que partes cuenta como la primera.
## Beneficio, cada semana fuera: aprobación en cada región visitada (menos por región si recorres varias) y mejor relación con su gobernador
## y sus alcaldes (VozRegional), que además cuentan la visita como atención.
## Costo de la ausencia, cada semana fuera: un movimiento interno menos, las cartas que van al Congreso cuestan `recargo_leyes` movimiento
## más y se acumulan pendientes en Santiago (más si recorres varias regiones) que, al volver, se pagan en capital y cohesión. La oposición
## aprovecha que no estás (el rival suma fuerza, RivalNemesis lee las acciones «gira»).
## Partir y volver antes son entradas «ext» (módulo «gira»). Estado: estado.extra["giras"] = {act: {regs, semanas, hechas, pend, sem},
## ult_fin, ciclo, n, hist: [{regs, semanas, sem, pend}]}. Sin azar.

const MODULO := "gira"
const _NADA := {}

var _ref: WeakRef


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func cfg() -> Dictionary:
	## Sección leyes.json › giras ({} si no existe: el módulo queda apagado).
	return (_ref.get_ref() as MotorTurno).catalogo_leyes.get("giras", _NADA)


func estado() -> Dictionary:
	## Estado del módulo (solo lectura: si aún no existe, uno vacío que no se guarda).
	var e: Dictionary = (_ref.get_ref() as MotorTurno).estado.extra.get("giras", _NADA)
	return e if not e.is_empty() else {"act": {}, "ult_fin": -1000, "ciclo": 0, "n": 0, "hist": []}


func _st() -> Dictionary:
	var e := (_ref.get_ref() as MotorTurno).estado
	if not e.extra.has("giras"):
		e.extra["giras"] = estado()
	return e.extra["giras"]


func activa() -> Dictionary:
	## La gira en curso: {regs, semanas, hechas, pend, sem} o {} si estás en Santiago.
	return estado()["act"]


func recargo_carta(carta: Dictionary) -> int:
	## Movimientos extra de una carta mientras estás de gira: las que van al Congreso (requisitos › ley) cuestan más.
	var _m: MotorTurno = _ref.get_ref()
	var g: Dictionary = _m.estado.extra.get("giras", _NADA)
	if g.is_empty() or (g["act"] as Dictionary).is_empty() or _m.estado.etapa != "gobierno":
		return 0
	var req: Variant = carta.get("requisitos")
	if req is Dictionary and (req as Dictionary).get("ley") != null:
		return int(cfg()["ausencia"]["recargo_leyes"])
	return 0


func factor(n: int) -> float:
	## Cuánto rinde cada región según cuántas recorres (1, 2 o 3).
	var f: Array = cfg()["beneficio"]["factor_regiones"]
	return float(f[clampi(n, 1, f.size()) - 1])


func pendientes_semana(n: int) -> float:
	## Pendientes que se acumulan en Santiago por cada semana de gira con `n` regiones.
	var a: Dictionary = cfg()["ausencia"]
	return float(a["pendientes_semana"]) + float(a["pendientes_por_region_extra"]) * float(maxi(0, n - 1))


func vista_previa(regs: Array, semanas: int) -> Dictionary:
	## Lo que costaría y daría una gira (solo lectura): {aprob_region, aprob_total, relacion, internos, recargo, pendientes, capital, cohesion}.
	var c := cfg()
	var n := maxi(1, regs.size())
	var b: Dictionary = c["beneficio"]
	var a: Dictionary = c["ausencia"]
	var por := float(b["aprobacion_semana"]) * factor(n)
	var pend := pendientes_semana(n) * float(semanas)
	return {"aprob_region": por * float(semanas), "aprob_total": por * float(semanas * regs.size()), "relacion": float(b["relacion_semana"]) * float(semanas),
		"internos": int(a["internos_menos"]) * semanas, "recargo": int(a["recargo_leyes"]), "pendientes": pend,
		"capital": float(a["al_volver"]["capital"]) * pend, "cohesion": float(a["al_volver"]["cohesion"]) * pend}


func verificar(regs: Array, semanas: int) -> Dictionary:
	## ¿Se puede partir de gira ahora a esas regiones por esas semanas? {ok, razon}.
	var _m: MotorTurno = _ref.get_ref()
	var c := cfg()
	if c.is_empty() or not bool(c.get("activo", false)):
		return {"ok": false, "razon": "gira_no_disponible"}
	if _m.estado.etapa != "gobierno" or _m.estado.turno_actual < int(c["semana_minima"]):
		return {"ok": false, "razon": "gira_no_disponible"}
	if not activa().is_empty():
		return {"ok": false, "razon": "gira_en_curso"}
	if _m.eventos.semana_abs() - int(estado()["ult_fin"]) < int(c["enfriamiento_semanas"]):
		return {"ok": false, "razon": "gira_reciente"}
	if regs.is_empty() or regs.size() > int(c["max_regiones"]) or semanas < 1 or semanas > int(c["max_semanas"]):
		return {"ok": false, "razon": "gira_invalida"}
	var vistas := {}
	for r in regs:
		if not _m.regiones.existe(String(r)) or (c["excluidas"] as Array).has(String(r)) or vistas.has(r):
			return {"ok": false, "razon": "gira_invalida"}
		vistas[r] = true
	return {"ok": true}


func semanas_para_poder() -> int:
	## Semanas que faltan para poder partir de nuevo (0 si ya se puede o hay una gira en curso).
	var _m: MotorTurno = _ref.get_ref()
	if cfg().is_empty() or not activa().is_empty():
		return 0
	return maxi(0, int(cfg()["enfriamiento_semanas"]) - (_m.eventos.semana_abs() - int(estado()["ult_fin"])))


func iniciar(regs: Array, semanas: int) -> Dictionary:
	## Parte de gira (entrada «ext»): esta semana ya cuenta como la primera fuera.
	var v := verificar(regs, semanas)
	if not bool(v["ok"]):
		return v
	var lista := PackedStringArray()
	for r in regs:
		lista.append(String(r))
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": MODULO, "accion": "iniciar", "a": ",".join(lista), "b": str(semanas)})
	_partir(Array(lista), semanas)
	return {"ok": true, "gira": activa()}


func volver() -> Dictionary:
	## Vuelve antes a Santiago (entrada «ext»): se pagan los pendientes acumulados hasta hoy.
	if activa().is_empty():
		return {"ok": false, "razon": "sin_gira"}
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": MODULO, "accion": "volver", "a": "", "b": ""})
	return _volver(true)


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo.
	if String(ent["accion"]) == "iniciar":
		var regs: Array = Array(String(ent["a"]).split(",", false))
		if bool(verificar(regs, int(ent["b"]))["ok"]):
			_partir(regs, int(ent["b"]))
	elif String(ent["accion"]) == "volver" and not activa().is_empty():
		_volver(true)


func _partir(regs: Array, semanas: int) -> void:
	var _m: MotorTurno = _ref.get_ref()
	var st := _st()
	st["act"] = {"regs": regs, "semanas": semanas, "hechas": 0, "pend": 0.0, "sem": _m.eventos.semana_abs()}
	st["ciclo"] = _m.estado.ciclo
	st["n"] = int(st["n"]) + 1
	_m.estado.registrar_accion("gira", HechosPrensa.con_prensa(_m.estado, {"fase": "inicio", "regs": regs.duplicate(), "semanas": semanas}, "gira", _nombres(_m, regs)), true)
	_semana(_m, st["act"])


static func _nombres(_m: MotorTurno, regs: Array) -> String:
	## Las regiones de la gira por su nombre: el titular corto que lee la prensa (HechosPrensa, «prensa» y «ref»). Varias van separadas por
	## «|» (una región puede llevar «y» en el nombre, «Arica y Parinacota»): TextosPrensa.ref las une al mostrarlas, «A, B y C» o «A, B and C».
	return TextosPrensa.SEP_LISTA.join(regs.map(func(r: Variant) -> String: return Bancadas.nombre_region(_m, String(r))))


func _semana(_m: MotorTurno, act: Dictionary) -> void:
	## Una semana fuera: aprobación y relación en las regiones, un movimiento interno menos y pendientes que se acumulan.
	var c := cfg()
	var b: Dictionary = c["beneficio"]
	var regs: Array = act["regs"]
	var por := float(b["aprobacion_semana"]) * factor(regs.size())
	_m.fx.causa_en_curso = String(b["texto_motivo"])
	for r in regs:
		_m.fx.aplicar_efecto({"ind": "aprobacion", "delta": por}, 1.0, String(r))
		_relacion(_m, String(r), float(b["relacion_semana"]), float(b["alcalde_mult"]))
	_m.fx.causa_en_curso = ""
	_m.estado.internos_actual = maxi(0, _m.estado.internos_actual - int(c["ausencia"]["internos_menos"]))
	act["hechas"] = int(act["hechas"]) + 1
	act["pend"] = float(act["pend"]) + pendientes_semana(regs.size())
	_m.estado.registrar_accion("gira", {"fase": "semana", "regs": regs.duplicate(), "hechas": act["hechas"]}, true)


func _relacion(_m: MotorTurno, region: String, delta: float, alcalde_mult: float) -> void:
	## Sube la relación del gobernador y de los alcaldes de la región (estado de VozRegional) y anota la visita como atención.
	var voz := _m.mod.voz
	var s: Dictionary = voz.st()
	var i: int = voz.idx.get(region, -1)
	if s.is_empty() or i < 0:
		return
	s["g"][i] = clampf(float(s["g"][i]) + delta, 0.0, 100.0)
	for k in range((voz.alc[i] as Array).size()):
		var j := voz.na * i + k
		s["a"][j] = clampf(float(s["a"][j]) + delta * alcalde_mult, 0.0, 100.0)
	s["ult"][i] = _m.eventos.semana_abs()


func _volver(antes: bool) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var st := _st()
	var act: Dictionary = st["act"]
	var al: Dictionary = cfg()["ausencia"]["al_volver"]
	var pend := float(act["pend"])
	var causa := String(cfg()["ausencia"]["texto_motivo"])
	_m.fx.sumar_ind("capital", float(al["capital"]) * pend, causa)
	_m.fx.sumar_ind("cohesion", float(al["cohesion"]) * pend, causa)
	(st["hist"] as Array).append({"regs": act["regs"], "semanas": int(act["hechas"]), "sem": int(act["sem"]), "pend": pend})
	while (st["hist"] as Array).size() > int(cfg()["historial"]):
		(st["hist"] as Array).remove_at(0)
	st["act"] = {}
	st["ult_fin"] = _m.eventos.semana_abs()
	_m.estado.registrar_accion("gira", HechosPrensa.con_prensa(_m.estado, {"fase": "vuelta", "regs": act["regs"], "semanas": int(act["hechas"]), "pend": pend, "antes": antes},
		"gira_vuelta", _nombres(_m, act["regs"])), true)
	return {"ok": true, "pendientes": pend, "capital": float(al["capital"]) * pend, "cohesion": float(al["cohesion"]) * pend}


func amanecer() -> void:
	## Cada semana de gobierno: sigue la gira (otra semana fuera) o vuelve si ya se cumplieron las semanas; un periodo nuevo la corta sin costo.
	var _m: MotorTurno = _ref.get_ref()
	if not _m.estado.extra.has("giras"):
		return
	var st := _st()
	var act: Dictionary = st["act"]
	if act.is_empty():
		return
	if int(st["ciclo"]) != _m.estado.ciclo or _m.estado.etapa != "gobierno":
		st["act"] = {}
		return
	if int(act["hechas"]) >= int(act["semanas"]):
		_volver(false)
	else:
		_semana(_m, act)
