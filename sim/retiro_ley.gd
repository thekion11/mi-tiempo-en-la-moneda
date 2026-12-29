class_name RetiroLey
extends RefCounted
## Retirar un proyecto de ley antes de que se vote (registro de pendientes n.º 35; dueño, 29-dic-2026: «esas 68 tambien agregalas»). El
## reglamento de la Cámara deja que su autor lo retire antes de que se vote: así no queda «desechado» y no espera el año del Art. 68. En el juego vale hasta la última votación (simplificación).
## Tres maneras (data/leyes.json › tabla_congreso › retiro): en silencio, explicándolo o acordándolo con tus aliados. A cambio vuelve parte
## del capital de sus urgencias, a los aliados que lo pedían les molesta y los que no lo querían lo agradecen. Sin azar ni estado propio.


static func cfg(t: TablaCongreso) -> Dictionary:
	## Reglas del retiro (data/leyes.json › tabla_congreso › retiro); {} si no están.
	return t.cfg().get("retiro", {})


static func opcion(t: TablaCongreso, id: String) -> Dictionary:
	## Una de las maneras de retirarlo, por id; {} si no existe.
	for o in cfg(t).get("opciones", []):
		if String(o["id"]) == id:
			return o
	return {}


static func verificar(t: TablaCongreso, accion: String, id: String) -> Dictionary:
	## Lo llama TablaCongreso.verificar con el proyecto ya encontrado en trámite. `id` vacío: si se puede retirar de alguna manera.
	if accion != "retirar" or cfg(t).is_empty():
		return {"ok": false, "razon": "tabla_accion_invalida"}
	if id == "":
		return {"ok": true}
	var o := opcion(t, id)
	if o.is_empty():
		return {"ok": false, "razon": "tabla_accion_invalida"}
	if bool(o.get("con_aliados", false)) and (t._ref.get_ref() as MotorTurno).estado.coalicion.is_empty():
		return {"ok": false, "razon": "retiro_sin_aliados"}
	if (t._ref.get_ref() as MotorTurno).estado.pa_actual < int(o["movimientos"]):
		return {"ok": false, "razon": "pa_insuficiente"}
	return {"ok": true}


static func pagado(m: MotorTurno, cid: String) -> float:
	## Capital que llevas puesto en urgencias de este proyecto desde que lo presentaste por última vez.
	var total := 0.0
	for a in m.estado.registro_acciones:
		var d: Dictionary = a["detalle"]
		if String(a["tipo"]) in ["carta", "presentar", "reingresar"] and String(d.get("id", "")) == cid:  # cada vez que la juegas, la cuenta parte de nuevo
			total = float(m.agenda.urgencia(String(d.get("urgencia", ""))).get("costo_capital", 0.0)) if d.has("urgencia") else 0.0
			if String(a["tipo"]) == "reingresar":
				total *= float(m.catalogo_leyes["agenda"]["reingreso_reducido"]["factor_costo"])
		elif String(a["tipo"]) == "tabla" and String(d.get("carta", "")) == cid and String(d.get("accion", "")) == "urgencia":
			total += float(m.agenda.urgencia(String(d.get("urgencia", ""))).get("costo_capital", 0.0))
	return total


static func aliados(m: MotorTurno, cid: String) -> Dictionary:
	## Aliados que piden y que rechazan los proyectos de esa área: {pide: [id], rechaza: [id]}.
	var cat := String(m._cartas_por_id[cid].get("categoria", ""))
	var res := {"pide": [], "rechaza": []}
	for id in m.estado.coalicion:
		if m.coalicion.partidos[id]["categorias_pedidas"].has(cat):
			res["pide"].append(id)
		elif m.coalicion.partidos[id]["categorias_rechazadas"].has(cat):
			res["rechaza"].append(id)
	return res


static func espera(m: MotorTurno, cid: String, o: Dictionary) -> int:
	## Semanas para volver a presentarlo: las de la manera elegida, o las que falten de su último rechazo (retirar una versión reducida no
	## borra el año del Art. 68).
	var n := int(o.get("espera_semanas", cfg(m.mod.tabla)["espera_semanas"]))
	var reg := m.estado.registro_acciones
	for i in range(reg.size() - 1, -1, -1):
		var d: Dictionary = reg[i]["detalle"]
		if String(reg[i]["etapa"]) != "gobierno":  # de un gobierno anterior: esa espera ya se contó aparte
			break
		if String(reg[i]["tipo"]) != "votacion" or String(d.get("carta", "")) != cid:
			continue
		if not bool(d.get("aprobada", true)):
			var ag: Dictionary = m.catalogo_leyes["agenda"]
			var origen := String(d.get("razon", "")) == "origen" or String(d.get("etapa", "")) == "primer_tramite"
			n = maxi(n, int(ag["semanas_art68_origen" if origen else "cooldown_rechazo_semanas"]) - (m.estado.turno_actual - int(reg[i]["turno"])))
		break
	return n


static func fue_retirada(m: MotorTurno, cid: String) -> bool:
	## Lo último que le pasó en el Congreso fue que la retiraste (no que la rechazaran).
	var reg := m.estado.registro_acciones
	for i in range(reg.size() - 1, -1, -1):
		var d: Dictionary = reg[i]["detalle"]
		if String(d.get("carta", "")) == cid:
			if String(reg[i]["tipo"]) == "votacion":
				return false
			if String(reg[i]["tipo"]) == "ley_retirada" or (String(reg[i]["tipo"]) == "tabla" and String(d.get("accion", "")) == "retirar"):
				return true
	return false


static func prob(m: MotorTurno, cid: String) -> float:
	## Probabilidad de que se apruebe si sigue en trámite (0 a 1); -1 si ya no está.
	var x := m.mod.tabla._buscar(cid)
	if x.is_empty():
		return -1.0
	return m.agenda.prob_hoy(x["p"], bool(x["agenda"]))


static func prever(m: MotorTurno, cid: String, id: String) -> Dictionary:
	## Qué pasaría (solo lectura): {puede, razon, movimientos, capital, aprobacion, pide, rechaza, aliados, espera}.
	var o := opcion(m.mod.tabla, id)
	var v := m.mod.tabla.verificar("retirar", cid, id)
	return {"puede": bool(v["ok"]), "razon": String(v.get("razon", "")), "movimientos": int(o["movimientos"]), "capital": pagado(m, cid) * float(o["devuelve"]), "aprobacion": float(o["aprobacion"]),
			"pide": float(o["pide"]), "rechaza": float(o["rechaza"]), "aliados": aliados(m, cid), "espera": espera(m, cid, o), "noticia": bool(o.get("noticia", false))}


static func aplicar(t: TablaCongreso, cid: String, id: String) -> Dictionary:
	## Retira el proyecto (ya verificado) y lo anota en el registro. Devuelve lo previsto más {ok, texto}.
	var m: MotorTurno = t._ref.get_ref()
	var o := opcion(t, id)
	var r := prever(m, cid, id)
	var x := t._buscar(cid)
	var en: Dictionary = (t._st()["p"] as Dictionary).get(cid, {})
	if bool(x["agenda"]):
		m.estado.agenda.erase(x["p"])
	else:
		m.estado.proyectos_ley.erase(x["p"])
	m.estado.pa_actual -= int(o["movimientos"])
	if float(r["capital"]) > 0.0:
		m.fx.sumar_ind("capital", float(r["capital"]), String(cfg(t)["texto_motivo"]))
	if float(o["aprobacion"]) != 0.0:
		m.fx.sumar_ind("aprobacion", float(o["aprobacion"]), String(cfg(t)["texto_motivo"]))
	for lado: String in ["pide", "rechaza"]:
		for aid in r["aliados"][lado]:
			var c: Dictionary = m.estado.coalicion[aid]
			c["satisfaccion"] = clampf(float(c["satisfaccion"]) + float(o[lado]), 0.0, 100.0)
	if not (r["aliados"]["pide"] as Array).is_empty() or not (r["aliados"]["rechaza"] as Array).is_empty():
		m.coalicion._recalcular_apoyo()
	if bool(en.get("cong", false)) or String(en.get("inf", "")) == "desf":  # la bancada que lo trababa en la comisión lo agradece
		TablaDecisiones._confianza(m, String(en["b"]), float(cfg(t)["confianza"]))
	m.agenda.anular_carta(cid)
	m.estado.agenda_rechazos[cid] = m.eventos.semana_abs() + int(r["espera"])
	var reg := {"accion": "retirar", "carta": cid, "modo": id, "comision": en.get("com", ""), "bancada": en.get("b", "")}
	if bool(o.get("noticia", false)):
		reg.merge({"prensa": "respuesta_fallida", "ref": String(m._cartas_por_id[cid]["titulo"])})
	m.estado.registrar_accion("tabla", reg, true)
	(t._st()["p"] as Dictionary).erase(cid)
	t._poner_recargos(t._proyectos(), t._sem())
	r.merge({"ok": true, "texto": String(o["dice"])})
	return r
