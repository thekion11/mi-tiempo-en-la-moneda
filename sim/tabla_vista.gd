class_name TablaVista
extends RefCounted
## Lecturas de la tabla del Congreso para la interfaz y los bots (ronda 17): presidencias del año, tabla de la semana y proyectos en
## comisión con sus decisiones posibles. Solo lectura de TablaCongreso (salió de ese archivo para dejarlo bajo 450 líneas).


static func presidencias(tb: TablaCongreso) -> Array[Dictionary]:
	## Para la interfaz: [{id, nombre, bancada, sigla, gob}] en el orden de los datos (vacío si aún no hay reparto).
	var _m: MotorTurno = tb._ref.get_ref()
	var res: Array[Dictionary] = []
	var pres: Dictionary = tb.estado().get("pres", TablaCongreso._NADA)
	if pres.is_empty():
		return res
	for k in tb.cfg()["comisiones"]:
		var b := String(pres.get(String(k["id"]), TablaCongreso.GOB))
		var sigla := String(_m.coalicion.partidos[b]["sigla"]) if _m.coalicion.partidos.has(b) else String(_m.estado.partido.get("sigla", ""))
		res.append({"id": k["id"], "nombre": k["nombre"], "bancada": b, "sigla": sigla, "gob": b == TablaCongreso.GOB})
	return res


static func sala(tb: TablaCongreso) -> Array[Dictionary]:
	## Tabla de la semana (solo lectura): [{carta_id, titulo, urgencia, congelado, entra}] en el orden en que compiten por el cupo.
	var _m: MotorTurno = tb._ref.get_ref()
	var res: Array[Dictionary] = []
	if not tb.activo():
		return res
	var libres := int(tb.cfg()["cupo_sala"])
	for x in tb._vencen(_m.estado.dia_actual + _m.estado.dias_por_turno):
		var cid := String(x["p"]["carta_id"])
		var cong := bool(tb.estado().get("p", TablaCongreso._NADA).get(cid, TablaCongreso._NADA).get("cong", false))
		var entra := not cong and libres > 0
		libres -= 1 if entra else 0
		res.append({"carta_id": cid, "titulo": _m._cartas_por_id[cid]["titulo"], "urgencia": tb._urg(x), "congelado": cong, "entra": entra})
	return res


static func en_comision(tb: TablaCongreso) -> Array[Dictionary]:
	## Para la interfaz y los bots: proyectos en trámite con su comisión: [{carta_id, titulo, comision, nombre_comision, bancada, sigla, gob,
	## congelado, semanas, informe, hostilidad, urgencia, recorte, indicaciones, puede: {indicaciones, suma, inmediata}}] (solo lectura).
	var _m: MotorTurno = tb._ref.get_ref()
	var res: Array[Dictionary] = []
	var st := tb.estado()
	if not tb.activo() or st.is_empty():
		return res
	for x in tb._proyectos():
		var cid := String(x["p"]["carta_id"])
		var en: Dictionary = st["p"].get(cid, TablaCongreso._NADA)
		if en.is_empty():
			continue
		var b := String(en["b"])
		var com := tb.comision_de(String(_m._cartas_por_id[cid].get("categoria", "")))
		res.append({"carta_id": cid, "titulo": _m._cartas_por_id[cid]["titulo"], "comision": en["com"], "nombre_comision": com.get("nombre", ""), "bancada": b,
			"sigla": String(_m.coalicion.partidos[b]["sigla"]) if _m.coalicion.partidos.has(b) else "", "gob": b == TablaCongreso.GOB, "congelado": bool(en["cong"]),
			"semanas": int(en["sc"]), "informe": String(en["inf"]), "hostilidad": float(en["h"]), "urgencia": tb._urg(x), "recorte": tb.recorte(cid),
			"indicaciones": bool(en["ind"]), "postergado": int(en["pos"]),
			"puede": {"indicaciones": String(tb.verificar("indicaciones", cid, "").get("razon", "")), "suma": String(tb.verificar("urgencia", cid, "suma").get("razon", "")),
				"inmediata": String(tb.verificar("urgencia", cid, "inmediata").get("razon", ""))}})
	return res
