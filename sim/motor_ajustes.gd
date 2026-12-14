class_name MotorAjustes
extends RefCounted
## Ajustes rápidos pedidos por el usuario el 4-dic-2026 (docs/DECISIONES.md §DF): cambiar una carta de la mano por otra del mazo y
## mover los impuestos con un control simple (subir / bajar) en vez de esperar una carta tributaria. Cifras en data/leyes.json › ajustes_rapidos.
## Estado: estado.extra["ajustes"] = {sem, cambios, nivel, ultima_tributaria}. Cada acción se registra como entrada «ext» (módulo «ajustes»).

var _ref: WeakRef
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


var _cfg_c: Dictionary = {}  # caché de la sección de leyes (los datos no se reemplazan durante la partida; solo se ajustan en su lugar)


func _cfg() -> Dictionary:
	if _cfg_c.is_empty():
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes.get("ajustes_rapidos", {})
	return _cfg_c


func _st() -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var st: Dictionary = _m.estado.extra.get("ajustes", {"sem": -1, "cambios": 0, "nivel": 0, "ultima_tributaria": -1000}).duplicate(true)
	if int(st["sem"]) != _m.eventos.semana_abs():
		st["sem"] = _m.eventos.semana_abs()
		st["cambios"] = 0
	return st


func cambios_restantes() -> int:
	## Cambios de carta que quedan esta semana.
	var c: Dictionary = _cfg().get("cambio_carta", {})
	return maxi(0, int(c.get("max_por_semana", 0)) - int(_st()["cambios"]))


func verificar_cambio(idx: int) -> Dictionary:
	## ¿Se puede cambiar la carta `idx` de la mano? {ok, costo} o {ok:false, razon}.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var c: Dictionary = _cfg().get("cambio_carta", {})
	if c.is_empty() or idx < 0 or idx >= _m.estado.mano.size():
		return {"ok": false, "razon": "ajuste_invalido"}
	if cambios_restantes() <= 0:
		return {"ok": false, "razon": "cambio_sin_cupo"}
	if _m.estado.pa_actual < int(c["costo_movimientos"]):
		return {"ok": false, "razon": "pa_insuficiente", "costo": int(c["costo_movimientos"])}
	return {"ok": true, "costo": int(c["costo_movimientos"])}


func cambiar_carta(idx: int) -> Dictionary:
	## Manda la carta `idx` de la mano al descarte y roba otra. {ok, sale, entra} o {ok:false, razon} sin cambiar nada.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var v := verificar_cambio(idx)
	if not bool(v["ok"]):
		return v
	var e := _m.estado
	var sale: Dictionary = e.mano[idx]
	e.registrar_entrada("ext", {"modulo": "ajustes", "accion": "cambiar", "a": str(idx), "b": String(sale["id"])})
	var st := _st()
	st["cambios"] = int(st["cambios"]) + 1
	e.extra["ajustes"] = st
	e.pa_actual -= int(v["costo"])
	e.mano.remove_at(idx)
	e.descarte.append(String(sale["id"]))
	_m.mazo.robar(int(_m.catalogo_leyes["mano"]["tamano"]))
	e.registrar_accion("cambiar_carta", {"carta": String(sale["id"])})
	return {"ok": true, "sale": String(sale["titulo"]), "entra": String(e.mano[e.mano.size() - 1]["titulo"]) if e.mano.size() > idx else ""}


func nivel_impuestos() -> int:
	## Nivel tributario actual: 0 = el de partida; positivo = impuestos más altos.
	return int(_st()["nivel"])


func semanas_para_tributaria() -> int:
	## Semanas que faltan para poder mover otra vez los impuestos (0 = ya se puede).
	var t: Dictionary = _cfg().get("impuestos", {})
	return maxi(0, int(t.get("semanas_entre_cambios", 0)) - ((_ref.get_ref() as MotorTurno).eventos.semana_abs() - int(_st()["ultima_tributaria"])))


func verificar_impuestos(dir: int) -> Dictionary:
	## ¿Se pueden subir (dir = 1) o bajar (dir = -1) los impuestos ahora? {ok, costo, efectos} o {ok:false, razon}.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var t: Dictionary = _cfg().get("impuestos", {})
	if t.is_empty() or (dir != 1 and dir != -1):
		return {"ok": false, "razon": "ajuste_invalido"}
	if _m.estado.etapa != "gobierno":
		return {"ok": false, "razon": "mundo_fuera_de_etapa"}
	if absi(nivel_impuestos() + dir) > int(t["nivel_max"]):
		return {"ok": false, "razon": "impuestos_al_limite"}
	if semanas_para_tributaria() > 0:
		return {"ok": false, "razon": "impuestos_muy_pronto"}
	if _m.estado.pa_actual < int(t["costo_movimientos"]):
		return {"ok": false, "razon": "pa_insuficiente", "costo": int(t["costo_movimientos"])}
	if _m.estado.ind("capital") < float(t["costo_capital"]):
		return {"ok": false, "razon": "mundo_sin_capital"}
	return {"ok": true, "costo": int(t["costo_movimientos"]), "efectos": t["subir" if dir == 1 else "bajar"]}


func mover_impuestos(dir: int) -> Dictionary:
	## Sube (1) o baja (-1) los impuestos un tramo: gasta movimientos y capital y aplica los efectos del tramo. {ok, nivel, efectos} o {ok:false, razon}.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var v := verificar_impuestos(dir)
	if not bool(v["ok"]):
		return v
	var e := _m.estado
	var t: Dictionary = _cfg()["impuestos"]
	e.registrar_entrada("ext", {"modulo": "ajustes", "accion": "impuestos", "a": str(dir), "b": ""})
	var st := _st()
	st["nivel"] = int(st["nivel"]) + dir
	st["ultima_tributaria"] = _m.eventos.semana_abs()
	e.extra["ajustes"] = st
	e.pa_actual -= int(v["costo"])
	_m.fx.sumar_ind("capital", -float(t["costo_capital"]))
	for ef in v["efectos"]:
		var e2 := {"ind": ef["ind"], "delta": float(ef["delta"])}
		if String(ef["ind"]) == "aprobacion":
			e2["alcance"] = "nacional"
		_m.fx.aplicar_efecto(e2, 1.0, "")
	e.registrar_accion("impuestos", {"dir": dir, "nivel": int(st["nivel"])})
	return {"ok": true, "nivel": int(st["nivel"]), "efectos": v["efectos"]}


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo ajustes.
	if String(ent["accion"]) == "cambiar":
		cambiar_carta(int(ent["a"]))
	elif String(ent["accion"]) == "impuestos":
		mover_impuestos(int(ent["a"]))
