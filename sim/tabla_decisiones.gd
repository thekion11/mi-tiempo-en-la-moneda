class_name TablaDecisiones
extends RefCounted
## Decisiones de la tabla del Congreso (TablaCongreso, ronda 17): aceptar indicaciones o poner urgencia a un proyecto. Separado de
## sim/tabla_congreso.gd por su tope de líneas (r14-rendimiento, 23-dic-2026); el mismo código que antes.


static func _confianza(_m: MotorTurno, bid: String, delta: float) -> void:
	## La bancada que preside recuerda lo que hiciste con su comisión (la misma confianza que usa la negociación de votos).
	if not _m.coalicion.partidos.has(bid) or not _m.mod.bancadas.activo():
		return
	var ini := float(_m.mod.bancadas.cfg()["confianza_inicial"])
	var b: Dictionary = (_m.mod.bancadas._st()["b"] as Dictionary).get_or_add(bid, {"conf": ini, "ap": 0, "ap_sem": 0, "rotas": 0, "ok": 0})
	b["conf"] = clampf(float(b["conf"]) + delta, 0.0, 100.0)


static func aplicar(t: TablaCongreso, accion: String, cid: String, b: String) -> Dictionary:
	## Aplica una decisión ya verificada («indicaciones» o «urgencia») y la anota en el registro; devuelve {ok, ...}.
	if accion == "retirar":
		return RetiroLey.aplicar(t, cid, b)
	var _m: MotorTurno = t._ref.get_ref()
	var x := t._buscar(cid)
	var p: Dictionary = x["p"]
	var en: Dictionary = t._st()["p"][cid]
	var res := {"ok": true}
	if accion == "indicaciones":
		var i: Dictionary = t.cfg()["indicaciones"]
		var r := t.recorte(cid)
		_m.estado.pa_actual -= int(i["movimientos"])
		p["escala"] = float(p["escala"]) * (1.0 - r)
		en["ind"] = true
		en["cong"] = false
		en["inf"] = "fav"
		_confianza(_m, String(en["b"]), float(i["confianza"]))
		res["recorte"] = r
	else:
		var u := _m.agenda.urgencia(b)
		_m.fx.sumar_ind("capital", -float(u["costo_capital"]), "urgencia legislativa")
		var tope := _m.estado.dia_actual + int(u["dias"])
		if bool(x["agenda"]):
			p["urgencia"] = b
			p["dia_etapa_fin"] = mini(int(p["dia_etapa_fin"]), tope)
		else:
			en["u"] = b
			p["dia_votacion"] = mini(int(p["dia_votacion"]), tope)
		if bool(en["cong"]) or String(en["inf"]) == "desf":
			_confianza(_m, String(en["b"]), float(t.cfg()["urgencia_confianza"]))
		if bool(en["cong"]):
			en["cong"] = false
			en["inf"] = "desf"
		(t._st()["urg"] as Array).append(t._sem())
		res["dia"] = p["dia_etapa_fin"] if bool(x["agenda"]) else p["dia_votacion"]
	_m.estado.registrar_accion("tabla", {"accion": accion, "carta": cid, "urgencia": b, "comision": en["com"], "bancada": en["b"]}, true)
	t._poner_recargos(t._proyectos(), t._sem())
	return res
