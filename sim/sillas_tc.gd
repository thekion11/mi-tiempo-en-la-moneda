class_name SillasTC
extends RefCounted
## Las diez sillas del Tribunal Constitucional (§IN paso 2; art. 92 CPR: tres las designa el Presidente, cuatro el Congreso y tres la
## Corte Suprema). Cada silla te es favorable o no; las que tienes sobre `neutro` suman a tc_exito (bajo `neutro` restan, con tope) a
## través de SistemasR8.regla_legal, que es lo que MotorLegal.resolver_tc lee. Al empezar hay `favorables_inicio` = `neutro` (no cambia
## nada). Durante el mandato se renuevan algunas en semanas fijas (leyes.json › instituciones › tc_sillas › renovaciones): la del
## Presidente la eliges tú (sin Senado; entrada «ext» quina_tc), la del Congreso solo cambia si tu gobierno tiene los dos tercios del
## Senado y la de la Suprema según quién nombraste en la Corte. Estado (solo cuando una silla cambia): Nombramientos.st()["tc"] =
## {f: {silla: favorable}, hechas: {"silla@ini": true}}. Sin azar salvo el reparto inicial (sembrado, solo presentación).

const _NADA := {}
const _VACIA: Array = []


static func cfg(m: MotorTurno) -> Dictionary:
	## leyes.json › instituciones › tc_sillas ({} si no existe).
	return m.catalogo_leyes["instituciones"].get("tc_sillas", _NADA)


static func activo(m: MotorTurno, nom: Nombramientos) -> bool:
	## ¿Corren las sillas del Tribunal? (con Congreso y desde el año de la quina)
	return not cfg(m).is_empty() and bool(cfg(m)["activo"]) and nom.activo()


static func sillas(m: MotorTurno, nom: Nombramientos) -> Array[Dictionary]:
	## Las diez sillas: [{i, origen, favorable, renueva (semana del mandato o -1), cambiada}] (solo lectura).
	var c := cfg(m)
	var res: Array[Dictionary] = []
	var org: Array = c.get("origenes", _VACIA)
	var orden: Array = range(org.size())
	var azar := RandomNumberGenerator.new()
	azar.seed = Huella.fnv32("%d:tc_sillas" % m.estado.semilla)
	for i in range(orden.size() - 1, 0, -1):
		var k := azar.randi_range(0, i)
		var t: Variant = orden[i]
		orden[i] = orden[k]
		orden[k] = t
	var fav0: Array = orden.slice(0, int(c.get("favorables_inicio", 0)))
	var f: Dictionary = nom.leer().get("tc", _NADA).get("f", _NADA)
	var ren := {}
	for r in c.get("renovaciones", _VACIA):
		ren[int(r["silla"])] = int(r["semana"])
	for i in org.size():
		res.append({"i": i, "origen": String(org[i]), "favorable": bool(f.get(str(i), fav0.has(i))), "renueva": int(ren.get(i, -1)), "cambiada": f.has(str(i))})
	return res


static func aporte(m: MotorTurno, nom: Nombramientos) -> float:
	## Lo que las sillas suman a tc_exito (0 mientras ninguna cambió: hay justo `neutro` favorables).
	if (nom.leer().get("tc", _NADA) as Dictionary).is_empty() or not activo(m, nom):
		return 0.0
	var c := cfg(m)
	var n := 0
	for s in sillas(m, nom):
		n += 1 if bool(s["favorable"]) else 0
	return clampf(float(c["por_silla"]) * float(n - int(c["neutro"])), -float(c["tope"]), float(c["tope"]))


static func ventanas(m: MotorTurno) -> PackedInt32Array:
	## [inicio, fin) de las semanas del mandato en que hay una renovación abierta (para el atajo de Nombramientos.amanecer).
	var c := cfg(m)
	var res := PackedInt32Array()
	for r in c.get("renovaciones", _VACIA):
		res.append(int(r["semana"]))
		res.append(int(r["semana"]) + int(c["plazo_semanas"]))
	return res


static func pendiente(m: MotorTurno, nom: Nombramientos) -> Dictionary:
	## La silla del Presidente que puedes designar hoy: {silla, ini, quedan, clave} o {}.
	if not activo(m, nom) or m.estado.etapa != "gobierno":
		return {}
	var c := cfg(m)
	var sg := LunaDeMiel.semana(m.estado)
	var hechas: Dictionary = nom.leer().get("tc", _NADA).get("hechas", _NADA)
	for r in c["renovaciones"]:
		var i := int(r["silla"])
		var w := int(r["semana"])
		if String(c["origenes"][i]) != "presidente" or sg < w or sg >= w + int(c["plazo_semanas"]):
			continue
		var ini := m.eventos.semana_abs() - (sg - w)
		var clave := "%d@%d" % [i, ini]
		if not hechas.has(clave):
			return {"silla": i, "ini": ini, "quedan": w + int(c["plazo_semanas"]) - sg, "clave": clave}
	return {}


static func _st(nom: Nombramientos) -> Dictionary:
	return (nom.st() as Dictionary).get_or_add("tc", {"f": {}, "hechas": {}})


static func semana(m: MotorTurno, nom: Nombramientos, sg: int) -> void:
	## Renovaciones de la semana: aviso de la del Presidente; la del Congreso y la de la Suprema se resuelven solas.
	if not activo(m, nom):
		return
	var c := cfg(m)
	var tx: Dictionary = c["textos"]
	for r in c["renovaciones"]:
		if int(r["semana"]) != sg:
			continue
		var i := int(r["silla"])
		match String(c["origenes"][i]):
			"presidente":
				nom.aviso_texto("tc_%d" % i, String(tx["aviso_presidente"]), Nombramientos.texto_de(String(tx["aviso_presidente_texto"]), {"semanas": str(int(c["plazo_semanas"]))}))
			"congreso":
				var hoy := m.legal.senado_hoy(m.estado, Jefaturas.cargo(m, "ministro_suprema")["quorum"])  # dos tercios en ejercicio (art. 92)
				var fav := int(hoy["votos"]) >= int(hoy["minimo"]) and int(hoy["total"]) > 0
				if fav:
					_st(nom)["f"][str(i)] = true
				nom.aviso_texto("tc_%d" % i, String(tx["aviso_congreso"]), String(tx["aviso_congreso_favorable" if fav else "aviso_congreso_igual"]))
			"suprema":
				var j := nom.jefe("ministro_suprema")
				if not j.is_empty() and String(j["perfil"]) != "neutro":
					_st(nom)["f"][str(i)] = String(j["perfil"]) == "cercano"
					nom.aviso_texto("tc_%d" % i, String(tx["aviso_suprema"]), String(tx["aviso_suprema_texto"]))


static func designar(m: MotorTurno, nom: Nombramientos, op: String) -> Dictionary:
	## Designas la silla del Presidente con una de las opciones (afín o independiente). Entrada «ext» del módulo «inst».
	var v := verificar(m, nom, op)
	if not bool(v["ok"]):
		return v
	m.estado.registrar_entrada("ext", {"modulo": Nombramientos.MODULO, "accion": "quina_tc", "a": "tc", "b": op})
	return _hacer(m, nom, op)


static func verificar(m: MotorTurno, nom: Nombramientos, op: String) -> Dictionary:
	## ¿Se puede designar ahora con esa opción? {ok} o {ok:false, razon}.
	if pendiente(m, nom).is_empty():
		return {"ok": false, "razon": "jefe_sin_vacante"}
	if opcion(m, op).is_empty():
		return {"ok": false, "razon": "inst_opcion_invalida"}
	return {"ok": true}


static func opcion(m: MotorTurno, op: String) -> Dictionary:
	## Una de las opciones para la silla del Presidente ({} si no existe).
	for o in cfg(m).get("opciones_presidente", _VACIA):
		if String(o["id"]) == op:
			return o
	return {}


static func reproducir(m: MotorTurno, nom: Nombramientos, ent: Dictionary) -> void:
	## Replay de una entrada quina_tc.
	if bool(verificar(m, nom, String(ent["b"]))["ok"]):
		_hacer(m, nom, String(ent["b"]))


static func _hacer(m: MotorTurno, nom: Nombramientos, op: String) -> Dictionary:
	var p := pendiente(m, nom)
	var o := opcion(m, op)
	var s := _st(nom)
	s["f"][str(int(p["silla"]))] = bool(o["favorable"])
	s["hechas"][String(p["clave"])] = true
	var ef := nom.efectos(o["efectos"])
	m.estado.registrar_accion("quina", {"cargo": "tc", "fase": "designa", "silla": int(p["silla"]), "opcion": op})
	return {"ok": true, "efectos": ef, "aporte": aporte(m, nom)}
