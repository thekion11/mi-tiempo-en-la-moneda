class_name MotorRemocion
extends RefCounted
## Remoción de cargos con reglas reales (dueño, 8-dic-2026, «2 a»; docs/DECISIONES.md §EG). Tres vías, según el cargo:
## - Ministros: son de exclusiva confianza del Presidente (art. 32 n.º 7 CPR): se cambian cuando quieras, por otro candidato
##   del mismo ministerio. Costo político ILUSTRATIVO pequeño (data/leyes.json › remocion › ministro).
## - Jefes de servicio de la Alta Dirección Pública (Ley 19.882): se puede pedir la renuncia, pero cuesta capital político y una
##   indemnización (ILUSTRATIVOS); el cargo queda vacante y se provee por concurso (MotorAdp.concursar).
## - Autoridades autónomas (Contralor, Fiscal Nacional y similares): no se remueven a voluntad. Solo la vía legal del cargo
##   (acusación constitucional o remoción por la Corte Suprema), como proceso largo e incierto: se inicia con costo, dura N semanas
##   y prospera con una probabilidad ILUSTRATIVA, con azar propio sembrado (no toca el RNG de la partida).
##   GANCHO (§EF): quién ocupa hoy cada cargo lo decide el módulo de nombramientos de jefes de instituciones. Al prosperar, aquí solo
##   se marca la vacante en estado.extra["remocion"]["vacantes"] y se llama a `al_remover` si alguien lo conectó.
## Cada acción es una entrada «ext» (módulo «remocion»). Estado: estado.extra["remocion"] = {proc: {cargo: sem_fin}, vacantes: [cargo]}.

var _ref: WeakRef
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno
var _azar := RandomNumberGenerator.new()
var al_remover: Callable = Callable()  # gancho para §EF: func(cargo: String) -> void, llamado cuando una remoción legal prospera


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func _cfg() -> Dictionary:
	return (_ref.get_ref() as MotorTurno).catalogo_leyes.get("remocion", {})


func _st() -> Dictionary:
	return (_ref.get_ref() as MotorTurno).estado.extra.get("remocion", {"proc": {}, "vacantes": []})


func _cobrar(ef: Dictionary, motivo: String) -> void:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	for k in ef:
		_m.fx.sumar_ind(String(k), float(ef[k]), motivo)


func cargo(cid: String) -> Dictionary:
	## Ficha de una autoridad autónoma ({} si no existe).
	for c in _cfg().get("autonomos", []):
		if String(c["id"]) == cid:
			return c
	return {}


func verificar(accion: String, a: String, b: String) -> Dictionary:
	## accion «ministro» (a = saliente, b = entrante), «adp» (a = servicio) o «legal» (a = cargo autónomo). {ok} o {ok:false, razon}.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if _cfg().is_empty() or _m.estado.etapa != "gobierno":
		return {"ok": false, "razon": "remocion_fuera_de_etapa"}
	if accion == "ministro":
		var g := _m.gabinete
		if not _m.estado.gabinete.has(a) or _m.estado.gabinete.has(b) or not _m.catalogo_ministros.has(b) or g.slot_de(a) != g.slot_de(b):
			return {"ok": false, "razon": "remocion_ministro_invalido"}
		return {"ok": true}
	if accion == "adp":
		var st: Dictionary = _m.estado.extra.get("adp", {})
		if not (st.get("jefes", {}) as Dictionary).has(a):
			return {"ok": false, "razon": "remocion_sin_jefe"}
		if _m.estado.ind("capital") < float(_cfg()["adp"]["capital_minimo"]):
			return {"ok": false, "razon": "adp_sin_capital"}
		return {"ok": true}
	if accion == "legal":
		var c := cargo(a)
		if c.is_empty():
			return {"ok": false, "razon": "remocion_cargo_invalido"}
		if (_st()["proc"] as Dictionary).has(a) or (_st()["vacantes"] as Array).has(a):
			return {"ok": false, "razon": "remocion_en_curso"}
		if _m.estado.ind("capital") < float(c["capital_minimo"]):
			return {"ok": false, "razon": "adp_sin_capital"}
		return {"ok": true, "semanas": int(c["semanas"]), "prob": float(c["prob_exito"])}
	return {"ok": false, "razon": "adp_accion_invalida"}


func cambiar_ministro(saliente: String, entrante: String) -> Dictionary:
	## Reemplaza a un ministro por otro candidato del mismo ministerio (exclusiva confianza).
	return _actuar("ministro", saliente, entrante)


func remover_jefe(sid: String) -> Dictionary:
	## Pide la renuncia a un jefe de servicio ADP: cuesta capital e indemnización; el cargo va a concurso.
	return _actuar("adp", sid, "")


func iniciar_legal(cid: String) -> Dictionary:
	## Inicia la vía legal contra una autoridad autónoma: se resuelve en N semanas, con resultado incierto.
	return _actuar("legal", cid, "")


func _actuar(accion: String, a: String, b: String) -> Dictionary:
	var v := verificar(accion, a, b)
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": "remocion", "accion": accion, "a": a, "b": b})
	return _ejecutar(accion, a, b)


func _ejecutar(accion: String, a: String, b: String) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var cfg := _cfg()
	if accion == "ministro":
		_m.estado.gabinete[_m.estado.gabinete.find(a)] = b
		_m.mod.consultas.nuevo_ministro(_m.gabinete.slot_de(a))
		_cobrar(cfg["ministro"]["efectos"], String(cfg["ministro"]["texto_motivo"]))
		_m.estado.registrar_accion("remocion_ministro", {"sale": a, "entra": b})
		_m.mazo.refiltrar_mano()
		return {"ok": true}
	if accion == "adp":
		var st: Dictionary = _m.estado.extra["adp"]
		(st["jefes"] as Dictionary).erase(a)
		_cobrar(cfg["adp"]["efectos"], String(cfg["adp"]["texto_motivo"]))
		_m.estado.registrar_accion("remocion_adp", {"servicio": a})
		return {"ok": true}
	var c := cargo(a)
	var st2 := _st()
	(st2["proc"] as Dictionary)[a] = _m.eventos.semana_abs() + int(c["semanas"])
	_m.estado.extra["remocion"] = st2
	_cobrar(c["efectos_inicio"], String(cfg["texto_motivo"]))
	_m.estado.registrar_accion("remocion_legal", {"cargo": a})
	return {"ok": true, "semanas": int(c["semanas"])}


func amanecer() -> void:
	## Cierra los procesos legales vencidos: prosperan (vacante y gancho) o fracasan (costo extra). Azar propio sembrado.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if not _m.estado.extra.has("remocion"):
		return
	var st := _st()
	var sem := _m.eventos.semana_abs()
	var proc: Dictionary = st["proc"]
	for cid in proc.keys():
		if int(proc[cid]) > sem:
			continue
		proc.erase(cid)
		var c := cargo(String(cid))
		_azar.seed = Huella.fnv32("%d:%d:remocion:%s" % [_m.estado.semilla, sem, String(cid)])
		var ok := _azar.randf() < float(c["prob_exito"]) + _m.mod.nom.ajuste_remocion(String(cid))  # §IN: la Corte que nombraste pesa en la del Fiscal
		if ok:
			(st["vacantes"] as Array).append(cid)
			if al_remover.is_valid():
				al_remover.call(String(cid))
		else:
			_cobrar(c["efectos_fracaso"], String(_cfg()["texto_motivo"]))
		_m.estado.registrar_accion("remocion_resultado", {"cargo": cid, "ok": ok})
	_m.estado.extra["remocion"] = st


func panel() -> Dictionary:
	## Solo lectura para la interfaz: {autonomos: [{id, nombre, via, semanas_restantes, vacante, puede}], adp_jefes: [sid]}.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var st := _st()
	var sem := _m.eventos.semana_abs()
	var filas: Array = []
	for c in _cfg().get("autonomos", []):
		var cid := String(c["id"])
		var fin := int((st["proc"] as Dictionary).get(cid, -1))
		filas.append({"id": cid, "nombre": c["nombre"], "via": c["via"], "semanas_restantes": fin - sem if fin >= 0 else -1,
				"vacante": (st["vacantes"] as Array).has(cid), "puede": bool(verificar("legal", cid, "")["ok"])})
	var jefes: Dictionary = _m.estado.extra.get("adp", {}).get("jefes", {})
	return {"autonomos": filas, "adp_jefes": jefes.keys()}


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo remocion.
	var accion := String(ent["accion"])
	if bool(verificar(accion, String(ent["a"]), String(ent["b"]))["ok"]):
		_ejecutar(accion, String(ent["a"]), String(ent["b"]))
