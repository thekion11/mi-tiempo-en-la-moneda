class_name MotorSubsidios
extends RefCounted
## Subsidios con costo recurrente (sistemas v3, E; pasos V3-11 y V3-12; dueño, 4-dic-2026: «solo lo que la ley permite, según la ley
## hay algunos gastos no modificables»). Catálogo real en data/subsidios.json (base legal y fuente): los fijados por ley permanente
## (flexible: false) no se tocan desde el panel; los de glosa presupuestaria se ajustan un paso arriba o abajo una vez por periodo
## o se derogan pagando su costo de retiro en aprobación. El gasto vigente al empezar ya está en el fiscal de partida: cada semana
## de gobierno el fiscal se mueve por la diferencia entre el costo semanal actual y el de partida. Cifras en data/leyes.json › subsidios.
## Estado: estado.extra["subsidios"] = {f: {id: factor}, der: {id: semana}, sem: {id: semana del último ajuste}}. Cada acción es una
## entrada «ext» (módulo «subsidios»); no hay azar, así que el replay da lo mismo.

var _ref: WeakRef
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno
var catalogo: Array = []


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


var _cfg_c: Dictionary = {}  # caché de la sección de leyes (los datos no se reemplazan durante la partida; solo se ajustan en su lugar)


func _cfg() -> Dictionary:
	if _cfg_c.is_empty():
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes.get("subsidios", {})
	return _cfg_c


func _st() -> Dictionary:
	return (_ref.get_ref() as MotorTurno).estado.extra.get("subsidios", {"f": {}, "der": {}, "sem": {}})


func subsidio(id: String) -> Dictionary:
	## Datos de un subsidio del catálogo ({} si no existe).
	for s in catalogo:
		if String(s["id"]) == id:
			return s
	return {}


func factor(id: String) -> float:
	## Multiplicador vigente del monto (1 al empezar, 0 si se derogó).
	var st := _st()
	if st["der"].has(id):
		return 0.0
	return float(st["f"].get(id, 1.0))


func costo_total() -> float:
	## Costo semanal vigente de todo el gasto permanente, en puntos de fiscal.
	var t := 0.0
	for s in catalogo:
		t += float(s["costo_semanal"]) * factor(String(s["id"]))
	return t


func costo_base() -> float:
	## Costo semanal de partida (ya incluido en el fiscal inicial), en puntos de fiscal.
	var t := 0.0
	for s in catalogo:
		t += float(s["costo_semanal"])
	return t


func verificar(accion: String, id: String, dir: int) -> Dictionary:
	## ¿Se puede ajustar (dir ±1) o derogar ese subsidio ahora? {ok} o {ok:false, razon}.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var s := subsidio(id)
	if _cfg().is_empty() or s.is_empty() or not accion in ["ajustar", "derogar"]:
		return {"ok": false, "razon": "subsidio_invalido"}
	if _m.estado.etapa != "gobierno":
		return {"ok": false, "razon": "subsidio_fuera_gobierno"}
	if not bool(s["flexible"]):
		return {"ok": false, "razon": "subsidio_inflexible"}
	var st := _st()
	if st["der"].has(id):
		return {"ok": false, "razon": "subsidio_derogado"}
	if accion == "derogar":
		return {"ok": true}
	if dir != 1 and dir != -1:
		return {"ok": false, "razon": "subsidio_invalido"}
	if st["sem"].has(id) and _m.eventos.semana_abs() - int(st["sem"][id]) < int(_cfg()["semanas_entre_ajustes"]):
		return {"ok": false, "razon": "subsidio_ajustado"}
	var nuevo := factor(id) + float(dir) * float(_cfg()["ajuste_paso"])
	var lo := float(_cfg()["factor_min"])
	var hi := float(_cfg()["factor_max"])
	if (nuevo < lo and not is_equal_approx(nuevo, lo)) or (nuevo > hi and not is_equal_approx(nuevo, hi)):
		return {"ok": false, "razon": "subsidio_limite"}
	return {"ok": true}


func ajustar(id: String, dir: int) -> Dictionary:
	## Sube (dir 1) o baja (dir −1) el monto de un subsidio flexible. {ok, factor} o {ok:false, razon} sin cambiar nada.
	var v := verificar("ajustar", id, dir)
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": "subsidios", "accion": "ajustar", "a": id, "b": str(dir)})
	return _ejecutar("ajustar", id, dir)


func derogar(id: String) -> Dictionary:
	## Deroga un subsidio flexible: deja de costar y resta su costo de retiro en aprobación. {ok} o {ok:false, razon}.
	var v := verificar("derogar", id, 0)
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": "subsidios", "accion": "derogar", "a": id, "b": "0"})
	return _ejecutar("derogar", id, 0)


func _ejecutar(accion: String, id: String, dir: int) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if not _m.estado.extra.has("subsidios"):
		_m.estado.extra["subsidios"] = {"f": {}, "der": {}, "sem": {}}
	var st: Dictionary = _m.estado.extra["subsidios"]
	var sem := _m.eventos.semana_abs()
	var motivo := String(_cfg()["texto_motivo"])
	var delta := 0.0
	if accion == "derogar":
		st["der"][id] = sem
		delta = -float(subsidio(id)["costo_retiro"])
	else:
		st["f"][id] = factor(id) + float(dir) * float(_cfg()["ajuste_paso"])
		st["sem"][id] = sem
		delta = float(_cfg()["aprobacion_alza"]) if dir > 0 else float(_cfg()["aprobacion_recorte"])
	_m.fx.delta_aprobacion(delta, "")
	_m.fx.anotar("aprobacion", motivo, delta)
	_m.estado.registrar_accion("subsidio", {"accion": accion, "id": id, "dir": dir})
	return {"ok": true, "factor": factor(id)}


func amanecer() -> void:
	## Cobra cada semana de gobierno la diferencia de gasto permanente respecto de la partida (ahorro si se recortó).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if _cfg().is_empty() or _m.estado.etapa != "gobierno" or not _m.estado.extra.has("subsidios"):
		return
	var d := costo_base() - costo_total()
	if not is_zero_approx(d):
		_m.fx.sumar_ind("fiscal", d, String(_cfg()["texto_motivo"]))


func panel() -> Dictionary:
	## Lista para la interfaz: {costo_total, costo_base, filas: [{id, nombre, base_legal, flexible, factor, costo, derogado, puede_subir, puede_bajar, puede_derogar}]}.
	var filas: Array = []
	for s in catalogo:
		var id := String(s["id"])
		filas.append({"id": id, "nombre": s["nombre"], "base_legal": s["base_legal"], "flexible": s["flexible"], "factor": factor(id),
				"costo": float(s["costo_semanal"]) * factor(id), "derogado": _st()["der"].has(id), "puede_subir": bool(verificar("ajustar", id, 1)["ok"]),
				"puede_bajar": bool(verificar("ajustar", id, -1)["ok"]), "puede_derogar": bool(verificar("derogar", id, 0)["ok"])})
	return {"costo_total": costo_total(), "costo_base": costo_base(), "filas": filas}


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo subsidios.
	var accion := String(ent["accion"])
	var id := String(ent["a"])
	var dir := int(String(ent["b"]))
	if bool(verificar(accion, id, dir)["ok"]):
		_ejecutar(accion, id, dir)
