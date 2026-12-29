class_name MotorPlebiscito
extends RefCounted
## Plebiscitos (dueño, 15-dic-2026, idea 7 aprobada: «plebiscitos que ponen en juego el capital político»). Dos tipos:
## - Plebiscito constitucional (reglas reales, Art. 128 y 129 CPR, texto de Ley Chile): se vota 120 días después del decreto de convocatoria,
##   el domingo siguiente si ese día no es domingo; el Tribunal Calificador comunica el resultado y la reforma se promulga. En la Constitución
##   el Presidente lo convoca cuando las Cámaras insisten por dos tercios en una reforma que él observó; el juego lo simplifica: puedes
##   llevar a plebiscito una reforma constitucional tuya que esté en trámite o que el Congreso acabe de rechazar (nota en la interfaz).
## - Consulta ciudadana sobre una ley (FICTICIA: el Art. 15 CPR solo permite las votaciones que la Constitución prevé): campaña más corta,
##   no vinculante; si gana, la ley vuelve al Congreso con votos extra; si pierde, se retira.
## Campaña: cada semana el «Sí» verdadero se acerca a un ancla (aprobación, cohesión, popularidad de la medida, campaña acumulada y un
## desgaste semanal del oficialismo). Una acción de campaña por semana (terreno, franja, aliados, debate con riesgo). Las encuestadoras de
## leyes.json › prensa publican el «Sí» con su efecto de casa y su error (Encuestadoras.medir, azar propio por hash). En la semana de la
## votación se cuenta con un error final: ganar da capital y aprobación (y la medida rige); perder cuesta mucho capital (más mientras peor).
## Estado: estado.extra["pleb"] = {c, tipo, carta, ini, voto, fecha, si, camp, pop, escala, acc: {semana: acción}, enc: [...], res, av};
## estado.extra["pleb_hist"] = [{carta, tipo, si, gana, sem}]. Entradas «ext» (módulo «pleb»). Cifras en leyes.json › plebiscito.

var _ref: WeakRef
const _NADA := {}


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


var _cfg_c: Dictionary = {}


func cfg() -> Dictionary:
	## leyes.json › plebiscito ({} si no hay o está apagado).
	if _cfg_c.is_empty():
		var c: Dictionary = (_ref.get_ref() as MotorTurno).catalogo_leyes.get("plebiscito", {})
		if bool(c.get("activo", false)):
			_cfg_c = c
	return _cfg_c


func _sem() -> int:
	return (_ref.get_ref() as MotorTurno).eventos.semana_abs()


func actual() -> Dictionary:
	## Plebiscito en curso (campaña o resultado de esta semana) o {}. Solo lectura.
	var e := (_ref.get_ref() as MotorTurno).estado
	var p: Dictionary = e.extra.get("pleb", _NADA)
	return p if not p.is_empty() and int(p["c"]) == e.ciclo else _NADA


func en_campana() -> bool:
	## ¿Hay una campaña plebiscitaria abierta?
	return not actual().is_empty() and (actual().get("res", _NADA) as Dictionary).is_empty()


func historial() -> Array:
	## Plebiscitos ya votados en la carrera: [{carta, tipo, si, gana, sem}].
	return (_ref.get_ref() as MotorTurno).estado.extra.get("pleb_hist", [])


func _tipo_de(carta: Dictionary) -> String:
	var ley: Variant = carta["requisitos"]["ley"]
	for t in cfg().get("tipos", _NADA):
		if (cfg()["tipos"][t]["leyes"] as Array).has(ley):
			return String(t)
	return ""


func candidatos() -> Array[Dictionary]:
	## Medidas que hoy se pueden llevar a votación popular: [{carta_id, titulo, tipo, origen ("tramite" o "rechazada"), ok, razon, costo}].
	var _m: MotorTurno = _ref.get_ref()
	var res: Array[Dictionary] = []
	if cfg().is_empty() or _m.estado.etapa != "gobierno" or _m.legal.sin_congreso():  # sin Congreso (decreto ley, §FD): nada en trámite que votar
		return res
	var vistos := {}
	for lista in [_m.estado.agenda, _m.estado.proyectos_ley]:
		for p in lista:
			vistos[String(p["carta_id"])] = "tramite"
	for cid in _m.estado.agenda_rechazos:
		if _m.agenda.en_espera(String(cid)) and not vistos.has(cid) and not RetiroLey.fue_retirada(_m, String(cid)):
			vistos[String(cid)] = "rechazada"
	for cid in vistos:
		var carta: Dictionary = _m._cartas_por_id.get(cid, _NADA)
		if carta.is_empty():
			continue
		var t := _tipo_de(carta)
		if t == "" or (t == "consulta" and vistos[cid] == "rechazada"):
			continue
		var v := verificar(t, String(cid))
		res.append({"carta_id": cid, "titulo": carta["titulo"], "tipo": t, "origen": vistos[cid], "ok": bool(v["ok"]), "razon": String(v.get("razon", "")),
			"costo": float(cfg()["tipos"][t]["costo_capital"])})
	return res


func dias_hasta_voto(tipo: String) -> int:
	## Días desde hoy hasta la votación: 120 días tras el decreto y el domingo siguiente si no cae en domingo (Art. 129 CPR); semanas fijas en la consulta.
	var _m: MotorTurno = _ref.get_ref()
	var t: Dictionary = cfg()["tipos"][tipo]
	if not t.has("dias_votacion"):
		return int(t["semanas"]) * _m.estado.dias_por_turno
	var dias := int(t["dias_votacion"])
	if bool(t.get("domingo", false)):
		var u := _unix(_m.estado.dia_actual + dias)
		while int(Time.get_datetime_dict_from_unix_time(u)["weekday"]) != 0:
			u += 86400
			dias += 1
	return dias


func _unix(dia: int) -> int:
	var _m: MotorTurno = _ref.get_ref()
	return Time.get_unix_time_from_datetime_string(String(_m.catalogo_leyes["calendario"]["fecha_inicio_mandato"]) + "T00:00:00") + (_m.estado.dias_carrera + dia) * 86400


func verificar(tipo: String, carta_id: String) -> Dictionary:
	## ¿Se puede convocar ahora? {ok, semanas, fecha} o {ok: false, razon[, costo]}.
	var _m: MotorTurno = _ref.get_ref()
	if cfg().is_empty() or _m.estado.etapa != "gobierno":
		return {"ok": false, "razon": "solo_en_gobierno"}
	if not cfg()["tipos"].has(tipo) or not _m._cartas_por_id.has(carta_id) or _tipo_de(_m._cartas_por_id[carta_id]) != tipo or _m.legal.sin_congreso():
		return {"ok": false, "razon": "plebiscito_invalido"}
	if not actual().is_empty():
		return {"ok": false, "razon": "plebiscito_en_curso"}
	var costo := float(cfg()["tipos"][tipo]["costo_capital"])
	if _m.estado.ind("capital") < costo:
		return {"ok": false, "razon": "capital_insuficiente", "costo": costo}
	var dias := dias_hasta_voto(tipo)
	var semanas := ceili(float(dias + 1) / float(_m.estado.dias_por_turno))
	if _m.estado.turno_actual + semanas > _m.turnos_mandato():
		return {"ok": false, "razon": "plebiscito_fuera_de_mandato"}
	return {"ok": true, "semanas": semanas, "fecha": Time.get_date_string_from_unix_time(_unix(_m.estado.dia_actual + dias))}


func convocar(tipo: String, carta_id: String) -> Dictionary:
	## Decreto de convocatoria: paga el capital, saca la medida del Congreso y abre la campaña. {ok, semanas, fecha} o {ok: false, razon}.
	var v := verificar(tipo, carta_id)
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": "pleb", "accion": "convocar", "a": tipo, "b": carta_id})
	return _convocar(tipo, carta_id, v)


func _convocar(tipo: String, carta_id: String, v: Dictionary) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var e := _m.estado
	var c := cfg()
	_m.fx.sumar_ind("capital", -float(c["tipos"][tipo]["costo_capital"]), String(c["texto_motivo"]))
	var escala := 1.0
	var region := ""
	for lista in [e.agenda, e.proyectos_ley]:
		for p in lista:
			if String(p["carta_id"]) == carta_id:
				escala = float(p["escala"])
				region = String(p.get("region", ""))
		lista.assign(lista.filter(func(p: Dictionary) -> bool: return String(p["carta_id"]) != carta_id))
	e.agenda_rechazos.erase(carta_id)
	e.cartas_ejecutadas[carta_id] = true  # mientras dure la campaña no se puede presentar de nuevo
	var pop := 0.0
	for ef in _m._cartas_por_id[carta_id]["efectos"]:
		if String(ef["ind"]) == "aprobacion":
			pop += float(ef["delta"])
	var p := {"c": e.ciclo, "tipo": tipo, "carta": carta_id, "ini": _sem(), "voto": _sem() + int(v["semanas"]) - 1, "fecha": String(v["fecha"]), "camp": 0.0,
		"pop": clampf(pop, -float(c["tope_popularidad"]), float(c["tope_popularidad"])) * float(c["peso_popularidad"]), "escala": escala, "region": region,
		"acc": {}, "enc": [], "res": {}, "av": []}
	p["si"] = ancla(p)
	e.extra["pleb"] = p
	e.registrar_accion("plebiscito_convocado", {"carta": carta_id, "tipo": tipo, "semanas": v["semanas"]})
	return {"ok": true, "semanas": v["semanas"], "fecha": v["fecha"]}


func ancla(p: Dictionary) -> float:
	## Hacia dónde va el «Sí» verdadero esta semana (0 a 100).
	var _m: MotorTurno = _ref.get_ref()
	var c := cfg()
	var e := _m.estado
	return clampf(float(c["si_base"]) + float(c["peso_aprobacion"]) * (e.ind("aprobacion") - 50.0) + float(c["peso_cohesion"]) * (e.ind("cohesion") - 50.0)
		+ float(p["pop"]) + float(p["camp"]) - float(c["desgaste_semanal"]) * float(_sem() - int(p["ini"])), 0.0, 100.0)


func accion(id: String) -> Dictionary:
	## Definición de una acción de campaña ({} si no existe).
	for a in cfg().get("acciones", []):
		if String(a["id"]) == id:
			return a
	return {}


func verificar_accion(id: String) -> Dictionary:
	## ¿Se puede hacer esta acción de campaña ahora? (una por semana). {ok} o {ok: false, razon}.
	var _m: MotorTurno = _ref.get_ref()
	var a := accion(id)
	if a.is_empty() or not en_campana():
		return {"ok": false, "razon": "sin_plebiscito"}
	if (actual()["acc"] as Dictionary).has(str(_sem())):
		return {"ok": false, "razon": "campana_semana_usada"}
	if _m.estado.ind("capital") < -float(a["capital"]):
		return {"ok": false, "razon": "capital_insuficiente", "costo": -float(a["capital"])}
	if float(a["fiscal"]) < 0.0 and _m.estado.ind("fiscal") < -float(a["fiscal"]):
		return {"ok": false, "razon": "fiscal_insuficiente"}
	return {"ok": true}


func campana(id: String) -> Dictionary:
	## Acción de campaña de la semana: {ok, delta, mal} o {ok: false, razon}.
	var v := verificar_accion(id)
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": "pleb", "accion": "campana", "a": id, "b": ""})
	return _campana(id)


func _campana(id: String) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var a := accion(id)
	var p := actual()
	var texto := String(cfg()["texto_motivo"])
	_m.fx.sumar_ind("capital", float(a["capital"]), texto)
	_m.fx.sumar_ind("fiscal", float(a["fiscal"]), texto)
	_m.fx.sumar_ind("cohesion", float(a["cohesion"]), texto)
	var delta := float(a["campana"])
	if a.has("por_aliado"):
		var umbral := float(_m.catalogo_leyes["coalicion"]["umbral_satisfechos"])
		for cid in _m.estado.coalicion:
			if float(_m.estado.coalicion[cid]["satisfaccion"]) >= umbral:
				delta += float(a["por_aliado"])
	var mal := false
	if a.has("riesgo"):
		mal = float(Huella.fnv32("%d:%d:pleb:%s" % [_m.estado.semilla, _sem(), id]) % 1000) / 1000.0 < float(a["riesgo"])
		if mal:
			delta = float(a["mal"])
	p["camp"] = float(p["camp"]) + delta
	(p["acc"] as Dictionary)[str(_sem())] = id
	_m.estado.registrar_accion("plebiscito_campana", {"accion": id, "delta": delta, "mal": mal})
	return {"ok": true, "delta": delta, "mal": mal}


func encuestas() -> Array:
	## Encuestas publicadas en esta campaña: [{enc, sem, si}] (lo más reciente al final).
	return actual().get("enc", [])


func promedio() -> float:
	## Promedio del «Sí» en la última encuesta de cada encuestadora (-1 si aún no hay).
	var ult := {}
	for x in encuestas():
		ult[String(x["enc"])] = float(x["si"])
	if ult.is_empty():
		return -1.0
	var s := 0.0
	for k in ult:
		s += float(ult[k])
	return s / float(ult.size())


func amanecer() -> void:
	## Cada semana de gobierno con campaña abierta: el «Sí» se mueve, publican las encuestadoras y, en la semana de la votación, se vota.
	var p := actual()
	if p.is_empty() or not (p["res"] as Dictionary).is_empty():
		return
	var _m: MotorTurno = _ref.get_ref()
	var c := cfg()
	var sem := _sem()
	p["si"] = float(p["si"]) + (ancla(p) - float(p["si"])) * float(c["convergencia"])
	var pr: Dictionary = _m.catalogo_leyes["prensa"]
	for enc in pr["encuestadoras"]:
		if _m.mod.prensa.encuestas.toca(enc, sem):
			var r := Encuestadoras._ruidos(Huella.fnv32("%d:%d:%s:pleb" % [_m.estado.semilla, sem, String(enc["id"])]), 1)[0]
			(p["enc"] as Array).append({"enc": String(enc["id"]), "sem": sem, "si": _m.mod.prensa.encuestas.medir(enc, float(p["si"]), r)})
	while (p["enc"] as Array).size() > int(c["historial_encuestas"]):
		(p["enc"] as Array).pop_front()
	if sem >= int(p["voto"]):
		_votar(p)
	elif (sem - int(p["ini"])) % maxi(1, int(c["aviso_cada"])) == 0 and sem > int(p["ini"]):
		(p["av"] as Array).append({"t": "encuesta"})


func _votar(p: Dictionary) -> void:
	var _m: MotorTurno = _ref.get_ref()
	var c := cfg()
	var e := _m.estado
	var r := Encuestadoras._ruidos(Huella.fnv32("%d:%d:pleb:final" % [e.semilla, _sem()]), 1)[0]
	var si := clampf(float(p["si"]) + r * float(c["ruido_final"]), 0.0, 100.0)
	var gana := si > 50.0
	var margen := absf(si - 50.0)
	var g: Dictionary = c["gana" if gana else "pierde"]
	var cap := minf(float(g["tope_capital"]), float(g["capital_base"]) + float(g["capital_por_punto"]) * margen)
	var texto := String(c["texto_motivo"])
	_m.fx.sumar_ind("capital", cap if gana else -cap, texto)
	var a0 := e.ind("aprobacion")
	_m.fx.delta_aprobacion(float(g["aprobacion"]), "")
	_m.fx.anotar("aprobacion", texto, e.ind("aprobacion") - a0)
	_m.fx.sumar_ind("cohesion", float(g["cohesion"]), texto)
	var cid := String(p["carta"])
	var t: Dictionary = c["tipos"][p["tipo"]]
	if gana and bool(t["vinculante"]):
		_m.cartas._ejecutar_carta(_m._cartas_por_id[cid], float(p["escala"]), String(p["region"]))  # el TRICEL comunica y se promulga (Art. 129)
		e.registrar_accion("votacion", {"carta": cid, "aprobada": true, "plebiscito": true}, true)
	elif gana:  # la consulta no es ley: el proyecto vuelve al Congreso con urgencia suma y el impulso de las urnas
		var nuevo := _m.agenda.abrir(_m._cartas_por_id[cid], float(p["escala"]), String(p["region"]), "suma", false)
		nuevo["recargo_extra"] = -float(t["bono_votos"])
	else:
		_m.agenda.liberar_rechazada(cid)
		e.registrar_accion("votacion", {"carta": cid, "aprobada": false, "etapa": "plebiscito"}, true)
	p["res"] = {"si": snappedf(si, 0.1), "gana": gana, "capital": cap if gana else -cap}
	(p["av"] as Array).append({"t": "resultado"})
	e.extra.get_or_add("pleb_hist", []).append({"carta": cid, "tipo": p["tipo"], "si": snappedf(si, 0.1), "gana": gana, "sem": _sem()})


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo «pleb».
	if String(ent["accion"]) == "convocar":
		var v := verificar(String(ent["a"]), String(ent["b"]))
		if bool(v["ok"]):
			_convocar(String(ent["a"]), String(ent["b"]), v)
	elif String(ent["accion"]) == "campana":
		if bool(verificar_accion(String(ent["a"]))["ok"]):
			_campana(String(ent["a"]))


func eventos_semana() -> Array[Dictionary]:
	## Paso 2 (tienen fecha): aviso breve de las encuestas cada aviso_cada semanas y el resultado la semana de la votación.
	var res: Array[Dictionary] = []
	var p := actual()
	if p.is_empty() or (p["av"] as Array).is_empty():
		return res
	var _m: MotorTurno = _ref.get_ref()
	var c := cfg()
	var titulo := String(_m._cartas_por_id[p["carta"]]["titulo"])
	var nombre := String(c["tipos"][p["tipo"]]["titulo"])
	for a in p["av"]:
		if String(a["t"]) == "resultado":
			var r: Dictionary = p["res"]
			var gana := bool(r["gana"])
			var cola := ("Se promulga como reforma constitucional." if bool(c["tipos"][p["tipo"]]["vinculante"]) else "La ley vuelve al Congreso con el impulso de las urnas.") if gana else "La medida se retira y tu capital político lo resiente."
			res.append({"id": "pleb_resultado_%d" % _sem(), "hora": String(c["hora"]), "votacion": null, "efectos": [],
				"titulo": ("Gana el Sí: %s" if gana else "Gana el No: %s") % titulo,
				"descripcion": "%s: el Sí obtiene %s %%. %s" % [nombre, ("%.1f" % float(r["si"])).replace(".", ","), cola], "plebiscito": true})
		else:
			var pm := promedio()
			res.append({"id": "pleb_encuesta_%d" % _sem(), "hora": String(c["hora"]), "votacion": null, "efectos": [], "menor": true,
				"titulo": "Plebiscito: el Sí marca %s %% en las encuestas" % ("%.0f" % pm),
				"descripcion": "Faltan %d semanas para votar %s. Puedes hacer una acción de campaña por semana en el Congreso." % [maxi(0, int(p["voto"]) - _sem()), titulo], "plebiscito": true})
	p["av"] = []
	return res

