class_name Jefaturas
extends RefCounted
## Nombramiento de los jefes de instituciones autónomas (dueño, 8-dic-2026, docs/DECISIONES.md §EF punto 4: «4 si»): Contralor, Fiscal
## Nacional, ministros de la Corte Suprema y consejeros del Banco Central, Servel, CPLT, ADP y CMF, con su regla real (quién propone y el
## quórum del Senado, `data/leyes.json › instituciones › jefaturas › cargos`). La vacante se abre en semanas fijas del mandato (ilustrativo)
## y queda abierta `plazo_semanas`; eliges un perfil y el Senado vota. Estado: estado.extra["jefes"] = {cargo: {sem, perfil, nombre, fem}, "rech_<cargo>": sem}
## (nombre ficticio: JefaturasNombres).
## Se guarda como entrada «ext» del módulo «inst» (accion «jefe», a = cargo, b = perfil): mismo replay, sin versión nueva de guardado.


static func _cfg(m: MotorTurno) -> Dictionary:
	return m.catalogo_leyes["instituciones"]["jefaturas"]


static func _st(m: MotorTurno) -> Dictionary:
	return m.estado.extra.get("jefes", {})


static func cargo(m: MotorTurno, id: String) -> Dictionary:
	## Definición del cargo ({id, institucion, cargo, propone, quorum, cita, semanas, verificado}) o {} si no existe.
	for c in _cfg(m)["cargos"]:
		if String(c["id"]) == id:
			return c
	return {}


static func perfil(m: MotorTurno, id: String) -> Dictionary:
	## Perfil de candidato ({id, nombre, bono_votos, efectos}) o {} si no existe.
	for p in _cfg(m)["perfiles"]:
		if String(p["id"]) == id:
			return p
	return {}


static func ventana(m: MotorTurno, id: String) -> Dictionary:
	## Vacante abierta hoy: {abierta, inicio_abs, quedan} (inicio en semanas absolutas; quedan = semanas que le restan, contando esta).
	var c := cargo(m, id)
	var sg := LunaDeMiel.semana(m.estado)
	var plazo := int(_cfg(m)["plazo_semanas"])
	if c.is_empty() or m.estado.etapa != "gobierno":
		return {"abierta": false, "inicio_abs": 0, "quedan": 0}
	if (m.estado.extra.get("remocion", {}).get("vacantes", []) as Array).has(id) and not _por_quina(m, id):  # §IN: la remoción dejó el cargo vacante
		return {"abierta": true, "inicio_abs": m.eventos.semana_abs(), "quedan": -1}
	for w in c["semanas"]:
		if sg >= int(w) and sg < int(w) + plazo and existe(m, c, int(w)):
			return {"abierta": true, "inicio_abs": m.eventos.semana_abs() - (sg - int(w)), "quedan": int(w) + plazo - sg}
	return {"abierta": false, "inicio_abs": 0, "quedan": 0}


static func existe(m: MotorTurno, c: Dictionary, w: int) -> bool:
	## ¿Existe el cargo en la semana `w` del mandato? Su «desde» (año) contra el año de esa semana: no hay Fiscal Nacional antes de 1999,
	## ni consejeros de la ADP antes de 2004, del CPLT antes de 2009, del Servel antes de 2012 ni de la CMF antes de 2018.
	return MotorIndices.anio_inicio(m) + w / 52 >= int(c.get("desde", 0))


static func _por_quina(m: MotorTurno, id: String) -> bool:
	## §IN: la Suprema y el Fiscal Nacional se nombran por quina (Nombramientos) cuando está activa.
	return m.mod != null and m.mod.nom != null and m.mod.nom.es_quina(id)


static func nombrado(m: MotorTurno, id: String) -> bool:
	## ¿Ya se nombró a alguien en la vacante abierta hoy?
	var v := ventana(m, id)
	var st := _st(m)
	return bool(v["abierta"]) and st.has(id) and int((st[id] as Dictionary)["sem"]) >= int(v["inicio_abs"])


static func prob(m: MotorTurno, id: String, perfil_id: String) -> float:
	## Probabilidad (0 a 1) de que el Senado apruebe a un candidato de ese perfil hoy. Solo lectura.
	var c := cargo(m, id)
	var p := perfil(m, perfil_id)
	if c.is_empty() or p.is_empty():
		return 0.0
	return m.legal.prob_acuerdo_senado(m.estado, c["quorum"], int(p["bono_votos"]) + bono_reglas(m, c))


static func bono_reglas(m: MotorTurno, c: Dictionary) -> int:
	## §R8: votos extra que deja la reforma de nombramientos judiciales para los cargos del Poder Judicial y la Fiscalía.
	if m.mod == null or m.mod.reglas == null or not (m.catalogo_leyes["reglas_vigentes"]["instituciones_judiciales"] as Array).has(String(c.get("institucion", ""))):
		return 0
	return int(m.mod.reglas.suma("bono_jefaturas_judiciales"))


static func verificar(m: MotorTurno, id: String, perfil_id: String) -> Dictionary:
	## ¿Se puede proponer ahora? {ok, costo} o {ok:false, razon}.
	var c := cargo(m, id)
	if m.estado.etapa != "gobierno":
		return {"ok": false, "razon": "inst_fuera_de_etapa"}
	if c.is_empty() or perfil(m, perfil_id).is_empty() or String(c["propone"]) == "senado":
		return {"ok": false, "razon": "inst_opcion_invalida"}
	if _por_quina(m, id):
		return {"ok": false, "razon": "jefe_por_quina"}
	if not bool(ventana(m, id)["abierta"]):
		return {"ok": false, "razon": "jefe_sin_vacante"}
	if nombrado(m, id):
		return {"ok": false, "razon": "jefe_ya_nombrado"}
	if int(_st(m).get("rech_" + id, -1)) == m.eventos.semana_abs():
		return {"ok": false, "razon": "jefe_rechazado_semana"}
	var costo := int(_cfg(m)["costo_movimientos"])
	if m.estado.pa_actual < costo:
		return {"ok": false, "razon": "pa_insuficiente", "costo": costo}
	return {"ok": true, "costo": costo}


static func proponer(m: MotorTurno, id: String, perfil_id: String) -> Dictionary:
	## Propone un candidato del perfil elegido y el Senado vota con el quórum real del cargo. Aprobado, aplica los efectos del perfil;
	## rechazado, cuesta capital y se puede intentar otra vez la semana siguiente. {ok, aprobada, voto, efectos} o {ok:false, razon}.
	var v := verificar(m, id, perfil_id)
	if not bool(v["ok"]):
		return v
	var e := m.estado
	var c := cargo(m, id)
	var p := perfil(m, perfil_id)
	e.registrar_entrada("ext", {"modulo": "inst", "accion": "jefe", "a": id, "b": perfil_id})
	e.pa_actual -= int(v["costo"])
	var voto := m.legal.acuerdo_senado(e, c["quorum"], int(p["bono_votos"]) + bono_reglas(m, c))
	var st: Dictionary = _st(m).duplicate(true)
	var aprobada := bool(voto["aprobada"])
	if aprobada:
		st[id] = {"sem": m.eventos.semana_abs(), "perfil": perfil_id}
		st[id].merge(JefaturasNombres.elegir(m, id, m.eventos.semana_abs()))  # su nombre ficticio, sin repetir el de otro cargo ni el de quien sale
		(e.extra.get("remocion", {}).get("vacantes", []) as Array).erase(id)  # §IN: la vacante que dejó una remoción queda cubierta
	else:
		st["rech_" + id] = m.eventos.semana_abs()
	e.extra["jefes"] = st
	var hechos: Array = []
	for ef in (p["efectos"] if aprobada else _cfg(m)["efectos_rechazo"]):
		var e2 := {"ind": ef["ind"], "delta": float(ef["delta"])}
		if String(ef["ind"]) == "aprobacion":
			e2["alcance"] = "nacional"
		m.fx.aplicar_efecto(e2, 1.0, "")
		hechos.append({"ind": ef["ind"], "delta": float(ef["delta"])})
	e.registrar_accion("nombramiento_jefe", {"cargo": id, "perfil": perfil_id, "aprobada": aprobada})
	return {"ok": true, "aprobada": aprobada, "voto": voto, "efectos": hechos}


static func panel(m: MotorTurno) -> Array[Dictionary]:
	## Solo lectura para la interfaz: [{id, cargo, institucion, propone, cita, verificado, abierta, quedan, nombrado, perfil, probs: {perfil: p}}].
	var filas: Array[Dictionary] = []
	for c in _cfg(m)["cargos"]:
		var id := String(c["id"])
		if _por_quina(m, id):
			continue  # §IN: van en la hoja de la quina (PanelQuina)
		if not (c["semanas"] as Array).any(func(w: Variant) -> bool: return existe(m, c, int(w))):
			continue  # en una partida de época, un cargo que aún no existe no se lista (Fiscal Nacional antes de 1999, CMF antes de 2018…)
		var v := ventana(m, id)
		var probs := {}
		for p in _cfg(m)["perfiles"]:
			probs[String(p["id"])] = prob(m, id, String(p["id"]))
		var st: Dictionary = _st(m).get(id, {})
		filas.append({"id": id, "cargo": String(c["cargo"]), "institucion": String(c["institucion"]), "propone": String(c["propone"]), "cita": String(c["cita"]),
			"verificado": bool(c["verificado"]), "abierta": bool(v["abierta"]), "quedan": int(v["quedan"]), "nombrado": nombrado(m, id),
			"perfil": String(st.get("perfil", "")), "probs": probs})
	return filas
