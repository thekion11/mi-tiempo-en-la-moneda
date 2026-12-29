class_name MotorOposicion
extends RefCounted
## Oposición activa (docs/DECISIONES.md §CS; pedido del usuario del 2-dic-2026: «negociar leyes, interacion con el gobierno, controlar tu bancada
## negociar comisiones. poder crticar el gobierno» y «todas»: más que hacer, poder ser oposición más tiempo y elegir qué oposición eres).
## Durante la etapa de oposición puedes: elegir tu postura (dura, dialogante o propositiva: cambia cuánto rinden tus cartas de oposición),
## elegir cuánto dura el periodo, negociar la presidencia de comisiones (dan un beneficio semanal), sentarte a una mesa con el gobierno,
## criticarlo en un tema y ordenar tu bancada. Cifras en data/leyes.json › oposicion_activa. El azar de las negociaciones es propio
## (semilla, semana y acción): no consume el de la partida. Estado: estado.opo = {ciclo, postura, semanas, comisiones: [], usos: {clave: semana}, mesas}.

var _ref: WeakRef  # referencia débil: evita el ciclo RefCounted motor <-> módulo
var _azar := RandomNumberGenerator.new()
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


var _cfg_c: Dictionary = {}  # caché de la sección de leyes (los datos no se reemplazan durante la partida; solo se ajustan en su lugar)


func _cfg() -> Dictionary:
	if _cfg_c.is_empty():
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes["oposicion_activa"]
	return _cfg_c


func _st() -> Dictionary:
	## Estado del periodo de oposición en curso (solo lectura: el de otro periodo no cuenta; se escribe al actuar).
	var e := (_ref.get_ref() as MotorTurno).estado
	if int(e.opo.get("ciclo", -1)) == e.ciclo:
		return e.opo
	return {"ciclo": e.ciclo, "postura": "", "semanas": "", "comisiones": [], "usos": {}, "mesas": 0}


func estado_periodo() -> Dictionary:
	## Estado del periodo de oposición en curso, solo para leer (el de otro periodo vuelve vacío). Lo usa la interfaz (§R11).
	return _st()


func semanas() -> int:
	## Cuántas semanas dura este periodo de oposición (la duración elegida, o la corta por defecto).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var d: Dictionary = _cfg()["duraciones"]
	var elegida := String(_m.estado.opo.get("semanas", "")) if int(_m.estado.opo.get("ciclo", -1)) == _m.estado.ciclo else ""
	return int(d[elegida]["semanas"]) if d.has(elegida) else int(_m.catalogo_leyes["oposicion"]["semanas"])


func multiplicador(carta: Dictionary, ef: Dictionary) -> float:
	## Cuánto rinde un efecto de una carta de oposición según tu postura (1 si no elegiste, no es carta de oposición o no estás en oposición).
	if (_ref.get_ref() as MotorTurno).estado.etapa != "oposicion" or String(carta.get("categoria", "")) != "oposicion":
		return 1.0
	var p := Datos.por_id(_cfg()["posturas"], String(_st()["postura"]))
	return float(p["mult"].get(String(ef["ind"]), 1.0)) if not p.is_empty() else 1.0


func prob_negociar() -> float:
	## Probabilidad de éxito al negociar una comisión o una mesa con el gobierno: sale de tu peso en el Congreso (bancada, aliados y cohesión).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var c: Dictionary = _cfg()["negociacion"]
	return clampf(float(c["base"]) + float(c["peso_bloqueo"]) * _m.eventos.prob_bloqueo() + _m.mod.personaje.reaccion("oposicion_mesa"), float(c["min"]), float(c["max"]))


func bono_bloqueo() -> float:
	## Lo que suman tus comisiones a la probabilidad de que tu postura prospere en las votaciones del gobierno.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if _m.estado.etapa != "oposicion" or int(_m.estado.opo.get("ciclo", -1)) != _m.estado.ciclo:
		return 0.0
	var total := 0.0
	for id in _m.estado.opo["comisiones"]:
		total += float(Datos.por_id(_cfg()["comisiones"], String(id)).get("prob_bloqueo", 0.0))
	return total


func _usada(clave: String) -> bool:
	return int(_st()["usos"].get(clave, -1)) == (_ref.get_ref() as MotorTurno).estado.turno_actual


func verificar(accion: String, id: String) -> Dictionary:
	## ¿Se puede hacer ahora? {ok[, costo]} o {ok:false, razon}. Acciones: postura, duracion, comision, mesa, criticar, bancada y, desde
	## §R11, las de OposicionOfensiva (fiscalizar, investigadora, interpelar, acusar, ley_alt, alianza).
	var e := (_ref.get_ref() as MotorTurno).estado
	if e.etapa != "oposicion":
		return {"ok": false, "razon": "opo_fuera_de_etapa"}
	var cfg := _cfg()
	var st := _st()
	if OposicionOfensiva.ACCIONES.has(accion):  # §R11: fiscalizar, investigar, interpelar, acusar, leyes alternativas y alianza
		return OposicionOfensiva.verificar(_ref.get_ref() as MotorTurno, st, accion, id)
	if (accion == "comision" or accion == "bancada") and (_ref.get_ref() as MotorTurno).legal.sin_congreso():
		return {"ok": false, "razon": "opo_sin_congreso"}  # época sin Congreso (§FD): ni comisiones ni bancada
	match accion:
		"postura":
			if Datos.por_id(cfg["posturas"], id).is_empty() or id == String(st["postura"]):
				return {"ok": false, "razon": "opo_opcion_invalida"}
			var costo := 0.0 if String(st["postura"]) == "" else float(cfg["costo_cambio_postura"])
			return {"ok": true, "costo": costo} if e.ind("capital") >= costo else {"ok": false, "razon": "opo_sin_capital"}
		"duracion":
			if not (cfg["duraciones"] as Dictionary).has(id) or id == String(st["semanas"]):
				return {"ok": false, "razon": "opo_opcion_invalida"}
			return {"ok": true, "costo": 0.0} if e.turno_actual <= int(cfg["semanas_para_elegir_duracion"]) else {"ok": false, "razon": "opo_duracion_tarde"}
		"comision":
			if Datos.por_id(cfg["comisiones"], id).is_empty() or (st["comisiones"] as Array).has(id):
				return {"ok": false, "razon": "opo_opcion_invalida"}
			if (st["comisiones"] as Array).size() >= int(cfg["max_comisiones"]):
				return {"ok": false, "razon": "opo_tope_comisiones"}
			if _usada("negociar"):
				return {"ok": false, "razon": "opo_ya_esta_semana"}
			return {"ok": true, "costo": float(cfg["costo_comision"])} if e.ind("capital") >= float(cfg["costo_comision"]) else {"ok": false, "razon": "opo_sin_capital"}
		"mesa":
			var mesa: Dictionary = cfg["mesa"]
			if Datos.por_id(mesa["opciones"], id).is_empty():
				return {"ok": false, "razon": "opo_opcion_invalida"}
			if int(st["mesas"]) >= int(mesa["max_por_periodo"]):
				return {"ok": false, "razon": "opo_tope_mesas"}
			if int(st["usos"].get("mesa", -1000)) + int(mesa["semanas_entre"]) > e.turno_actual or _usada("negociar"):
				return {"ok": false, "razon": "opo_ya_esta_semana"}
			return {"ok": true, "costo": 0.0}
		"criticar":
			if Datos.por_id(cfg["criticar"]["temas"], id).is_empty():
				return {"ok": false, "razon": "opo_opcion_invalida"}
			return {"ok": true, "costo": 0.0} if not _usada("criticar") else {"ok": false, "razon": "opo_ya_esta_semana"}
		"bancada":
			if Datos.por_id(cfg["bancada"], id).is_empty():
				return {"ok": false, "razon": "opo_opcion_invalida"}
			if _usada("bancada"):
				return {"ok": false, "razon": "opo_ya_esta_semana"}
			var cb := float(Datos.por_id(cfg["bancada"], id)["costo_capital"])
			return {"ok": true, "costo": cb} if e.ind("capital") >= cb else {"ok": false, "razon": "opo_sin_capital"}
	return {"ok": false, "razon": "opo_opcion_invalida"}


func _aplicar(efectos: Array, escala: float = 1.0) -> void:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	for ef in efectos:
		_m.fx.aplicar_efecto({"ind": ef["ind"], "delta": float(ef["delta"]) * escala, "alcance": "nacional"}, 1.0, "")


func _suerte(clave: String, prob: float) -> bool:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	_azar.seed = Huella.fnv32("%d:%d:opo:%s" % [_m.estado.semilla, _m.eventos.semana_abs(), clave])
	return _azar.randf() < prob


func actuar(accion: String, id: String) -> Dictionary:
	## Ejecuta una acción de oposición y la registra en el guardado. {ok, exito, efectos, texto} o {ok:false, razon} sin cambiar nada.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var v := verificar(accion, id)
	if not bool(v["ok"]):
		return v
	var e := _m.estado
	var cfg := _cfg()
	var st := _st()
	e.opo = st  # a partir de la primera acción el periodo tiene estado propio
	e.registrar_entrada("opo", {"accion": accion, "id": id})
	if float(v.get("costo", 0.0)) > 0.0:
		_m.fx.sumar_ind("capital", -float(v["costo"]))
	var exito := true
	var efectos: Array = []
	var detalle := {}
	if OposicionOfensiva.ACCIONES.has(accion):
		var r := OposicionOfensiva.actuar(_m, st, accion, id, _suerte)
		exito = bool(r["exito"])
		efectos = r["efectos"]
		detalle = r["detalle"]
	match accion:
		"postura":
			st["postura"] = id
		"duracion":
			st["semanas"] = id
		"comision":
			st["usos"]["negociar"] = e.turno_actual
			exito = _suerte("comision:" + id, prob_negociar())
			if exito:
				(st["comisiones"] as Array).append(id)
		"mesa":
			st["usos"]["negociar"] = e.turno_actual
			st["usos"]["mesa"] = e.turno_actual
			st["mesas"] = int(st["mesas"]) + 1
			exito = _suerte("mesa:" + id, prob_negociar())
			efectos = Datos.por_id(cfg["mesa"]["opciones"], id)["efectos"] if exito else cfg["mesa"]["mal"]
		"criticar":
			st["usos"]["criticar"] = e.turno_actual
			var t := Datos.por_id(cfg["criticar"]["temas"], id)
			var fuerte := e.ind("rival") >= float(cfg["criticar"]["rival_fuerte"])  # criticar a un gobierno popular es más arriesgado
			exito = not _suerte("criticar:" + id, float(t["riesgo"]) * (float(cfg["criticar"]["mult_riesgo_rival_fuerte"]) if fuerte else 1.0))
			efectos = t["efectos"] if exito else t["mal"]
		"bancada":
			st["usos"]["bancada"] = e.turno_actual
			efectos = Datos.por_id(cfg["bancada"], id)["efectos"]
	_aplicar(efectos)
	e.registrar_accion("oposicion", {"accion": accion, "id": id, "exito": exito})
	return {"ok": true, "exito": exito, "efectos": efectos, "detalle": detalle}


func amanecer() -> void:
	## Cada semana de oposición: el beneficio de las comisiones que presides.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if int(_m.estado.opo.get("ciclo", -1)) != _m.estado.ciclo:
		return
	for id in _m.estado.opo["comisiones"]:
		_aplicar(Datos.por_id(_cfg()["comisiones"], String(id)).get("semanal", []))


func vista() -> Dictionary:
	## Para la interfaz (solo lectura): {postura, semanas, semanas_restantes, comisiones, mesas_restantes, prob_negociar, usada: {negociar, criticar, bancada}}.
	var st := _st()
	return {"postura": String(st["postura"]), "semanas": PreviaCiclos.semanas_oposicion(_ref.get_ref()), "semanas_restantes": maxi(0, PreviaCiclos.semanas_oposicion(_ref.get_ref()) - (_ref.get_ref() as MotorTurno).estado.turno_actual + 1), "comisiones": (st["comisiones"] as Array).duplicate(),
			"mesas_restantes": maxi(0, int(_cfg()["mesa"]["max_por_periodo"]) - int(st["mesas"])), "prob_negociar": prob_negociar(),
			"usada": {"negociar": _usada("negociar"), "criticar": _usada("criticar"), "bancada": _usada("bancada")},
			"ofensiva": OposicionOfensiva.vista(_ref.get_ref() as MotorTurno, st) if not OposicionOfensiva.cfg(_ref.get_ref() as MotorTurno).is_empty() else {}}
