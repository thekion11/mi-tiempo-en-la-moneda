class_name MotorAdp
extends RefCounted
## Nombramientos de la Alta Dirección Pública (dueño, 8-dic-2026: «las balas de plata en la vida real son puestos de grandes instituciones
## que el presidente puede cambiar […]» y «si a todo»; docs/DECISIONES.md §DS). Regla real: Ley 19.882, art. trigésimo sexto bis (agregado
## por la Ley 20.955 de 2016): dentro de los tres meses siguientes al inicio del período presidencial, el Presidente puede eximir del concurso
## hasta doce cargos de jefe superior de servicio afectos al Sistema de ADP (primer nivel jerárquico), una sola vez por cargo. Después, un
## cargo de primer nivel se provee por concurso. Cifras de efecto ILUSTRATIVAS en data/leyes.json › adp.
## «Mantener al actual» (dueño, 8-dic-2026): ratificar al jefe vigente dentro del plazo; no gasta cupo, da un efecto pequeño de continuidad
## y cierra el nombramiento directo de ese cargo en el período (la decisión del Presidente sobre el cargo ya se tomó); el concurso posterior
## sigue abierto. Estado: estado.extra["adp"] = {per, directos, usados: [sid], ratif: [sid], jefes: {sid: {perfil, sem, esc}}, conc: {sid: sem_fin}}. `per` identifica
## el período (estado.dias_carrera al empezar el gobierno): al cambiar, vuelven los 12 cupos y el plazo. Cada acción es una entrada «adp»;
## el escándalo usa azar propio sembrado (semilla, semana, servicio): no toca el RNG de la partida y el replay da lo mismo.

var _ref: WeakRef
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno
var _azar := RandomNumberGenerator.new()


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


var _cfg_c: Dictionary = {}  # caché de la sección de leyes (los datos no se reemplazan durante la partida; solo se ajustan en su lugar)


func _cfg() -> Dictionary:
	if _cfg_c.is_empty():
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes.get("adp", {})
	return _cfg_c


func activa() -> bool:
	## true si hay datos de ADP y se está gobernando.
	return not _cfg().is_empty() and (_ref.get_ref() as MotorTurno).estado.etapa == "gobierno"


func _st() -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var st: Dictionary = _m.estado.extra.get("adp", {})
	if st.is_empty() or int(st["per"]) != _m.estado.dias_carrera:  # período nuevo: cupos y plazo nuevos; los jefes siguen en sus cargos
		st = {"per": _m.estado.dias_carrera, "directos": 0, "usados": [], "ratif": [], "jefes": st.get("jefes", {}), "conc": {}}
	return st


func servicio(sid: String) -> Dictionary:
	## Ficha del servicio ({} si no existe).
	for s in _cfg().get("servicios", []):
		if String(s["id"]) == sid:
			return s
	return {}


func semana_gobierno() -> int:
	## Semana del período presidencial (1 = primera); 0 fuera del gobierno.
	return LunaDeMiel.semana((_ref.get_ref() as MotorTurno).estado)


func en_plazo() -> bool:
	## ¿Sigue abierta la ventana de nombramiento directo (los tres meses del art. trigésimo sexto bis)?
	var s := semana_gobierno()
	return s >= 1 and s <= int(_cfg()["semanas_plazo"])


func cupos_restantes() -> int:
	## Nombramientos directos que quedan en este período (0 fuera de plazo).
	if not activa() or not en_plazo():
		return 0
	return int(_cfg()["cupos_directos"]) - int(_st()["directos"])


func semanas_restantes() -> int:
	## Semanas que le quedan a la ventana (0 si ya cerró).
	return maxi(0, int(_cfg()["semanas_plazo"]) - semana_gobierno() + 1) if activa() and en_plazo() else 0


func verificar(accion: String, sid: String, perfil: String) -> Dictionary:
	## ¿Se puede? accion «directo» (con perfil «tecnico» o «politico»), «mantener» (perfil vacío) o «concurso». {ok, ...} o {ok:false, razon}.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if not activa():
		return {"ok": false, "razon": "adp_fuera_de_etapa"}
	if servicio(sid).is_empty():
		return {"ok": false, "razon": "adp_servicio_invalido"}
	var st := _st()
	if (st["conc"] as Dictionary).has(sid):
		return {"ok": false, "razon": "adp_en_concurso"}
	var ratif: Array = st.get("ratif", [])
	if accion == "mantener":
		if not en_plazo():
			return {"ok": false, "razon": "adp_fuera_de_plazo"}
		if (st["usados"] as Array).has(sid):
			return {"ok": false, "razon": "adp_ya_nombrado"}
		if ratif.has(sid):
			return {"ok": false, "razon": "adp_ya_ratificado"}
		return {"ok": true, "costo": 0}
	if accion == "directo":
		if ratif.has(sid):
			return {"ok": false, "razon": "adp_ya_ratificado"}
		if not (_cfg()["perfiles"] as Dictionary).has(perfil):
			return {"ok": false, "razon": "adp_perfil_invalido"}
		if not en_plazo():
			return {"ok": false, "razon": "adp_fuera_de_plazo"}
		if cupos_restantes() <= 0:
			return {"ok": false, "razon": "adp_sin_cupos"}
		if (st["usados"] as Array).has(sid):
			return {"ok": false, "razon": "adp_ya_nombrado"}
		return {"ok": true, "costo": 0}
	if accion == "concurso":
		var c: Dictionary = _cfg()["concurso"]
		if _m.estado.pa_actual < int(c["costo_movimientos"]):
			return {"ok": false, "razon": "pa_insuficiente", "costo": int(c["costo_movimientos"])}
		if _m.estado.ind("capital") < float(c["costo_capital"]):
			return {"ok": false, "razon": "adp_sin_capital"}
		return {"ok": true, "costo": int(c["costo_movimientos"]), "semanas": int(c["semanas"])}
	return {"ok": false, "razon": "adp_accion_invalida"}


func nombrar(sid: String, perfil: String) -> Dictionary:
	## Nombramiento directo (sin concurso) dentro del plazo.
	return _actuar("directo", sid, perfil)


func mantener(sid: String) -> Dictionary:
	## Ratifica a la autoridad vigente dentro del plazo: no gasta cupo de nombramiento directo.
	return _actuar("mantener", sid, "")


func concursar(sid: String) -> Dictionary:
	## Llama a concurso de ADP para el cargo: el jefe nuevo (perfil técnico) asume al terminar.
	return _actuar("concurso", sid, "")


func _actuar(accion: String, sid: String, perfil: String) -> Dictionary:
	var v := verificar(accion, sid, perfil)
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("adp", {"accion": accion, "id": sid, "perfil": perfil})
	return _ejecutar(accion, sid, perfil)


func _ejecutar(accion: String, sid: String, perfil: String) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var st := _st()
	var sem := _m.eventos.semana_abs()
	if accion == "directo":
		st["directos"] = int(st["directos"]) + 1
		(st["usados"] as Array).append(sid)
		_asumir(st, sid, perfil, sem)
		_m.estado.extra["adp"] = st
		_m.estado.registrar_accion("adp", {"servicio": sid, "perfil": perfil})
		return {"ok": true, "perfil": perfil}
	if accion == "mantener":
		var r: Array = st.get("ratif", [])
		r.append(sid)
		st["ratif"] = r
		var ef: Dictionary = _cfg()["mantener"]["efectos"]
		for k in ef:
			_m.fx.sumar_ind(String(k), float(ef[k]), String(_cfg()["texto_motivo"]))
		_m.estado.extra["adp"] = st
		_m.estado.registrar_accion("adp_mantener", {"servicio": sid})
		return {"ok": true}
	var c: Dictionary = _cfg()["concurso"]
	_m.estado.pa_actual -= int(c["costo_movimientos"])
	_m.fx.sumar_ind("capital", -float(c["costo_capital"]), String(_cfg()["texto_motivo"]))
	(st["conc"] as Dictionary)[sid] = sem + int(c["semanas"])
	_m.estado.extra["adp"] = st
	_m.estado.registrar_accion("adp_concurso", {"servicio": sid})
	return {"ok": true, "semanas": int(c["semanas"])}


func _asumir(st: Dictionary, sid: String, perfil: String, sem: int) -> void:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	(st["jefes"] as Dictionary)[sid] = {"perfil": perfil, "sem": sem, "esc": false}
	var ef: Dictionary = _cfg()["perfiles"][perfil]["efectos"]
	for k in ef:
		_m.fx.sumar_ind(String(k), float(ef[k]), String(_cfg()["texto_motivo"]))


func amanecer() -> void:
	## Cada semana de gobierno: terminan los concursos vencidos y los jefes políticos pueden caer en un escándalo (una vez cada uno).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if not activa() or not _m.estado.extra.has("adp"):
		return
	var st := _st()
	var sem := _m.eventos.semana_abs()
	var conc: Dictionary = st["conc"]
	for sid in conc.keys():
		if int(conc[sid]) <= sem:
			conc.erase(sid)
			_asumir(st, String(sid), String(_cfg()["concurso"]["perfil"]), sem)
	var jefes: Dictionary = st["jefes"]
	for sid in jefes.keys():
		var j: Dictionary = jefes[sid]
		var p: Dictionary = _cfg()["perfiles"][String(j["perfil"])]
		if bool(j["esc"]) or float(p["riesgo_escandalo"]) <= 0.0 or sem - int(j["sem"]) > int(p["semanas_riesgo"]):
			continue
		_azar.seed = Huella.fnv32("%d:%d:adp:%s" % [_m.estado.semilla, sem, String(sid)])
		if _azar.randf() < float(p["riesgo_escandalo"]):
			j["esc"] = true
			for k in p["escandalo"]:
				_m.fx.sumar_ind(String(k), float(p["escandalo"][k]), String(_cfg()["texto_escandalo"]))
			_m.estado.registrar_accion("adp_escandalo", {"servicio": sid})
	_m.estado.extra["adp"] = st


func panel() -> Dictionary:
	## Solo lectura para la interfaz: {cupos, semanas, en_plazo, filas: [{id, nombre, sigla, perfil, ratificado, escandalo, concurso_semanas, puede_directo, puede_mantener, puede_concurso}]}.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var st := _st()
	var sem := _m.eventos.semana_abs()
	var filas: Array = []
	for s in _cfg().get("servicios", []):
		var sid := String(s["id"])
		var j: Dictionary = (st["jefes"] as Dictionary).get(sid, {})
		var c := int((st["conc"] as Dictionary).get(sid, -1))
		filas.append({"id": sid, "nombre": s["nombre"], "sigla": s["sigla"], "perfil": String(j.get("perfil", "")),
				"ratificado": (st.get("ratif", []) as Array).has(sid), "escandalo": bool(j.get("esc", false)),
				"concurso_semanas": c - sem if c >= 0 else -1, "puede_directo": bool(verificar("directo", sid, "tecnico")["ok"]),
				"puede_mantener": bool(verificar("mantener", sid, "")["ok"]),
				"puede_concurso": bool(verificar("concurso", sid, "")["ok"])})
	return {"cupos": cupos_restantes(), "semanas": semanas_restantes(), "en_plazo": activa() and en_plazo(), "filas": filas}


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «adp».
	var accion := String(ent["accion"])
	var sid := String(ent["id"])
	var perfil := String(ent["perfil"])
	if bool(verificar(accion, sid, perfil)["ok"]):
		_ejecutar(accion, sid, perfil)
