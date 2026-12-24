class_name CuentaPublica
extends RefCounted
## Cuenta Pública del 1 de junio con anuncios concretos (ronda 13, «Súmalas todas», dueño, 16-dic-2026: «Cuenta Pública del 1 de junio:
## eliges los anuncios del discurso y la reacción mueve la aprobación»). La Cuenta Pública ya ofrecía una cadena nacional gratis
## (CadenaNacional, motivo «cuenta_publica»); aquí el discurso se arma con 1 a 3 anuncios concretos más el tono y el cierre de la cadena:
## una ley en trámite (agenda legislativa), una obra en curso, una promesa de campaña pendiente o una medida del Ejecutivo (costo fiscal).
## La reacción suma la de la cadena (tema «balance») y la de cada anuncio, por la credibilidad (anuncios cumplidos e incumplidos antes)
## y por el tono. Las leyes, obras y promesas anunciadas quedan como compromisos hasta la Cuenta siguiente (o el fin del mandato): si se
## cumplen suman aprobación; si la ley cae o vence el plazo, restan. Cifras en leyes.json › discursos › cuenta_publica.
## Estado: estado.extra["cuenta"] = {comp: [{k, ref, nombre, reg, vence, c, est}], usadas: {medida: ciclo}, cur, ult: {s, ids, mal, d}}.
## Cada discurso es una entrada «ext» (módulo «cuenta», accion «discurso», a = "tono|cierre", b = ids separados por coma); el azar es
## el de la cadena (Huella de la semilla y la semana): no toca el RNG de la partida.

const _NADA := {}
var _ref: WeakRef


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


var _cfg_c: Dictionary = {}


func cfg() -> Dictionary:
	## leyes.json › discursos › cuenta_publica ({} si no hay sección o está apagada).
	if _cfg_c.is_empty():
		var s: Dictionary = (_ref.get_ref() as MotorTurno).catalogo_leyes.get("discursos", _NADA)
		if bool(s.get("activo", false)):
			_cfg_c = s.get("cuenta_publica", _NADA)
	return _cfg_c


func activo() -> bool:
	## ¿Hay Cuenta Pública con anuncios en esta partida? (necesita la cadena nacional).
	return not cfg().is_empty() and (_ref.get_ref() as MotorTurno).mod.cadena.activo()


func st() -> Dictionary:
	## Estado del módulo (se crea vacío al primer uso).
	var e := (_ref.get_ref() as MotorTurno).estado
	if not e.extra.has("cuenta"):
		e.extra["cuenta"] = {"comp": [], "usadas": {}, "cur": 0, "ult": {}}
	return e.extra["cuenta"]


func disponible() -> bool:
	## ¿Toca armar ahora la Cuenta Pública? (la cadena de la Cuenta está ofrecida y vigente).
	return activo() and (_ref.get_ref() as MotorTurno).mod.cadena.motivo() == "cuenta_publica"


func medida(id: String) -> Dictionary:
	## Datos numéricos de una medida del Ejecutivo ({} si no existe).
	for x in cfg().get("medidas", []):
		if String(x["id"]) == id:
			return x
	return _NADA


func credibilidad() -> float:
	## Multiplicador de los anuncios por lo cumplido e incumplido de las Cuentas anteriores de este gobierno.
	var _m: MotorTurno = _ref.get_ref()
	var c: Dictionary = cfg()["credibilidad"]
	var x := 1.0
	if not _m.estado.extra.has("cuenta"):
		return x
	for k in st()["comp"]:
		if int(k["c"]) != _m.estado.ciclo:
			continue
		if String(k["est"]) == "cumplido":
			x += float(c["por_cumplido"])
		elif String(k["est"]) == "incumplido":
			x += float(c["por_incumplido"])
	return clampf(x, float(c["minimo"]), float(c["maximo"]))


func _abiertos() -> Dictionary:
	## {id de anuncio: true} de los compromisos aún abiertos de este gobierno (no se anuncian dos veces).
	var _m: MotorTurno = _ref.get_ref()
	var res := {}
	if _m.estado.extra.has("cuenta"):
		for k in st()["comp"]:
			if String(k["est"]) == "abierto" and int(k["c"]) == _m.estado.ciclo:
				res["%s:%s" % [k["k"], k["ref"]]] = true
	return res


func opciones() -> Array[Dictionary]:
	## Anuncios posibles ahora: [{id, tipo, ref, nombre, region, aprob, semanas, prob, avance, fiscal}] (leyes, obras, promesas y medidas;
	## hasta max_por_tipo de cada una). Solo lectura.
	var _m: MotorTurno = _ref.get_ref()
	var e := _m.estado
	var c := cfg()
	var res: Array[Dictionary] = []
	if c.is_empty():
		return res
	var tope := int(c["max_por_tipo"])
	var ya := _abiertos()
	var t: Dictionary = c["tipos"]
	var n := 0
	for p in _m.agenda.en_tramite():
		var id := "ley:" + String(p["carta_id"])
		if n < tope and not ya.has(id):
			res.append({"id": id, "tipo": "ley", "ref": String(p["carta_id"]), "nombre": String(p["titulo"]), "region": "", "aprob": float(t["ley"]["aprob"]),
				"semanas": int(p["semanas_restantes"]), "prob": float(p["prob_aprobacion"]), "etapa": String(p["etapa_nombre"]), "fiscal": 0.0})
			n += 1
	n = 0
	for o in e.obras_en_curso:
		var id := "obra:" + String(o["id"])
		if n < tope and not ya.has(id):
			var falta := maxi(0, int(o["dias_totales"]) - int(o["dias_avanzados"]))
			res.append({"id": id, "tipo": "obra", "ref": String(o["id"]), "nombre": String(o["nombre"]), "region": String(o["region"]), "aprob": float(t["obra"]["aprob"]),
				"semanas": ceili(float(falta) / float(e.dias_por_turno)), "avance": float(o["dias_avanzados"]) / float(maxi(1, int(o["dias_totales"]))), "fiscal": 0.0})
			n += 1
	n = 0
	for p in e.promesas_pendientes():
		var id := "promesa:" + String(p["carta_id"])
		if n < tope and not ya.has(id):
			res.append({"id": id, "tipo": "promesa", "ref": String(p["carta_id"]), "nombre": String(p["titulo"]), "region": "", "aprob": float(t["promesa"]["aprob"]), "fiscal": 0.0})
			n += 1
	var usadas: Dictionary = st()["usadas"] if e.extra.has("cuenta") else _NADA
	for x in c["medidas"]:
		if int(usadas.get(String(x["id"]), 0)) != e.ciclo:
			res.append({"id": "medida:" + String(x["id"]), "tipo": "medida", "ref": String(x["id"]), "nombre": "", "region": String(x.get("region", "")),
				"aprob": float(x["aprob"]), "fiscal": float(x["fiscal"])})
	return res


func _por_ids(ids: Array) -> Array[Dictionary]:
	## Las opciones con esos ids, en el orden pedido ([] si alguna no existe o se repite).
	var todas := {}
	for o in opciones():
		todas[String(o["id"])] = o
	var res: Array[Dictionary] = []
	var vistos := {}
	for id in ids:
		if not todas.has(String(id)) or vistos.has(String(id)):
			return []
		vistos[String(id)] = true
		res.append(todas[String(id)])
	return res


func verificar(ids: Array, _tono_id: String, cierre_id: String) -> Dictionary:
	## ¿Se puede dar la Cuenta Pública con estos anuncios? {ok, motivo, costo, gratis} o {ok: false, razon}.
	if not disponible():
		return {"ok": false, "razon": "cuenta_no_disponible"}
	var c := cfg()
	if ids.size() < int(c["min_anuncios"]) or ids.size() > int(c["max_anuncios"]):
		return {"ok": false, "razon": "cuenta_anuncios"}
	if (c["cierres_excluidos"] as Array).has(cierre_id):
		return {"ok": false, "razon": "cadena_invalida"}
	if _por_ids(ids).is_empty():
		return {"ok": false, "razon": "cuenta_anuncios"}
	return (_ref.get_ref() as MotorTurno).mod.cadena.verificar()


func vista(ids: Array, tono_id: String, cierre_id: String) -> Dictionary:
	## Lo que se espera del discurso: la vista de la cadena (tema «balance») con los anuncios sumados: {ok, aprob, riesgo, mal, sectores,
	## efectos, regiones, anuncios: [{id, tipo, aprob}], extra, cred, por_region: {región: delta}} o {ok: false, razon}.
	var _m: MotorTurno = _ref.get_ref()
	var c := cfg()
	var vi := _m.mod.cadena.vista(String(c["tema"]), tono_id, cierre_id)
	if not bool(vi["ok"]):
		return vi
	var lista := _por_ids(ids)
	if lista.is_empty() and not ids.is_empty():
		return {"ok": false, "razon": "cuenta_anuncios"}
	var cred := credibilidad()
	var mult := float(_m.mod.cadena.tono(tono_id)["mult"])
	var extra := 0.0
	var acc: Dictionary = (vi["sectores"] as Dictionary).duplicate()
	var efs: Array = (vi["efectos"] as Array).duplicate()
	var por_reg := {}
	var detalle: Array = []
	for o in lista:
		var a := float(o["aprob"]) * cred * mult
		extra += a
		detalle.append({"id": o["id"], "tipo": o["tipo"], "aprob": a})
		var tipo := String(o["tipo"])
		if tipo == "medida":
			var md := medida(String(o["ref"]))
			SectoresCadena.sumar(acc, md["sectores"])
			efs.append({"ind": "fiscal", "delta": float(md["fiscal"])})
		else:
			SectoresCadena.sumar(acc, c["tipos"][tipo]["sectores"])
		if String(o["region"]) != "":
			var r := float(c["tipos"]["obra"]["region"]) if tipo == "obra" else float(o["aprob"])
			por_reg[String(o["region"])] = float(por_reg.get(String(o["region"]), 0.0)) + r * cred
	vi["aprob"] = float(vi["aprob"]) + extra
	vi["mal"] = float(vi["mal"]) + float(c["mal_fraccion_anuncios"]) * extra
	vi["sectores"] = acc
	vi["efectos"] = efs
	vi["anuncios"] = detalle
	vi["extra"] = extra
	vi["cred"] = cred
	vi["por_region"] = por_reg
	return vi


func emitir(ids: Array, tono_id: String, cierre_id: String) -> Dictionary:
	## Da la Cuenta Pública: el resultado de la cadena ({ok, salio_mal, delta, cambios, reacciones…}) más {anuncios, cred, compromisos},
	## o {ok: false, razon} sin cambiar nada. Queda en el guardado como entrada «ext» del módulo «cuenta».
	var v := verificar(ids, tono_id, cierre_id)
	if not bool(v["ok"]):
		return v
	var vi := vista(ids, tono_id, cierre_id)
	if not bool(vi["ok"]):
		return vi
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": "cuenta", "accion": "discurso", "a": "%s|%s" % [tono_id, cierre_id], "b": ",".join(ids)})
	return _ejecutar(ids, tono_id, cierre_id, v, vi)


func _ejecutar(ids: Array, tono_id: String, cierre_id: String, v: Dictionary, vi: Dictionary) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var e := _m.estado
	var c := cfg()
	var s := st()
	var lista := _por_ids(ids)
	var r := _m.mod.cadena._ejecutar(String(c["tema"]), tono_id, cierre_id, v, vi)
	var mal := bool(r["salio_mal"])
	if not mal and not _m.regiones.pesos.is_empty():
		for rid in vi["por_region"]:
			_m.regiones.aplicar_delta(e, float(vi["por_region"][rid]), String(rid), 0.0)
	var sem := _m.eventos.semana_abs()
	var vence := sem + plazo()
	var nuevos: Array = []
	for o in lista:
		if String(o["tipo"]) == "medida":
			s["usadas"][String(o["ref"])] = e.ciclo
			continue
		var k := {"k": String(o["tipo"]), "ref": String(o["ref"]), "nombre": String(o["nombre"]), "reg": String(o["region"]), "vence": vence, "c": e.ciclo, "est": "abierto"}
		(s["comp"] as Array).append(k)
		nuevos.append(k)
	s["cur"] = e.registro_acciones.size()
	s["ult"] = {"s": sem, "ids": ids.duplicate(), "mal": mal, "d": float(r["delta"])}
	e.registrar_accion("cuenta_publica", {"anuncios": ids.duplicate(), "mal": mal}, true)
	r["anuncios"] = vi["anuncios"]
	r["cred"] = vi["cred"]
	r["compromisos"] = nuevos
	r["vence"] = vence
	return r


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo «cuenta».
	var p := String(ent["a"]).split("|")
	if p.size() != 2:
		return
	var ids: Array = Array(String(ent["b"]).split(",", false))
	var v := verificar(ids, p[0], p[1])
	if not bool(v["ok"]):
		return
	var vi := vista(ids, p[0], p[1])
	if bool(vi["ok"]):
		_ejecutar(ids, p[0], p[1], v, vi)


func compromisos(solo_abiertos := false) -> Array:
	## Compromisos de las Cuentas de este gobierno: [{k, ref, nombre, reg, vence, est}] (est: abierto, cumplido o incumplido).
	var _m: MotorTurno = _ref.get_ref()
	if not _m.estado.extra.has("cuenta"):
		return []
	return (st()["comp"] as Array).filter(func(k: Dictionary) -> bool: return int(k["c"]) == _m.estado.ciclo and (not solo_abiertos or String(k["est"]) == "abierto"))


func plazo() -> int:
	## Semanas de plazo de un anuncio dado ahora: hasta la próxima Cuenta (plazo_semanas) o el fin del mandato, lo que llegue antes.
	var e := (_ref.get_ref() as MotorTurno).estado
	return mini(int(cfg()["plazo_semanas"]), maxi(1, (e.duracion_mandato_dias - e.dia_actual) / e.dias_por_turno))


func resueltos_semana() -> Array:
	## Compromisos de este gobierno que se cumplieron o incumplieron en esta semana: [{k, ref, nombre, est, …}] (ronda 14).
	var sem := (_ref.get_ref() as MotorTurno).eventos.semana_abs()
	return compromisos().filter(func(k: Dictionary) -> bool: return int(k.get("sr", -1)) == sem)


func por_vencer(semanas: int) -> Array:
	## Compromisos abiertos de este gobierno cuyo plazo vence en `semanas` o menos: [{k, ref, nombre, vence, …}] (la prensa pregunta).
	var sem := (_ref.get_ref() as MotorTurno).eventos.semana_abs()
	return compromisos(true).filter(func(k: Dictionary) -> bool: return int(k["vence"]) - sem <= semanas)


func incumplidos() -> int:
	## Anuncios de la Cuenta Pública incumplidos en este gobierno (la prensa ya no te cree igual: más riesgo en el punto de prensa).
	return compromisos().filter(func(k: Dictionary) -> bool: return String(k["est"]) == "incumplido").size()


func amanecer() -> void:
	## Amanecer de gobierno: revisa los compromisos abiertos (ley aprobada o caída, obra terminada, promesa cumplida, plazo vencido) y aplica
	## lo que suma o resta cada uno. Sin compromisos abiertos no hace nada.
	var _m: MotorTurno = _ref.get_ref()
	var e := _m.estado
	if not e.extra.has("cuenta") or cfg().is_empty():
		return
	var s: Dictionary = e.extra["cuenta"]
	var abiertos: Array = (s["comp"] as Array).filter(func(k: Dictionary) -> bool: return String(k["est"]) == "abierto")
	if abiertos.is_empty():
		return
	var reg := e.registro_acciones
	var cur := int(s["cur"])
	if cur > reg.size():
		cur = 0
	var votos := {}
	var pos := _m.mod.reg_idx.posiciones(reg, "votacion")
	for j in range(IndiceRegistro.desde_pos(pos, cur), pos.size()):
		var a: Dictionary = reg[pos[j]]
		if a["etapa"] == "gobierno":
			votos[String(a["detalle"].get("carta", ""))] = bool(a["detalle"].get("aprobada", false))
	s["cur"] = reg.size()
	var sem := _m.eventos.semana_abs()
	for k in abiertos:
		if int(k["c"]) != e.ciclo:
			k["est"] = "caducado"  # gobierno anterior: queda fuera sin efecto
			continue
		var est := _resultado(_m, k, votos)
		if est == "" and sem > int(k["vence"]):
			est = "incumplido"
		if est != "":
			_resolver(_m, k, est)


func _resultado(_m: MotorTurno, k: Dictionary, votos: Dictionary) -> String:
	match String(k["k"]):
		"ley":
			if votos.has(String(k["ref"])):
				return "cumplido" if bool(votos[String(k["ref"])]) else "incumplido"
		"obra":
			for o in _m.estado.obras_terminadas:
				if String(o["id"]) == String(k["ref"]):
					return "cumplido"
		"promesa":
			for p in _m.estado.promesas_campana:
				if String(p["carta_id"]) == String(k["ref"]):
					return "cumplido" if bool(p.get("cumplida", false)) else ""
	return ""


func _resolver(_m: MotorTurno, k: Dictionary, est: String) -> void:
	var c := cfg()
	var t: Dictionary = c["tipos"][String(k["k"])]
	k["est"] = est
	k["sr"] = _m.eventos.semana_abs()  # semana en que se resolvió (el asistente de la semana lo cuenta)
	var ok := est == "cumplido"
	_m.fx.sumar_ind("aprobacion", float(t["cumple"] if ok else t["incumple"]), String(c["texto_cumplido" if ok else "texto_incumplido"]))
	_m.estado.registrar_accion("anuncio_cuenta", {"tipo": String(k["k"]), "nombre": String(k["nombre"]), "cumplido": ok}, true)
