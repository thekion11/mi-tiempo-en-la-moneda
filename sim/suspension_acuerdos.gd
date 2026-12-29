class_name SuspensionAcuerdos
extends RefCounted
## Acuerdos comerciales que se suspenden cuando la relación se enfría, y lo que eso les cuesta a las regiones (registro de pendientes n.º 38;
## dueño, 29-dic-2026: «esas 68 tambien agregalas»; docs/DISENO_SISTEMAS_V3.md §F: «Un acuerdo puede suspenderse» y «costo regional»).
## Si la relación con los socios cae `caida_max` puntos bajo la de siempre, avisan; si en `aviso_semanas` no mejora, lo suspenden: deja de
## empujar la economía y las regiones que le venden lo sienten. Se responde con una delegación, cediendo o sin ceder. También puedes
## dejarlo tú. Cifras en data/leyes.json › acuerdos › suspension; qué sector gana y cuál compite, en data/acuerdos.json (`gana`, `cede`).
## Estado: estado.extra["acuerdos"]["sus"] = {id: {f: "aviso"|"suspendido", t: semana, propia, resp: semana}}, solo si pasa algo. Sin azar.

const _NADA := {}


static func cfg(ac: MotorAcuerdos) -> Dictionary:
	## Las cifras, en leyes.json › acuerdos › suspension; vacías (nada se suspende) en una partida empezada antes de esta regla.
	return ac._cfg().get("suspension", _NADA) if ReglasGuardado.rige(ac.m.estado, ReglasGuardado.EXTERIOR) else _NADA


static func activa(ac: MotorAcuerdos) -> bool:
	## ¿Hoy los acuerdos se pueden suspender? No en otra época ni en una partida de antes de la regla.
	return not cfg(ac).is_empty() and not _otra_epoca(ac)


static func situacion(ac: MotorAcuerdos, id: String) -> Dictionary:
	## {} si está normal; si no {f, t, propia, resp}.
	return (ac._st().get("sus", _NADA) as Dictionary).get(id, _NADA)


static func suspendido(ac: MotorAcuerdos, id: String) -> bool:
	## ¿Hoy no rige, porque lo suspendieron o porque lo dejaste?
	return String(situacion(ac, id).get("f", "")) == "suspendido"


static func caida(ac: MotorAcuerdos, id: String, extra: float = 0.0, con: Array = []) -> float:
	## Cuántos puntos bajó la relación media con sus socios desde la de siempre (negativo si mejoró). `extra`: si además se moviera eso (con
	## `con`, solo con esos países).
	## Con un bloque (CPTPP, Unión Europea) pelearse con un solo socio no basta: el promedio manda.
	var mundo := ac.m.mod.mundo
	var socios: Array = ac.acuerdo(id).get("socios", [])
	if socios.is_empty():
		return 0.0
	var s := 0.0
	for iso in socios:
		s += mundo.relacion_base(String(iso)) - mundo.relacion(String(iso), extra if con.is_empty() or con.has(iso) else 0.0)
	return s / float(socios.size())


static func regiones_de(ac: MotorAcuerdos, id: String) -> Dictionary:
	## {gana: regiones que venden a esos países, cede: regiones cuyos productores compiten con ellos}, según su perfil productivo.
	var a := ac.acuerdo(id)
	var res := {"gana": [], "cede": []}
	var perfiles: Dictionary = ac.m.mod.voz.datos.get("regiones", _NADA)
	var fuera := EscenarioCascara.regiones_fuera(ac.m.estado.partido.get("escenario"))
	for r in ac.m.regiones.catalogo:
		var rid := String(r["id"])
		var p: Array = (perfiles.get(rid, _NADA) as Dictionary).get("perfil", [])
		if fuera.has(rid):
			continue
		if (a.get("gana", []) as Array).any(func(x: Variant) -> bool: return p.has(x)):
			res["gana"].append(rid)
		elif (a.get("cede", []) as Array).any(func(x: Variant) -> bool: return p.has(x)):
			res["cede"].append(rid)
	return res


static func golpe(ac: MotorAcuerdos, id: String) -> float:
	## Puntos de aprobación que pierde cada región que vende a esos países si el acuerdo se cae.
	return float(cfg(ac)["region_base"]) + float(cfg(ac)["region_peso"]) * float(ac.acuerdo(id)["peso"])


static func _regiones(ac: MotorAcuerdos, id: String, gana: float, cede: float) -> void:
	var m := ac.m
	if m.regiones.pesos.is_empty():
		return
	var rs := regiones_de(ac, id)
	var antes := m.estado.ind("aprobacion")
	for par: Array in [["gana", gana], ["cede", cede]]:
		var d := float(par[1])
		if d == 0.0:
			continue
		for rid in rs[par[0]]:
			m.regiones.aplicar_delta(m.estado, d * (m.fx.rendimiento() if d > 0.0 else 1.0), String(rid), 0.0)
	m.fx.anotar("aprobacion", String(ac._cfg()["texto_motivo"]), m.estado.ind("aprobacion") - antes)


static func al_firmar(ac: MotorAcuerdos, id: String) -> void:
	## Un acuerdo nuevo entra en vigor: lo celebran las regiones que le venden y lo resienten las que compiten.
	if activa(ac):
		var x := golpe(ac, id) * float(cfg(ac)["al_firmar"])
		_regiones(ac, id, x, -x)


static func peso_suspendido(ac: MotorAcuerdos) -> float:
	## Peso de los acuerdos reales suspendidos: lo que la economía de partida ya traía y hoy falta.
	var s := 0.0
	for id in ac._st().get("sus", _NADA):
		if suspendido(ac, String(id)) and bool(ac.acuerdo(String(id))["real"]):
			s += float(ac.acuerdo(String(id))["peso"])
	return s


static func semana(ac: MotorAcuerdos) -> void:
	## Cada `cada_semanas` de gobierno: avisos nuevos, suspensiones que vencen y acuerdos que vuelven. Solo mira los países cuya relación se movió.
	var c := cfg(ac)
	var m := ac.m
	var sem := m.eventos.semana_abs()
	if c.is_empty() or posmod(sem, int(c["cada_semanas"])) != 0 or _otra_epoca(ac):
		return
	for id in _por_mirar(ac):
		var s := situacion(ac, id)
		var baja := caida(ac, id)
		if s.is_empty():
			if baja >= float(c["caida_max"]):
				_poner(ac, id, {"f": "aviso", "t": sem, "propia": false})
				_anotar(ac, id, "aviso")
		elif bool(s["propia"]):
			continue
		elif baja <= float(c["caida_vuelve"]):
			_volver(ac, id)
		elif String(s["f"]) == "aviso" and sem - int(s["t"]) > int(c["aviso_semanas"]) + int(c["cada_semanas"]):
			_poner(ac, id, {"f": "aviso", "t": sem, "propia": false})  # quedó de un gobierno anterior: el plazo empieza de nuevo
		elif String(s["f"]) == "aviso" and sem - int(s["t"]) >= int(c["aviso_semanas"]):
			_suspender(ac, id, false)


static func _otra_epoca(ac: MotorAcuerdos) -> bool:
	return EscenarioCalendario.otro_tiempo(ac.m.estado.partido.get("escenario"))


static func _por_mirar(ac: MotorAcuerdos) -> Array[String]:
	## Los que hoy están tensos o caídos y, si algún país cayó lo suficiente, los acuerdos con él (el promedio de un grupo nunca baja más que
	## su peor socio, así que sin una caída grande no hay nada que mirar: esto corre en cada partida y casi siempre termina aquí).
	var r: Array[String] = []
	var sus: Dictionary = ac._st().get("sus", _NADA)
	for id in sus:
		r.append(String(id))
	var mundo := ac.m.mod.mundo
	var tope := float(cfg(ac)["caida_max"])
	var caidos := {}
	var rel: Dictionary = mundo._st()["rel"]
	for iso in rel:
		if float(rel[iso]) < 0.0 and mundo.relacion_base(String(iso)) - mundo.relacion(String(iso)) >= tope:
			caidos[String(iso)] = true
	for iso in ac.m.catalogo_leyes.get("exterior", _NADA).get("vecinos", _NADA):
		if mundo.relacion_base(String(iso)) - mundo.relacion(String(iso)) >= tope:
			caidos[String(iso)] = true
	if caidos.is_empty():
		return r
	for a in ac.catalogo.get("lista", []):
		var id := String(a["id"])
		if not sus.has(id) and (a["socios"] as Array).any(func(x: Variant) -> bool: return caidos.has(String(x))) and ac.vigente(id) and not _va_con_otro(ac, a):
			r.append(id)
	return r


static func _va_con_otro(ac: MotorAcuerdos, a: Dictionary) -> bool:
	## Hay otro acuerdo más grande con los mismos socios (Hong Kong y China): el reclamo llega una sola vez, por ese.
	return ac.catalogo["lista"].any(func(b: Dictionary) -> bool: return b["socios"] == a["socios"] and float(b["peso"]) > float(a["peso"]) and ac.vigente(String(b["id"])))


static func _poner(ac: MotorAcuerdos, id: String, s: Dictionary) -> void:
	(ac._st_rw().get_or_add("sus", {}) as Dictionary)[id] = s


static func _anotar(ac: MotorAcuerdos, id: String, fase: String) -> void:
	ac.m.estado.registrar_accion("acuerdo_tension", {"id": id, "fase": fase}, true)


static func _suspender(ac: MotorAcuerdos, id: String, propia: bool) -> void:
	var nuevo := {"f": "suspendido", "t": ac.m.eventos.semana_abs(), "propia": propia}
	if propia:  # salir y ceder en la misma semana subiría la relación con todos los socios
		nuevo["resp"] = nuevo["t"]
	elif situacion(ac, id).has("resp"):  # la espera entre respuestas sigue corriendo
		nuevo["resp"] = situacion(ac, id)["resp"]
	_poner(ac, id, nuevo)
	if String(ac.negociacion().get("id", "")) == id:  # el capítulo que se negociaba se cae con él
		ac._st_rw()["neg"] = {}
	var x := golpe(ac, id)
	_regiones(ac, id, -x, x * float(cfg(ac)["region_compite"]))
	_anotar(ac, id, "dejado" if propia else "suspendido")


static func _volver(ac: MotorAcuerdos, id: String) -> void:
	## Se arregló: sale de la lista y, si estaba suspendido, las regiones recuperan parte.
	var estaba := suspendido(ac, id)
	(ac._st_rw()["sus"] as Dictionary).erase(id)
	if estaba:
		var x := golpe(ac, id) * float(cfg(ac)["region_vuelve"])
		_regiones(ac, id, x, -x * float(cfg(ac)["region_compite"]))
	_anotar(ac, id, "vuelve" if estaba else "calma")


static func opciones(ac: MotorAcuerdos, id: String) -> Array:
	## Las respuestas que hoy tienen sentido: «no ceder» solo mientras es un aviso.
	var s := situacion(ac, id)
	return [] if s.is_empty() else (cfg(ac)["opciones"] as Array).filter(func(o: Dictionary) -> bool: return not bool(o.get("solo_aviso", false)) or String(s["f"]) == "aviso")


static func verificar(ac: MotorAcuerdos, accion: String, id: String, op: String = "") -> Dictionary:
	## ¿Se puede responder a la tensión («responder», con opción) o dejar el acuerdo («dejar»)? {ok} o {ok: false, razon}.
	var e := ac.m.estado
	if cfg(ac).is_empty() or e.etapa != "gobierno" or _otra_epoca(ac):
		return {"ok": false, "razon": "acuerdo_fuera_de_etapa"}
	if ac.acuerdo(id).is_empty() or not ac.vigente(id):
		return {"ok": false, "razon": "acuerdo_no_vigente"}
	var s := situacion(ac, id)
	var o: Dictionary = cfg(ac)["dejar"]
	if accion == "dejar":
		if String(s.get("f", "")) == "suspendido":
			return {"ok": false, "razon": "acuerdo_suspendido"}
		if String(ac.negociacion().get("id", "")) == id:
			return {"ok": false, "razon": "acuerdo_negociando"}
	else:
		if s.is_empty():
			return {"ok": false, "razon": "acuerdo_sin_tension"}
		var cual := opciones(ac, id).filter(func(x: Dictionary) -> bool: return String(x["id"]) == op)
		if cual.is_empty():
			return {"ok": false, "razon": "acuerdo_invalido"}
		o = cual[0]
		var falta := int(s.get("resp", -1000)) + int(cfg(ac)["espera_respuesta"]) - ac.m.eventos.semana_abs()
		if falta > 0:
			return {"ok": false, "razon": "acuerdo_recien_dejado" if bool(s["propia"]) and int(s["t"]) == int(s["resp"]) else "acuerdo_respuesta_reciente", "semanas": falta}
	if e.pa_actual < int(o["movimientos"]):
		return {"ok": false, "razon": "pa_insuficiente", "costo": int(o["movimientos"])}
	if e.ind("capital") < float(o.get("capital", 0.0)):
		return {"ok": false, "razon": "acuerdo_sin_capital"}
	return {"ok": true}


static func prever(ac: MotorAcuerdos, id: String, op: String) -> Dictionary:
	## Qué pasaría al responder (solo lectura): lo que de verdad se movería hoy, con topes y rendimientos ya contados.
	var o: Dictionary = (cfg(ac)["opciones"] as Array).filter(func(x: Dictionary) -> bool: return String(x["id"]) == op)[0]
	var s := situacion(ac, id)
	var r := _previsto(ac, id, o, verificar(ac, "responder", id, op), bool(o.get("solo_aviso", false)))
	r["vuelve"] = not bool(r["suspende"]) and _basta(ac, s, caida(ac, id, float(o["relacion"])))
	r["levanta"] = _levanta(ac, id, float(o["relacion"])) if float(o["relacion"]) > 0.0 else []
	r["ya_aplaudido"] = float(o["aprobacion"]) > 0.0 and _ya_aplaudido(ac)
	if bool(r["ya_aplaudido"]):
		r["aprobacion"] = 0.0
	return r


static func prever_dejar(ac: MotorAcuerdos, id: String) -> Dictionary:
	## Lo mismo para retirarse por decisión propia.
	return _previsto(ac, id, cfg(ac)["dejar"], verificar(ac, "dejar", id), true)


static func _previsto(ac: MotorAcuerdos, id: String, o: Dictionary, v: Dictionary, suspende: bool) -> Dictionary:
	var antes := caida(ac, id)
	return {"puede": bool(v["ok"]), "razon": String(v.get("razon", "")), "semanas": int(v.get("semanas", 0)), "movimientos": int(o["movimientos"]), "capital": float(o.get("capital", 0.0)),
			"relacion": antes - caida(ac, id, float(o["relacion"])), "aprobacion": float(o.get("aprobacion", 0.0)), "cede": float(o.get("cede", 0.0)), "suspende": suspende, "vuelve": false, "arrastra": _arrastra(ac, id, float(o["relacion"])), "levanta": [],
			"ya_aplaudido": false, "estaba": suspendido(ac, id), "golpe": golpe(ac, id), "sube": golpe(ac, id) * float(cfg(ac)["region_compite"]) * ac.m.fx.rendimiento(),
			"negociaba": String(ac.negociacion().get("id", "")) == id, "inversion_anual": float(ac.acuerdo(id)["peso"]) * float(ac._cfg()["efecto_semanal"]["inversion"]) * float(cfg(ac)["semanas_anio"]), "regiones": regiones_de(ac, id)}


static func _arrastra(ac: MotorAcuerdos, id: String, d: float) -> Array[String]:
	## Otros acuerdos con esos países que quedarían en tensión: enfriar un bloque enfría también lo firmado con cada socio.
	var r: Array[String] = []
	if d >= 0.0:
		return r
	var socios: Array = ac.acuerdo(id)["socios"]
	for a in ac.catalogo["lista"]:
		var otro := String(a["id"])
		if otro != id and (a["socios"] as Array).any(func(x: Variant) -> bool: return socios.has(x)) and situacion(ac, otro).is_empty() and ac.vigente(otro) \
				and not _va_con_otro(ac, a) and caida(ac, otro, d, socios) >= float(cfg(ac)["caida_max"]):
			r.append(otro)
	return r


static func _levanta(ac: MotorAcuerdos, id: String, d: float) -> Array[String]:
	## Otros acuerdos tensos o suspendidos que se arreglan a la vez, porque son con los mismos países (China y Hong Kong).
	var r: Array[String] = []
	for otro in ac._st().get("sus", _NADA):
		if String(otro) != id and not bool(situacion(ac, String(otro))["propia"]) and _basta(ac, _NADA, caida(ac, String(otro), d, ac.acuerdo(id)["socios"])):
			r.append(String(otro))
	return r


static func _ya_aplaudido(ac: MotorAcuerdos) -> bool:
	## Plantarse se aplaude una vez cada `aplauso_espera` semanas: repetirlo no regala aprobación.
	return ac.m.eventos.semana_abs() - int(ac._st().get("aplauso", -1000)) < int(cfg(ac)["aplauso_espera"])


static func _basta(ac: MotorAcuerdos, s: Dictionary, queda: float) -> bool:
	## ¿Con esa caída vuelve a la normalidad? Si lo dejaste tú, basta con salir de la tensión.
	return queda < float(cfg(ac)["caida_max"]) if bool(s.get("propia", false)) else queda <= float(cfg(ac)["caida_vuelve"])


static func hacer(ac: MotorAcuerdos, accion: String, id: String, op: String = "") -> Dictionary:
	## Responde a una tensión o deja un acuerdo, y lo guarda para el replay. {ok, …} o {ok: false, razon} sin cambiar nada.
	var v := verificar(ac, accion, id, op)
	if not bool(v["ok"]):
		return v
	ac.m.estado.registrar_entrada("ext", {"modulo": "acuerdos", "accion": accion, "a": id, "b": op})
	return aplicar(ac, accion, id, op)


static func aplicar(ac: MotorAcuerdos, accion: String, id: String, op: String) -> Dictionary:
	## Aplica una respuesta ya verificada (lo usan el botón y la repetición de partidas).
	var m := ac.m
	var motivo := String(ac._cfg()["texto_motivo"])
	if accion == "dejar":
		var d: Dictionary = cfg(ac)["dejar"]
		m.estado.pa_actual -= int(d["movimientos"])
		_relacion(ac, id, float(d["relacion"]))
		_suspender(ac, id, true)
		return {"ok": true, "id": id}
	var o: Dictionary = opciones(ac, id).filter(func(x: Dictionary) -> bool: return String(x["id"]) == op)[0]
	var r := prever(ac, id, op)
	m.estado.pa_actual -= int(o["movimientos"])
	if float(o["capital"]) != 0.0:
		m.fx.sumar_ind("capital", -float(o["capital"]), motivo)
	if float(r["aprobacion"]) != 0.0:
		m.fx.sumar_ind("aprobacion", float(r["aprobacion"]), motivo)
	if float(r["aprobacion"]) > 0.0:
		ac._st_rw()["aplauso"] = m.eventos.semana_abs()
	if float(o["cede"]) != 0.0:
		_regiones(ac, id, 0.0, float(o["cede"]))
	_relacion(ac, id, float(o["relacion"]))
	if bool(r["suspende"]):
		_suspender(ac, id, false)
	elif bool(r["vuelve"]):
		_volver(ac, id)
	else:
		(ac._st_rw()["sus"][id] as Dictionary)["resp"] = m.eventos.semana_abs()
		_anotar(ac, id, "respuesta")
	for otro in r["levanta"]:
		_volver(ac, String(otro))
	r.merge({"ok": true, "id": id, "texto": String(o["dice_repetido"] if bool(r["ya_aplaudido"]) else o["dice"])})
	return r


static func _relacion(ac: MotorAcuerdos, id: String, d: float) -> void:
	for iso in ac.acuerdo(id)["socios"]:
		ac.m.mod.mundo.sumar_relacion(String(iso), d)
