class_name MotorTrucos
extends RefCounted
## Consola de trucos (P07-01, dueño 7-dic-2026): sube o baja a mano cualquier estadística. Solo para pruebas por ahora; la UI
## (game/componentes/consola_trucos.gd) está escondida y se abre con un gesto secreto. Cifras en data/leyes.json › trucos.
## Cada truco se registra como entrada «ext» (módulo «trucos») para que el replay del guardado dé la misma partida, y deja
## estado.extra["trucos"] = {usos}: desde el primer uso la partida queda marcada «con trucos» y no se puede desmarcar.
## No consume el RNG: una partida sin trucos sigue exactamente igual que antes.
##
## Claves de estadística: "aprobacion", "capital", "cohesion", "fiscal" (indicadores 0..100), "region:<id>" (aprobación de
## una región), "movimientos", "internos", "eco:<id>" (indicador económico), "aliado:<id>" (satisfacción de un aliado) y "empresa:<id>" (capacidad de una empresa del Estado:
## cada «+» es un aporte de capital sin costo, con la misma curva sin techo de §DU; solo gobernando).

const INDICADORES := ["aprobacion", "capital", "cohesion", "fiscal"]

var _ref: WeakRef
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


var _cfg_c: Dictionary = {}  # caché de la sección de leyes (los datos no se reemplazan durante la partida; solo se ajustan en su lugar)


func _cfg() -> Dictionary:
	if _cfg_c.is_empty():
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes.get("trucos", {})
	return _cfg_c


func con_trucos() -> bool:
	## ¿Se usó algún truco en esta partida? (No se puede quitar.)
	return int((_ref.get_ref() as MotorTurno).estado.extra.get("trucos", {}).get("usos", 0)) > 0


func usos() -> int:
	## Cuántos trucos se han aplicado en la partida.
	return int((_ref.get_ref() as MotorTurno).estado.extra.get("trucos", {}).get("usos", 0))


func paso(clave: String) -> float:
	## Tamaño de un toque de «+»/«−» para la estadística `clave`.
	var c := _cfg()
	if clave.begins_with("eco:"):
		return float(c["paso_economia"])
	if clave.begins_with("aliado:"):
		return float(c["paso_satisfaccion"])
	if clave.begins_with("empresa:"):
		return float((_ref.get_ref() as MotorTurno).catalogo_leyes["empresas_estado"]["acciones"]["potenciar"]["capacidad"])  # un aporte de capital, sin costo
	if clave == "movimientos" or clave == "internos":
		return float(c["paso_movimientos"])
	return float(c["paso_indicador"])


func estadisticas() -> Array[Dictionary]:
	## Lista de lo que se puede tocar ahora: [{clave, nombre, valor}].
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var e := _m.estado
	var res: Array[Dictionary] = []
	var nombres := {"aprobacion": "Aprobación nacional", "capital": "Capital político", "cohesion": "Cohesión", "fiscal": "Caja fiscal"}
	for k in INDICADORES:
		res.append({"clave": k, "nombre": nombres[k], "valor": e.ind(k)})
	res.append({"clave": "movimientos", "nombre": "Movimientos", "valor": float(e.pa_actual)})
	if e.etapa == "gobierno":
		res.append({"clave": "internos", "nombre": "Movimientos internos", "valor": float(e.internos_actual)})
	var regs: Array = e.aprobacion_regional.keys()
	regs.sort()
	var nom_reg := {}
	for rc in _m.regiones.catalogo:
		nom_reg[String(rc["id"])] = String(rc.get("nombre", rc["id"]))
	for r in regs:
		res.append({"clave": "region:" + String(r), "nombre": "Aprobación " + String(nom_reg.get(String(r), r)), "valor": float(e.aprobacion_regional[r])})
	var alis: Array = e.coalicion.keys()
	alis.sort()
	for a in alis:
		res.append({"clave": "aliado:" + String(a), "nombre": "Satisfacción " + String(a), "valor": float(e.coalicion[a].get("satisfaccion", 0.0))})
	if e.etapa == "gobierno":
		for emp in _m.mod.empresas.empresas():
			var id := String(emp["id"])
			res.append({"clave": "empresa:" + id, "nombre": "Capacidad " + String(emp.get("nombre", id)), "valor": float(_m.mod.empresas.estado_de(id)["cap"])})
	for ind in _m.catalogo_leyes.get("economia", {}).get("indicadores", []):
		res.append({"clave": "eco:" + String(ind["id"]), "nombre": String(ind["nombre"]), "valor": _m.economia.valor(String(ind["id"]))})
	return res


func valido(clave: String) -> bool:
	## ¿Existe la estadística `clave` en esta etapa de la partida?
	for s in estadisticas():
		if String(s["clave"]) == clave:
			return true
	return false


func aplicar(clave: String, delta: float) -> Dictionary:
	## Suma `delta` a la estadística `clave`. {ok, valor} o {ok:false, razon} sin cambiar nada.
	if not valido(clave) or delta == 0.0:
		return {"ok": false, "razon": "truco_invalido"}
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": "trucos", "accion": clave, "a": str(delta), "b": ""})
	_ejecutar(clave, delta)
	return {"ok": true, "valor": _valor(clave)}


func _valor(clave: String) -> float:
	for s in estadisticas():
		if String(s["clave"]) == clave:
			return float(s["valor"])
	return 0.0


func _ejecutar(clave: String, delta: float) -> void:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var e := _m.estado
	var st: Dictionary = e.extra.get("trucos", {"usos": 0}).duplicate()
	st["usos"] = int(st["usos"]) + 1
	e.extra["trucos"] = st
	if clave in INDICADORES:
		_m.fx.sumar_ind(clave, delta)
	elif clave == "movimientos":
		e.pa_actual = maxi(0, e.pa_actual + int(delta))
	elif clave == "internos":
		e.internos_actual = maxi(0, e.internos_actual + int(delta))
	elif clave.begins_with("region:"):
		_m.fx.regiones.aplicar_delta(e, delta, clave.substr(7), 0.0)
	elif clave.begins_with("aliado:"):
		var c: Dictionary = e.coalicion[clave.substr(7)]
		c["satisfaccion"] = clampf(float(c["satisfaccion"]) + delta, 0.0, 100.0)
	elif clave.begins_with("eco:"):
		_m.economia.ajustar({clave.substr(4): delta})
	elif clave.begins_with("empresa:"):
		var emp := _m.mod.empresas
		var id := clave.substr(8)
		var s := emp.estado_de(id)
		s["cap"] = emp._crecer(float(s["cap"]), delta) if delta > 0.0 else emp._cap(float(s["cap"]) + delta)
		emp._guardar(id, s)


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo trucos.
	_ejecutar(String(ent["accion"]), float(ent["a"]))
