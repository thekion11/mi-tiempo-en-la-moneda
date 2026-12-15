class_name CoalicionTension
extends RefCounted
## Tensiones de la coalición (dueño, 15-dic-2026, idea 4 aprobada: «coaliciones y partidos: socios que piden cuotas, amenazan con irse o
## rompen»). Completa MotorCoalicion (satisfacción, cuotas de ministerios y asesores, exigencia de cargos y ruptura bajo umbral_ruptura):
## - Rumbo: cada carta de una categoría que un socio rechaza lo aleja de ti («der» sube) y cada una que pide lo acerca; decae cada semana.
## - Amenaza: si un socio está bajo umbral_amenaza (más alto cuanto más apetito le diste) o te alejaste de su línea, te da un ultimátum
##   (aviso urgente, gasta una ficha del ritmo compartido) con plazo. Respondes en la Coalición: ceder (cupos en el gabinete y seremis de
##   las regiones, sube su apetito), negociar a medias (resultado según su afinidad, con azar propio) o no ceder. Al vencer, si sigue mal, se va.
## - Ruptura: además de lo de MotorCoalicion (cohesión, capital y sus votos), cuesta aprobación y deja rencor: su bancada vota más en tu
##   contra (Bancadas) y no vuelve sin reconciliación hasta que pasen semanas_rencor semanas.
## - Reconciliación: con el rencor ya bajo rencor_max, pagas capital y vuelve con satisfacción baja.
## Estado: estado.coalicion[id] lleva {der, am: {mot, sem, vence}, am_ult, ap}; estado.extra["coal_ex"] = {id: {sem, mot}}; avisos de la semana
## en estado.extra["coal_av"]. Las respuestas y reconciliaciones son entradas «ext» (módulo «coal»). Cifras en leyes.json › coalicion › tension.

var _ref: WeakRef
const _NADA := {}


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


var _cfg_c: Dictionary = {}


func cfg() -> Dictionary:
	## leyes.json › coalicion › tension ({} si no hay o está apagada).
	if _cfg_c.is_empty():
		var t: Dictionary = (_ref.get_ref() as MotorTurno).catalogo_leyes["coalicion"].get("tension", {})
		if bool(t.get("activo", false)):
			_cfg_c = t
	return _cfg_c


func _sem() -> int:
	return (_ref.get_ref() as MotorTurno).eventos.semana_abs()


func rencor(id: String) -> float:
	## 1 recién rota la coalición con ese partido; baja a 0 en semanas_rencor semanas. 0 si nunca rompió. Solo lectura.
	var ex: Dictionary = (_ref.get_ref() as MotorTurno).estado.extra.get("coal_ex", _NADA)
	if not ex.has(id) or cfg().is_empty():
		return 0.0
	return clampf(1.0 - float(_sem() - int(ex[id]["sem"])) / float(maxi(1, int(cfg()["semanas_rencor"]))), 0.0, 1.0)


func umbral(id: String) -> float:
	## Satisfacción bajo la cual ese socio amenaza: sube con el apetito que le diste.
	var c: Dictionary = (_ref.get_ref() as MotorTurno).estado.coalicion.get(id, _NADA)
	return float(cfg()["umbral_amenaza"]) + float(cfg()["apetito_umbral"]) * float(c.get("ap", 0))


func amenaza(id: String) -> Dictionary:
	## Ultimátum vigente de un socio: {mot, sem, vence} o {}.
	return (_ref.get_ref() as MotorTurno).estado.coalicion.get(id, _NADA).get("am", _NADA)


func carta_jugada(c: Dictionary, pide: bool) -> void:
	## Una carta de una categoría que el socio pide (true) o rechaza (false): mueve su rumbo.
	if cfg().is_empty():
		return
	c["der"] = maxf(0.0, float(c.get("der", 0.0)) + float(cfg()["deriva_pedida" if pide else "deriva_rechazada"]))


func amanecer() -> void:
	## Cada semana de gobierno (desde MotorCoalicion.amanecer): decae el rumbo, vencen los ultimátums y nacen los nuevos.
	var _m: MotorTurno = _ref.get_ref()
	var e := _m.estado
	if cfg().is_empty() or e.etapa != "gobierno" or e.coalicion.is_empty():
		return
	var c := cfg()
	var ahora := _sem()
	for id in e.coalicion.keys():
		var s: Dictionary = e.coalicion[id]
		if s.has("der"):
			s["der"] = float(s["der"]) * float(c["deriva_decae"])
		var am: Dictionary = s.get("am", _NADA)
		var sat := float(s["satisfaccion"])
		if not am.is_empty():
			if ahora >= int(am["vence"]):
				s.erase("am")
				if sat < umbral(id) or float(s.get("der", 0.0)) >= float(c["umbral_deriva"]):
					_m.coalicion.salir(id, true)  # se va: el ultimátum venció sin respuesta suficiente
			continue
		if ahora - int(s.get("am_ult", -1000)) < int(c["separacion_amenazas"]):
			continue
		var mot := ""
		if float(s.get("der", 0.0)) >= float(c["umbral_deriva"]):
			mot = "rumbo"
		elif sat < umbral(id):
			mot = "cargos" if _m.coalicion.exige_cargos(id) and _m.coalicion._cargos_faltan(id) else "malestar"
		if mot != "":
			s["am"] = {"mot": mot, "sem": ahora, "vence": ahora + int(c["semanas_ultimatum"])}
			s["am_ult"] = ahora
			_aviso({"t": "amenaza", "id": id, "mot": mot})


func al_romper(id: String) -> void:
	## Llamada por MotorCoalicion.salir cuando un socio rompe enojado: aprobación, rencor y aviso.
	var _m: MotorTurno = _ref.get_ref()
	if cfg().is_empty() or _m.estado.etapa != "gobierno":
		return
	var a0 := _m.estado.ind("aprobacion")
	_m.fx.delta_aprobacion(-float(cfg()["ruptura_aprobacion"]) * _m.coalicion.dependencia(), "")
	_m.fx.anotar("aprobacion", String(cfg()["texto_motivo"]), _m.estado.ind("aprobacion") - a0)
	_m.estado.extra.get_or_add("coal_ex", {})[id] = {"sem": _sem()}
	_aviso({"t": "ruptura", "id": id, "mot": ""})


func _aviso(a: Dictionary) -> void:
	(_ref.get_ref() as MotorTurno).estado.extra.get_or_add("coal_av", []).append(a)


func respuestas(id: String) -> Array[Dictionary]:
	## Respuestas posibles al ultimátum de un socio: [{id, titulo, detalle, ok, razon, prob}]. Solo lectura.
	var res: Array[Dictionary] = []
	for r in cfg().get("respuestas", []):
		var v := verificar(id, String(r["id"]))
		res.append({"id": r["id"], "titulo": r["titulo"], "detalle": r["detalle"], "ok": bool(v["ok"]), "razon": String(v.get("razon", "")), "prob": prob(id, String(r["id"]))})
	return res


func prob(id: String, resp: String) -> float:
	## Probabilidad de que la respuesta resulte (1 salvo «negociar», que depende de su afinidad).
	var r := _resp(resp)
	if not r.has("prob_base"):
		return 1.0
	return clampf(float(r["prob_base"]) + float(r["prob_afinidad"]) * ((_ref.get_ref() as MotorTurno).coalicion.afinidad(id) - 0.5), 0.0, 1.0)


func _resp(id: String) -> Dictionary:
	for r in cfg().get("respuestas", []):
		if String(r["id"]) == id:
			return r
	return {}


func verificar(id: String, resp: String) -> Dictionary:
	## ¿Se puede responder así ahora? {ok} o {ok: false, razon}.
	var _m: MotorTurno = _ref.get_ref()
	var r := _resp(resp)
	if r.is_empty():
		return {"ok": false, "razon": "respuesta_invalida"}
	if amenaza(id).is_empty():
		return {"ok": false, "razon": "sin_amenaza"}
	if _m.estado.ind("capital") < -float(r["capital"]):
		return {"ok": false, "razon": "capital_insuficiente", "costo": -float(r["capital"])}
	return {"ok": true}


func responder(id: String, resp: String) -> Dictionary:
	## Responde el ultimátum: {ok, resulto, satisfaccion} o {ok: false, razon}.
	var v := verificar(id, resp)
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": "coal", "accion": "responder", "a": id, "b": resp})
	return _responder(id, resp)


func _responder(id: String, resp: String) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var e := _m.estado
	var r := _resp(resp)
	var s: Dictionary = e.coalicion[id]
	var texto := String(cfg()["texto_motivo"])
	var azar := Huella.fnv32("%d:%d:coal:%s:%s" % [e.semilla, _sem(), id, resp])
	var resulto := float(azar % 1000) / 1000.0 < prob(id, resp)
	var capital := float(r["capital"])
	if int(r.get("seremis", 0)) > 0:  # cupos regionales: salen del cupo de seremis del gobierno; si no quedan, cuesta más capital
		var dadas := _m.mod.bancadas.usar_cupo("seremi", int(r["seremis"]))
		capital += float(cfg()["capital_sin_seremis"]) * float(int(r["seremis"]) - dadas)
	_m.fx.sumar_ind("capital", capital, texto)
	_m.fx.sumar_ind("cohesion", float(r["cohesion"]), texto)
	if resulto:
		s["satisfaccion"] = clampf(float(s["satisfaccion"]) + float(r["satisfaccion"]), 0.0, 100.0)
		s["der"] = maxf(0.0, float(s.get("der", 0.0)) + float(r["deriva"]))
		s["ap"] = int(s.get("ap", 0)) + int(r["apetito"])
		if resp != "desafiar":
			s.erase("am")  # atendido: el ultimátum se levanta
	_m.coalicion._recalcular_apoyo()
	e.registrar_accion("coalicion_respuesta", {"id": id, "respuesta": resp, "resulto": resulto})
	return {"ok": true, "resulto": resulto, "satisfaccion": float(s["satisfaccion"])}


func ex_aliados() -> Array[Dictionary]:
	## Partidos que rompieron contigo: [{id, rencor, puede, costo}] (puede = ya admite reconciliación). Solo lectura.
	var _m: MotorTurno = _ref.get_ref()
	var res: Array[Dictionary] = []
	for id in _m.estado.extra.get("coal_ex", _NADA):
		var rc := rencor(String(id))
		if rc <= 0.0 or _m.estado.coalicion.has(id):
			continue
		res.append({"id": id, "rencor": rc, "puede": bool(verificar_reconciliar(String(id))["ok"]), "costo": costo_reconciliar(String(id))})
	return res


func costo_reconciliar(id: String) -> float:
	## Capital que cuesta reconciliarse: más mientras más fresco el rencor.
	return float(cfg().get("reconciliar", _NADA).get("capital", 0.0)) * (1.0 + rencor(id))


func bloquea_union(id: String) -> bool:
	## Un partido con rencor no vuelve con una invitación simple: hay que reconciliarse.
	return rencor(id) > 0.0


func verificar_reconciliar(id: String) -> Dictionary:
	## ¿Se puede pedir la reconciliación ahora? {ok} o {ok: false, razon[, costo]}.
	var _m: MotorTurno = _ref.get_ref()
	if cfg().is_empty() or _m.estado.etapa != "gobierno":
		return {"ok": false, "razon": "solo_en_gobierno"}
	if rencor(id) <= 0.0 or _m.estado.coalicion.has(id):
		return {"ok": false, "razon": "sin_rencor"}
	if rencor(id) > float(cfg()["reconciliar"]["rencor_max"]):
		return {"ok": false, "razon": "rencor_reciente"}
	if _m.coalicion._n_aliados() >= int(_m.catalogo_leyes["coalicion"]["max_aliados"]):
		return {"ok": false, "razon": "limite_aliados"}
	if _m.estado.ind("capital") < costo_reconciliar(id):
		return {"ok": false, "razon": "capital_insuficiente", "costo": costo_reconciliar(id)}
	return {"ok": true}


func reconciliar(id: String) -> Dictionary:
	## Vuelve un ex socio: paga capital y entra con satisfacción baja. {ok} o {ok: false, razon}.
	var v := verificar_reconciliar(id)
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": "coal", "accion": "reconciliar", "a": id, "b": ""})
	return _reconciliar(id)


func _reconciliar(id: String) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var e := _m.estado
	_m.fx.sumar_ind("capital", -costo_reconciliar(id), String(cfg()["texto_motivo"]))
	(e.extra["coal_ex"] as Dictionary).erase(id)
	e.coalicion[id] = {"satisfaccion": float(cfg()["reconciliar"]["satisfaccion"]), "ministros": [], "asesores": [], "am_ult": _sem()}
	_m.coalicion._recalcular_apoyo()
	e.registrar_accion("coalicion_reconciliacion", {"id": id})
	return {"ok": true}


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo «coal».
	var id := String(ent["a"])
	if String(ent["accion"]) == "responder":
		if bool(verificar(id, String(ent["b"]))["ok"]):
			_responder(id, String(ent["b"]))
	elif String(ent["accion"]) == "reconciliar":
		if bool(verificar_reconciliar(id)["ok"]):
			_reconciliar(id)


func eventos_semana() -> Array[Dictionary]:
	## Paso 2 (urgentes, gastan ficha del ritmo): un aviso por cada ultimátum nuevo y cada ruptura de la semana, dicho por la jefatura de su bancada.
	var _m: MotorTurno = _ref.get_ref()
	var res: Array[Dictionary] = []
	var av: Array = _m.estado.extra.get("coal_av", [])
	if av.is_empty():
		return res
	var c := cfg()
	for a in av:
		var id := String(a["id"])
		var p: Dictionary = _m.coalicion.partidos[id]
		var am := amenaza(id)
		var desc := ""
		var linea := ""
		if String(a["t"]) == "ruptura":
			desc = "%s deja tu coalición: pierdes sus votos en el Congreso y su rencor pesará en las votaciones. Podrás reconciliarte más adelante en la Coalición." % String(p["nombre"])
			linea = "Nos vamos. Nadie nos escuchó en este gobierno."
		else:
			var plazo := maxi(1, int(am.get("vence", _sem())) - _sem())
			desc = "%s te da %d semanas para responder en la Coalición: ceder, negociar o no ceder. Si no se calman, se van." % [String(p["sigla"]), plazo]
			linea = {"rumbo": "El gobierno se aleja de lo que prometimos juntos. Así no podemos seguir.",
				"cargos": "Le pedimos cargos en el gabinete y en las regiones y no llegan. Esto tiene plazo.",
				"malestar": "Nuestra gente está molesta. Si no hay gestos, nos vamos."}.get(String(a["mot"]), "")
		res.append({"id": "coal_%s_%s_%d" % [a["t"], id, _sem()], "hora": String(c["hora"]), "votacion": null, "efectos": [],
			"titulo": ("%s rompe con tu gobierno" if String(a["t"]) == "ruptura" else "%s amenaza con irse") % String(p["sigla"]),
			"descripcion": desc, "linea": linea, "personaje": _m.mod.bancadas.personaje(id), "coalicion": id})
	_m.estado.extra["coal_av"] = []
	return res
