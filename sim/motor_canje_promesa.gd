class_name MotorCanjePromesa
extends RefCounted
## P07-06 (docs/PEDIDOS_07DIC.md): movimiento interno «Empujar una promesa». Canjea una carta de la mano por la carta de una promesa
## de campaña pendiente. Cuesta movimientos internos y, a elección, capital político o satisfacción de un aliado; tope de canjes por mandato.
## Cifras en data/leyes.json › internos_promesas. Estado: estado.extra["canje_promesa"] = {ciclo, usados}. Entrada del guardado: `canje_promesa`.

var _ref: WeakRef
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


var _cfg_c: Dictionary = {}  # caché de la sección de leyes (los datos no se reemplazan durante la partida; solo se ajustan en su lugar)


func _cfg() -> Dictionary:
	if _cfg_c.is_empty():
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes.get("internos_promesas", {})
	return _cfg_c


func usados() -> int:
	## Canjes hechos en el mandato actual (el contador se reinicia con cada periodo de la carrera).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var st: Dictionary = _m.estado.extra.get("canje_promesa", {})
	return int(st.get("usados", 0)) if int(st.get("ciclo", -1)) == _m.estado.ciclo else 0


func restantes() -> int:
	## Canjes que quedan en este mandato.
	return maxi(0, int(_cfg().get("tope_por_mandato", 0)) - usados())


func _en_mano(carta_id: String) -> bool:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	for c in _m.estado.mano:
		if String(c["id"]) == carta_id:
			return true
	return false


func motivo_promesa(carta_id: String) -> String:
	## "" si la promesa de esa carta se puede empujar con un canje; si no, la razón (texto en game/componentes/razones.gd).
	var _m: MotorTurno = _ref.get_ref()
	var pendiente := _m.estado.promesas_pendientes().any(func(p: Dictionary) -> bool: return String(p["carta_id"]) == carta_id)
	if not pendiente:
		return "canje_promesa_no_pendiente"
	var carta: Dictionary = _m._cartas_por_id.get(carta_id, {})
	if carta.is_empty() or _m.estado.cartas_ejecutadas.has(carta_id):
		return "canje_carta_no_disponible"
	if carta["requisitos"]["ley"] != null:
		return "canje_es_ley"
	if _en_mano(carta_id):
		return "canje_ya_en_mano"
	if not _m.gabinete.disponible(carta):
		return "canje_carta_no_disponible"
	return ""


func promesas() -> Array[Dictionary]:
	## Salida para la UI: promesas pendientes (sin repetir carta) con {carta_id, titulo, motivo}; motivo "" = se puede canjear.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var res: Array[Dictionary] = []
	var vistas := {}
	for p in _m.estado.promesas_pendientes():
		var cid := String(p["carta_id"])
		if vistas.has(cid):
			continue
		vistas[cid] = true
		res.append({"carta_id": cid, "titulo": String(p["titulo"]), "motivo": motivo_promesa(cid)})
	return res


func verificar(idx: int, carta_id: String, pago: String) -> Dictionary:
	## ¿Se puede canjear la carta `idx` de la mano por la de la promesa `carta_id`, pagando con `pago` ("capital" o id de un aliado)?
	## {ok, costo} o {ok:false, razon}.
	var _m: MotorTurno = _ref.get_ref()
	var cfg := _cfg()
	if cfg.is_empty():
		return {"ok": false, "razon": "canje_invalido"}
	if _m.estado.etapa != "gobierno":
		return {"ok": false, "razon": "solo_en_gobierno"}
	var motivo := motivo_promesa(carta_id)
	if motivo != "":
		return {"ok": false, "razon": motivo}
	if idx < 0 or idx >= _m.estado.mano.size():
		return {"ok": false, "razon": "canje_invalido"}
	if restantes() <= 0:
		return {"ok": false, "razon": "canje_sin_cupo"}
	var costo := int(cfg["costo_internos"])
	if _m.estado.internos_actual < costo:
		return {"ok": false, "razon": "movimientos_insuficientes", "costo": costo}
	if pago == "capital":
		if _m.estado.ind("capital") < float(cfg["costo_capital"]):
			return {"ok": false, "razon": "canje_sin_capital"}
	elif _m.estado.coalicion.has(pago):
		if float(_m.estado.coalicion[pago]["satisfaccion"]) < float(cfg["costo_satisfaccion"]):
			return {"ok": false, "razon": "canje_aliado_molesto"}
	else:
		return {"ok": false, "razon": "canje_pago_invalido"}
	return {"ok": true, "costo": costo}


func canjear(idx: int, carta_id: String, pago: String) -> Dictionary:
	## Saca la carta `idx` de la mano (al descarte) y pone en su lugar la carta de la promesa. {ok, sale, entra} o {ok:false, razon} sin cambios.
	var v := verificar(idx, carta_id, pago)
	if not bool(v["ok"]):
		return v
	var _m: MotorTurno = _ref.get_ref()
	var e := _m.estado
	var cfg := _cfg()
	e.registrar_entrada("canje_promesa", {"idx": idx, "carta": carta_id, "pago": pago})
	e.extra["canje_promesa"] = {"ciclo": e.ciclo, "usados": usados() + 1}
	e.internos_actual -= int(v["costo"])
	if pago == "capital":
		_m.fx.sumar_ind("capital", -float(cfg["costo_capital"]))
	else:
		e.coalicion[pago]["satisfaccion"] = maxf(0.0, float(e.coalicion[pago]["satisfaccion"]) - float(cfg["costo_satisfaccion"]))
	var sale: Dictionary = e.mano[idx]
	e.descarte.append(String(sale["id"]))
	e.mazo.erase(carta_id)
	e.descarte.erase(carta_id)
	var entra: Dictionary = _m._cartas_por_id[carta_id]
	e.mano[idx] = entra
	e.registrar_accion("canje_promesa", {"sale": String(sale["id"]), "entra": carta_id, "pago": pago})
	return {"ok": true, "sale": String(sale["titulo"]), "entra": String(entra["titulo"]), "idx": idx}
