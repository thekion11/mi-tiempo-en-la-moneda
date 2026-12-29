class_name NombramientosSenado
extends RefCounted
## Reglas de la quina (Nombramientos, docs/DECISIONES.md §IN): proponer, las gestiones antes de votar, la votación del Senado por los dos
## tercios en ejercicio (art. 78 y art. 85; el acuerdo usa un azar propio de la vacante), el rechazo (la Corte reemplaza al rechazado y
## esperas), retirar el nombre, la reacción a un rechazo por un voto, el nombramiento y su huella (efectos del perfil, promesa a una
## bancada, sombra que puede volver y eventos del nombrado). Votos = los del Senado de hoy (MotorLegal) + lo que aporta la persona
## (mérito e independencia suman, la cercanía resta votos de la oposición y suma uno de los tuyos) + gestiones + reglas vigentes.
## Cifras en leyes.json › instituciones › quina (ilustrativas). Sin estado propio: escribe en Nombramientos.st().

const _NADA := {}
const _VACIA: Array = []


static func gestion_def(m: MotorTurno, gid: String) -> Dictionary:
	## Definición de una gestión antes de votar ({} si no existe).
	for g in m.catalogo_leyes["instituciones"]["quina"]["gestiones"]:
		if String(g["id"]) == gid:
			return g
	return {}


static func oferta_def(m: MotorTurno, oid: String) -> Dictionary:
	## Definición de una oferta a una bancada ({} si no existe).
	for o in gestion_def(m, "negociar_bancada").get("ofertas", _VACIA):
		if String(o["id"]) == oid:
			return o
	return {}


static func inclinacion(m: MotorTurno, bid: String, cand: Dictionary) -> float:
	## Cuánto se inclina una bancada por esta persona: su afinidad con el gobierno (Bancadas) más lo que piden o rechazan de lo que a la
	## persona le gusta o le incomoda (categorías de carta). Solo lectura.
	var b := m.mod.bancadas
	if not b.activo() or not m.coalicion.partidos.has(bid):
		return 0.0
	var lean: Dictionary = b.cfg()["lean"]
	var p: Dictionary = m.coalicion.partidos[bid]
	var x := b.inclinacion(bid, "")
	for g in cand.get("gusta", _VACIA):
		x += float(lean["pide"]) if (p["categorias_pedidas"] as Array).has(g) else (float(lean["rechaza"]) if (p["categorias_rechazadas"] as Array).has(g) else 0.0)
	for g in cand.get("incomoda", _VACIA):
		x -= float(lean["pide"]) if (p["categorias_pedidas"] as Array).has(g) else 0.0
	return x


static func aporte(m: MotorTurno, cand: Dictionary) -> int:
	## Votos que la persona suma o resta por sí misma (quina › votos).
	var v: Dictionary = m.catalogo_leyes["instituciones"]["quina"]["votos"]
	var x := float(v["por_merito"]) * (float(cand["merito"]) - float(v["merito_ref"])) + float(v["por_indep"]) * maxf(0.0, float(cand["independencia"]) - float(v["indep_ref"]))
	x -= minf(float(v["tope_cerc"]), float(v["por_cerc"]) * maxf(0.0, float(cand["cercania"]) - float(v["cerc_ref"])))
	if int(cand["cercania"]) >= int(v["cerc_propios"]):
		x += float(v["propios_cerc"])
	return roundi(x) + int(v["ajuste"])


static func votos(m: MotorTurno, nom: Nombramientos, v: Dictionary, cand: Dictionary) -> Dictionary:
	## Votos esperados hoy para esta persona, sin azar: {base, aporte, gestiones, reglas, total, minimo, n, prob}.
	var c := Jefaturas.cargo(m, String(v["cargo"]))
	var hoy := m.legal.senado_hoy(m.estado, c["quorum"])
	var d := nom.datos_vac(v)
	var ap := aporte(m, cand)
	var ges := int(d.get("votos", _NADA).get(String(cand["id"]), 0)) + (int(d.get("bono", 0)) if not d.is_empty() else 0)
	var rg := Jefaturas.bono_reglas(m, c)
	var total := clampi(int(hoy["votos"]) + ap + ges + rg, 0, int(hoy["total"]))
	var r := int(hoy["ruido"]) + int(m.catalogo_leyes["instituciones"]["quina"]["votos"]["ruido_extra"])  # ausencias y senadores en el pasillo
	var ok := 0
	for k in range(-r, r + 1):
		if clampi(total + k, 0, int(hoy["total"])) >= int(hoy["minimo"]):
			ok += 1
	return {"base": int(hoy["votos"]), "aporte": ap, "gestiones": ges, "reglas": rg, "total": total, "minimo": int(hoy["minimo"]), "n": int(hoy["total"]),
		"ruido": r, "prob": float(ok) / float(2 * r + 1)}


static func ganancia_bancada(m: MotorTurno, cand: Dictionary, bid: String, oid: String) -> int:
	## Votos que una bancada te da por esta persona con esa oferta (0: no te escucha).
	var g := gestion_def(m, "negociar_bancada")
	var o := oferta_def(m, oid)
	if o.is_empty():
		return 0
	var x := float(o["swing"]) * (float(g["votos_base"]) + float(g["por_inclinacion"]) * inclinacion(m, bid, cand))
	return clampi(roundi(x), 0, int(g["tope"]))


static func bancadas(m: MotorTurno, cand: Dictionary) -> Array[Dictionary]:
	## Las bancadas que más se inclinan por esta persona (quina › gestiones › negociar_bancada › bancadas_max): [{id, sigla, nombre, votos}].
	var res: Array[Dictionary] = []
	if not m.mod.bancadas.activo():
		return res
	for b in m.mod.bancadas.lista():
		res.append({"id": String(b["id"]), "sigla": String(b["sigla"]), "nombre": String(b["nombre"]), "votos": ganancia_bancada(m, cand, String(b["id"]), "cargo"),
			"incl": inclinacion(m, String(b["id"]), cand)})
	res.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["incl"]) > float(b["incl"]) or (float(a["incl"]) == float(b["incl"]) and String(a["id"]) < String(b["id"])))
	return res.slice(0, int(gestion_def(m, "negociar_bancada")["bancadas_max"]))


static func _en_quina(nom: Nombramientos, v: Dictionary, cand: String) -> Dictionary:
	for x in nom.quina(v):
		if String(x["id"]) == cand:
			return x
	return {}


static func verificar(m: MotorTurno, nom: Nombramientos, accion: String, a: String, cand: String, b: String) -> Dictionary:
	## ¿Se puede hacer ahora? {ok, ...} o {ok:false, razon}. `a` es el cargo (o el id del evento en quina_decidir).
	var c := nom.cfg()
	if m.estado.etapa != "gobierno":
		return {"ok": false, "razon": "inst_fuera_de_etapa"}
	if accion == "quina_decidir" and a.begins_with(TomaRazon.PREFIJO):
		return TomaRazon.verificar(nom, a, int(b))
	if accion == "quina_decidir" and a.begins_with(InstitucionesNuevas.PREFIJO):
		return InstitucionesNuevas.verificar(nom, m, a, int(b))
	if accion == "quina_decidir":
		var p: Dictionary = nom.leer().get("pend", _NADA)
		if p.is_empty() or String(p["id"]) != a:
			return {"ok": false, "razon": "evento_sin_decision"}
		if int(b) < 0 or int(b) >= (c["eventos"][String(p["tipo"])]["opciones"] as Array).size():
			return {"ok": false, "razon": "opcion_invalida"}
		return {"ok": true}
	var v := nom.vacante(a)
	if v.is_empty():
		return {"ok": false, "razon": "jefe_sin_vacante"}
	var d := nom.datos_vac(v)
	var prop := String(d.get("prop", ""))
	var sem := m.eventos.semana_abs()
	match accion:
		"quina_elegir":
			if int(d.get("espera", -1)) > sem:
				return {"ok": false, "razon": "quina_espera", "semanas": int(d["espera"]) - sem}
			if prop != "":
				return {"ok": false, "razon": "quina_ya_propuesto"}
			if _en_quina(nom, v, cand).is_empty():
				return {"ok": false, "razon": "inst_opcion_invalida"}
			if m.estado.pa_actual < int(c["costo_proponer"]):
				return {"ok": false, "razon": "pa_insuficiente", "costo": int(c["costo_proponer"])}
			return {"ok": true, "costo": int(c["costo_proponer"])}
		"quina_gestion":
			var x := _en_quina(nom, v, cand)
			var partes := b.split("|")
			var g := gestion_def(m, partes[0])
			if x.is_empty() or g.is_empty() or partes.size() < 3:
				return {"ok": false, "razon": "inst_opcion_invalida"}
			if not bool(g.get("antes_de_proponer", false)) and prop != cand:
				return {"ok": false, "razon": "quina_sin_propuesta"}
			var hechas: Array = x["gestiones"]
			if hechas.size() >= int(c["max_gestiones"]):
				return {"ok": false, "razon": "quina_sin_gestiones"}
			if hechas.has(String(g["id"])):
				return {"ok": false, "razon": "quina_gestion_hecha"}
			if String(g.get("vedada_por", "")) != "" and nom.reforma():
				return {"ok": false, "razon": "quina_gestion_vedada"}
			if m.estado.pa_actual < int(g["movimientos"]):
				return {"ok": false, "razon": "pa_insuficiente", "costo": int(g["movimientos"])}
			if String(g["id"]) == "negociar_bancada":
				return _verificar_bancada(m, nom, x, partes[1], partes[2], int(g["movimientos"]))
			return {"ok": true, "costo": int(g["movimientos"])}
		"quina_votar", "quina_retirar":
			if prop == "":
				return {"ok": false, "razon": "quina_sin_propuesta"}
			return {"ok": true}
		"quina_reaccion":
			var u: Dictionary = d.get("ultimo", _NADA)
			if u.is_empty() or not bool(u.get("falto_uno", false)) or bool(u.get("reac", false)):
				return {"ok": false, "razon": "evento_sin_decision"}
			if int(b) < 0 or int(b) >= (c["reaccion_un_voto"] as Array).size():
				return {"ok": false, "razon": "opcion_invalida"}
			return {"ok": true}
	return {"ok": false, "razon": "inst_opcion_invalida"}


static func _verificar_bancada(m: MotorTurno, nom: Nombramientos, x: Dictionary, bid: String, oid: String, costo: int) -> Dictionary:
	var o := oferta_def(m, oid)
	if o.is_empty() or not bancadas(m, x).any(func(f: Dictionary) -> bool: return String(f["id"]) == bid):
		return {"ok": false, "razon": "oferta_invalida"}
	var cap := float(o.get("capital", 0.0))
	if o.has("usa"):
		if m.mod.bancadas.cupo_libre(String(o["usa"])) == 0:
			return {"ok": false, "razon": "sin_cupo_cargos"}
		cap = float(m.mod.bancadas.costos(String(o["usa"]), bid)["capital"])
	elif not (nom.leer().get("prom", _NADA) as Dictionary).is_empty():
		return {"ok": false, "razon": "quina_promesa_pendiente"}
	if m.estado.ind("capital") < cap:
		return {"ok": false, "razon": "capital_insuficiente", "costo": cap}
	var gan := ganancia_bancada(m, x, bid, oid)
	if gan <= 0:
		return {"ok": false, "razon": "bancada_no_escucha"}
	return {"ok": true, "costo": costo, "votos": gan, "capital": cap}


static func actuar(m: MotorTurno, nom: Nombramientos, accion: String, a: String, cand: String, b: String) -> Dictionary:
	## Verifica, registra la entrada «ext» (módulo «inst») y aplica.
	var v := verificar(m, nom, accion, a, cand, b)
	if not bool(v["ok"]):
		return v
	m.estado.registrar_entrada("ext", {"modulo": Nombramientos.MODULO, "accion": accion, "a": a if cand == "" else "%s|%s" % [a, cand], "b": b})
	return _hacer(m, nom, accion, a, cand, b, v)


static func reproducir(m: MotorTurno, nom: Nombramientos, ent: Dictionary) -> void:
	## Replay de una entrada quina_*.
	var accion := String(ent["accion"])
	if accion == "quina_tc":
		SillasTC.reproducir(m, nom, ent)
		return
	var partes := String(ent["a"]).split("|")
	var cand := partes[1] if partes.size() > 1 else ""
	var v := verificar(m, nom, accion, partes[0], cand, String(ent["b"]))
	if bool(v["ok"]):
		_hacer(m, nom, accion, partes[0], cand, String(ent["b"]), v)


static func _hacer(m: MotorTurno, nom: Nombramientos, accion: String, cid: String, cand: String, b: String, ver: Dictionary) -> Dictionary:
	var c := nom.cfg()
	var e := m.estado
	var sem := m.eventos.semana_abs()
	if accion == "quina_decidir" and cid.begins_with(TomaRazon.PREFIJO):
		return TomaRazon.decidir(m, nom, int(b))
	if accion == "quina_decidir" and cid.begins_with(InstitucionesNuevas.PREFIJO):
		return InstitucionesNuevas.decidir(m, nom, int(b))
	if accion == "quina_decidir":
		return _decidir(m, nom, int(b))
	var v := nom.vacante(cid)
	var d := nom.datos_vac(v, true)
	match accion:
		"quina_elegir":
			e.pa_actual -= int(ver["costo"])
			d["prop"] = cand
			e.registrar_accion("quina", {"cargo": cid, "fase": "propone", "cand": cand})
			return {"ok": true}
		"quina_gestion":
			var partes := b.split("|")
			var gid := partes[0]
			var g := gestion_def(m, gid)
			e.pa_actual -= int(ver["costo"])
			(d["ges"].get_or_add(cand, []) as Array).append(gid)
			var x := nom.candidato(cand)
			var gan := 0
			var res := {"ok": true, "gestion": gid}
			match gid:
				"audiencia_previa":
					(d["visto"] as Array).append(cand)
					res["sombra"] = String(x["sombra"])
				"defender_en_comision":
					gan = clampi(roundi(float(g["base"]) + float(g["por_merito"]) * (float(x["merito"]) - float(g["merito_ref"]))), 1, int(g["tope"]))
				"negociar_bancada":
					gan = int(ver["votos"])
					_bancada(m, nom, cid, partes[1], partes[2], float(ver["capital"]))
				"reunion_privada":
					gan = int(g["votos"])
					if nom.azar("filtra:%s:%s:%d" % [String(v["clave"]), cand, sem]) < float(g["prob_filtracion"]):
						res["filtrada"] = true
						res["efectos"] = nom.efectos(g["efectos_filtracion"])
						nom.aviso("filtra_" + cid, "aviso_filtracion", {"candidato": String(x["nombre"])})
						var mj := _ministro_justicia(m)
						if mj != "":  # el escándalo puede crecer hasta un caso de corrupción (CasosCorrupcion lo lee la semana siguiente)
							e.registrar_accion("escandalo_ministro", {"ministro": mj, "quina": cid}, true)
			d["votos"][cand] = int(d["votos"].get(cand, 0)) + gan
			res["votos"] = gan
			e.registrar_accion("quina", {"cargo": cid, "fase": "gestion", "cand": cand, "gestion": gid, "votos": gan})
			return res
		"quina_votar":
			return _votar(m, nom, v, d, sem)
		"quina_retirar":
			var ef := nom.efectos(c["retirar"]["efectos"])
			(d["fuera"] as Array).append(String(d["prop"]))
			e.registrar_accion("quina", {"cargo": cid, "fase": "retira", "cand": String(d["prop"])})
			d["prop"] = ""
			return {"ok": true, "efectos": ef}
		"quina_reaccion":
			var op: Dictionary = c["reaccion_un_voto"][int(b)]
			d["ultimo"]["reac"] = true
			d["bono"] = int(d.get("bono", 0)) + int(op.get("votos_siguiente", 0))
			return {"ok": true, "efectos": nom.efectos(op["efectos"])}
	return {"ok": false, "razon": "inst_opcion_invalida"}


static func _ministro_justicia(m: MotorTurno) -> String:
	for id in m.estado.gabinete:
		if m.gabinete.slot_de(String(id)) == "min_justicia":
			return String(id)
	return ""


static func _bancada(m: MotorTurno, nom: Nombramientos, cid: String, bid: String, oid: String, cap: float) -> void:
	## Paga la oferta a la bancada: un cargo de su cupo (con la confianza que suma) o la promesa del próximo nombre.
	var o := oferta_def(m, oid)
	var bc := m.mod.bancadas
	var texto := String(bc.cfg()["texto_motivo"])
	m.fx.sumar_ind("capital", -cap, texto)
	if o.has("usa"):
		var cs := bc.costos(String(o["usa"]), bid)
		m.fx.sumar_ind("cohesion", -float(cs["cohesion"]), texto)
		bc.usar_cupo(String(o["usa"]), 1)
		_confianza(m, bid, float(bc.oferta(String(o["usa"])).get("confianza", 0.0)))
	else:
		nom.st()["prom"] = {"b": bid, "sem": m.eventos.semana_abs(), "cargo": cid}


static func _confianza(m: MotorTurno, bid: String, delta: float) -> void:
	## Suma confianza a la memoria de una bancada (Bancadas): lo cumplido sube, la promesa rota baja.
	var bc := m.mod.bancadas
	var s: Dictionary = bc._st()
	var b: Dictionary = (s["b"] as Dictionary).get_or_add(bid, {"conf": float(bc.cfg()["confianza_inicial"]), "ap": 0, "ap_sem": 0, "rotas": 0, "ok": 0})
	b["conf"] = clampf(float(b["conf"]) + delta, 0.0, 100.0)
	if delta < 0.0:
		b["rotas"] = int(b["rotas"]) + 1


static func _votar(m: MotorTurno, nom: Nombramientos, v: Dictionary, d: Dictionary, sem: int) -> Dictionary:
	var c := nom.cfg()
	var cid := String(v["cargo"])
	var cand := String(d["prop"])
	var x := nom.candidato(cand)
	var q := votos(m, nom, v, x)
	var r := nom.rng("voto:%s:%s:%d" % [String(v["clave"]), cand, sem])  # azar propio de la vacante: no toca el de la partida
	var si := clampi(int(q["total"]) + r.randi_range(-int(q["ruido"]), int(q["ruido"])), 0, int(q["n"]))
	var voto := {"aprobada": si >= int(q["minimo"]), "senado": si, "min_senado": int(q["minimo"]), "total_senado": int(q["n"])}
	var no := int(voto["total_senado"]) - int(voto["senado"])
	voto["ausentes"] = mini(no, roundi(nom.azar("aus:%s:%d" % [String(v["clave"]), sem]) * float(c["votos"]["ausentes_max"])))
	d["bono"] = 0
	if bool(voto["aprobada"]):
		var en := {}
		for f in nom.quina(v):
			if String(f["id"]) == cand:
				en = f
		var ef := nombrar(m, nom, v, en if not en.is_empty() else x, voto)
		return {"ok": true, "aprobada": true, "voto": voto, "efectos": ef, "falto_uno": false}
	var ef2 := nom.efectos(c["efectos_rechazo"])
	(d["fuera"] as Array).append(cand)
	d["prop"] = ""
	d["espera"] = sem + int(c["espera_rechazo"])
	var falto := int(voto["senado"]) == int(voto["min_senado"]) - 1
	d["ultimo"] = {"cand": cand, "nombre": String(x["nombre"]), "aprobada": false, "si": int(voto["senado"]), "min": int(voto["min_senado"]),
		"total": int(voto["total_senado"]), "ausentes": int(voto["ausentes"]), "falto_uno": falto, "reac": false, "sem": sem}
	m.estado.registrar_accion("quina", {"cargo": cid, "fase": "rechazo", "cand": cand, "si": int(voto["senado"])})
	return {"ok": true, "aprobada": false, "voto": voto, "efectos": ef2, "falto_uno": falto}


static func nombrar(m: MotorTurno, nom: Nombramientos, v: Dictionary, x: Dictionary, voto: Dictionary) -> Array:
	## Deja nombrada a la persona: ficha en el cargo, vacante cerrada, efectos de su perfil, promesa a la bancada, sombra y eventos futuros.
	var c := nom.cfg()
	var s := nom.st()
	var cid := String(v["cargo"])
	var id := String(x["id"])
	var sem := m.eventos.semana_abs()
	var perfil := nom.perfil_de(x)
	s["jefes"][cid] = {"id": id, "nombre": String(x["nombre"]), "cargo": String(Jefaturas.cargo(m, cid)["cargo"]), "sem": sem, "perfil": perfil,
		"indep": int(x["independencia"]), "cerc": int(x["cercania"]), "merito": int(x["merito"]), "c": m.estado.ciclo, "rem": String(v["motivo"]) == "destituido"}
	s["hechas"][String(v["clave"])] = true
	(s["usados"] as Array).append(id)
	var rv: Array = m.estado.extra.get("remocion", _NADA).get("vacantes", _VACIA)
	if rv.has(cid):
		rv.erase(cid)  # la remoción ya no deja el cargo vacante: se podrá volver a intentar contra quien nombraste
	var d := nom.datos_vac(v, true)
	d["prop"] = ""
	d["ultimo"] = {"cand": id, "nombre": String(x["nombre"]), "aprobada": true, "si": int(voto.get("senado", 0)), "min": int(voto.get("min_senado", 0)),
		"total": int(voto.get("total_senado", 0)), "ausentes": int(voto.get("ausentes", 0)), "falto_uno": false, "reac": true, "sem": sem}
	var ef := nom.efectos(c["efectos_nombrado"].get(perfil, _VACIA))
	var pr: Dictionary = s["prom"]
	if not pr.is_empty() and int(pr["sem"]) < int(v["ini"]):  # la promesa del próximo nombre se juega en esta vacante
		var rota := String(x.get("bancada", "")) != String(pr["b"])
		if rota:
			var sr: Dictionary = oferta_def(m, "proximo_nombre")["si_se_rompe"]
			_confianza(m, String(pr["b"]), float(sr["confianza"]))
			m.fx.sumar_ind("capital", float(sr["capital"]), String(m.mod.bancadas.cfg()["texto_motivo"]))
		s["prom"] = {}
		m.estado.registrar_accion("quina", {"cargo": cid, "fase": "promesa", "bancada": String(pr["b"]), "rota": rota})
	var so: Dictionary = c["sombra"]
	if not nom.datos_vac(v).get("visto", _VACIA).has(id) and nom.azar("sombra:%s" % String(v["clave"])) < float(so["prob_vuelve"]):
		(s["sombras"] as Array).append({"sem": sem + _entre(nom, "sombra_sem:" + String(v["clave"]), int(so["semanas_min"]), int(so["semanas_max"])), "cargo": cid, "cand": id})
	var ev: Dictionary = c["eventos"]
	for tipo in ["tu_juez_falla_en_contra", "deuda_de_gratitud"]:  # el fallo en contra pesa según el perfil (prob_perfil); el favor, solo con uno cercano
		var pe := float(ev[tipo].get("prob_perfil", _NADA).get(perfil, ev["prob"] if String(ev[tipo]["perfil"]) == perfil else 0.0))
		if pe > 0.0 and cid == "ministro_suprema" and nom.azar("ev:%s:%s" % [tipo, String(v["clave"])]) < pe:
			(s["prog"] as Array).append({"sem": sem + _entre(nom, "ev_sem:" + String(v["clave"]), int(ev["semanas_min"]), int(ev["semanas_max"])), "tipo": tipo, "cargo": cid, "cand": id})
	m.estado.registrar_accion("nombramiento_jefe", {"cargo": cid, "perfil": perfil, "aprobada": true, "cand": id})
	return ef


static func _entre(nom: Nombramientos, clave: String, a: int, b: int) -> int:
	return a + int(nom.azar(clave) * float(b - a + 1))


static func semana(m: MotorTurno, nom: Nombramientos, s: Dictionary, sem: int) -> void:
	## Lo que trae la semana a quien nombraste: sombras que vuelven, eventos programados y el evento que venció sin respuesta.
	var c := nom.cfg()
	var p: Dictionary = s.get("pend", _NADA)
	if not p.is_empty() and sem > int(p["vence"]):
		s["pend"] = {}  # sin respuesta: el caso sigue su curso sin ti
	var so: Array = s.get("sombras", _VACIA)
	for i in range(so.size() - 1, -1, -1):
		if int(so[i]["sem"]) > sem:
			continue
		var x := nom.candidato(String(so[i]["cand"]))
		var clave := String(so[i].get("texto", "sombra"))
		nom.efectos(c["sombra"]["efectos"])
		nom.aviso("sombra_" + String(so[i]["cand"]), "aviso_" + clave, {"candidato": String(x.get("nombre", "")), "sombra": String(x.get("sombra", ""))})
		so.remove_at(i)
	var pg: Array = s.get("prog", _VACIA)
	if pg.is_empty() or not (s["pend"] as Dictionary).is_empty():
		return
	for i in pg.size():
		if int(pg[i]["sem"]) <= sem and _abrir_evento(m, nom, s, pg[i], sem):
			pg.remove_at(i)
			return


static func _abrir_evento(m: MotorTurno, nom: Nombramientos, s: Dictionary, pg: Dictionary, sem: int) -> bool:
	## Abre el evento programado; false si aún no toca: el fallo en contra necesita un decreto u obra que detener (FalloSuprema).
	var ev: Dictionary = nom.cfg()["eventos"]
	var t: Dictionary = ev[String(pg["tipo"])]
	var obj: Dictionary = FalloSuprema.objetivo(m, nom, t["detiene"]) if t.has("detiene") else _NADA
	if t.has("detiene") and obj.is_empty():
		return sem > int(pg["sem"]) + int(t["detiene"]["espera_semanas"])  # nada que detener: se espera y, pasado el plazo, se descarta
	var x := nom.candidato(String(pg["cand"]))
	var id := "%s%s_%d" % [Nombramientos.PREFIJO, String(pg["tipo"]), sem]
	s["pend"] = {"id": id, "tipo": String(pg["tipo"]), "cargo": String(pg["cargo"]), "cand": String(pg["cand"]), "vence": sem + int(ev["plazo_semanas"])}
	var hecho: Array = nom.efectos(t["base"]) + (FalloSuprema.detener(m, nom, obj, t["detiene"]) if not obj.is_empty() else [])
	var ops: Array = []
	for o in t["opciones"]:
		ops.append({"texto": String(o["texto"]), "efectos": (o["efectos"] as Array).duplicate(true)})
	var vals := {"candidato": String(x.get("nombre", "")), "objetivo": String(obj.get("nombre", "")), "dias": str(int(t.get("detiene", _NADA).get("obra_dias", 0)))}
	var txt := String(t["texto_obra" if String(obj.get("tipo", "")) == "obra" else "texto"])  # el decreto detenido o la obra paralizada, con su nombre
	nom.encolar({"id": id, "titulo": nom.texto_de(String(t["titulo"]), vals), "descripcion": nom.texto_de(txt, vals), "hora": "11:00",
		"votacion": null, "efectos": hecho if not obj.is_empty() else [], "menor": false, "opciones": ops})
	m.estado.registrar_accion("quina", {"cargo": String(pg["cargo"]), "fase": "evento", "tipo": String(pg["tipo"])})
	return true


static func _decidir(m: MotorTurno, nom: Nombramientos, idx: int) -> Dictionary:
	var s := nom.st()
	var p: Dictionary = s["pend"]
	var op: Dictionary = nom.cfg()["eventos"][String(p["tipo"])]["opciones"][idx]
	var ef := nom.efectos(op["efectos"])
	var sem := m.eventos.semana_abs()
	if op.has("vuelve") and nom.azar("vuelve:%s" % String(p["id"])) < float(op["vuelve"]):
		(s["sombras"] as Array).append({"sem": sem + _entre(nom, "vuelve_sem:" + String(p["id"]), int(nom.cfg()["sombra"]["semanas_min"]), int(nom.cfg()["sombra"]["semanas_max"])),
			"cargo": String(p["cargo"]), "cand": String(p["cand"]), "texto": "sobre"})
	m.estado.registrar_accion("quina", {"cargo": String(p["cargo"]), "fase": "decision", "tipo": String(p["tipo"]), "opcion": idx})
	s["pend"] = {}
	return {"ok": true, "renuncia": {}, "efectos": ef, "salio_mal": false, "efectos_riesgo": [], "futuro": 0, "congreso": false, "rapida": []}
