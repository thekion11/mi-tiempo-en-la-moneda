class_name DebateTelevisado
extends RefCounted
## Debates televisados (dueño, 14-dic-2026: «Cadena nacional y debates»). En la campaña, el debate presidencial de la franja pasa a ser un
## cara a cara con el candidato rival (ficticio); en gobierno, un líder de la oposición del elenco ampliado te desafía antes de las
## elecciones de mitad de mandato o cuando presentas al Congreso una ley de tu programa. Tres rondas: la moderadora pregunta, el rival
## ataca con un estilo (cifras, emoción, golpe personal o promesa fácil; su rasgo lo inclina a uno) y tú respondes con un tono (datos,
## empatía, contraataque o mano tendida). La matriz de leyes.json › cadena_debates › debate premia leer el ataque; restan la competencia
## del rival y tu baja credibilidad, y suma tu buena relación con él. El total decide: ganado, parejo o perdido (aprobación, prensa, tu
## partido e indicadores según el motivo). Tus tonos mueven además tu relación con el rival y con los sectores. Si dejas pasar el plazo
## sin presentarte, es silla vacía; rechazarlo cuesta menos.
## Desde el 23-dic-2026, una o dos rondas preguntan por lo que hiciste en la partida (sim/debate_memoria.gd), dos buenas respuestas seguidas
## suman un poco más y el público se inclina según los puntos.
## Estado: estado.extra["debate"] = {pend: {id, motivo, ref, rival, temas, sem, vence, ronda, pts, tonos, etapa[, mem, racha]}, hechos: {}, ult_proy, cur, usados}.
## Cada respuesta o rechazo es una entrada «ext» (módulo «debate»); el azar es propio (Huella): el replay da lo mismo.

var _ref: WeakRef
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


var _cfg_c: Dictionary = {}


func cfg() -> Dictionary:
	## leyes.json › cadena_debates › debate ({} si no hay sección o está apagada).
	if _cfg_c.is_empty():
		var s: Dictionary = (_ref.get_ref() as MotorTurno).catalogo_leyes.get("cadena_debates", {})
		if bool(s.get("activo", false)):
			_cfg_c = s.get("debate", {})
	return _cfg_c


func _st() -> Dictionary:
	var e := (_ref.get_ref() as MotorTurno).estado
	if not e.extra.has("debate"):
		e.extra["debate"] = {"pend": {}, "hechos": {}, "ult_proy": -1000, "cur": 0}
	return e.extra["debate"]


func pendiente() -> Dictionary:
	## Debate abierto y aún en plazo ({} si no hay): {id, motivo, ref, rival, temas, sem, vence, ronda, pts, tonos, etapa}.
	var _m: MotorTurno = _ref.get_ref()
	var p: Dictionary = _st()["pend"]
	if p.is_empty() or String(p["etapa"]) != _m.estado.etapa or _m.eventos.semana_abs() > int(p["vence"]):
		return {}
	return p


func tema(id: String) -> Dictionary:
	## Datos de un tema del debate ({} si no existe).
	for t in cfg().get("temas", []):
		if String(t["id"]) == id:
			return t
	return {}


func tono(id: String) -> Dictionary:
	## Datos de un tono de respuesta ({} si no existe).
	for t in cfg().get("tonos", []):
		if String(t["id"]) == id:
			return t
	return {}


func rival() -> Dictionary:
	## Rival del debate pendiente: {id ("" si no es del elenco), nombre, cargo, rasgo, competencia} ({} sin debate).
	var p := pendiente()
	return {} if p.is_empty() else _rival_de(String(p["rival"]))


func _rival_de(pid: String) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	if pid == "":
		var rc: Dictionary = cfg()["rival_campana"]
		var r9 := _m.mod.campana_dec.rival()  # §R9: el rival cambia con la semilla y la campaña (nombre, estilo y competencia)
		if not r9.is_empty() and not (_m.estado.ciclo == 1 and rc.get("original") is Dictionary):  # el rival de un escenario manda en su 1.ª campaña
			return {"id": "", "nombre": String(r9["nombre"]), "cargo": String(r9["cargo"]), "rasgo": String(r9["rasgo"]), "competencia": float(r9["competencia"])}
		var nc: Dictionary = rc["original"] if _m.estado.ciclo > 1 and rc.get("original") is Dictionary else rc  # rival de escenario: solo la 1.ª campaña
		return {"id": "", "nombre": String(nc["nombre"]), "cargo": String(nc["cargo"]), "rasgo": String(rc["rasgo"]), "competencia": float(rc["competencia"])}
	var f := _m.mod.profundidad.ficha(pid)
	var p := _m.mod.agendas.personaje(pid)
	return {"id": pid, "nombre": String(p.get("nombre", pid)), "cargo": String(p.get("rol", "")), "rasgo": String(f.get("rasgo", "")),
		"competencia": float(f.get("competencia", p.get("competencia", 0.0)))}


func _texto(s: String, p: Dictionary) -> String:
	return s.replace("{ref}", String(p["ref"])).replace("{rival}", String(_rival_de(String(p["rival"]))["nombre"]))


func estilo(p: Dictionary, ronda: int) -> String:
	## Estilo del ataque del rival en esa ronda (con la semilla; su rasgo lo inclina a uno).
	var _m: MotorTurno = _ref.get_ref()
	var c := cfg()
	var est: Array = c["estilos"]
	var az := RandomNumberGenerator.new()
	az.seed = Huella.fnv32("%d:debate:%s:%d" % [_m.estado.semilla, p["id"], ronda])
	var pref := String(c["estilo_por_rasgo"].get(_rival_de(String(p["rival"]))["rasgo"], ""))
	if pref != "" and az.randf() < float(c["prob_estilo_rasgo"]):
		return pref
	return String(est[az.randi_range(0, est.size() - 1)])


func ronda_actual() -> Dictionary:
	## Lo que muestra la ronda en curso: {ronda, rondas, tema, titulo, pregunta, ataque, estilo, pista, opciones: [{tono, texto, respuesta}]}
	## ({} si no hay debate o ya terminó). La pista del asesor solo aparece si tu relación con los asesores llega a umbral_pista.
	var p := pendiente()
	var c := cfg()
	if p.is_empty() or int(p["ronda"]) >= int(c["rondas"]):
		return {}
	var _m: MotorTurno = _ref.get_ref()
	var r := int(p["ronda"])
	var t := tema(String(p["temas"][r]))
	var es := estilo(p, r)
	var banco: Array = t["lineas"][es]
	var mem: Dictionary = memoria(p, r)  # ronda sobre lo que hiciste (sim/debate_memoria.gd); {} en las de tema fijo
	var ataque := DebateMemoria.ataque(_m, mem, es) if not mem.is_empty() else _texto(String(banco[Huella.fnv32("%d:ataque:%s:%d" % [_m.estado.semilla, p["id"], r]) % banco.size()]), p)
	var ops: Array[Dictionary] = []
	for to in c["tonos"]:
		ops.append({"tono": String(to["id"]), "texto": String(to["texto"]), "respuesta": DebateMemoria.respuesta(_m, mem, String(to["id"])) if not mem.is_empty() else _texto(String(t["respuestas"][to["id"]]), p)})
	var pista := ""
	if (_m.estado.etapa == "gobierno" and _m.mod.profundidad.relacion(String(c["asesor_pista"])) >= float(c["umbral_pista"])) or (_m.estado.etapa == "campana" and r == 0):  # §R9: en campaña, tu equipo estudió al rival para la primera ronda
		pista = String(c["pistas"][es])
	return {"ronda": r + 1, "rondas": int(c["rondas"]), "tema": String(t["id"]), "titulo": String(t["texto"]) if mem.is_empty() else String(DebateMemoria.cfg(_m)["titulo"]),
		"pregunta": _texto(String(t["pregunta"]), p) if mem.is_empty() else DebateMemoria.pregunta(_m, mem, String(p["id"])), "memoria": mem, "publico": DebateMemoria.publico(_m, float(p["pts"])),
		"ataque": ataque, "estilo": es, "pista": pista, "opciones": ops}


func memoria(p: Dictionary, r: int) -> Dictionary:
	## Hecho de tu partida por el que pregunta la ronda `r` ({} si es de tema fijo): {h, ref, op, n}.
	return (p.get("mem", {}) as Dictionary).get(str(r), {})


func _puntos(p: Dictionary, r: int, tono_id: String) -> float:
	var _m: MotorTurno = _ref.get_ref()
	var c := cfg()
	var riv := _rival_de(String(p["rival"]))
	var pts := float(c["matriz"][estilo(p, r)][tono_id])
	var mem := memoria(p, r)
	if not mem.is_empty():
		pts = DebateMemoria.nota(_m, mem, tono_id, pts)
	pts += (float(riv["competencia"]) - float(c["competencia_rival"]["centro"])) * float(c["competencia_rival"]["por_punto"])
	if String(riv["id"]) != "":
		pts += (_m.mod.profundidad.relacion(String(riv["id"])) - float(c["relacion_rival"]["centro"])) * float(c["relacion_rival"]["por_punto"])
	var az := RandomNumberGenerator.new()
	az.seed = Huella.fnv32("%d:ruido:%s:%d" % [_m.estado.semilla, p["id"], r])
	pts += az.randf_range(-1.0, 1.0) * float(c["ruido"])
	if _m.estado.ind("aprobacion") < float(c["umbral_credibilidad"]):
		pts += float(c["castigo_credibilidad"])
	return pts


func verificar(tono_id: String) -> Dictionary:
	## ¿Se puede responder ahora con ese tono? {ok} o {ok: false, razon}.
	if pendiente().is_empty():
		return {"ok": false, "razon": "debate_sin_pendiente"}
	if tono(tono_id).is_empty():
		return {"ok": false, "razon": "debate_tono_invalido"}
	return {"ok": true}


func responder(tono_id: String) -> Dictionary:
	## Responde la ronda en curso: {ok, ronda, puntos, veredicto (bien|parejo|mal), fin, resultado (al final)} o {ok: false, razon}.
	var v := verificar(tono_id)
	if not bool(v["ok"]):
		return v
	var p := pendiente()
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": "debate", "accion": "responder", "a": tono_id, "b": String(p["id"])})
	return _responder(p, tono_id)


func _responder(p: Dictionary, tono_id: String) -> Dictionary:
	var r := int(p["ronda"])
	var _m: MotorTurno = _ref.get_ref()
	var pts := _puntos(p, r, tono_id)
	var ver := "bien" if pts >= 1.0 else ("mal" if pts < 0.0 else "parejo")
	var racha: Dictionary = DebateMemoria.cfg(_m).get("racha", {})
	p["racha"] = int(p.get("racha", 0)) + 1 if ver == "bien" else 0
	var seguidas := not racha.is_empty() and int(p["racha"]) >= int(racha["desde"])
	if seguidas:
		pts += float(racha["bono"])
	var mem := memoria(p, r)
	p["pts"] = float(p["pts"]) + pts
	(p["tonos"] as Array).append(tono_id)
	p["ronda"] = r + 1
	var res := {"ok": true, "ronda": r + 1, "puntos": pts, "veredicto": ver, "fin": false, "publico": DebateMemoria.publico(_m, float(p["pts"])),
		"porque": String(DebateMemoria.hecho(_m, String(mem["h"])).get("porque", "")) if not mem.is_empty() and ver != "parejo" else "",
		"racha": String(racha["texto"]) if seguidas else "", "remate": DebateMemoria.remate(_m, ver, "%s:%d" % [p["id"], r])}
	if int(p["ronda"]) >= int(cfg()["rondas"]):
		res["fin"] = true
		res["resultado"] = _cerrar(p, false)
	return res


func rechazar() -> Dictionary:
	## Rechaza el debate antes de empezar: {ok, delta} o {ok: false, razon}. Cuesta menos que la silla vacía.
	var p := pendiente()
	if p.is_empty() or int(p["ronda"]) > 0:
		return {"ok": false, "razon": "debate_sin_pendiente"}
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": "debate", "accion": "rechazar", "a": "", "b": String(p["id"])})
	return _ausencia(cfg()["rechazo"], "rechazo")


func _ausencia(x: Dictionary, que: String) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var e := _m.estado
	var antes := e.ind("aprobacion")
	_m.fx.delta_aprobacion(float(x["aprob"]), "")
	_m.fx.anotar("aprobacion", String(cfg()["texto_motivo"]), e.ind("aprobacion") - antes)
	if e.etapa == "campana":
		_m.mod.campana_dec.al_debate(e.ind("aprobacion") - antes)  # §R9: faltar al debate de campaña también se recuerda
	var p: Dictionary = _st()["pend"]
	var cambios := SectoresCadena.aplicar(_m, x["sectores"], "el debate al que no fue")
	e.registrar_accion("debate", {"id": String(p.get("id", "")), "motivo": String(p.get("motivo", "")), "resultado": que, "rival": String(p.get("rival", ""))})
	_st()["pend"] = {}
	return {"ok": true, "delta": e.ind("aprobacion") - antes, "resultado": que, "cambios": cambios}


func _cerrar(p: Dictionary, abandono: bool) -> Dictionary:
	## Resultado del debate: aplica aprobación, indicadores del motivo, prensa y partido, y la relación con el rival y los sectores.
	var _m: MotorTurno = _ref.get_ref()
	var c := cfg()
	var e := _m.estado
	var pts := float(p["pts"])
	if abandono:
		pts += float(c["ronda_abandonada"]) * (int(c["rondas"]) - int(p["ronda"]))
	var que := "ganado" if pts >= float(c["umbral_gana"]) else ("perdido" if pts <= float(c["umbral_pierde"]) else "empate")
	var rs: Dictionary = c["resultados"][que]
	var pm: Dictionary = c["por_motivo"].get(String(p["motivo"]), {})
	var antes := e.ind("aprobacion")
	_m.fx.delta_aprobacion(float(rs["aprob"]) * float(pm.get("mult_aprob", 1.0)), "", true)
	_m.fx.anotar("aprobacion", String(c["texto_motivo"]), e.ind("aprobacion") - antes)
	if e.etapa == "campana":
		_m.mod.campana_dec.al_debate(e.ind("aprobacion") - antes)  # §R9: el debate de campaña se recuerda el día de la elección
	for ef in pm.get(que, []):
		_m.fx.aplicar_efecto(ef, 1.0, "")
	var acc := {}
	SectoresCadena.sumar(acc, rs["sectores"])
	var al_rival := 0.0
	for tid in p["tonos"]:
		var to := tono(String(tid))
		SectoresCadena.sumar(acc, to["sectores"])
		al_rival += float(to["rival"])
	var ref := "el debate sobre «%s»" % String(p["ref"]) if String(p["motivo"]) == "proyecto" else "el debate televisado"
	var cambios := SectoresCadena.aplicar(_m, acc, ref)
	var pid := String(p["rival"])
	var rel_antes := _m.mod.profundidad.relacion(pid) if pid != "" else 0.0
	if pid != "" and al_rival != 0.0 and e.etapa == "gobierno":
		var sc := SectoresCadena.cfg(_m)
		_m.mod.profundidad.hechos(pid, [[String(sc["hecho_a_favor"] if al_rival > 0.0 else sc["hecho_en_contra"]), absf(al_rival) / float(sc["relacion_por_hecho"]), ref]])
	e.registrar_accion("debate", {"id": String(p["id"]), "motivo": String(p["motivo"]), "resultado": que, "puntos": pts, "rival": pid})
	_st()["pend"] = {}
	return {"resultado": que, "texto": String(rs["texto"]), "puntos": pts, "delta": e.ind("aprobacion") - antes, "cambios": cambios,
		"rival": _rival_de(pid), "rival_antes": rel_antes, "rival_despues": _m.mod.profundidad.relacion(pid) if pid != "" else 0.0,
		"reacciones": SectoresCadena.reacciones(_m, cambios, "debate:%s" % p["id"])}


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo «debate».
	var p := pendiente()
	if p.is_empty() or String(p["id"]) != String(ent["b"]):
		return
	if String(ent["accion"]) == "rechazar":
		if int(p["ronda"]) == 0:
			_ausencia(cfg()["rechazo"], "rechazo")
	elif bool(verificar(String(ent["a"]))["ok"]):
		_responder(p, String(ent["a"]))


# ---------------------------------------------------------------- invitaciones
func eventos_semana(ocurridos: Array) -> Array[Dictionary]:
	## Paso 2 del turno (al final): vence el debate que quedó sin terminar (silla vacía o rondas abandonadas) y abre uno nuevo si toca
	## (debate presidencial de la campaña, mitad de mandato o una ley de tu programa presentada). Devuelve el aviso «debate» para la cola.
	var res: Array[Dictionary] = []
	var _m: MotorTurno = _ref.get_ref()
	var c := cfg()
	if c.is_empty():
		return res
	var st := _st()
	var sem := _m.eventos.semana_abs()
	var p: Dictionary = st["pend"]
	if not p.is_empty() and (sem > int(p["vence"]) or String(p["etapa"]) != _m.estado.etapa):
		if String(p["etapa"]) == _m.estado.etapa:  # se acabó el plazo en la misma etapa: cuenta como ausencia o abandono
			if int(p["ronda"]) == 0:
				_ausencia(c["silla_vacia"], "silla_vacia")
			else:
				_cerrar(p, true)
		st["pend"] = {}
	var nuevo := _invitacion(_m, st, ocurridos, sem)
	if nuevo.is_empty() or not (st["pend"] as Dictionary).is_empty():
		return res
	var mot := String(nuevo["motivo"])
	var temas: Array = c["temas_por_motivo"][mot]
	var elegidos: Array = []
	if mot == "proyecto":
		elegidos.append(String(temas[0]))
	var k := 0
	while elegidos.size() < int(c["rondas"]) and k < temas.size() * 4:
		var t := String(temas[Huella.fnv32("%d:temas:%d:%d" % [_m.estado.semilla, sem, k]) % temas.size()])
		if not elegidos.has(t):
			elegidos.append(t)
		k += 1
	var pid := _m.mod.nemesis.rival_eleccion() if mot == "campana" else ("" if mot == "balotaje" else _rival_gobierno(_m, mot))  # campaña tras tu gobierno: el rival con nombre (r13); si no, el de §R9
	var pend := {"id": "deb_%s_%d" % [mot, sem], "motivo": mot, "ref": String(nuevo.get("ref", "")), "rival": pid, "temas": elegidos, "sem": sem,
		"vence": sem + int(c["semanas_plazo"]) - 1, "ronda": 0, "pts": 0.0, "tonos": [], "etapa": _m.estado.etapa}
	var mem := DebateMemoria.elegir(_m, mot, sem, st.get_or_add("usados", []))  # rondas sobre lo que hiciste
	if not mem.is_empty():
		pend["mem"] = mem
	st["pend"] = pend
	var mo: Dictionary = c["motivos"][mot]
	res.append({"id": "debate_%d" % sem, "titulo": String(mo["titulo"]), "descripcion": _texto(String(mo["descripcion"]), pend),
		"hora": String(c["hora"]), "votacion": null, "efectos": [], "menor": false, "debate": {"id": pend["id"], "motivo": mot, "rival": pid}})
	return res


func _invitacion(_m: MotorTurno, st: Dictionary, ocurridos: Array, sem: int) -> Dictionary:
	var c := cfg()
	var e := _m.estado
	if e.etapa == "campana":
		var clave_b := "balotaje_%d" % e.ciclo
		if e.ronda_electoral == 2 and c["motivos"].has("balotaje") and not st["hechos"].has(clave_b):  # §R9: debate a dos de la segunda vuelta
			st["hechos"][clave_b] = true
			return {"motivo": "balotaje"}
		for ev in ocurridos:
			if (c["gatillos_campana"] as Array).has(String(ev.get("id", ""))):
				return {"motivo": "campana"}
		return {}
	if e.etapa != "gobierno":
		return {}
	var clave := "intermedias_%d" % e.ciclo
	if not st["hechos"].has(clave):  # la fecha de las intermedias solo se busca mientras su debate no ha salido (proxima() es de solo lectura)
		var px := _m.intermedias.proxima()
		if not px.is_empty() and int(px["turno"]) - e.turno_actual == int(c["semanas_antes_intermedias"]):
			st["hechos"][clave] = true
			return {"motivo": "intermedias"}
	var ley := _presentada(_m, st)
	if ley != "" and sem - int(st["ult_proy"]) >= int(c["separacion_proyecto"]):
		st["ult_proy"] = sem
		return {"motivo": "proyecto", "ref": ley}
	return {}


func _presentada(_m: MotorTurno, st: Dictionary) -> String:
	## Título de una promesa de campaña presentada al Congreso desde la lectura anterior del registro ("" si no hubo).
	var reg := _m.estado.registro_acciones
	var desde := int(st["cur"])
	if desde > reg.size():
		desde = 0
	st["cur"] = reg.size()
	var res := ""
	var pos := _m.mod.reg_idx.posiciones(reg, "presentar")  # solo los proyectos presentados nuevos, en orden (IndiceRegistro)
	if pos.is_empty() or pos[-1] < desde:
		return res
	for j in range(IndiceRegistro.desde_pos(pos, desde), pos.size()):
		var a: Dictionary = reg[pos[j]]
		if a["etapa"] != "gobierno":
			continue
		var cid := String(a["detalle"].get("id", ""))
		for pr in _m.estado.promesas_pendientes():
			if pr["carta_id"] == cid:
				res = String(pr["titulo"])
	return res


func _rival_gobierno(_m: MotorTurno, mot: String) -> String:
	## El rival del motivo (leyes.json); en las intermedias, el rival con nombre si existe (r13); si no está en el elenco, el más ambicioso de la oposición.
	var pid := String(cfg()["rival_por_motivo"].get(mot, ""))
	if mot == "intermedias" and _m.mod.nemesis.visible():
		pid = _m.mod.nemesis.id()
	if not _m.mod.agendas.personaje(pid).is_empty():
		return pid
	var mejor := ""
	var amb := -1.0
	for id in SectoresCadena.miembros("oposicion"):
		var a := float(_m.mod.agendas.personaje(id).get("ambicion", 0.0))
		if a > amb:
			amb = a
			mejor = id
	return mejor
