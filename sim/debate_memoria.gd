class_name DebateMemoria
extends RefCounted
## Debate que pregunta por lo que hiciste (dueño, 23-dic-2026: «Las cinco, en orden»; docs/DECISIONES.md §C5-1). Una o dos rondas de cada
## debate televisado dejan el tema fijo y salen de tu propia partida: una promesa que el Congreso rechazó o que nunca presentaste, un
## veto, una ley que gustó o dolió, una decisión tuya con la opción que elegiste, una emergencia, una obra prometida a una bancada que no
## cumpliste, un escándalo, un partido que se fue, tu silla vacía. La nota de cada tono depende de lo que pasó de verdad (`postura`), y el
## estilo del ataque del rival pesa menos (`peso_ataque`): culpar al Congreso sirve si de verdad te rechazó la ley, no si nunca la enviaste.
## Funciones sobre el motor; las usa DebateTelevisado, que guarda en el debate pendiente `mem` = {ronda: {h, ref, op, n}}. Los datos vienen
## de data/debate_memoria.json (leyes › debate_memoria). El registro solo se lee cuando se abre un debate: no cuesta nada por semana.

const _GOB: Array[String] = ["fin_mandato", "crisis"]


static func cfg(m: MotorTurno) -> Dictionary:
	## Datos de las preguntas ({} si no están: el debate queda con sus temas fijos).
	return m.catalogo_leyes.get("debate_memoria", {})


static func hecho(m: MotorTurno, id: String) -> Dictionary:
	## Textos y notas de una situación ({} si no existe).
	return (cfg(m).get("hechos", {}) as Dictionary).get(id, {})


static func elegir(m: MotorTurno, motivo: String, sem: int, usados: Array) -> Dictionary:
	## Rondas de memoria del debate que se abre: {"0": {h, ref, op, n}, …} con tipos distintos y sin repetir lo ya preguntado. Anota en
	## `usados` lo elegido. {} si no hay nada que preguntar.
	var c := cfg(m)
	var cuantas := int((c.get("rondas", {}) as Dictionary).get(motivo, 0))
	if cuantas <= 0:
		return {}
	var az := RandomNumberGenerator.new()
	az.seed = Huella.fnv32("%d:debate_memoria:%s:%d" % [m.estado.semilla, motivo, sem])
	var lista := _candidatos(m, c, az)
	var hechos: Dictionary = c["hechos"]
	var mejores := {}  # el hecho más recordable de cada tipo; después se sortea entre tipos, para que las muchas decisiones no tapen al resto
	for x: Dictionary in lista:
		x["_p"] = float(hechos[x["h"]]["peso"]) + float(x["_p"]) + az.randf() * float(c["azar_peso"])
		var tipo := String(hechos[x["h"]]["tipo"])
		if not usados.has("%s|%s" % [tipo, x["ref"]]) and (not mejores.has(tipo) or float(x["_p"]) > float(mejores[tipo]["_p"])):
			mejores[tipo] = x
	var orden: Array = mejores.keys()
	for tipo in orden:
		mejores[tipo]["_p"] = float(mejores[tipo]["_p"]) + az.randf() * float(c["azar_tipo"])
	orden.sort_custom(func(a: String, b: String) -> bool: return mejores[a]["_p"] > mejores[b]["_p"] if mejores[a]["_p"] != mejores[b]["_p"] else a < b)
	var rondas: Array = [1] if cuantas == 1 else range(0, cuantas * 2, 2)
	var res := {}
	for tipo in orden.slice(0, cuantas):
		var x: Dictionary = mejores[tipo]
		usados.append("%s|%s" % [tipo, x["ref"]])
		res[str(int(rondas[res.size()]))] = {"h": x["h"], "ref": x["ref"], "op": x["op"], "n": x["n"]}
	return res


static func _c(h: String, ref: String, extra := 0.0, op := "", n := 0) -> Dictionary:
	return {"h": h, "ref": ref, "op": op, "n": n, "_p": extra}


static func _candidatos(m: MotorTurno, c: Dictionary, az: RandomNumberGenerator) -> Array[Dictionary]:
	var res: Array[Dictionary] = []
	var e := m.estado
	var reg := e.registro_acciones
	var ind := m.mod.reg_idx.al_dia(reg)
	if e.etapa == "campana":
		_de_campana(m, c, az, res)
	else:
		_de_gobierno(m, c, reg, ind, res)
	_decisiones(m, c, reg, ind, res)
	var debates := ind.de("debate")
	if not debates.is_empty() and String(reg[debates[-1]]["detalle"]["resultado"]) in ["silla_vacia", "rechazo"]:
		res.append(_c("silla_vacia", "%d" % int(reg[debates[-1]]["turno"])))
	return res


static func _de_campana(m: MotorTurno, c: Dictionary, az: RandomNumberGenerator, res: Array[Dictionary]) -> void:
	var e := m.estado
	var pend := e.promesas_pendientes()
	if not pend.is_empty():
		var p: Dictionary = pend[az.randi() % pend.size()]
		res.append(_c("camp_promesa", String(p["titulo"]), 0.5 if String(p.get("ambicion", "")) == "grande" else 0.0))
	if pend.size() >= int(c["promesas_muchas"]):
		res.append(_c("camp_muchas", "promesas", 0.0, "", pend.size()))
	var vis: Dictionary = (e.extra.get("campana_r9", {}) as Dictionary).get("vis", {})
	var sin_ir: Array = m.regiones.catalogo.filter(func(r: Dictionary) -> bool: return not vis.has(String(r["id"])))
	if not sin_ir.is_empty() and not vis.is_empty():  # solo si hubo terreno: quien no sale a ninguna parte no recibe esta pregunta
		res.append(_c("camp_region", String(sin_ir[az.randi() % sin_ir.size()]["nombre"])))
	for i in range(e.carrera.size() - 1, -1, -1):
		var r := String(e.carrera[i].get("resultado", ""))
		if r in _GOB:
			res.append(_c("gobierno_caido" if r == "crisis" else "gobierno_cumplido", "%d" % int(e.carrera[i].get("ciclo", 0))))
			break


static func _carta(m: MotorTurno, id: String) -> Dictionary:
	return m._cartas_por_id.get(id, {})


static func _aprob(efectos: Array) -> float:
	var t := 0.0
	for ef in efectos:
		if String(ef.get("ind", "")) == "aprobacion":
			t += float(ef.get("delta", 0.0))
	return t


static func _de_gobierno(m: MotorTurno, c: Dictionary, reg: Array, ind: IndiceRegistro, res: Array[Dictionary]) -> void:
	var e := m.estado
	var rechazadas := {}
	var promesas := {}
	for p in e.promesas_campana:
		promesas[String(p["carta_id"])] = true
	for i in ind.de("votacion"):
		var d: Dictionary = reg[i]["detalle"]
		var id := String(d["carta"])
		var ca := _carta(m, id)
		if String(reg[i]["etapa"]) != "gobierno" or ca.is_empty():
			continue
		var rec := _reciente(c, e, reg[i])
		if bool(d["aprobada"]):
			rechazadas.erase(id)
			var ap := _aprob(ca.get("efectos", []))
			if ap != 0.0:
				res.append(_c("ley_popular" if ap > 0.0 else "ley_impopular", String(ca["titulo"]), rec))
		else:
			rechazadas[id] = true
			if not promesas.has(id):
				res.append(_c("ley_rechazada", String(ca["titulo"]), rec))
	var tramite := {}
	for a in e.agenda:
		tramite[String(a["carta_id"])] = true
	for p in e.promesas_pendientes():
		var pid := String(p["carta_id"])
		if e.turno_actual < int(c["semanas_promesa"]) and not rechazadas.has(pid):
			continue  # recién partiendo no se cobra
		var h := "promesa_tramite" if tramite.has(pid) else ("promesa_rechazada" if rechazadas.has(pid) else "promesa_nunca")
		res.append(_c(h, String(p["titulo"]), float(c["peso_promesa_grande"]) if String(p.get("ambicion", "")) == "grande" else 0.0, "", e.turno_actual))
	for i in ind.de("veto"):
		var d: Dictionary = reg[i]["detalle"]
		if String(d.get("resultado", "")) in ["vetada", "insistida"]:
			res.append(_c("veto", HechosPrensa._mocion(m, String(d["mocion"])), _reciente(c, e, reg[i])))
	for i in ind.de("sala_crisis"):
		var d: Dictionary = reg[i]["detalle"]
		if String(d["fase"]) == "cierre":
			var bien := float(d["pts"]) >= float(c["sala_bien"])
			res.append(_c("sala_bien" if bien else "sala_mal", _sala(m, String(d["tipo"])), _reciente(c, e, reg[i])))
	for i in ind.de("promesa_bancada"):
		var d: Dictionary = reg[i]["detalle"]
		if not bool(d["ok"]):
			res.append(_c("compromiso_roto", String((m.coalicion.partidos.get(String(d["bancada"]), {}) as Dictionary).get("nombre", "")), _reciente(c, e, reg[i])))
	for i in ind.de("obra_terminada"):
		var d: Dictionary = reg[i]["detalle"]
		res.append(_c("obra_atrasada" if int(d.get("retrasos", 0)) > 0 else "obra_lista", String(d["nombre"]), _reciente(c, e, reg[i])))
	for i in ind.de("escandalo_ministro"):
		var mid := String(reg[i]["detalle"]["ministro"])
		var cartera := String((m.catalogo_ministros.get(mid, {}) as Dictionary).get("cartera", ""))
		res.append(_c("escandalo_sigue" if e.gabinete.has(mid) else "escandalo_salio", cartera.trim_prefix("Ministerio de ").trim_prefix("Ministerio del ").trim_prefix("Ministerio de la "), _reciente(c, e, reg[i])))
	for x in VozCiudadanaLectura.contradicciones(m):  # §VC: dijiste una cosa en público y jugaste la contraria
		res.append(_c("contradiccion", String(x["titulo"]), _reciente(c, e, x), String(x["dicho"]), int(x["hace"])))
	for i in ind.de("coalicion_ruptura"):
		var bid := String(reg[i]["detalle"]["id"])
		if not e.coalicion.has(bid):
			res.append(_c("ruptura", String((m.coalicion.partidos.get(bid, {}) as Dictionary).get("nombre", "")), _reciente(c, e, reg[i])))


static func _decisiones(m: MotorTurno, c: Dictionary, reg: Array, ind: IndiceRegistro, res: Array[Dictionary]) -> void:
	## Decisiones de eventos de esta etapa con la opción que elegiste: las que salieron mal o las de más peso.
	var etapa := m.estado.etapa
	for i in ind.de("decision"):
		if String(reg[i]["etapa"]) != etapa:
			continue
		var d: Dictionary = reg[i]["detalle"]
		var evt: Dictionary = m.eventos._por_id.get(String(d["evento"]), {})
		var ops: Array = evt.get("opciones", []) if evt.get("opciones") is Array else []
		var k := int(d["idx"])
		if k < 0 or k >= ops.size() or bool(evt.get("menor", false)):
			continue
		var op: Dictionary = ops[k]
		var txt := String(op.get("texto", ""))
		if txt.length() > int(c["largo_op"]) or txt == "" or txt.contains("{") or txt.contains("«") or String(evt["titulo"]).contains("«"):
			continue
		var peso := 0.0
		for ef in op.get("efectos", []):
			peso += absf(float(ef.get("delta", 0.0)))
		if bool(d.get("mal", false)):
			res.append(_c("decision_mal", String(evt["titulo"]), _reciente(c, m.estado, reg[i]), txt))
		elif peso >= float(c["decision_impacto"]):
			res.append(_c("decision_bien", String(evt["titulo"]), _reciente(c, m.estado, reg[i]), txt))


static func _reciente(c: Dictionary, e: EstadoSimulacion, a: Dictionary) -> float:
	## 0 a 1: lo de las últimas semanas se recuerda más.
	return clampf(1.0 - float(e.turno_actual - int(a["turno"])) / float(c["semanas_recientes"]), 0.0, 1.0)


static func _sala(m: MotorTurno, tipo: String) -> String:
	var ts: Variant = (m.catalogo_leyes.get("sala_crisis", {}) as Dictionary).get("tipos", {})
	if ts is Dictionary:
		return String((ts as Dictionary).get(tipo, {}).get("nombre", tipo))
	return String(Datos.por_id(ts, tipo).get("nombre", tipo))


static func _llenar(s: String, x: Dictionary) -> String:
	return s.replace("{ref}", String(x["ref"])).replace("{op}", String(x["op"])).replace("{n}", str(int(x["n"])))


static func pregunta(m: MotorTurno, x: Dictionary, debate_id: String) -> String:
	## Pregunta de la moderadora, con lo que hiciste puesto.
	var ps: Array = hecho(m, String(x["h"]))["preguntas"]
	return _llenar(String(ps[Huella.fnv32("%d:%s:%s" % [m.estado.semilla, debate_id, x["h"]]) % ps.size()]), x)


static func ataque(m: MotorTurno, x: Dictionary, estilo: String) -> String:
	## Lo que dice el rival, según el tipo de hecho y su estilo.
	return _llenar(String(cfg(m)["ataques"][hecho(m, String(x["h"]))["tipo"]][estilo]), x)


static func respuesta(m: MotorTurno, x: Dictionary, tono: String) -> String:
	## Lo que dices tú con ese tono sobre el hecho `x`, con sus marcas llenas.
	return _llenar(String(hecho(m, String(x["h"]))["respuestas"][tono]), x)


static func nota(m: MotorTurno, x: Dictionary, tono: String, por_estilo: float) -> float:
	## Puntos de un tono en una ronda de memoria: cuánto calza con lo que pasó, más parte de la lectura del ataque.
	return float(hecho(m, String(x["h"]))["postura"][tono]) + por_estilo * float(cfg(m)["peso_ataque"])


static func remate(m: MotorTurno, veredicto: String, clave: String) -> String:
	## Lo que contesta el rival al final de la ronda ("" sin datos).
	var l: Array = (cfg(m).get("remates", {}) as Dictionary).get(veredicto, [])
	return "" if l.is_empty() else String(l[Huella.fnv32("%d:remate:%s" % [m.estado.semilla, clave]) % l.size()])


static func publico(m: MotorTurno, pts: float) -> float:
	## Parte del público que está contigo (0 a 100) con los puntos que llevas; -1 sin datos.
	var p: Dictionary = cfg(m).get("publico", {})
	return -1.0 if p.is_empty() else clampf(float(p["centro"]) + pts * float(p["por_punto"]), float(p["min"]), float(p["max"]))
