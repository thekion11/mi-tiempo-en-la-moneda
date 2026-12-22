class_name PuntoPrensa
extends RefCounted
## Punto de prensa con preguntas (ronda 13, «Súmalas todas», dueño, 16-dic-2026: «Punto de prensa con preguntas: respondes a periodistas
## eligiendo entre respuestas, con riesgo de frases que se viralizan»). En gobierno, cada pocas semanas y por un movimiento, citas a la
## prensa: 2 a 4 periodistas de los medios ficticios (leyes.json › prensa › medios, cada uno con su periodista del elenco) preguntan por lo
## que pasó esta semana y la anterior (HechosPrensa: escándalos, crisis, leyes, obras, traspiés, anuncios incumplidos de la Cuenta
## Pública…; sin hechos, por la aprobación o la economía). Cada pregunta se responde con datos, una evasiva, una frase para el titular o
## un contraataque a la prensa: suman o restan aprobación según la postura del medio y cambian la relación con el periodista. La frase y
## el contraataque pueden salir mal: la frase se recorta y se viraliza; el traspié queda en el registro como el de la vocería, así que
## la tendencia del muro de la semana siguiente y los titulares de la prensa lo recogen (TendenciaRedes, HechosPrensa). Cifras en
## leyes.json › discursos › punto_prensa; textos en data/prensa.json › discursos.
## Ronda 14 (22-dic-2026): también pregunta por los anuncios de la Cuenta Pública que están por vencer, y cada anuncio incumplido
## sube el riesgo de que la frase o el contraataque se recorten (lo que anuncias se recuerda y se cobra).
## Estado: estado.extra["punto"] = {ult, cur: {s, p: [{t, r, c, m, per}], r: [respuestas], v: índice viral o -1, d}}. Abrir y cada
## respuesta son entradas «ext» (módulo «punto»); el azar es propio (Huella de la semilla, la semana y la pregunta).

const _NADA := {}
const GENERICOS := ["aprobacion", "economia"]
var _ref: WeakRef


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


var _cfg_c: Dictionary = {}


func cfg() -> Dictionary:
	## leyes.json › discursos › punto_prensa ({} si no hay sección o está apagada).
	if _cfg_c.is_empty():
		var s: Dictionary = (_ref.get_ref() as MotorTurno).catalogo_leyes.get("discursos", _NADA)
		if bool(s.get("activo", false)):
			_cfg_c = s.get("punto_prensa", _NADA)
	return _cfg_c


func activo() -> bool:
	## ¿Hay punto de prensa en esta partida? (necesita la prensa con sus medios).
	var _m: MotorTurno = _ref.get_ref()
	return not cfg().is_empty() and not _m.mod.prensa.cfg().is_empty()


func _st() -> Dictionary:
	var e := (_ref.get_ref() as MotorTurno).estado
	if not e.extra.has("punto"):
		e.extra["punto"] = {"ult": -1000, "cur": {}}
	return e.extra["punto"]


func actual() -> Dictionary:
	## Punto de prensa abierto esta semana: {s, p, r, v, d} ({} si no hay).
	var _m: MotorTurno = _ref.get_ref()
	if not _m.estado.extra.has("punto"):
		return _NADA
	var c: Dictionary = _st()["cur"]
	return c if not c.is_empty() and int(c["s"]) == _m.eventos.semana_abs() else _NADA


func pendiente() -> int:
	## Índice de la próxima pregunta sin responder del punto abierto (-1 si no hay punto o ya se respondió todo).
	var c := actual()
	if c.is_empty():
		return -1
	return (c["r"] as Array).find("")


func espera() -> int:
	## Semanas que faltan para poder citar otro punto de prensa (0 = ya se puede).
	var _m: MotorTurno = _ref.get_ref()
	var ult := int(_st()["ult"]) if _m.estado.extra.has("punto") else -1000
	return maxi(0, ult + int(cfg().get("semanas_espera", 0)) - _m.eventos.semana_abs())


func verificar() -> Dictionary:
	## ¿Se puede citar un punto de prensa ahora? {ok, costo} o {ok: false, razon[, semanas]}.
	var _m: MotorTurno = _ref.get_ref()
	if not activo():
		return {"ok": false, "razon": "punto_inactivo"}
	if _m.estado.etapa != "gobierno":
		return {"ok": false, "razon": "mundo_fuera_de_etapa"}
	if not actual().is_empty():
		return {"ok": false, "razon": "punto_abierto"}
	if espera() > 0:
		return {"ok": false, "razon": "punto_espera", "semanas": espera()}
	var costo := int(cfg()["costo_movimientos"])
	if _m.estado.pa_actual < costo:
		return {"ok": false, "razon": "pa_insuficiente", "costo": costo}
	return {"ok": true, "costo": costo}


func temas_semana() -> Array[Dictionary]:
	## Temas posibles de las preguntas, de más a menos peso: [{t, r, c}] con los hechos de esta semana y la anterior (HechosPrensa) y los
	## anuncios incumplidos de la Cuenta Pública; si faltan, la aprobación y la economía. Solo lectura.
	var _m: MotorTurno = _ref.get_ref()
	var c := cfg()
	var temas: Dictionary = c["temas"]
	var reg := _m.estado.registro_acciones
	var desde := reg.size()
	var tope := _m.estado.turno_actual - int(c["semanas_atras"])
	while desde > 0 and int(reg[desde - 1]["turno"]) >= tope:
		desde -= 1
	var lista: Array = []
	var i := 0
	for h in HechosPrensa.leer(_m, desde, {}):
		if temas.has(String(h["tipo"])):
			lista.append([float(temas[h["tipo"]]["peso"]), i, {"t": String(h["tipo"]), "r": String(h["ref"]), "c": String(h["cat"])}])
			i += 1
	for j in range(desde, reg.size()):
		var a: Dictionary = reg[j]
		if String(a["tipo"]) == "anuncio_cuenta" and not bool(a["detalle"]["cumplido"]):
			lista.append([float(temas["anuncio_incumplido"]["peso"]), i, {"t": "anuncio_incumplido", "r": String(a["detalle"]["nombre"]), "c": ""}])
			i += 1
	if _m.mod.cuenta.activo():  # ronda 14: lo anunciado que está por vencer también se pregunta
		for k in _m.mod.cuenta.por_vencer(int(c["aviso_anuncio_semanas"])):
			lista.append([float(temas["anuncio_pendiente"]["peso"]), i, {"t": "anuncio_pendiente", "r": String(k["nombre"]), "c": ""}])
			i += 1
	lista.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] or (a[0] == b[0] and a[1] < b[1]))
	var res: Array[Dictionary] = []
	for x in lista:
		res.append(x[2])
	for g in GENERICOS:
		res.append({"t": g, "r": "", "c": "economia" if g == "economia" else ""})
	return res


func _medio_para(_m: MotorTurno, tema: Dictionary, usados: Dictionary, sal: int) -> Dictionary:
	## El medio con periodista que más se interesa por el tema y aún no pregunta (desempate por la semilla).
	var mejor: Dictionary = _NADA
	var puntos := -1.0
	for md in _m.mod.prensa.cfg()["medios"]:
		if String(md.get("personaje", "")) == "" or usados.has(String(md["id"])):
			continue
		var it: Dictionary = md.get("interes", _NADA)
		var p := float(it.get(String(tema["t"]), 1.0)) * float(it.get("cat:" + String(tema["c"]), 1.0))
		p += 0.1 * float(Huella.fnv32("%d:%d:punto_medio:%s" % [_m.estado.semilla, sal, md["id"]]) % 10000) / 10000.0  # desempate
		if p > puntos:
			puntos = p
			mejor = md
	return mejor


func preguntas() -> Array[Dictionary]:
	## Las preguntas que traería un punto de prensa ahora: [{t, r, c, m (medio), per (periodista)}] (entre preguntas_min y preguntas_max:
	## una por hecho de peso, sin repetir medio). Solo lectura: abrir() las fija.
	var _m: MotorTurno = _ref.get_ref()
	var c := cfg()
	var res: Array[Dictionary] = []
	var temas := temas_semana()
	var reales := temas.size() - GENERICOS.size()
	var n := clampi(reales, int(c["preguntas_min"]), int(c["preguntas_max"]))
	var usados := {}
	var sem := _m.eventos.semana_abs()
	for t in temas:
		if res.size() >= n:
			break
		var md := _medio_para(_m, t, usados, sem * 7 + res.size())
		if md.is_empty():
			break
		usados[String(md["id"])] = true
		var q: Dictionary = t.duplicate()
		q["m"] = String(md["id"])
		q["per"] = String(md["personaje"])
		res.append(q)
	return res


func abrir() -> Dictionary:
	## Cita el punto de prensa: cobra el movimiento y fija las preguntas. {ok, preguntas} o {ok: false, razon}.
	var v := verificar()
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": "punto", "accion": "abrir", "a": "", "b": ""})
	return _abrir(v)


func _abrir(v: Dictionary) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var s := _st()
	var sem := _m.eventos.semana_abs()
	_m.estado.pa_actual -= int(v["costo"])
	var ps := preguntas()
	var rs: Array = []
	rs.resize(ps.size())
	rs.fill("")
	s["ult"] = sem
	s["cur"] = {"s": sem, "p": ps, "r": rs, "v": -1, "d": 0.0}
	_m.estado.registrar_accion("punto_prensa", {"n": ps.size()}, true)
	return {"ok": true, "preguntas": ps}


func respuesta(id: String) -> Dictionary:
	## Datos de una forma de responder ({} si no existe).
	for r in cfg().get("respuestas", []):
		if String(r["id"]) == id:
			return r
	return _NADA


func vista(i: int, resp: String) -> Dictionary:
	## Lo que se espera de responder la pregunta `i` con `resp`: {ok, aprob, riesgo, mal, relacion, postura} o {ok: false, razon}.
	var _m: MotorTurno = _ref.get_ref()
	var cur := actual()
	var r := respuesta(resp)
	if cur.is_empty() or r.is_empty() or i < 0 or i >= (cur["p"] as Array).size():
		return {"ok": false, "razon": "punto_invalido"}
	var c := cfg()
	var q: Dictionary = cur["p"][i]
	var post := _m.mod.prensa.postura(_m.mod.prensa.medio(String(q["m"])))
	var riesgo := float(r["riesgo"])
	if riesgo > 0.0:
		riesgo += float(c["temas"].get(String(q["t"]), _NADA).get("riesgo", 0.0)) + float(c["riesgo_por_hostilidad"]) * maxf(0.0, -post)
		if _m.estado.ind("aprobacion") < float(c["umbral_credibilidad"]):
			riesgo += float(c["riesgo_extra_baja_credibilidad"])
		if _m.mod.cuenta.activo():  # ronda 14: cada anuncio incumplido de la Cuenta Pública hace que la prensa te lea con más malicia
			riesgo += minf(float(c["tope_riesgo_incumplidos"]), float(c["riesgo_por_incumplido"]) * _m.mod.cuenta.incumplidos())
	return {"ok": true, "aprob": float(r["aprob"]) + float(r["por_postura"]) * post, "riesgo": clampf(riesgo, 0.0, 1.0), "mal": float(r["mal"]),
		"relacion": float(r["relacion"]), "postura": post}


func responder(i: int, resp: String) -> Dictionary:
	## Responde la pregunta `i` (la próxima sin responder). {ok, viral, delta, relacion, fin} o {ok: false, razon} sin cambiar nada.
	if i != pendiente():
		return {"ok": false, "razon": "punto_invalido"}
	var vi := vista(i, resp)
	if not bool(vi["ok"]):
		return vi
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": "punto", "accion": "responder", "a": str(i), "b": resp})
	return _responder(i, resp, vi)


func _responder(i: int, resp: String, vi: Dictionary) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var e := _m.estado
	var c := cfg()
	var cur := actual()
	var q: Dictionary = cur["p"][i]
	var h := Huella.fnv32("%d:%d:punto:%d:%s" % [e.semilla, int(cur["s"]), i, resp])
	var viral := float(vi["riesgo"]) > 0.0 and float(h % 10000) / 10000.0 < float(vi["riesgo"])
	var d := float(vi["mal"]) if viral else float(vi["aprob"])
	var tope := float(c["tope_aprobacion"])
	d = clampf(d, -tope - float(cur["d"]), tope - float(cur["d"]))
	cur["r"][i] = resp
	cur["d"] = float(cur["d"]) + d
	var texto := String(c["texto_motivo"])
	if d != 0.0:
		_m.fx.sumar_ind("aprobacion", d, texto)
	for ef in respuesta(resp)["efectos"]:
		_m.fx.sumar_ind(String(ef["ind"]), float(ef["delta"]), texto)
	var rel := float(vi["relacion"]) - (float(c["relacion_viral"]) if viral else 0.0)  # la frase recortada molesta también al que la publicó
	var sc := SectoresCadena.cfg(_m)
	if rel != 0.0 and not sc.is_empty() and _m.mod.profundidad.activo():
		_m.mod.profundidad.hechos(String(q["per"]), [[String(sc["hecho_a_favor"] if rel > 0.0 else sc["hecho_en_contra"]), absf(rel), "su punto de prensa"]])
	if viral and int(cur["v"]) < 0:
		cur["v"] = i
		e.registrar_accion("voceria", {"tipo": "punto_prensa", "mal": true}, true)  # el traspié lo recogen la tendencia del muro y la prensa
	return {"ok": true, "viral": viral, "delta": d, "relacion": rel, "fin": pendiente() < 0, "pregunta": q}


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo «punto».
	if String(ent["accion"]) == "abrir":
		var v := verificar()
		if bool(v["ok"]):
			_abrir(v)
	elif String(ent["accion"]) == "responder":
		var i := int(String(ent["a"]))
		if i == pendiente():
			var vi := vista(i, String(ent["b"]))
			if bool(vi["ok"]):
				_responder(i, String(ent["b"]), vi)
