class_name DebatePresupuestos
extends RefCounted
## Reparto por partidas y debate de la Ley de Presupuestos (docs/DISENO_SISTEMAS_V3.md §G «Meta posterior», pasos V3-26 y V3-27; dueño, 4-dic-2026:
## «que sea por temas y ministerios, y que se pueda tomar las recomendaciones o simplemente relleno automático o manual, esa parte puede ser como
## todo un debate que haga vivo el juego»). Dentro del plazo del Art. 67 CPR el gobierno ingresa el proyecto con una orientación y un reparto
## (recomendaciones de los ministros, relleno automático según la orientación o manual), lo ajusta por partidas y cada semana responde una demanda
## del debate (ministro que pide más, oposición que condiciona votos, comisión mixta que recorta): ceder o mantener. El apoyo ganado suma votos en
## la votación final, que se pide a mano o llega sola en la última semana del plazo (MotorLeyPresupuestos.aplicar). Al votarse, cada punto de una
## partida sobre o bajo su base mueve los indicadores de su sector. Cifras en data/leyes.json › ley_presupuestos › debate.
## Estado: estado.extra["lpd"] = {anios: {"AAAA": {orientacion, modo, reparto, apoyo, semana_ini, resp: {semana: accion}, votada}}}.
## Cada decisión es una entrada «ext» (módulo «lpd»); la demanda de cada semana sale de Huella.fnv32 (semilla, ciclo, año y semana).

const MODOS := ["recomendado", "automatico", "manual"]
var _ref: WeakRef
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


var _cfg_c: Dictionary = {}  # caché de la sección de leyes (los datos no se reemplazan durante la partida; solo se ajustan en su lugar)


func _cfg() -> Dictionary:
	if _cfg_c.is_empty():
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes["ley_presupuestos"]["debate"]
	return _cfg_c


func _anios() -> Dictionary:
	return (_ref.get_ref() as MotorTurno).estado.extra.get("lpd", {"anios": {}})["anios"]


func registro(anio: int) -> Dictionary:
	## Debate de ese año ({orientacion, modo, reparto, apoyo, semana_ini, resp, votada}) o {} si no se abrió.
	return _anios().get(str(anio), {})


func abierto(anio: int) -> bool:
	## true si el proyecto de ese año está en debate (ingresado y aún sin votar).
	var r := registro(anio)
	return not r.is_empty() and not bool(r["votada"])


func actual() -> Dictionary:
	## Debate abierto de la ventana en curso, o {}.
	var v := (_ref.get_ref() as MotorTurno).mod.ley_presupuestos.ventana()
	return registro(int(v["anio"])) if bool(v["abierta"]) and abierto(int(v["anio"])) else {}


func reparto_de(modo: String, orientacion: String) -> Dictionary:
	## Reparto inicial (partida -> % del gasto, suma 100) de un modo: «automatico» sigue la orientación; «recomendado» parte de la base y suma
	## el bono a cada partida cuyo ministro piensa como tu partido (lo descuenta del resto); «manual» parte de la base.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var c := _cfg()
	var res := {}
	if modo == "automatico":
		res = (c["automatico"][orientacion] as Dictionary).duplicate()
	else:
		for id in c["orden"]:
			res[id] = int(c["partidas"][id]["base"])
	if modo == "recomendado":
		var rc: Dictionary = c["recomendacion"]
		for id in c["orden"]:
			if String(id) == "resto" or int(res["resto"]) - int(rc["bono"]) < int(c["minimo_partida"]):
				continue
			for mi in c["partidas"][id]["ministerios"]:
				var t := _m.gabinete.de_ministerio(String(mi))
				if t != "" and _m.gabinete.afinidad(t) >= float(rc["umbral_afinidad"]):
					res[id] = int(res[id]) + int(rc["bono"])
					res["resto"] = int(res["resto"]) - int(rc["bono"])
					break
	return res


func demanda(anio: int, semana: int) -> Dictionary:
	## Demanda del debate de esa semana: {id, partida, nombre, texto, titular, ceder, mantener}.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var c := _cfg()
	var h := Huella.fnv32("%d:%d:%d:%d:lpd" % [_m.estado.semilla, _m.estado.ciclo, anio, semana])
	var d: Dictionary = (c["demandas"][h % (c["demandas"] as Array).size()] as Dictionary).duplicate(true)
	var cand: Array = []
	for id in c["orden"]:
		if String(id) != "resto" and (String(d["id"]) != "ministro" or not (c["partidas"][id]["ministerios"] as Array).is_empty()):
			cand.append(id)
	var p := String(cand[(h >> 3) % cand.size()])
	var nombre := String(c["partidas"][p]["nombre"])
	d["partida"] = p
	d["nombre"] = nombre
	d["texto"] = String(d["texto"]) % nombre.to_lower()
	d["titular"] = String(d["titular"]) % nombre.to_lower()
	return d


func demanda_pendiente() -> Dictionary:
	## Demanda de esta semana aún sin responder, o {}.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var r := actual()
	var sem := _m.eventos.semana_abs()
	if r.is_empty() or (r["resp"] as Dictionary).has(str(sem)):
		return {}
	return demanda(int(_m.mod.ley_presupuestos.ventana()["anio"]), sem)


func prob_aprobacion() -> float:
	## Probabilidad de despacho (la cámara más difícil) con el apoyo ganado hasta ahora (para la interfaz).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var r := actual()
	var p := _m.legal.prob_aprobacion(_m.estado, String(_m.catalogo_leyes["ley_presupuestos"]["tipo_ley"]), -float(r.get("apoyo", 0.0)))
	return minf(float(p["senado"]), float(p["camara"]))


func verificar(accion: String, a: String, b: String) -> Dictionary:
	## ¿Se puede hacer ahora? {ok} o {ok:false, razon}. Acciones: abrir (a = orientación, b = modo), mover (de b hacia a), ceder, mantener, votar.
	var c := _cfg()
	if accion == "abrir":
		var v := (_ref.get_ref() as MotorTurno).mod.ley_presupuestos.verificar(a)
		if not bool(v["ok"]):
			return v
		if not MODOS.has(b):
			return {"ok": false, "razon": "lpd_modo_invalido"}
		return {"ok": true}
	if actual().is_empty():
		return {"ok": false, "razon": "lpd_sin_debate"}
	if accion == "mover":
		var r := actual()
		if not (r["reparto"] as Dictionary).has(a) or not (r["reparto"] as Dictionary).has(b) or a == b:
			return {"ok": false, "razon": "lpd_partida_invalida"}
		if int(r["reparto"][b]) - int(c["paso"]) < int(c["minimo_partida"]):
			return {"ok": false, "razon": "lpd_partida_al_minimo"}
		return {"ok": true}
	if accion == "ceder" or accion == "mantener":
		return {"ok": true} if not demanda_pendiente().is_empty() else {"ok": false, "razon": "lpd_sin_demanda"}
	return {"ok": true} if accion == "votar" else {"ok": false, "razon": "lpd_accion_invalida"}


func decidir(accion: String, a: String = "", b: String = "") -> Dictionary:
	## Ejecuta una acción del debate y la registra («ext», módulo «lpd»). {ok, ...} o {ok:false, razon} sin cambiar nada.
	var v := verificar(accion, a, b)
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": "lpd", "accion": accion, "a": a, "b": b})
	return _aplicar(accion, a, b)


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo lpd.
	if bool(verificar(String(ent["accion"]), String(ent["a"]), String(ent["b"]))["ok"]):
		_aplicar(String(ent["accion"]), String(ent["a"]), String(ent["b"]))


func _guardar(anio: int, r: Dictionary) -> void:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if not _m.estado.extra.has("lpd"):
		_m.estado.extra["lpd"] = {"anios": {}}
	_m.estado.extra["lpd"]["anios"][str(anio)] = r


func _mover(r: Dictionary, hacia: String, desde: String, puntos: int) -> void:
	var minimo := int(_cfg()["minimo_partida"])
	var n := mini(puntos, int(r["reparto"][desde]) - minimo)
	if n > 0:
		r["reparto"][desde] = int(r["reparto"][desde]) - n
		r["reparto"][hacia] = int(r["reparto"][hacia]) + n


func _mayor(r: Dictionary, salvo: String) -> String:
	var mejor := ""
	for id in _cfg()["orden"]:
		if String(id) != salvo and (mejor == "" or int(r["reparto"][id]) > int(r["reparto"][mejor])):
			mejor = String(id)
	return mejor


func _efectos(lista: Array, factor: float) -> void:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	for ef in lista:
		var e2 := {"ind": ef["ind"], "delta": float(ef["delta"]) * factor}
		if String(ef["ind"]) == "aprobacion":
			e2["alcance"] = "nacional"
		_m.fx.aplicar_efecto(e2, 1.0, "")


func _aplicar(accion: String, a: String, b: String) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var c := _cfg()
	var anio := int(_m.mod.ley_presupuestos.ventana()["anio"])
	if accion == "abrir":
		_guardar(anio, {"orientacion": a, "modo": b, "reparto": reparto_de(b, a), "apoyo": 0.0, "semana_ini": _m.eventos.semana_abs(), "resp": {}, "votada": false})
		_m.estado.registrar_accion("debate_presupuestos", {"anio": anio, "accion": accion, "orientacion": a, "modo": b})
		return {"ok": true, "anio": anio}
	var r: Dictionary = registro(anio).duplicate(true)
	if accion == "mover":
		_mover(r, a, b, int(c["paso"]))
	elif accion == "ceder" or accion == "mantener":
		var d := demanda_pendiente()
		var op: Dictionary = d[accion]
		var mv := int(op.get("mover", 0))
		if mv > 0:
			_mover(r, String(d["partida"]), _mayor(r, String(d["partida"])), mv)
		elif mv < 0:
			_mover(r, "resto", String(d["partida"]), -mv)
		r["apoyo"] = clampf(float(r["apoyo"]) + float(op["apoyo"]), float(c["apoyo_min"]), float(c["apoyo_max"]))
		r["resp"][str(_m.eventos.semana_abs())] = accion
		_efectos(op["efectos"], 1.0)
		_m.estado.registrar_accion("debate_presupuestos", {"anio": anio, "accion": accion, "titular": d["titular"]})
	elif accion == "votar":
		_guardar(anio, r)
		return _votar(anio)
	_guardar(anio, r)
	return {"ok": true, "anio": anio}


func _votar(anio: int) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var c := _cfg()
	var r: Dictionary = registro(anio).duplicate(true)
	r["votada"] = true
	_guardar(anio, r)
	var res := _m.mod.ley_presupuestos.aplicar(anio, String(r["orientacion"]), float(r["apoyo"]))
	for id in c["orden"]:  # rige aunque el Congreso no la despache (Art. 67 CPR): el reparto se aplica igual
		_efectos(c["partidas"][id]["efectos_por_punto"], float(int(r["reparto"][id]) - int(c["partidas"][id]["base"])))
	return res


func amanecer() -> void:
	## Si el plazo llega a su última semana (o ya cerró) con el debate abierto, el Congreso vota solo.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if not _m.estado.extra.has("lpd") or _m.estado.etapa != "gobierno":
		return
	var v := _m.mod.ley_presupuestos.ventana()
	for k in _anios().keys():
		if abierto(int(k)) and (not bool(v["abierta"]) or int(v["anio"]) != int(k) or int(v["semanas_restantes"]) == 0):
			_votar(int(k))
