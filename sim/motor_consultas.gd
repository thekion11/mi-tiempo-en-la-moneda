class_name MotorConsultas
extends RefCounted
## Ministros que hablan y consultan (P07-05, dueño 7-dic-2026). Cada `cada_semanas` semanas de gobierno un ministro del gabinete
## plantea una consulta de su cartera con tres salidas (aprobar su proyecto, darle presupuesto o posponer). La respuesta cambia su
## lealtad, que se suma a la relación con su cartera en el presupuesto ministerial, y algunos indicadores. Si nadie responde en
## `plazo_semanas`, al amanecer cuenta como posponer. Cifras en data/leyes.json › consultas_ministros.
## Estado: estado.extra["consultas"] = {resp: {semana_inicio: opción}, leal: {cartera: puntos}}. Cada respuesta es una entrada
## «ext» (módulo «consultas»); quién consulta sale de un azar propio sembrado con la semilla y la semana, así que el replay da lo mismo.

var _ref: WeakRef
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


var _cfg_c: Dictionary = {}  # caché de la sección de leyes (los datos no se reemplazan durante la partida; solo se ajustan en su lugar)


func _cfg() -> Dictionary:
	if _cfg_c.is_empty():
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes.get("consultas_ministros", {})
	return _cfg_c


const _SIN_ST := {"resp": {}, "leal": {}}  # = estado.extra.consultas antes de la primera respuesta (solo lectura: _aplicar y golpe_delegacion crean el propio)


func _st() -> Dictionary:
	return (_ref.get_ref() as MotorTurno).estado.extra.get("consultas", _SIN_ST)


func opcion(id: String) -> Dictionary:
	## Datos de una opción de respuesta ({} si no existe).
	for o in _cfg().get("opciones", []):
		if String(o["id"]) == id:
			return o
	return {}


func _inicio(sem: int) -> int:
	return sem - posmod(sem, int(_cfg()["cada_semanas"]))


func ministro_de(inicio: int) -> String:
	## Id del ministro que consulta en el periodo que empieza en la semana `inicio` ("" sin gabinete).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var g: Array[String] = _m.estado.gabinete.duplicate()
	if g.is_empty():
		return ""
	g.sort()
	return g[Huella.fnv32("%d:%d:consulta" % [_m.estado.semilla, inicio]) % g.size()]


func pendiente() -> Dictionary:
	## Consulta abierta ahora: {inicio, ministro, cartera, vence} o {} si no hay ninguna.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if _cfg().is_empty() or _m.estado.etapa != "gobierno":
		return {}
	var sem := _m.eventos.semana_abs()
	var ini := _inicio(sem)
	if sem - ini >= int(_cfg()["plazo_semanas"]) or _st()["resp"].has(str(ini)):
		return {}
	var id := ministro_de(ini)
	if id == "":
		return {}
	return {"inicio": ini, "ministro": id, "cartera": _m.gabinete.slot_de(id), "vence": ini + int(_cfg()["plazo_semanas"])}


func lealtad(cartera: String) -> float:
	## Puntos de lealtad que suman las respuestas a las consultas de esa cartera (acotados a ± lealtad_tope).
	if _cfg().is_empty():
		return 0.0
	return float(_st()["leal"].get(cartera, 0.0))


func golpe_delegacion(ministro_id: String) -> void:
	## §R7: un encargo delegado que fracasa daña la relación con ese ministro: baja la lealtad de su cartera (leyes.json › delegacion ›
	## lealtad_si_falla), que pesa en su presupuesto y en el riesgo de sus próximos encargos (recargo_delegacion).
	var _m: MotorTurno = _ref.get_ref()
	var golpe := float(_m.catalogo_leyes["delegacion"].get("lealtad_si_falla", 0.0))
	var cartera := _m.gabinete.slot_de(ministro_id)
	if _cfg().is_empty() or golpe <= 0.0 or cartera == "":
		return
	sumar_lealtad(cartera, -golpe)


func tope() -> float:
	## Cuánto puede subir o bajar la lealtad de una cartera (0 si la sección no existe).
	return float(_cfg().get("lealtad_tope", 0.0))


func nuevo_ministro(cartera: String, sale: String, entra: String) -> void:
	## Cambió quien ocupa esa cartera: empieza sin historia contigo (ni decisiones ni lealtad). La lealtad de quien se fue queda guardada con
	## su nombre: si vuelve al gabinete la trae de vuelta, y si terminó mal cuenta entre los dolidos.
	var _m: MotorTurno = _ref.get_ref()
	for evt in _m.catalogo_eventos:
		if evt.has("actor") and String(evt["actor"]["id"]) == cartera:
			_m.estado.decisiones.erase(String(evt["id"]))
	var st: Dictionary = _m.estado.extra.get("consultas", {})
	if not st.has("leal") or not ReglasGuardado.rige(_m.estado, ReglasGuardado.GABINETE):
		return
	var leal: Dictionary = st["leal"]
	var fueron: Dictionary = st.get("fueron", {})
	if leal.has(cartera):
		fueron[sale] = leal[cartera]
		leal.erase(cartera)
	if fueron.has(entra):
		leal[cartera] = fueron[entra]
		fueron.erase(entra)
	if not fueron.is_empty() or st.has("fueron"):
		st["fueron"] = fueron


func relevo(antes: Array, ahora: Array) -> void:
	## Al nombrar otro gabinete: cada cartera que cambió de manos empieza de cero (o como quedó con esa persona, si ya había estado).
	var gab := (_ref.get_ref() as MotorTurno).gabinete
	if not ReglasGuardado.rige((_ref.get_ref() as MotorTurno).estado, ReglasGuardado.GABINETE):
		return
	var entran := {}
	for id in ahora:
		entran[gab.slot_de(String(id))] = String(id)
	for id in antes:
		var slot := gab.slot_de(String(id))
		if not ahora.has(id):
			nuevo_ministro(slot, String(id), String(entran.get(slot, "")))


func dolidos() -> int:
	## Ministros y exministros que terminaron mal contigo (lealtad de dolido_bajo o menos).
	var e := (_ref.get_ref() as MotorTurno).estado
	var st: Dictionary = e.extra.get("consultas", {})
	var todas: Array = (st.get("leal", {}) as Dictionary).values() + (st.get("fueron", {}) as Dictionary).values()
	var bajo := float(_cfg().get("dolido_bajo", 0.0))
	var hoy := ReglasGuardado.rige(e, ReglasGuardado.GABINETE)
	return todas.filter(func(x: float) -> bool: return x <= bajo if hoy else x < 0.0).size()


func sumar_lealtad(cartera: String, delta: float) -> void:
	## Mueve la lealtad de una cartera, dentro de ± lealtad_tope.
	var _m: MotorTurno = _ref.get_ref()
	if not _m.estado.extra.has("consultas"):
		_m.estado.extra["consultas"] = {"resp": {}, "leal": {}}
	var leal: Dictionary = _m.estado.extra["consultas"]["leal"]
	leal[cartera] = clampf(float(leal.get(cartera, 0.0)) + delta, -tope(), tope())


func recargo_delegacion(ministro_id: String) -> float:
	## §R7: probabilidad de fallo extra al delegar en un ministro resentido (lealtad negativa de su cartera × recargo_por_deslealtad).
	var _m: MotorTurno = _ref.get_ref()
	var r := float(_m.catalogo_leyes["delegacion"].get("recargo_por_deslealtad", 0.0))
	if r <= 0.0 or _cfg().is_empty():
		return 0.0
	var leal: Dictionary = _m.estado.extra.get("consultas", _SIN_ST)["leal"]
	if leal.is_empty():
		return 0.0  # nadie tiene lealtad anotada: no hace falta su cartera
	return maxf(0.0, -float(leal.get(_m.gabinete.slot_de(ministro_id), 0.0))) * r


func responder(id: String) -> Dictionary:
	## Responde la consulta abierta. {ok, cartera, lealtad} o {ok:false, razon} sin cambiar nada.
	var p := pendiente()
	if p.is_empty():
		return {"ok": false, "razon": "consulta_sin_pendiente"}
	if opcion(id).is_empty():
		return {"ok": false, "razon": "consulta_invalida"}
	var ef: Dictionary = opcion(id).get("efectos", {})
	for ind in ["capital", "fiscal"]:  # revisión 16-dic (A3): sin capital o caja, la respuesta que los gasta no salía gratis
		if float(ef.get(ind, 0.0)) < 0.0 and (_ref.get_ref() as MotorTurno).estado.ind(ind) < -float(ef[ind]):
			return {"ok": false, "razon": "consulta_sin_recursos", "ind": ind}
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": "consultas", "accion": id, "a": "", "b": ""})
	return _aplicar(p, id)


func _aplicar(p: Dictionary, id: String) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var o := opcion(id)
	if not _m.estado.extra.has("consultas"):
		_m.estado.extra["consultas"] = {"resp": {}, "leal": {}}
	var st: Dictionary = _m.estado.extra["consultas"]
	var cartera := String(p["cartera"])
	var tope := float(_cfg()["lealtad_tope"])
	st["resp"][str(int(p["inicio"]))] = id
	st["leal"][cartera] = clampf(float(st["leal"].get(cartera, 0.0)) + float(o["lealtad"]), -tope, tope)
	var motivo := String(_cfg()["texto_motivo"])
	var ef: Dictionary = o.get("efectos", {})
	for ind in ef:
		if String(ind) == "aprobacion":
			_m.fx.delta_aprobacion(float(ef[ind]), "")
			_m.fx.anotar("aprobacion", motivo, float(ef[ind]))
		else:
			_m.fx.sumar_ind(String(ind), float(ef[ind]), motivo)
	_m.estado.registrar_accion("consulta", {"ministro": p["ministro"], "opcion": id})
	_racha(st, id, cartera)
	return {"ok": true, "cartera": cartera, "lealtad": float(st["leal"].get(cartera, 0.0))}


func _racha(st: Dictionary, id: String, cartera: String) -> void:
	## §R12: la consulta número racha_renuncia que se pospone seguida hace renunciar al ministro que la planteó (y cuesta costo_renuncia).
	var _m: MotorTurno = _ref.get_ref()
	st["racha"] = int(st.get("racha", 0)) + 1 if id == "posponer" else 0
	var n := int(_cfg().get("racha_renuncia", 0))
	if n <= 0 or int(st["racha"]) < n or _m.estado.etapa != "gobierno":
		return
	st["racha"] = 0
	if _m.gabinete.revisar_renuncia(cartera, true).is_empty():
		return
	var ef: Dictionary = _cfg().get("costo_renuncia", {})
	for ind in ef:
		if String(ind) == "aprobacion":
			_m.fx.delta_aprobacion(float(ef[ind]), "")
			_m.fx.anotar("aprobacion", String(_cfg()["texto_motivo"]), float(ef[ind]))
		else:
			_m.fx.sumar_ind(String(ind), float(ef[ind]), String(_cfg()["texto_motivo"]))


func amanecer() -> void:
	## Si la consulta del periodo venció sin respuesta, cuenta como posponer.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if _cfg().is_empty() or _m.estado.etapa != "gobierno":
		return
	var sem := _m.eventos.semana_abs()
	var ini := _inicio(sem)
	if sem - ini != int(_cfg()["plazo_semanas"]) or _st()["resp"].has(str(ini)):
		return
	var id := ministro_de(ini)
	if id != "":
		_aplicar({"inicio": ini, "ministro": id, "cartera": _m.gabinete.slot_de(id)}, "posponer")


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo consultas.
	var p := pendiente()
	if not p.is_empty() and not opcion(String(ent["accion"])).is_empty():
		_aplicar(p, String(ent["accion"]))
