class_name VozCiudadana
extends RefCounted
## Voz ciudadana (dueño, 23-dic-2026: «que los ciudadanos hagan exigencias directas, incluso nombres de lugares, o otras cosas ambiguas, opinar
## sobre contingencias»; docs/DECISIONES.md §VC). Llegan cartas de vecinos (exigencias concretas, lugares sin nombre y cartas ambiguas) y los
## medios piden tu opinión. Los compromisos vencen, tus opiniones se comparan con lo que juegas y todo mueve «tu palabra» (0 a 100), que
## multiplica la aprobación que ganas aquí. No es un evento de pantalla ni gasta fichas del ritmo. Datos: data/voz_ciudadana.json (leyes ›
## voz_ciudadana). Decisiones: entrada «ext» (módulo «ciudadanos»). Azar propio (semilla + semana): no gasta m.rng.
## Estado: estado.extra["ciudadanos"] = {c: ciclo, off, pal, n: exigencias recibidas, px / pc: semana de la próxima exigencia / contingencia,
## ab: [{t: grupo, id, sem, vence, av: averiguada}], comp: [{id, sem, vence, pos}], vis: {id: semana}, op: {id: {p: postura, sem, pos, cam,
## cer}}, nom: [{id, nombre, propio, ok, sem}], h: [{t, id, r: resultado, k, sem}] (las últimas historial_max), cur: cursor del registro}.

const MODULO := "ciudadanos"
const GRUPOS := ["concretas", "ambiguas", "nombres"]
const NOTICIAS := ["cumplido", "incumplido", "coherente", "contradiccion", "silencio"]  # llegan solas, sin que toques nada
const _NADA := {}
const _PARES := [["regional", "aprobacion"], ["nacional", "aprobacion"], ["fiscal", "fiscal"], ["capital", "capital"]]  # efecto → indicador

var _ref: WeakRef
var _con_tema := {}  # caché de los datos: cartas que tocan alguna contingencia (las demás no se comparan)
var _leidas := {}  # noticias ya vistas en esta sesión (fuera del guardado)


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func cfg() -> Dictionary:
	## data/voz_ciudadana.json, dentro de leyes ({} si no existe: el módulo queda apagado).
	return (_ref.get_ref() as MotorTurno).catalogo_leyes.get("voz_ciudadana", _NADA)


func estado() -> Dictionary:
	## Solo lectura; {} si todavía no hay.
	return (_ref.get_ref() as MotorTurno).estado.extra.get(MODULO, _NADA)


func activo() -> bool:
	## ¿Llegan cartas en esta partida? (en gobierno y con el calendario de hoy: no en los gobiernos de época)
	var s := estado()
	return (_ref.get_ref() as MotorTurno).estado.etapa == "gobierno" and not s.is_empty() and not bool(s["off"])


func azar(sal: String) -> float:
	## Azar propio de 0 a 1 con la semilla y `sal`.
	return float(Huella.fnv32("%d:%s:%s" % [(_ref.get_ref() as MotorTurno).estado.semilla, MODULO, sal]) % 10000) / 10000.0


func palabra() -> float:
	## Tu palabra, de 0 a 100.
	return float(estado().get("pal", 0.0))


func tramo() -> String:
	## «baja», «media» o «alta» según tu palabra.
	var c: Dictionary = cfg()["reglas"]["palabra"]
	return "baja" if palabra() < float(c["baja"]) else ("alta" if palabra() >= float(c["alta"]) else "media")


func ficha(t: String, id: String) -> Dictionary:
	## Los datos de una carta o contingencia.
	return cfg()[t][id]


func abiertas() -> Array[Dictionary]:
	## Lo que espera respuesta, lo que vence antes primero: [{t, id, sem, vence, av, quedan, datos}].
	var res: Array[Dictionary] = []
	if not (estado().get("ab", []) as Array).is_empty() and activo():
		var sem := (_ref.get_ref() as MotorTurno).eventos.semana_abs()
		for x in estado()["ab"]:
			var y: Dictionary = (x as Dictionary).duplicate()
			y.merge({"quedan": int(y["vence"]) - sem, "datos": ficha(String(y["t"]), String(y["id"]))})
			res.append(y)
	res.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return int(p["vence"]) < int(q["vence"]) or (int(p["vence"]) == int(q["vence"]) and String(p["id"]) < String(q["id"])))
	return res


func compromisos() -> Array[Dictionary]:
	## Los compromisos vigentes: [{id, sem, vence, quedan, datos}].
	var res: Array[Dictionary] = []
	for x in estado().get("comp", []):
		var y: Dictionary = (x as Dictionary).duplicate()
		y["quedan"] = int(y["vence"]) - (_ref.get_ref() as MotorTurno).eventos.semana_abs()
		y["datos"] = ficha("concretas", String(y["id"]))
		res.append(y)
	return res


func opiniones() -> Array[Dictionary]:
	## Tus posturas a favor o en contra que todavía se pueden comparar con una carta: [{id, p, sem, cam, hace, datos}], la más nueva primero.
	var res: Array[Dictionary] = []
	var ahora := (_ref.get_ref() as MotorTurno).eventos.semana_abs()
	for id in estado().get("op", {}):
		var o: Dictionary = estado()["op"][id]
		if _viva(o, String(id), ahora):
			res.append({"id": String(id), "p": o["p"], "sem": o["sem"], "cam": o["cam"], "hace": ahora - int(o["sem"]), "datos": ficha("contingencias", String(id))})
	res.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return int(p["sem"]) > int(q["sem"]) or (int(p["sem"]) == int(q["sem"]) and String(p["id"]) < String(q["id"])))
	return res


func _viva(o: Dictionary, id: String, sem: int) -> bool:
	return not bool(o["cer"]) and String(o["p"]) in ["favor", "contra"] and sem - int(o["sem"]) <= int(cfg()["reglas"]["contingencias"]["memoria_semanas"]) \
			and not (ficha("contingencias", id)["cartas_a_favor"] as Array).is_empty()


func amanecer() -> void:
	## Cada semana de gobierno: vence lo que no respondiste, se comparan tus dichos con las cartas nuevas y, si toca, llega algo.
	var _m: MotorTurno = _ref.get_ref()
	var c := cfg()
	if c.is_empty() or _m.estado.etapa != "gobierno":
		return
	var s: Dictionary = _m.estado.extra.get(MODULO, _NADA)
	var sem := _m.eventos.semana_abs()
	if s.is_empty() or int(s["c"]) != _m.estado.ciclo:
		s = _nuevo(_m, c["reglas"], s, sem)
	if bool(s["off"]):
		return
	var pr: Dictionary = c["reglas"]["palabra"]
	s["pal"] = float(s["pal"]) + (float(pr["inicial"]) - float(s["pal"])) * float(pr["deriva_semanal"])  # la gente olvida, lo bueno y lo malo
	if not (s["ab"] as Array).is_empty():
		for x in (s["ab"] as Array).duplicate():
			if sem >= int(x["vence"]):
				_silencio(_m, s, x, sem)
	_mirar_cartas(_m, s, sem)
	if sem >= int(s["px"]):
		_llega_exigencia(_m, c, s, sem)
	if sem >= int(s["pc"]):
		_llega_contingencia(_m, c, s, sem)


func _nuevo(_m: MotorTurno, r: Dictionary, viejo: Dictionary, sem: int) -> Dictionary:
	## Estado del gobierno que empieza: tu palabra, los nombres que pusiste y lo ya visto siguen contigo; lo pendiente no.
	var s := {"c": _m.estado.ciclo, "off": not bool(r["activo"]) or EscenarioCalendario.otro_tiempo(_m.estado.partido.get("escenario")),
		"pal": float(viejo.get("pal", r["palabra"]["inicial"])), "n": int(viejo.get("n", 0)), "px": sem + int(r["exigencias"]["semana_min"]) - 1,
		"pc": sem + int(r["contingencias"]["semana_min"]) - 1, "ab": [], "comp": [], "vis": viejo.get("vis", {}), "op": {}, "nom": viejo.get("nom", []),
		"h": [], "cur": 0}
	_m.estado.extra[MODULO] = s
	return s


func _silencio(_m: MotorTurno, s: Dictionary, x: Dictionary, sem: int) -> void:
	var t := String(x["t"])
	(s["ab"] as Array).erase(x)
	_efecto(_m, s, cfg()["reglas"]["exigencias" if t == "concretas" else t]["silencio"], t, String(x["id"]))
	_anotar(_m, s, t, String(x["id"]), "silencio", -1, sem)


func _mirar_cartas(_m: MotorTurno, s: Dictionary, sem: int) -> void:
	## Compara los compromisos y las opiniones con las cartas que jugaste desde la última vez.
	var reg := _m.estado.registro_acciones
	var desde := int(s["cur"]) if int(s["cur"]) <= reg.size() else 0
	s["cur"] = reg.size()
	if (s["comp"] as Array).is_empty() and (s["op"] as Dictionary).is_empty():
		return
	var pc := _m.mod.reg_idx.posiciones(reg, "carta")
	if _con_tema.is_empty():
		for d in (cfg()["contingencias"] as Dictionary).values():
			for cid in d["cartas_a_favor"]:
				_con_tema[String(cid)] = true
	for k in range(IndiceRegistro.desde_pos(pc, desde), pc.size()):
		var cid := String(reg[pc[k]]["detalle"]["id"])
		if not (s["comp"] as Array).is_empty():
			_cumple(_m, s, reg[pc[k]]["detalle"], int(pc[k]), sem)
		if _con_tema.has(cid):
			_recuerda(_m, s, cid, int(pc[k]), sem)
	for x in (s["comp"] as Array).duplicate():
		if sem >= int(x["vence"]):
			(s["comp"] as Array).erase(x)
			_efecto(_m, s, cfg()["reglas"]["exigencias"]["incumplido"], "concretas", String(x["id"]))
			_anotar(_m, s, "concretas", String(x["id"]), "incumplido", -1, sem)


func _cumple(_m: MotorTurno, s: Dictionary, jugada: Dictionary, pos: int, sem: int) -> void:
	for x in s["comp"]:  # una carta cumple un solo compromiso: el más antiguo de esa área; si es regional, tiene que ser en su región
		var f := ficha("concretas", String(x["id"]))
		if pos >= int(x["pos"]) and f["categoria"] == _m._cartas_por_id.get(jugada["id"], _NADA).get("categoria", "") and VozCiudadanaLectura.sirve(_m, jugada, f["region"]):
			(s["comp"] as Array).erase(x)
			_efecto(_m, s, cfg()["reglas"]["exigencias"]["cumplido"], "concretas", String(x["id"]))
			_anotar(_m, s, "concretas", String(x["id"]), "cumplido", -1, sem)
			return


func _recuerda(_m: MotorTurno, s: Dictionary, cid: String, pos: int, sem: int) -> void:
	for id in s["op"]:
		var o: Dictionary = s["op"][id]
		if pos >= int(o["pos"]) and (ficha("contingencias", String(id))["cartas_a_favor"] as Array).has(cid) and _viva(o, String(id), sem):
			o["cer"] = true  # una vez por tema
			var r := "coherente" if String(o["p"]) == "favor" else "contradiccion"
			_efecto(_m, s, cfg()["reglas"]["contingencias"][r], "contingencias", String(id))
			_anotar(_m, s, "contingencias", String(id), r, sem - int(o["sem"]), sem)


func _cerrando(_m: MotorTurno) -> bool:
	return _m.estado.turno_actual > int(_m.catalogo_leyes["hemiciclo"]["duracion_mandato_dias"]) / int(_m.catalogo_leyes["hemiciclo"]["dias_por_turno"]) - int(cfg()["reglas"]["cierre_semanas"])


func _libres(_m: MotorTurno, s: Dictionary, grupo: Dictionary, espera: int, sem: int) -> Array[String]:
	var res: Array[String] = []
	var mes := _m.eventos.director.mes_actual()
	for id in grupo:
		var meses: Array = (grupo[id] as Dictionary).get("meses", [])
		if (not (s["vis"] as Dictionary).has(id) or sem - int(s["vis"][id]) >= espera) and (meses.is_empty() or meses.any(func(x: Variant) -> bool: return int(x) == mes)) \
				and VozCiudadanaLectura.a_la_vista(_m, grupo[id]):
			res.append(String(id))
	return res


func _llega_exigencia(_m: MotorTurno, c: Dictionary, s: Dictionary, sem: int) -> void:
	var r: Dictionary = c["reglas"]["exigencias"]
	s["px"] = sem + int(r["cada_semanas"])
	if _cerrando(_m) or (s["ab"] as Array).filter(func(x: Dictionary) -> bool: return String(x["t"]) != "contingencias").size() >= int(r["max_abiertas"]):
		return
	var turno: Array = r["turno_tipos"]
	var tipos: Array = [String(turno[int(s["n"]) % turno.size()])]
	tipos.append_array(GRUPOS.filter(func(g: String) -> bool: return g != String(tipos[0])))  # si ya viste todas las de su turno, otra clase
	for t in tipos:
		var ids := _libres(_m, s, c[t], int(r["sin_repetir_semanas"]), sem)
		if not ids.is_empty():
			s["n"] = int(s["n"]) + 1
			_abrir(_m, s, String(t), ids[int(azar("ex:%d" % sem) * float(ids.size()))], sem, int(r["plazo"]))
			return


func _llega_contingencia(_m: MotorTurno, c: Dictionary, s: Dictionary, sem: int) -> void:
	var r: Dictionary = c["reglas"]["contingencias"]
	s["pc"] = sem + int(r["cada_semanas"])
	var ids := _libres(_m, s, c["contingencias"], int(r["retorno_semanas"]), sem)
	if not _cerrando(_m) and not ids.is_empty():
		_abrir(_m, s, "contingencias", ids[int(azar("co:%d" % sem) * float(ids.size()))], sem, int(r["plazo"]))


func _abrir(_m: MotorTurno, s: Dictionary, t: String, id: String, sem: int, plazo: int) -> void:
	(s["ab"] as Array).append({"t": t, "id": id, "sem": sem, "vence": sem + plazo, "av": false})
	s["vis"][id] = sem
	_m.estado.registrar_accion(MODULO, {"fase": "llega", "t": t, "id": id}, true)


func _efecto(_m: MotorTurno, s: Dictionary, caso: Dictionary, t: String, id: String) -> void:
	## Aplica {efectos, palabra} de un resultado. La aprobación que ganas se multiplica por tu palabra; la que pierdes, no.
	var ef: Dictionary = caso.get("efectos", _NADA)
	var r: Dictionary = cfg()["reglas"]
	var mult := float(r["palabra"]["mult_base"]) + float(r["palabra"]["mult_por_punto"]) * float(s["pal"])
	_m.fx.causa_en_curso = String(r["texto_motivo"])
	for par in _PARES:
		var d := float(ef.get(par[0], 0.0))
		if d == 0.0:
			continue
		var e := {"ind": par[1], "delta": minf(d, float(r["contingencias"]["tope_nacional"])) if String(par[0]) == "nacional" else d}
		if String(par[1]) == "aprobacion":
			e["alcance"] = par[0]
		_m.fx.aplicar_efecto(e, mult if d > 0.0 and String(par[1]) == "aprobacion" else 1.0, String(ficha(t, id).get("region", "")))
	_m.fx.causa_en_curso = ""
	if ef.has("sectores"):
		SectoresCadena.mover(_m, ef["sectores"], "%s:%s" % [MODULO, id])
	s["pal"] = clampf(float(s["pal"]) + float(caso.get("palabra", 0.0)), 0.0, 100.0)


func _anotar(_m: MotorTurno, s: Dictionary, t: String, id: String, r: String, k: int, sem: int) -> void:
	var h: Array = s["h"]
	h.append({"t": t, "id": id, "r": r, "k": k, "sem": sem})
	if h.size() > int(cfg()["reglas"]["historial_max"]):
		h.pop_front()
	_m.estado.registrar_accion(MODULO, {"fase": r, "t": t, "id": id, "k": k}, true)


static func nombre_limpio(t: String, largo: int) -> String:
	## El nombre que escribiste, sin espacios de más; «» si es vacío, muy largo o tiene signos que no van en un letrero.
	var res := " ".join(t.split(" ", false))
	for ch in res:
		if ch.to_upper() == ch.to_lower() and not (ch.is_valid_int() or ch in " .'-°"):
			return ""
	return res if res.length() <= largo else ""


func revisar(accion: String, id: String, b: String = "") -> Dictionary:
	## ¿Se puede? {ok} o {ok: false, razon}. Acciones: resolver, comprometer, derivar, explicar (exigencia concreta), averiguar y elegir (carta
	## ambigua, `b` = opción), nombrar (`b` = opción o «=nombre propio»), votar, opinar (`b` = favor, contra, matiz o no_corresponde) y
	## cambiar (reconocer que cambiaste de opinión sobre el tema `id`).
	if not activo():
		return {"ok": false, "razon": "solo_en_gobierno"}
	var r: Dictionary = cfg()["reglas"]
	if accion == "cambiar":
		var o: Dictionary = (estado()["op"] as Dictionary).get(id, _NADA)
		if o.is_empty() or bool(o["cam"]) or not _viva(o, id, (_ref.get_ref() as MotorTurno).eventos.semana_abs()):
			return {"ok": false, "razon": "ciudadanos_sin_opinion"}
		return _mov(int(r["contingencias"]["cambiar"]["costo_mov"]))
	var x := _carta(id)
	if x.is_empty():
		return {"ok": false, "razon": "ciudadanos_cerrada"}
	var d := ficha(String(x["t"]), id)
	var n := (d.get("opciones", []) as Array).size()
	match "%s/%s" % [x["t"], accion]:
		"concretas/resolver":
			if float((_ref.get_ref() as MotorTurno).estado.indicadores.get("fiscal", 0.0)) < -float(r["exigencias"]["resolver"]["efectos"]["fiscal"]):
				return {"ok": false, "razon": "fiscal_insuficiente"}
			return _mov(int(r["exigencias"]["resolver"]["costo_mov"]))
		"concretas/comprometer":
			if (estado()["comp"] as Array).size() >= int(r["exigencias"]["comprometer"]["max_vigentes"]):
				return {"ok": false, "razon": "ciudadanos_muchos_compromisos"}
			return {"ok": true}
		"concretas/derivar", "concretas/explicar":
			return {"ok": true}
		"ambiguas/averiguar":
			return {"ok": false, "razon": "ciudadanos_cerrada"} if bool(x["av"]) else _mov(int(r["ambiguas"]["averiguar"]["costo_mov"]))
		"nombres/votar":
			return _mov(int(r["nombres"]["votar"]["costo_mov"]))
		"ambiguas/elegir", "nombres/nombrar":
			if String(x["t"]) == "nombres" and b.begins_with("="):
				return {"ok": true} if escribe_nombre() and nombre_limpio(b.substr(1), int(r["nombres"]["largo_max"])) != "" else {"ok": false, "razon": "ciudadanos_nombre"}
			return {"ok": true} if b.is_valid_int() and int(b) >= 0 and int(b) < n else {"ok": false, "razon": "opcion_invalida"}
		"contingencias/opinar":
			return {"ok": true} if (d["posturas"] as Dictionary).has(b) or b == "no_corresponde" else {"ok": false, "razon": "opcion_invalida"}
	return {"ok": false, "razon": "opcion_invalida"}


func escribe_nombre() -> bool:  # en el desafío de la semana no: el código que se comparte no lleva texto escrito por el jugador
	return not (_ref.get_ref() as MotorTurno).estado.partido.get("desafio") is Dictionary


func _mov(costo: int) -> Dictionary:
	return {"ok": true} if (_ref.get_ref() as MotorTurno).estado.pa_actual >= costo else {"ok": false, "razon": "pa_insuficiente"}


func _carta(id: String) -> Dictionary:
	var i := (estado()["ab"] as Array).map(func(x: Dictionary) -> String: return String(x["id"])).find(id)
	return _NADA if i < 0 else estado()["ab"][i]


func actuar(accion: String, id: String, b: String = "") -> Dictionary:
	## Tu respuesta (ver revisar): {ok, r: resultado, k: opción, ciegas, nombre, pal: cuánto cambió tu palabra} o {ok: false, razon}.
	var v := revisar(accion, id, b)
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": MODULO, "accion": accion, "a": id, "b": b})
	return _hacer(accion, id, b)


func reproducir(ent: Dictionary) -> void:
	## Replay de una respuesta.
	if bool(revisar(String(ent["accion"]), String(ent["a"]), String(ent["b"]))["ok"]):
		_hacer(String(ent["accion"]), String(ent["a"]), String(ent["b"]))


func _hacer(accion: String, id: String, b: String) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var s := estado()
	var r: Dictionary = cfg()["reglas"]
	var sem := _m.eventos.semana_abs()
	var antes := float(s["pal"])
	var res := {"ok": true, "r": accion, "k": int(b) if b.is_valid_int() else -1, "ciegas": false, "nombre": ""}
	if accion == "cambiar":
		var o: Dictionary = s["op"][id]
		_m.estado.pa_actual -= int(r["contingencias"]["cambiar"]["costo_mov"])
		o.merge({"p": "contra" if String(o["p"]) == "favor" else "favor", "sem": sem, "cam": true, "pos": _m.estado.registro_acciones.size()}, true)
		_efecto(_m, s, r["contingencias"]["cambiar"], "contingencias", id)
		_anotar(_m, s, "contingencias", id, "cambio", -1, sem)
		res["pal"] = float(s["pal"]) - antes
		return res
	var x := _carta(id)
	if accion == "averiguar":
		_m.estado.pa_actual -= int(r["ambiguas"]["averiguar"]["costo_mov"])
		x["av"] = true
		_efecto(_m, s, r["ambiguas"]["averiguar"], "ambiguas", id)
		res["pal"] = float(s["pal"]) - antes
		return res
	(s["ab"] as Array).erase(x)
	match String(x["t"]):
		"concretas":
			_responder(_m, s, r["exigencias"], accion, id, res, sem)
		"ambiguas":
			_efecto(_m, s, {"efectos": ficha("ambiguas", id)["opciones"][int(b)]["efectos"]}, "ambiguas", id)
			res["ciegas"] = not bool(x["av"]) and azar("ciegas:%s:%d" % [id, sem]) < float(r["ambiguas"]["a_ciegas"]["prob"])
			if bool(res["ciegas"]):
				_efecto(_m, s, r["ambiguas"]["a_ciegas"], "ambiguas", id)
		"nombres":
			_nombrar(_m, s, r["nombres"], id, b, res, sem)
		"contingencias":
			_opinar(_m, s, r["contingencias"], id, b, res, sem)
	_anotar(_m, s, String(x["t"]), id, String(res["r"]), int(res["k"]), sem)
	res["pal"] = float(s["pal"]) - antes
	return res


func _responder(_m: MotorTurno, s: Dictionary, r: Dictionary, accion: String, id: String, res: Dictionary, sem: int) -> void:
	if accion == "derivar":
		res["r"] = "derivar_bien" if String(ficha("concretas", id)["quien"]) == "municipio" else "derivar_mal"
	elif accion == "comprometer":
		(s["comp"] as Array).append({"id": id, "sem": sem, "vence": sem + int(r["comprometer"]["plazo_semanas"]), "pos": _m.estado.registro_acciones.size()})
	elif accion == "resolver":
		_m.estado.pa_actual -= int(r["resolver"]["costo_mov"])
	_efecto(_m, s, r[res["r"]], "concretas", id)


func _nombrar(_m: MotorTurno, s: Dictionary, r: Dictionary, id: String, b: String, res: Dictionary, sem: int) -> void:
	## El nombre lo decide quien tiene la facultad (concejo, directorio o ministerio); si votan los vecinos, se respeta siempre.
	var d := ficha("nombres", id)
	if String(res["r"]) == "votar":
		_m.estado.pa_actual -= int(r["votar"]["costo_mov"])
		var gusta := (d["opciones"] as Array).map(func(o: Dictionary) -> float: return float((o["efectos"] as Dictionary).get("regional", 0.0)))
		var g := gusta.find(gusta.max())
		res["k"] = g
		_efecto(_m, s, r["votar"], "nombres", id)
		(s["nom"] as Array).append({"id": id, "k": g, "nombre": "", "sem": sem})
		return
	if azar("nombre:%s:%d" % [id, sem]) >= float(r["prob_acepta"][d["decide"]]) + float(r["prob_por_palabra"]) * float(s["pal"]):
		res["r"] = "rechazado"
		_efecto(_m, s, r["rechazo"], "nombres", id)
		return
	if b.begins_with("="):
		res["nombre"] = nombre_limpio(b.substr(1), int(r["largo_max"]))
		_efecto(_m, s, r["propio"], "nombres", id)
	else:
		_efecto(_m, s, {"efectos": d["opciones"][int(b)]["efectos"]}, "nombres", id)
	(s["nom"] as Array).append({"id": id, "k": int(res["k"]), "nombre": res["nombre"], "sem": sem})


func _opinar(_m: MotorTurno, s: Dictionary, r: Dictionary, id: String, b: String, res: Dictionary, sem: int) -> void:
	var d := ficha("contingencias", id)
	res["r"] = b
	if b == "no_corresponde":
		_efecto(_m, s, r["no_corresponde"][d["tipo"]], "contingencias", id)
		return
	var vieja: Dictionary = (s["op"] as Dictionary).get(id, _NADA)
	_efecto(_m, s, {"efectos": d["posturas"][b]["efectos"]}, "contingencias", id)
	if String(d["tipo"]) == "tribunales" and b != "matiz":
		_efecto(_m, s, r["tribunales_opinar"], "contingencias", id)
	if not vieja.is_empty() and b != "matiz" and String(vieja["p"]) != "matiz" and String(vieja["p"]) != b:
		_efecto(_m, s, r["cambiar"], "contingencias", id)  # la segunda vez dijiste lo contrario, y alguien guardó la primera
		res["cambio"] = true
	s["op"][id] = {"p": b, "sem": sem, "pos": _m.estado.registro_acciones.size(), "cam": false, "cer": false}


func noticias() -> Array[Dictionary]:
	## Lo que pasó solo esta semana (compromisos, contradicciones, silencios) y todavía no abres.
	var res: Array[Dictionary] = []
	if activo():
		var sem := (_ref.get_ref() as MotorTurno).eventos.semana_abs()
		for x in estado()["h"]:
			if int(x["sem"]) >= sem - 1 and NOTICIAS.has(String(x["r"])) and not _leidas.has(_clave(x)):
				res.append(x)
	return res


func leer() -> void:
	## La persona abrió el panel: las noticias dejan de contar.
	for x in noticias():
		_leidas[_clave(x)] = true


static func _clave(x: Dictionary) -> String:
	return "%s:%s:%d" % [x["id"], x["r"], int(x["sem"])]
