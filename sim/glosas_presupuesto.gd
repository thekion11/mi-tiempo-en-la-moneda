class_name GlosasPresupuesto
extends RefCounted
## Glosas de la Ley de Presupuestos negociadas con las bancadas (ronda 17, 22-dic-2026; dueño: «profunidzar en mecanicas» y «sube el nivel,
## busca mas mejoras posibles»). Antes el presupuesto y las bancadas no se cruzaban. Mientras el proyecto está en debate
## (DebatePresupuestos), hasta `max_ofertas` bancadas (las de más diputados, sin la tuya) piden una glosa a cambio de sus votos:
## - «region»: dos puntos más para una partida de lo que piden (salud, educación, seguridad, social u obras), que salen del resto del
##   gasto, con destino a su región fuerte. Al votarse la ley, esa región sube su aprobación y la bancada confía más en ti.
## - «recorte» (solo la oposición, si subiste sobre su base una partida de lo que rechaza): recortarle dos puntos.
## Aceptar suma su apoyo al despacho (el «apoyo» del debate: fracción de cada cámara, hasta apoyo_max); rechazar baja su confianza.
## Todo pasa por el reparto por ministerio: lo que mueve una glosa cambia los efectos de la partida al votarse (y lo que ejecuta el año).
## Estado: estado.extra["glosas"] = {anio: {bancada: {e: "aceptada" | "rechazada", t: tipo, r: región}}}. Decisiones: entradas «ext» (módulo «glosa»). Sin azar.
## Cifras ilustrativas en leyes.json › glosas; bancadas y partidos ficticios.

const MODULO := "glosa"
const CLAVE := "glosas"
const _NADA := {}

var _ref: WeakRef


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func cfg() -> Dictionary:
	## leyes.json › glosas ({} si no existe: sin glosas).
	return (_ref.get_ref() as MotorTurno).catalogo_leyes.get("glosas", _NADA)


func _debate() -> Dictionary:
	## Debate abierto ({} si no hay) y su año: {r, anio}.
	var _m: MotorTurno = _ref.get_ref()
	var c := cfg()
	if c.is_empty() or not bool(c.get("activo", false)) or _m.estado.etapa != "gobierno" or not _m.mod.bancadas.activo():
		return _NADA
	var r := _m.mod.debate_lp.actual()
	if r.is_empty():
		return _NADA
	return {"r": r, "anio": int(_m.mod.ley_presupuestos.ventana()["anio"])}


func _registro(anio: int) -> Dictionary:
	return (_ref.get_ref() as MotorTurno).estado.extra.get(CLAVE, _NADA).get(str(anio), _NADA)


func _partida_de(bid: String) -> String:
	## Partida a la que apunta la glosa de una bancada: la primera de lo que pide que tenga partida, o la de obras.
	var _m: MotorTurno = _ref.get_ref()
	var mapa: Dictionary = cfg()["categoria_partida"]
	for cat in _m.coalicion.partidos[bid]["categorias_pedidas"]:
		if mapa.has(String(cat)):
			return String(mapa[String(cat)])
	return String(cfg()["partida_defecto"])


func _mas_subida(r: Dictionary, paso: int, bid: String) -> String:
	## La partida que más subiste sobre su base (al menos un paso) entre las de lo que esa bancada rechaza, o «».
	var _m: MotorTurno = _ref.get_ref()
	var c: Dictionary = _m.catalogo_leyes["ley_presupuestos"]["debate"]
	var mapa: Dictionary = cfg()["categoria_partida"]
	var rechaza := {}
	for cat in _m.coalicion.partidos[bid]["categorias_rechazadas"]:
		rechaza[String(mapa.get(String(cat), ""))] = true
	var mejor := ""
	var sobre := paso - 1
	for id in c["orden"]:
		var s := int(r["reparto"][id]) - int(c["partidas"][id]["base"])
		if rechaza.has(String(id)) and s > sobre:
			mejor = String(id)
			sobre = s
	return mejor


func ofertas() -> Array[Dictionary]:
	## Glosas que piden hoy las bancadas: [{bancada, sigla, nombre, aliado, lider, tipo, partida, nombre_partida, region, nombre_region, apoyo,
	## diputados, estado, razon}] (vacío sin debate abierto). Solo lectura.
	var _m: MotorTurno = _ref.get_ref()
	var res: Array[Dictionary] = []
	var db := _debate()
	if db.is_empty():
		return res
	var c := cfg()
	var dc: Dictionary = _m.catalogo_leyes["ley_presupuestos"]["debate"]
	var paso := int(dc["paso"])
	var r: Dictionary = db["r"]
	var bs := _m.mod.bancadas.lista()
	var comp := _m.legal.composicion(_m.estado, true)
	var asientos := _m.mod.bancadas.asientos_de(bs, true, int(comp["total"]) - int(comp["propios"]))
	var orden: Array = range(bs.size())
	orden.sort_custom(func(a: int, b: int) -> bool: return asientos[a] > asientos[b] or (asientos[a] == asientos[b] and a < b))
	var hechas := _registro(int(db["anio"]))
	for i in orden.slice(0, int(c["max_ofertas"])):
		if int(asientos[i]) <= 0:
			continue
		var b: Dictionary = bs[i]
		var bid := String(b["id"])
		var subida := _mas_subida(r, paso, bid)
		var recorte := not bool(b["aliado"]) and subida != ""
		var partida := subida if recorte else _partida_de(bid)
		var apoyo := float(c["swing_recorte" if recorte else "swing_region"]) * float(asientos[i]) / float(maxi(1, int(comp["total"])))
		var o := {"bancada": bid, "sigla": b["sigla"], "nombre": b["nombre"], "aliado": b["aliado"], "lider": b["lider"], "tipo": "recorte" if recorte else "region",
			"partida": partida, "nombre_partida": String(dc["partidas"][partida]["nombre"]), "region": b["region"],
			"nombre_region": Bancadas.nombre_region(_m, String(b["region"])), "apoyo": apoyo, "diputados": int(asientos[i]), "estado": String(hechas.get(bid, _NADA).get("e", ""))}
		o["razon"] = _razon(o, r, paso)
		res.append(o)
	return res


func _razon(o: Dictionary, r: Dictionary, paso: int) -> String:
	## Por qué no se puede aceptar ahora («» si se puede).
	var dlp := (_ref.get_ref() as MotorTurno).mod.debate_lp
	if String(o["estado"]) != "":
		return "glosa_ya_respondida"
	if String(o["tipo"]) == "region" and float(int(r["reparto"]["resto"]) - paso) < dlp.minimo("resto"):
		return "lpd_partida_al_minimo"
	if String(o["tipo"]) == "recorte" and float(int(r["reparto"][String(o["partida"])]) - paso) < dlp.minimo(String(o["partida"])):
		return "lpd_partida_al_minimo"
	return ""


func _oferta(bid: String) -> Dictionary:
	for o in ofertas():
		if String(o["bancada"]) == bid:
			return o
	return _NADA


func verificar(accion: String, bid: String) -> Dictionary:
	## ¿Se puede responder ahora? {ok, oferta} o {ok: false, razon}. Acciones: «aceptar» o «rechazar».
	var o := _oferta(bid)
	if o.is_empty():
		return {"ok": false, "razon": "lpd_sin_debate" if _debate().is_empty() else "glosa_sin_oferta"}
	if accion != "aceptar" and accion != "rechazar":
		return {"ok": false, "razon": "glosa_accion_invalida"}
	if String(o["estado"]) != "":
		return {"ok": false, "razon": "glosa_ya_respondida"}
	if accion == "aceptar" and String(o["razon"]) != "":
		return {"ok": false, "razon": o["razon"]}
	return {"ok": true, "oferta": o}


func decidir(accion: String, bid: String) -> Dictionary:
	## Acepta o rechaza la glosa de esa bancada y lo registra («ext», módulo «glosa»). {ok, ...} o {ok: false, razon} sin cambiar nada.
	var v := verificar(accion, bid)
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": MODULO, "accion": accion, "a": bid, "b": ""})
	return _aplicar(accion, v["oferta"])


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo «glosa».
	var v := verificar(String(ent["accion"]), String(ent["a"]))
	if bool(v["ok"]):
		_aplicar(String(ent["accion"]), v["oferta"])


func _aplicar(accion: String, o: Dictionary) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var db := _debate()
	var anio := int(db["anio"])
	var bid := String(o["bancada"])
	var reg: Dictionary = (_m.estado.extra.get_or_add(CLAVE, {}) as Dictionary).get_or_add(str(anio), {})
	reg[bid] = {"e": "aceptada" if accion == "aceptar" else "rechazada", "t": o["tipo"], "r": o["region"]}
	if accion == "aceptar":
		var dlp := _m.mod.debate_lp
		var r: Dictionary = dlp.registro(anio).duplicate(true)
		var paso := int(_m.catalogo_leyes["ley_presupuestos"]["debate"]["paso"])
		var p := String(o["partida"])
		if String(o["tipo"]) == "region":
			r["reparto"]["resto"] = int(r["reparto"]["resto"]) - paso
		r["reparto"][p] = int(r["reparto"][p]) + (paso if String(o["tipo"]) == "region" else -paso)
		var dc: Dictionary = _m.catalogo_leyes["ley_presupuestos"]["debate"]
		r["apoyo"] = clampf(float(r["apoyo"]) + float(o["apoyo"]), float(dc["apoyo_min"]), float(dc["apoyo_max"]))
		dlp._guardar(anio, r)
	else:
		_confianza(bid, float(cfg()["confianza_rechazo"]))
	_m.estado.registrar_accion("glosa", {"accion": accion, "bancada": bid, "tipo": o["tipo"], "partida": o["partida"], "region": o["region"], "anio": anio}, true)
	return {"ok": true, "tipo": o["tipo"], "apoyo": o["apoyo"]}


func _confianza(bid: String, delta: float) -> void:
	var _m: MotorTurno = _ref.get_ref()
	var ini := float(_m.mod.bancadas.cfg()["confianza_inicial"])
	var b: Dictionary = (_m.mod.bancadas._st()["b"] as Dictionary).get_or_add(bid, {"conf": ini, "ap": 0, "ap_sem": 0, "rotas": 0, "ok": 0})
	b["conf"] = clampf(float(b["conf"]) + delta, 0.0, 100.0)


func al_votar(anio: int) -> Array[Dictionary]:
	## Lo llama DebatePresupuestos al votar la ley de ese año: cada glosa regional aceptada se cumple (aprobación en su región y confianza
	## de la bancada). Devuelve lo cumplido [{bancada, region}] para el resumen.
	var _m: MotorTurno = _ref.get_ref()
	var res: Array[Dictionary] = []
	var c := cfg()
	var reg := _registro(anio)
	if c.is_empty() or reg.is_empty():
		return res
	for bid in reg:
		var d: Dictionary = reg[bid]
		if String(d["e"]) != "aceptada":
			continue
		_confianza(String(bid), float(c["confianza_cumplida"]))
		if String(d["t"]) == "region" and _m.regiones.existe(String(d["r"])):
			_m.regiones.aplicar_delta(_m.estado, float(c["aprobacion_region"]), String(d["r"]), 0.0)
		res.append({"bancada": bid, "region": d["r"], "tipo": d["t"]})
	return res
