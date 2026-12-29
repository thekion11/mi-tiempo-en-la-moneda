class_name NocheMoneda
extends RefCounted
## La Moneda de noche (ronda 18, 23-dic-2026; idea 4 del dueño, «dale con las 5 ideas»: «escenas cortas con tu familia, tu asesor o un
## ministro que duda, que cambian su lealtad»). Cada `cada_semanas` semanas de gobierno se ofrece, sin pantalla de evento ni fichas del
## ritmo, una escena corta y opcional (pastilla «Noche» del mapa) con tu familia (pareja, hijo, madre: cercanía 0 a 100), tu jefe de
## gabinete (confianza; trae información) o un ministro de tu gabinete elegido por su situación (el que más duda, el que perdió un
## choque, el ambicioso, Hacienda con la caja en rojo…). Cada respuesta mueve la lealtad del ministro con los hechos noche_* de la
## profundidad de personajes, la cercanía de tu familia, la confianza del jefe de gabinete o tu desvelo; puede dar información, marcar
## una escena que vuelve semanas después (cola) o dejar una secuela que se resuelve sola al amanecer de su semana (NocheSecuelas).
## Rendimiento: el amanecer solo marca la semana de la noche (ult) y resuelve las secuelas que vencen; qué escena y con quién se elige
## recién cuando la interfaz lo pregunta (oferta(), con caché por semana que no es estado), así que una semana sin mirar la noche no cuesta.
## Estado: estado.extra["noche"] = {ciclo, ult, n, resp, fam: {rol: cercanía}, conf, fuera, desv, sd, vistas: {esc: sem}, mar: {marca:
## sem}, cola: [{s, esc}], pend: [{s, t, pj, o}], ultpj: {id: sem}, dia: [{s, esc, o, pj, info}], sec: [{s, t, pj, k}]}.
## Familia: la de siempre o, si la partida viene de la Carrera, la que formaste allá (NocheFamilia).
## Decisión: entrada «ext» (módulo «noche», a = escena, b = «respuesta:protagonista»). Sin RNG del motor. Cifras en leyes.json › noche_moneda.

const MODULO := "noche"
const _NADA := {}

var _ref: WeakRef
var _por_id: Dictionary = {}  # id -> escena de leyes.json (se arma una vez)
var _comp: Dictionary = {}  # escenas compiladas para elegir (NocheEscenas.compilar; se arma una vez)
var _cache: Dictionary = {}  # oferta de esta semana ya elegida: {k: "ciclo:semana", of} (no es estado: se rehace igual desde el estado)


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func cfg() -> Dictionary:
	## leyes.json › noche_moneda ({} si no existe: el módulo queda apagado).
	return (_ref.get_ref() as MotorTurno).catalogo_leyes.get("noche_moneda", _NADA)


func activo() -> bool:
	## ¿Hay noches en esta partida? En gobierno, con la sección encendida y fuera de las épocas históricas (sus textos son de hoy:
	## teléfonos, redes, la Alameda con cámaras).
	var _m: MotorTurno = _ref.get_ref()
	var c := cfg()
	if c.is_empty() or not bool(c.get("activo", false)) or _m.estado.etapa != "gobierno":
		return false
	var esc: Variant = _m.estado.partido.get("escenario")
	return not (esc is Dictionary and bool((esc as Dictionary).get("quitar_eventos_reales", false)))


func escena(id: String) -> Dictionary:
	## La escena `id` de leyes.json › noche_moneda › escenas o escenas_carrera ({} si no existe).
	if _por_id.is_empty():
		for e in NocheEscenas.todas(cfg()):
			_por_id[String(e["id"])] = e
	return _por_id.get(id, _NADA)


func compiladas() -> Dictionary:
	## Las escenas listas para elegir (NocheEscenas.compilar), armadas una vez por motor.
	if _comp.is_empty():
		_comp = NocheEscenas.compilar(cfg())
	return _comp


func estado() -> Dictionary:
	## Estado del módulo (solo lectura; {} antes de la primera noche).
	return (_ref.get_ref() as MotorTurno).estado.extra.get(MODULO, _NADA)


func _st() -> Dictionary:
	var e := (_ref.get_ref() as MotorTurno).estado
	var st: Dictionary = e.extra.get(MODULO, _NADA)
	if st.is_empty():
		var c := cfg()
		st = {"ciclo": e.ciclo, "fam": NocheFamilia.inicial(_ref.get_ref(), c), "conf": float(c["asesor"]["inicial"]), "fuera": 0,
			"desv": float(c["desvelo"]["inicial"]), "sd": (_ref.get_ref() as MotorTurno).eventos.semana_abs(), "dia": []}
		_nuevo_gobierno(st)
		e.extra[MODULO] = st
	elif int(st["ciclo"]) != e.ciclo:  # gobierno nuevo de la carrera: la familia y el jefe de gabinete siguen; lo demás empieza de cero
		st["ciclo"] = e.ciclo
		_nuevo_gobierno(st)
	return st


static func _nuevo_gobierno(st: Dictionary) -> void:
	for k in ["vistas", "mar", "ultpj"]:
		st[k] = {}
	st["cola"] = []
	st["pend"] = []
	st["sec"] = []
	st["ult"] = -1000
	st["resp"] = -1
	st["n"] = 0


# ---------------------------------------------------------------- lectura para la interfaz
func oferta() -> Dictionary:
	## La escena que te espera esta noche: {sem, esc, pj} o {} si no es semana de noche, ninguna escena calza o ya respondiste. Se elige
	## la primera vez que se pregunta en la semana (NocheEscenas.elegir) y queda en caché hasta que respondas.
	var _m: MotorTurno = _ref.get_ref()
	if not activo():
		return _NADA
	var st := estado()
	var sem := _m.eventos.semana_abs()
	if st.is_empty() or int(st["ult"]) != sem or int(st["resp"]) == sem:
		return _NADA
	var k := "%d:%d" % [int(st["ciclo"]), sem]
	if String(_cache.get("k", "")) != k:
		_cache = {"k": k, "of": NocheEscenas.elegir(_m, self, st, sem)}
	return _cache["of"]


func respondida() -> bool:
	## ¿Ya respondiste la escena de esta semana?
	return activo() and int(estado().get("resp", -1)) == (_ref.get_ref() as MotorTurno).eventos.semana_abs()


func cercania(rol: String) -> float:
	## Cercanía de un miembro de tu familia (0 a 100).
	var st := estado()
	if st.is_empty():  # antes de la primera noche
		return 0.0 if cfg().is_empty() else float(NocheFamilia.inicial(_ref.get_ref(), cfg()).get(rol, 0.0))
	return float((st["fam"] as Dictionary).get(rol, 0.0))


func confianza() -> float:
	## Confianza de tu jefe de gabinete (0 a 100).
	return float(estado().get("conf", cfg().get("asesor", _NADA).get("inicial", 0.0)))


func asesor_fuera() -> int:
	## Semanas que faltan para que vuelva tu jefe de gabinete (0 si está).
	var f := int(estado().get("fuera", 0))
	return maxi(0, f - (_ref.get_ref() as MotorTurno).eventos.semana_abs()) if f > 0 else 0


func desvelo() -> float:
	## Tu desvelo hoy (0 a 100), con lo que bajó solo desde la última vez que se anotó.
	var st := estado()
	if st.is_empty():
		return float(cfg().get("desvelo", _NADA).get("inicial", 0.0))
	return desvelo_en(st, (_ref.get_ref() as MotorTurno).eventos.semana_abs())


func desvelo_en(st: Dictionary, sem: int) -> float:
	## Desvelo de `st` en la semana `sem`: lo anotado menos lo que baja solo cada semana (sin cambiar el estado).
	return maxf(0.0, float(st["desv"]) - float(cfg()["desvelo"]["baja_semana"]) * float(maxi(0, sem - int(st["sd"]))))


func _desv_al_dia(st: Dictionary, sem: int) -> void:
	st["desv"] = desvelo_en(st, sem)
	st["sd"] = sem


func diario() -> Array:
	## Lo que dejaron las últimas noches, de la más antigua a la más reciente: [{s, esc, o, pj, info}].
	return estado().get("dia", [])


func secuelas_semana() -> Array:
	## Secuelas que se resolvieron este amanecer: [{s, t, pj, k}] (k: clave del texto en lineas_personajes › noche › secuelas).
	var sem := (_ref.get_ref() as MotorTurno).eventos.semana_abs()
	return (estado().get("sec", []) as Array).filter(func(x: Dictionary) -> bool: return int(x["s"]) == sem)


# ---------------------------------------------------------------- decisión del jugador
func verificar(esc: String, idx: int, estricto: bool = true) -> Dictionary:
	## ¿Se puede responder `idx` en la escena `esc`? {ok} o {ok: false, razon}. Sin `estricto` (al reproducir) no vuelve a elegir la
	## escena: basta que exista y sea semana de noche sin responder.
	if not activo():
		return {"ok": false, "razon": "solo_en_gobierno"}
	var st := estado()
	var sem := (_ref.get_ref() as MotorTurno).eventos.semana_abs()
	var of: Dictionary = oferta() if estricto else ({"esc": esc} if not st.is_empty() and int(st["ult"]) == sem and int(st["resp"]) != sem else _NADA)
	if of.is_empty() or String(of["esc"]) != esc:
		return {"ok": false, "razon": "noche_sin_escena"}
	var e := escena(esc)
	if e.is_empty() or idx < 0 or idx >= (e["op"] as Array).size():
		return {"ok": false, "razon": "noche_opcion_invalida"}
	return {"ok": true}


func elegir(idx: int) -> Dictionary:
	## Responde la escena de esta noche con la opción `idx` y lo registra («ext», módulo «noche»). {ok, esc, pj, op, info, secuela, sale}
	## o {ok: false, razon}.
	var of := oferta()
	var esc := String(of.get("esc", ""))
	var v := verificar(esc, idx)
	if not bool(v["ok"]):
		return v
	var pj := String(of["pj"])
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": MODULO, "accion": "elegir", "a": esc, "b": "%d:%s" % [idx, pj]})
	return _aplicar(esc, idx, pj)


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo «noche» (b = «respuesta:protagonista»).
	var b := String(ent["b"])
	var idx := int(b.get_slice(":", 0))
	if bool(verificar(String(ent["a"]), idx, false)["ok"]):
		_aplicar(String(ent["a"]), idx, b.get_slice(":", 1))


func _aplicar(esc: String, idx: int, pj: String) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var c := cfg()
	var st := _st()
	var sem := _m.eventos.semana_abs()
	var cola: Array = st["cola"]
	for i in range(cola.size()):
		if String(cola[i]["esc"]) == esc and int(cola[i]["s"]) <= sem:
			cola.remove_at(i)  # la escena en cola que esperaba ya se vivió
			break
	var op: Dictionary = (escena(esc)["op"] as Array)[idx]
	_desv_al_dia(st, sem)
	st["desv"] = clampf(float(st["desv"]) + float(c["desvelo"]["por_noche"]) + float(op.get("desvelo", 0.0)), 0.0, 100.0)  # quedarse despierto ya cuesta
	var fam: Dictionary = st["fam"]
	if op.has("cerca") and fam.has(pj):
		fam[pj] = clampf(float(fam[pj]) + float(op["cerca"]), 0.0, 100.0)
	if op.has("conf"):
		st["conf"] = clampf(float(st["conf"]) + float(op["conf"]), 0.0, 100.0)
	if bool(op.get("asesor_fuera", false)):
		st["fuera"] = sem + int(c["asesor"]["fuera_semanas"])
	if op.has("hecho") and _m.estado.gabinete.has(pj):
		_m.mod.profundidad.hecho(pj, String(op["hecho"]))
		st["ultpj"][pj] = sem
	for ind in ["aprob", "capital"]:
		if op.has(ind):
			NocheSecuelas.efecto(_m, "aprobacion" if ind == "aprob" else "capital", float(op[ind]))
	if op.has("marca"):
		st["mar"][String(op["marca"])] = sem
	if op.has("sigue"):
		(st["cola"] as Array).append({"s": sem + int(op["sigue"]["en"]), "esc": String(op["sigue"]["esc"])})
	var sec: Dictionary = op.get("secuela", _NADA)
	if not sec.is_empty():
		NocheSecuelas.agendar(st, {"s": sem + int(sec["en"]), "t": String(sec["t"]), "pj": pj, "o": sem})
	var info := NocheSecuelas.info(_m, String(op["info"])) if op.has("info") else {}
	var sale := {}
	if bool(op.get("sale", false)) and _m.estado.gabinete.has(pj):
		sale = _m.gabinete.revisar_renuncia(_m.gabinete.slot_de(pj), true)
		if not sale.is_empty():
			_m.mazo.refiltrar_mano()
	st["vistas"][esc] = sem
	st["n"] = int(st["n"]) + 1
	st["resp"] = sem
	_cache = {}
	NocheSecuelas.anotar_diario(st, {"s": sem, "esc": esc, "o": idx, "pj": pj, "info": info}, int(c["diario_max"]))
	_m.estado.registrar_accion("noche", {"accion": "elegir", "esc": esc, "op": idx, "pj": pj}, true)
	return {"ok": true, "esc": esc, "pj": pj, "op": idx, "info": info, "secuela": not sec.is_empty() or op.has("sigue"), "sale": sale}


# ---------------------------------------------------------------- semana
func amanecer() -> void:
	## Cada semana de gobierno: vuelve el jefe de gabinete si cumplió su tiempo fuera, se resuelven las secuelas que vencen, se pierden
	## las escenas en cola que esperaron demasiado y, cada `cada_semanas` desde `primera_semana`, la semana queda marcada como noche
	## (la escena se elige al preguntar, oferta()).
	if not activo():
		return
	var _m: MotorTurno = _ref.get_ref()
	var c := cfg()
	var st := _st()
	var e := _m.estado
	var sem := e.dias_carrera / e.dias_por_turno + e.turno_actual  # = semana_abs()
	if int(st["fuera"]) > 0 and sem >= int(st["fuera"]):
		st["fuera"] = 0
		st["conf"] = float(c["asesor"]["inicial"])
	var pend: Array = st["pend"]
	if not pend.is_empty() and int(pend[0]["s"]) <= sem:
		NocheSecuelas.resolver(_m, self, st, sem)
	var cola: Array = st["cola"]
	while not cola.is_empty() and int(cola[0]["s"]) + int(c["cola_vence"]) < sem:
		cola.pop_front()  # la escena esperó demasiado: se pierde
	if _m.estado.turno_actual < int(c["primera_semana"]) or sem - int(st["ult"]) < int(c["cada_semanas"]):
		return
	st["ult"] = sem
	_desv_al_dia(st, sem)
