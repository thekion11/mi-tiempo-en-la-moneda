class_name OposicionOfensiva
extends RefCounted
## §R11 (revisión del 22-dic-2026): la oposición no solo espera. Acciones propias con costo y riesgo, según la Constitución:
## fiscalizar (solicitar antecedentes, art. 52 N° 1 a), comisión especial investigadora (art. 52 N° 1 c), interpelar a un ministro
## (art. 52 N° 1 b), acusación constitucional contra un ministro (arts. 52 N° 2 y 53 N° 1), leyes alternativas (mociones; las que crean
## gasto son de iniciativa exclusiva del Presidente, art. 65, y van como propuesta programática) y la alianza para la próxima elección
## (pactos y primarias, Ley 20.640). Fiscalizar junta antecedentes que hacen prosperar la interpelación y la acusación; las leyes
## alternativas y la alianza dejan votos para la campaña siguiente (estado.extra["opo_legado"], lo suma CampanaDecisiones el día 1).
## Cifras en data/leyes.json › oposicion_ofensiva. La llama MotorOposicion (mismas entradas «opo» del guardado: {accion, id}).
## Estado propio dentro de estado.opo: evidencia, ofe {accion: veces}, ult {accion: semana}, leyes [ids], alianza.

const ACCIONES := ["fiscalizar", "investigadora", "interpelar", "acusar", "ley_alt", "alianza"]
const SIN_CONGRESO_OK := ["alianza"]  # en una época sin Congreso solo queda la alianza
const SECCION := {"investigadora": "investigadora", "interpelar": "interpelacion", "acusar": "acusacion"}  # acción -> sección de datos


static func cfg(m: MotorTurno) -> Dictionary:
	## Sección oposicion_ofensiva de leyes.json ({} si no está: las acciones no se ofrecen).
	return m.catalogo_leyes.get("oposicion_ofensiva", {})


static func disposicion(m: MotorTurno, st: Dictionary) -> float:
	## Cuánto acompañan los otros partidos de oposición tus firmas y votos (0..1): cohesión de tu partido, desgaste del gobierno y alianza.
	var d: Dictionary = cfg(m)["disposicion"]
	var ali := Datos.por_id(cfg(m)["alianza"]["opciones"], String(st.get("alianza", "")))
	var v := float(d["base"]) + float(d["por_cohesion"]) * (m.estado.ind("cohesion") - float(d["centro"])) + float(d["por_rival"]) * (float(d["centro"]) - m.estado.ind("rival")) + float(ali.get("disposicion", 0.0))
	return clampf(v, float(d["min"]), float(d["max"]))


static func votos(m: MotorTurno, st: Dictionary) -> Dictionary:
	## Firmas y votos con que cuentas en cada cámara: {dip, sen, n_dip, n_sen}. Tu bancada + la parte dispuesta del bloque opositor.
	var h: Dictionary = m.catalogo_leyes["hemiciclo"]
	var n_sen := int(h["total_senadores"])
	var n_dip := int(h["total_diputados"])
	var sen := int(m.estado.partido.get("escanos_propios", m.catalogo_leyes["congreso"]["escanos_propios_defecto"]))
	var dip := roundi(float(sen) * float(n_dip) / float(maxi(1, n_sen)))
	var electo: Dictionary = m.estado.extra.get("congreso", {})
	if not electo.is_empty():
		sen = int(electo.get("senadores", 0)) + int(electo.get("pacto_senadores", 0))
		dip = int(electo.get("diputados", 0)) + int(electo.get("pacto_diputados", 0))
	var k := float(cfg(m)["bloque_opositor"]) * disposicion(m, st)
	return {"dip": mini(n_dip, dip + roundi(k * float(n_dip))), "sen": mini(n_sen, sen + roundi(k * float(n_sen))), "n_dip": n_dip, "n_sen": n_sen}


static func _bono(m: MotorTurno, st: Dictionary, accion: String) -> float:
	return float(cfg(m)["bono_postura"].get(String(st.get("postura", "")), {}).get(accion, 0.0))


static func _veces(st: Dictionary, accion: String) -> int:
	return int((st.get("ofe", {}) as Dictionary).get(accion, 0))


static func _espera_ok(m: MotorTurno, st: Dictionary, accion: String, espera: int) -> bool:
	var ult := int((st.get("ult", {}) as Dictionary).get(accion, -1000))
	return ult + espera <= m.estado.turno_actual


static func evidencia(st: Dictionary) -> int:
	## Antecedentes reunidos en este periodo de oposición.
	return int(st.get("evidencia", 0))


static func prob(m: MotorTurno, st: Dictionary, accion: String, id: String) -> float:
	## Probabilidad de que la acción prospere (la que muestra la interfaz y la que se sortea). Acusación: Cámara × Senado.
	var c := cfg(m)
	match accion:
		"fiscalizar":
			return clampf(float(Datos.por_id(c["fiscalizar"]["temas"], id).get("prob", 0.0)) + _bono(m, st, accion), 0.0, 1.0)
		"investigadora":
			return clampf(float(c["investigadora"]["prob"]) + _bono(m, st, accion), 0.0, 1.0)
		"interpelar":
			var i: Dictionary = c["interpelacion"]
			return clampf(float(i["prob_base"]) + float(i["por_evidencia"]) * float(evidencia(st)) + _bono(m, st, accion), 0.0, float(i["prob_max"]))
		"acusar":
			var p := prob_camaras(m, st)
			return float(p["camara"]) * float(p["senado"])
		"ley_alt":
			return clampf(float(Datos.por_id(c["ley_alternativa"]["temas"], id).get("prob", 0.0)) + _bono(m, st, accion), 0.0, 1.0)
		"alianza":
			var o := Datos.por_id(c["alianza"]["opciones"], id)
			return clampf(float(o.get("prob", 1.0)) + (_bono(m, st, accion) if o.has("prob") else 0.0), 0.0, 1.0)
	return 0.0


static func prob_camaras(m: MotorTurno, st: Dictionary) -> Dictionary:
	## Acusación: probabilidad de que la Cámara declare que ha lugar y de que el Senado condene. {camara, senado}.
	var a: Dictionary = cfg(m)["acusacion"]
	var v := votos(m, st)
	var extra := float(a["por_evidencia"]) * float(maxi(0, evidencia(st) - int(a["evidencia_min"]))) + _bono(m, st, "acusar")
	var f := func(propios: int, n: int) -> float:
		return clampf(0.5 + float(a["pendiente"]) * (float(propios) / float(maxi(1, n)) - 0.5) + extra, float(a["prob_min"]), float(a["prob_max"]))
	return {"camara": f.call(int(v["dip"]), int(v["n_dip"])), "senado": f.call(int(v["sen"]), int(v["n_sen"]))}


static func verificar(m: MotorTurno, st: Dictionary, accion: String, id: String) -> Dictionary:
	## ¿Se puede ahora? {ok, costo} o {ok:false, razon}. MotorOposicion ya comprobó que estás en la oposición.
	var c := cfg(m)
	if c.is_empty():
		return {"ok": false, "razon": "opo_opcion_invalida"}
	if m.legal.sin_congreso() and not SIN_CONGRESO_OK.has(accion):
		return {"ok": false, "razon": "opo_sin_congreso"}
	var t := m.estado.turno_actual
	var usos: Dictionary = st.get("usos", {})
	var v := votos(m, st)
	var costo := 0.0
	match accion:
		"fiscalizar":
			if Datos.por_id(c["fiscalizar"]["temas"], id).is_empty():
				return {"ok": false, "razon": "opo_opcion_invalida"}
			if int(usos.get("fiscalizar", -1)) == t:
				return {"ok": false, "razon": "opo_ya_esta_semana"}
			if float(v["dip"]) < float(c["fiscalizar"]["quorum_presentes"]) * float(v["n_dip"]) * float(m.catalogo_leyes["congreso"]["asistencia_presentes"]):
				return {"ok": false, "razon": "opo_sin_firmas"}
			costo = float(c["fiscalizar"]["costo"])
		"investigadora", "interpelar", "acusar":
			var a: Dictionary = c[String(SECCION[accion])]
			if int(usos.get("ofensiva", -1)) == t:
				return {"ok": false, "razon": "opo_ya_esta_semana"}
			if _veces(st, accion) >= int(a["max_por_periodo"]):
				return {"ok": false, "razon": "opo_tope_periodo"}
			if a.has("espera") and not _espera_ok(m, st, accion, int(a["espera"])):
				return {"ok": false, "razon": "opo_ya_esta_semana"}
			if a.has("quorum_ejercicio") and float(v["dip"]) < float(a["quorum_ejercicio"]) * float(v["n_dip"]):
				return {"ok": false, "razon": "opo_sin_firmas"}
			if accion == "acusar":
				if int(v["dip"]) < int(a["firmas_min"]):
					return {"ok": false, "razon": "opo_sin_firmas"}
				if evidencia(st) < int(a["evidencia_min"]):
					return {"ok": false, "razon": "opo_sin_evidencia"}
			costo = float(a["costo"])
		"ley_alt":
			var l: Dictionary = c["ley_alternativa"]
			if Datos.por_id(l["temas"], id).is_empty() or (st.get("leyes", []) as Array).has(id):
				return {"ok": false, "razon": "opo_opcion_invalida"}
			if _veces(st, accion) >= int(l["max_por_periodo"]):
				return {"ok": false, "razon": "opo_tope_periodo"}
			if not _espera_ok(m, st, accion, int(l["espera"])):
				return {"ok": false, "razon": "opo_ya_esta_semana"}
			costo = float(l["costo"])
		"alianza":
			var o := Datos.por_id(c["alianza"]["opciones"], id)
			if o.is_empty():
				return {"ok": false, "razon": "opo_opcion_invalida"}
			if String(st.get("alianza", "")) != "":
				return {"ok": false, "razon": "opo_tope_periodo"}
			if t < int(c["alianza"]["desde_semana"]):
				return {"ok": false, "razon": "opo_alianza_temprano"}
			if (st.get("leyes", []) as Array).size() < int(o.get("requiere_leyes", 0)):
				return {"ok": false, "razon": "opo_faltan_leyes"}
		_:
			return {"ok": false, "razon": "opo_opcion_invalida"}
	return {"ok": true, "costo": costo} if m.estado.ind("capital") >= costo else {"ok": false, "razon": "opo_sin_capital"}


static func actuar(m: MotorTurno, st: Dictionary, accion: String, id: String, suerte: Callable) -> Dictionary:
	## Resuelve la acción (ya verificada y cobrada): {exito, efectos, detalle}. Escribe en st; los efectos los aplica MotorOposicion.
	## suerte(clave, prob) -> bool: el azar propio de la oposición (no consume el de la partida).
	var c := cfg(m)
	var t := m.estado.turno_actual
	for k in ["usos", "ofe", "ult"]:
		if not st.has(k):
			st[k] = {}
	st["ofe"][accion] = _veces(st, accion) + 1
	st["ult"][accion] = t
	var p := prob(m, st, accion, id)
	var exito := true
	var efectos: Array = []
	var detalle := {}
	var tope_ev := int(c["evidencia_max"])
	match accion:
		"fiscalizar":
			st["usos"]["fiscalizar"] = t
			var tf := Datos.por_id(c["fiscalizar"]["temas"], id)
			exito = suerte.call("fis:" + id, p)
			efectos = tf["hallazgo"] if exito else tf["nada"]
			if exito:
				st["evidencia"] = mini(tope_ev, evidencia(st) + int(tf["evidencia"]))
		"investigadora":
			st["usos"]["ofensiva"] = t
			var a: Dictionary = c["investigadora"]
			exito = suerte.call("inv", p)
			efectos = a["exito"] if exito else a["mal"]
			if exito:
				st["evidencia"] = mini(tope_ev, evidencia(st) + int(a["evidencia"]))
		"interpelar":
			st["usos"]["ofensiva"] = t
			var a: Dictionary = c["interpelacion"]
			exito = suerte.call("int", p)
			efectos = a["exito"] if exito else a["mal"]
			st["evidencia"] = maxi(0, evidencia(st) - int(a["usa_evidencia"]))
		"acusar":
			st["usos"]["ofensiva"] = t
			var a: Dictionary = c["acusacion"]
			var pc := prob_camaras(m, st)
			var camara: bool = suerte.call("acu_camara", float(pc["camara"]))
			var senado: bool = camara and suerte.call("acu_senado", float(pc["senado"]))
			exito = senado
			efectos = a["aprobada"] if senado else (a["senado_rechaza"] if camara else a["camara_rechaza"])
			detalle = {"camara": camara, "senado": senado}
			st["evidencia"] = 0
		"ley_alt":
			var tl := Datos.por_id(c["ley_alternativa"]["temas"], id)
			if not st.has("leyes"):
				st["leyes"] = []
			(st["leyes"] as Array).append(id)
			exito = suerte.call("ley:" + id, p)
			efectos = tl["efectos"] if exito else tl["mal"]
			_legar(m, "programa", float(tl["programa"]) * (1.0 if exito else 0.5))  # discutida o no, queda en tu programa (a medias si nadie la discutió)
		"alianza":
			var o := Datos.por_id(c["alianza"]["opciones"], id)
			st["alianza"] = id
			exito = suerte.call("ali:" + id, p) if o.has("prob") else true
			efectos = (o["efectos"] as Array) + ([] if exito else o.get("mal", []))
			_legar(m, "alianza", float(o["huella"]) if exito else float(o.get("mal_huella", 0.0)))
	if accion != "alianza":  # §R13: lo que sale bien o mal pesa en tus primarias internas (la acusación que cae en el Senado no suma ni resta)
		PrimariasPartido.registrar_accion(m, st, accion, exito, accion == "acusar" and bool(detalle.get("camara", false)) and not exito)
	return {"exito": exito, "efectos": efectos, "detalle": detalle}


static func _legar(m: MotorTurno, fuente: String, puntos: float) -> void:
	## Lo que esta oposición deja para la campaña siguiente (puntos de voto que suma CampanaDecisiones el día 1 de esa campaña).
	var e := m.estado
	var lg: Dictionary = e.extra.get("opo_legado", {})
	if int(lg.get("ciclo", -1)) != e.ciclo + 1:
		lg = {"ciclo": e.ciclo + 1, "programa": 0.0, "alianza": 0.0}
	var c := cfg(m)
	if fuente == "programa":
		lg["programa"] = minf(float(lg["programa"]) + puntos, float(c["programa_tope"]))
	else:
		lg["alianza"] = puntos
	e.extra["opo_legado"] = lg


static func legado(m: MotorTurno, ciclo: int) -> float:
	## Puntos de voto que la oposición dejó para la campaña del ciclo dado (con tope); 0 si no dejó nada.
	var lg: Dictionary = m.estado.extra.get("opo_legado", {})
	if lg.is_empty() or int(lg.get("ciclo", -1)) != ciclo or cfg(m).is_empty():
		return 0.0
	return clampf(float(lg.get("programa", 0.0)) + float(lg.get("alianza", 0.0)), -float(cfg(m)["legado_tope"]), float(cfg(m)["legado_tope"]))


static func vista(m: MotorTurno, st: Dictionary) -> Dictionary:
	## Para la interfaz: {evidencia, votos, disposicion, legado, prob_camaras, alianza, leyes}.
	return {"evidencia": evidencia(st), "votos": votos(m, st), "disposicion": disposicion(m, st), "legado": legado(m, m.estado.ciclo + 1),
			"prob_camaras": prob_camaras(m, st), "alianza": String(st.get("alianza", "")), "leyes": (st.get("leyes", []) as Array).duplicate()}
