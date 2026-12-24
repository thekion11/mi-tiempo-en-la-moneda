class_name Bancadas
extends RefCounted
## Bancadas del Congreso (dueño, 15-dic-2026, idea 1: «cada votación se puede negociar a cambio de cargos u obras»). Cada cámara se parte en
## tu bancada (con tus socios de pacto) y una por partido ficticio de data/coalicion.json, con su jefatura. La proyección de un proyecto reparte
## por bancada los votos que espera el motor (MotorLegal.composicion: el total no cambia) según afinidad, lo que piden o rechazan, satisfacción
## (socios), rencor (ex socios) y confianza. Antes de votar se negocia: un cargo (con cupo por gobierno), una obra en su región (promesa que se
## paga al vencer o se rompe y se recuerda) o un cambio al proyecto (rinde menos); cuesta capital, cohesión o aprobación y sube el apetito.
## Lo ganado queda en p["neg"] y suma en cada votación que le quede. Estado: estado.extra["bancadas"] = {c, cupos, b: {partido: {conf, ap,
## ap_sem, rotas, ok}}, prom, av}. Cada negociación es una entrada «ext» (módulo «bancadas»). Sin azar. Cifras en leyes.json › bancadas.

var _ref: WeakRef
const _NADA := {}


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


var _cfg_c: Dictionary = {}


func cfg() -> Dictionary:
	## leyes.json › bancadas ({} si no hay sección).
	if _cfg_c.is_empty():
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes.get("bancadas", {})
	return _cfg_c


func activo() -> bool:
	## ¿Hay bancadas negociables en esta partida?
	return bool(cfg().get("activo", false))


func _leer() -> Dictionary:
	## Estado sin crearlo (lectura): el del gobierno en curso o vacío.
	var e := (_ref.get_ref() as MotorTurno).estado
	var s: Variant = e.extra.get("bancadas")
	return s if s != null else _NADA


func _st() -> Dictionary:
	## Estado del gobierno en curso (los cupos y las promesas se reinician con cada gobierno; la memoria de las bancadas no).
	var e := (_ref.get_ref() as MotorTurno).estado
	var s: Variant = e.extra.get("bancadas")
	if s == null or int(s["c"]) != e.ciclo:
		s = {"c": e.ciclo, "cupos": {}, "b": {} if s == null else s["b"], "prom": [], "av": []}
		e.extra["bancadas"] = s
	return s


func oferta(id: String) -> Dictionary:
	## Definición de una oferta ({} si no existe).
	for o in cfg().get("ofertas", []):
		if String(o["id"]) == id:
			return o
	return {}


func memoria(bid: String) -> Dictionary:
	## Lo que una bancada recuerda de ti: {conf, ap (apetito vigente), rotas, ok}. Solo lectura.
	var m: Dictionary = _leer().get("b", _NADA).get(bid, _NADA)
	var c := cfg()
	var ap := int(m.get("ap", 0))
	if ap > 0:
		var baja := maxi(1, int(c["apetito_baja_semanas"]))
		ap = maxi(0, ap - (_sem() - int(m.get("ap_sem", 0))) / baja)
	return {"conf": float(m.get("conf", c.get("confianza_inicial", 50.0))), "ap": ap, "rotas": int(m.get("rotas", 0)), "ok": int(m.get("ok", 0))}


func _sem() -> int:
	return (_ref.get_ref() as MotorTurno).eventos.semana_abs()


func cupo_libre(oferta_id: String) -> int:
	## Cargos de ese tipo que aún puedes repartir en este gobierno (-1 = sin cupo: obras y cambios).
	var o := oferta(oferta_id)
	if not o.has("cupo"):
		return -1
	var s := _leer()
	var usados := int(s.get("cupos", _NADA).get(oferta_id, 0)) if not s.is_empty() and int(s["c"]) == (_ref.get_ref() as MotorTurno).estado.ciclo else 0
	return maxi(0, int(o["cupo"]) - usados)


func usar_cupo(oferta_id: String, n: int) -> int:
	## Gasta hasta `n` cargos de un tipo (la coalición los usa al ceder cupos regionales); devuelve cuántos gastó.
	var libre := cupo_libre(oferta_id)
	var k := mini(n, libre) if libre >= 0 else 0
	if k > 0:
		var cu: Dictionary = _st()["cupos"]
		cu[oferta_id] = int(cu.get(oferta_id, 0)) + k
	return k


# ---------------------------------------------------------------- composición
func _excluidos() -> Array:
	## Partidos que votan como tuyos: tu partido de origen y tus socios del pacto electoral (sus escaños ya son «propios»).
	var _m: MotorTurno = _ref.get_ref()
	var res: Array = []
	for id in _m.estado.coalicion:
		if bool(_m.estado.coalicion[id].get("propio", false)):
			res.append(id)
	if _m.estado.extra.has("previa") and _m.mod.previa.hay_previa():
		res.append_array(_m.estado.extra["previa"].get("pacto", []))
	return res


func lista() -> Array[Dictionary]:
	## Bancadas de hoy (sin la propia): [{id, sigla, nombre, aliado, rencor, lider, region}] en el orden de los datos.
	var _m: MotorTurno = _ref.get_ref()
	var fuera := _excluidos()
	var res: Array[Dictionary] = []
	for id in _m.coalicion.partidos:
		if fuera.has(id):
			continue
		var p: Dictionary = _m.coalicion.partidos[id]
		res.append({"id": id, "sigla": p["sigla"], "nombre": p["nombre"], "aliado": _m.estado.coalicion.has(id),
			"rencor": _m.mod.tension.rencor(id), "lider": p.get("lider", {}), "region": String(p.get("region_fuerte", ""))})
	return res


static func repartir(total: int, pesos: Array) -> Array[int]:
	## Reparte `total` en enteros proporcionales a `pesos` (resto mayor; empates por orden).
	var res: Array[int] = []
	var suma := 0.0
	for w in pesos:
		suma += maxf(0.0, float(w))
	var restos: Array = []
	var dado := 0
	for i in range(pesos.size()):
		var x := float(total) * maxf(0.0, float(pesos[i])) / suma if suma > 0.0 else 0.0
		res.append(floori(x))
		dado += floori(x)
		restos.append([x - floorf(x), i])
	restos.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]) or (float(a[0]) == float(b[0]) and int(a[1]) < int(b[1])))
	for k in range(mini(total - dado, restos.size())):
		res[int(restos[k][1])] += 1
	return res


func inclinacion(bid: String, categoria: String) -> float:
	## Cuánto se inclina una bancada a votar contigo en un proyecto de esa categoría (-1 a 1, se suma al apoyo base). Solo lectura.
	var _m: MotorTurno = _ref.get_ref()
	var c: Dictionary = cfg()["lean"]
	var p: Dictionary = _m.coalicion.partidos[bid]
	var x := float(c["afinidad"]) * (_m.coalicion.afinidad(bid) - 0.5) * 2.0
	if p["categorias_pedidas"].has(categoria):
		x += float(c["pide"])
	elif p["categorias_rechazadas"].has(categoria):
		x += float(c["rechaza"])
	if _m.estado.coalicion.has(bid):
		x += float(c["aliado"]) * (float(_m.estado.coalicion[bid]["satisfaccion"]) - 50.0) / 50.0
	x += float(c["ex_aliado"]) * _m.mod.tension.rencor(bid)
	x += float(c["confianza"]) * (float(memoria(bid)["conf"]) - float(cfg()["confianza_inicial"]))
	return x


func proyeccion(carta_id: String, camara: bool) -> Dictionary:
	## Votos esperados por bancada en una cámara para un proyecto en trámite (sin azar): {total, minimo, si, propios, filas:
	## [{id, sigla, escanos, si, neg}]}. Los de las bancadas suman lo mismo que espera el motor; lo negociado se suma encima.
	var _m: MotorTurno = _ref.get_ref()
	var p := proyecto(carta_id)
	if p.is_empty():
		return {}
	var t := _m.legal.tipo(String(p["tipo_ley"]))
	var comp := _m.legal.composicion(_m.estado, camara)
	var total := int(comp["total"])
	var propios := int(comp["propios"])
	var esperados := clampi(propios + int(comp["aliados"]) - roundi(float(total) * recargo(p)), 0, total)
	var bs := lista()
	var asientos := asientos_de(bs, camara, total - propios)
	var cat := String(_m._cartas_por_id[carta_id].get("categoria", ""))
	var apoyo := _m.legal.apoyo_base(_m.estado)
	var c := cfg()
	var brutos: Array = []
	for i in range(bs.size()):
		var f := apoyo
		if bool(bs[i]["aliado"]):
			var sat := float(_m.estado.coalicion[bs[i]["id"]]["satisfaccion"]) / 100.0
			f = sat + (1.0 - sat) * apoyo
		brutos.append(float(asientos[i]) * clampf(f + inclinacion(String(bs[i]["id"]), cat), float(c["fraccion_min"]), float(c["fraccion_max"])))
	var si_b := _ajustar(brutos, asientos, maxi(0, esperados - propios))
	var neg: Dictionary = p.get("neg", _NADA).get("por", _NADA)
	var filas: Array[Dictionary] = []
	var si := mini(propios, esperados)
	for i in range(bs.size()):
		var gan := int(neg.get(bs[i]["id"], [0, 0])[0 if camara else 1])
		var x := mini(int(asientos[i]), si_b[i] + gan)
		si += x
		filas.append({"id": bs[i]["id"], "sigla": bs[i]["sigla"], "escanos": int(asientos[i]), "si": x, "neg": gan})
	return {"total": total, "minimo": int(t.get("votos_minimos_camara" if camara else "votos_minimos", 0)), "si": si, "propios": propios, "filas": filas}


func asientos_de(bs: Array[Dictionary], camara: bool, resto: int) -> Array[int]:
	## Escaños de cada bancada de `bs` en una cámara: los `resto` que no son tuyos, en proporción a sus escaños en los datos.
	var pesos: Array = bs.map(func(b: Dictionary) -> float: return float((_ref.get_ref() as MotorTurno).coalicion.partidos[b["id"]]["escanos_camara" if camara else "escanos_senado"]))
	return repartir(maxi(0, resto), pesos)


static func _ajustar(brutos: Array, topes: Array[int], objetivo: int) -> Array[int]:
	## Escala `brutos` para que sumen `objetivo` sin pasar de cada tope (dos pasadas) y los vuelve enteros.
	var x: Array = brutos.duplicate()
	for _vuelta in range(3):
		var suma := 0.0
		var libre := 0.0
		for i in range(x.size()):
			suma += float(x[i])
			if float(x[i]) < float(topes[i]):
				libre += float(x[i])
		var falta := float(objetivo) - suma
		if absf(falta) < 0.01 or libre <= 0.0:
			break
		for i in range(x.size()):
			if float(x[i]) < float(topes[i]):
				x[i] = clampf(float(x[i]) * (1.0 + falta / libre), 0.0, float(topes[i]))
	var cabe := 0
	for v in topes:
		cabe += v
	var res := repartir(mini(objetivo, cabe), x)
	for i in range(res.size()):  # el resto mayor no mira topes: lo que sobra pasa a otra bancada con espacio
		while res[i] > topes[i]:
			res[i] -= 1
			for j in range(res.size()):
				if res[j] < topes[j]:
					res[j] += 1
					break
	return res


func proyecto(carta_id: String) -> Dictionary:
	## Proyecto en trámite de esa carta (agenda legislativa o ley de la mano), o {}.
	var e := (_ref.get_ref() as MotorTurno).estado
	for p in e.agenda:
		if String(p["carta_id"]) == carta_id:
			return p
	for p in e.proyectos_ley:
		if String(p["carta_id"]) == carta_id:
			return p
	return {}


func recargo(p: Dictionary) -> float:
	## Fracción de cada cámara que la urgencia le resta al proyecto (solo los de la agenda llevan urgencia).
	if not p.has("urgencia"):
		return float(p.get("rt", 0.0))  # r17: recargo de la tabla del Congreso (informe de la comisión, urgencias, abuso)
	return float((_ref.get_ref() as MotorTurno).agenda.urgencia(String(p["urgencia"])).get("recargo_votos", 0.0)) + float(p.get("recargo_extra", 0.0)) + float(p.get("rt", 0.0))


func negociables() -> Array[Dictionary]:
	## Proyectos que todavía van a votación: [{carta_id, titulo, camara (la próxima que vota)}]. Solo lectura.
	var _m: MotorTurno = _ref.get_ref()
	var res: Array[Dictionary] = []
	if not activo() or _m.estado.etapa != "gobierno":
		return res
	for p in _m.estado.agenda:
		if MotorAgenda.ETAPAS_VOTO.has(p["etapa"]) or p["etapa"] == "comision_mixta":
			res.append({"carta_id": p["carta_id"], "titulo": _m._cartas_por_id[p["carta_id"]]["titulo"], "camara": _m.agenda._camara_de(p) if p["etapa"] != "comision_mixta" else String(p["origen"])})
	for p in _m.estado.proyectos_ley:
		if bool(_m.legal.tipo(String(p["tipo_ley"])).get("requiere_votacion", true)):
			res.append({"carta_id": p["carta_id"], "titulo": _m._cartas_por_id[p["carta_id"]]["titulo"], "camara": String(p.get("origen", "camara"))})
	return res


# ---------------------------------------------------------------- negociación
func costos(oferta_id: String, bid: String) -> Dictionary:
	## Costo de una oferta a esa bancada, con su apetito: {capital, cohesion, aprobacion, fiscal} (positivos = lo que pierdes).
	var o := oferta(oferta_id)
	var k := 1.0 + float(memoria(bid)["ap"]) * float(cfg()["apetito_costo"])
	return {"capital": float(o.get("capital", 0.0)) * k, "cohesion": -float(o.get("cohesion", 0.0)) * k, "aprobacion": -float(o.get("aprobacion", 0.0)) * k, "fiscal": float(o.get("fiscal", 0.0)) * k}


func ganancia(carta_id: String, bid: String, oferta_id: String) -> Array[int]:
	## Votos que ganarías con esa oferta: [diputados, senadores]. Solo lectura.
	var _m: MotorTurno = _ref.get_ref()
	var o := oferta(oferta_id)
	var res: Array[int] = [0, 0]
	if o.is_empty() or not _m.coalicion.partidos.has(bid):
		return res
	var cat := String(_m._cartas_por_id[carta_id].get("categoria", ""))
	var sw := float(o["swing_rechaza"]) if o.has("swing_rechaza") and _m.coalicion.partidos[bid]["categorias_rechazadas"].has(cat) else float(o["swing"])
	var c := cfg()
	var fconf := clampf(float(memoria(bid)["conf"]) / float(c["confianza_inicial"]), float(c["factor_confianza_min"]), float(c["factor_confianza_max"]))
	for k in range(2):
		var pr := proyeccion(carta_id, k == 0)
		for f in pr.get("filas", []):
			if String(f["id"]) == bid:
				var libre := int(f["escanos"]) - int(f["si"])
				res[k] = maxi(1, roundi(float(libre) * sw * fconf)) if libre > 0 else 0
				res[k] = mini(res[k], libre)
	return res


func verificar(carta_id: String, bid: String, oferta_id: String) -> Dictionary:
	## ¿Se puede hacer esa oferta ahora? {ok, costos, ganancia} o {ok: false, razon}.
	var _m: MotorTurno = _ref.get_ref()
	if not activo() or _m.estado.etapa != "gobierno":
		return {"ok": false, "razon": "solo_en_gobierno"}
	var p := proyecto(carta_id)
	if p.is_empty() or not negociables().any(func(x: Dictionary) -> bool: return String(x["carta_id"]) == carta_id):
		return {"ok": false, "razon": "proyecto_no_en_tramite"}
	var o := oferta(oferta_id)
	if o.is_empty() or not lista().any(func(b: Dictionary) -> bool: return String(b["id"]) == bid):
		return {"ok": false, "razon": "oferta_invalida"}
	var neg: Dictionary = p.get("neg", _NADA)
	if (neg.get("por", _NADA) as Dictionary).has(bid):
		return {"ok": false, "razon": "bancada_ya_negociada"}
	if (neg.get("ofertas", []) as Array).size() >= int(cfg()["max_ofertas_proyecto"]):
		return {"ok": false, "razon": "proyecto_sin_mas_ofertas"}
	if String(o["tipo"]) == "cambio" and bool(neg.get("cambio", false)):
		return {"ok": false, "razon": "proyecto_ya_cambiado"}
	if cupo_libre(oferta_id) == 0:
		return {"ok": false, "razon": "sin_cupo_cargos"}
	var cs := costos(oferta_id, bid)
	if _m.estado.ind("capital") < float(cs["capital"]):
		return {"ok": false, "razon": "capital_insuficiente", "costo": cs["capital"]}
	var g := ganancia(carta_id, bid, oferta_id)
	if g[0] + g[1] == 0:
		return {"ok": false, "razon": "bancada_ya_vota_contigo"}
	return {"ok": true, "costos": cs, "ganancia": g}


func negociar(carta_id: String, bid: String, oferta_id: String) -> Dictionary:
	## Hace la oferta: paga sus costos, suma los votos al proyecto y deja la promesa o el cargo. {ok, ganancia, costos} o {ok: false, razon}.
	var v := verificar(carta_id, bid, oferta_id)
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": "bancadas", "accion": "negociar", "a": "%s|%s" % [carta_id, bid], "b": oferta_id})
	return _aplicar(carta_id, bid, oferta_id, v)


func _aplicar(carta_id: String, bid: String, oferta_id: String, v: Dictionary) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var o := oferta(oferta_id)
	var cs: Dictionary = v["costos"]
	var g: Array = v["ganancia"]
	var s := _st()
	var texto := String(cfg()["texto_motivo"])
	_m.fx.sumar_ind("capital", -float(cs["capital"]), texto)
	_m.fx.sumar_ind("cohesion", -float(cs["cohesion"]), texto)
	if float(cs["aprobacion"]) != 0.0:
		var a0 := _m.estado.ind("aprobacion")
		_m.fx.delta_aprobacion(-float(cs["aprobacion"]), "")
		_m.fx.anotar("aprobacion", texto, _m.estado.ind("aprobacion") - a0)
	var b: Dictionary = (s["b"] as Dictionary).get_or_add(bid, {"conf": float(cfg()["confianza_inicial"]), "ap": 0, "ap_sem": 0, "rotas": 0, "ok": 0})
	b["ap"] = int(memoria(bid)["ap"]) + 1
	b["ap_sem"] = _sem()
	b["conf"] = clampf(float(b["conf"]) + float(o.get("confianza", 0.0)), 0.0, 100.0)
	var p := proyecto(carta_id)
	var neg: Dictionary = p.get_or_add("neg", {"camara": 0, "senado": 0, "por": {}, "ofertas": [], "cambio": false})
	neg["camara"] = int(neg["camara"]) + int(g[0])
	neg["senado"] = int(neg["senado"]) + int(g[1])
	neg["por"][bid] = [int(g[0]), int(g[1])]
	(neg["ofertas"] as Array).append("%s:%s" % [oferta_id, bid])
	match String(o["tipo"]):
		"cargo":
			usar_cupo(oferta_id, 1)
		"obra":
			(s["prom"] as Array).append({"b": bid, "region": String(_m.coalicion.partidos[bid].get("region_fuerte", "")), "vence": _sem() + int(o["semanas"]),
				"costo": float(cs["fiscal"]), "carta": carta_id})
		"cambio":
			neg["cambio"] = true
			p["escala"] = float(p["escala"]) * (1.0 - float(o["recorte"]))
	_m.estado.registrar_accion("negociacion", {"carta": carta_id, "bancada": bid, "oferta": oferta_id, "dip": g[0], "sen": g[1]})
	return {"ok": true, "ganancia": g, "costos": cs}


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo «bancadas».
	var p := String(ent["a"]).split("|")
	if p.size() != 2:
		return
	var v := verificar(p[0], p[1], String(ent["b"]))
	if bool(v["ok"]):
		_aplicar(p[0], p[1], String(ent["b"]), v)


# ---------------------------------------------------------------- promesas
func promesas() -> Array:
	## Obras prometidas aún vigentes: [{b, region, vence, costo, carta}]. Solo lectura.
	return _leer().get("prom", [])


func amanecer() -> void:
	## Cada semana de gobierno (solo si hay promesas): las obras que vencen se pagan de la caja o se rompen.
	var s := _leer()
	if s.is_empty() or (s["prom"] as Array).is_empty() or int(s["c"]) != (_ref.get_ref() as MotorTurno).estado.ciclo:
		return
	var _m: MotorTurno = _ref.get_ref()
	var pc: Dictionary = cfg()["promesa"]
	var quedan: Array = []
	for pr in s["prom"]:
		if int(pr["vence"]) > _sem():
			quedan.append(pr)
			continue
		var bid := String(pr["b"])
		var b: Dictionary = (s["b"] as Dictionary).get_or_add(bid, {"conf": float(cfg()["confianza_inicial"]), "ap": 0, "ap_sem": 0, "rotas": 0, "ok": 0})
		var ok := _m.estado.ind("fiscal") >= float(pr["costo"])
		if ok:
			_m.fx.sumar_ind("fiscal", -float(pr["costo"]), "obra prometida a una bancada")
			if _m.regiones.existe(String(pr["region"])):
				_m.regiones.aplicar_delta(_m.estado, float(pc["aprobacion_region"]), String(pr["region"]), 0.0)
			b["conf"] = clampf(float(b["conf"]) + float(pc["cumplida_confianza"]), 0.0, 100.0)
			b["ok"] = int(b["ok"]) + 1
		else:
			_m.fx.sumar_ind("capital", float(pc["rota_capital"]), "promesa rota a una bancada")
			b["conf"] = clampf(float(b["conf"]) + float(pc["rota_confianza"]), 0.0, 100.0)
			b["rotas"] = int(b["rotas"]) + 1
			if _m.estado.coalicion.has(bid):
				var c: Dictionary = _m.estado.coalicion[bid]
				c["satisfaccion"] = clampf(float(c["satisfaccion"]) + float(pc["rota_satisfaccion"]), 0.0, 100.0)
		(s["av"] as Array).append({"b": bid, "region": pr["region"], "ok": ok, "costo": pr["costo"]})
		_m.estado.registrar_accion("promesa_bancada", {"bancada": bid, "ok": ok})
	s["prom"] = quedan


func eventos_semana() -> Array[Dictionary]:
	## Paso 2 (tienen fecha): un aviso por cada obra prometida que venció esta semana, dicho por la jefatura de esa bancada.
	var res: Array[Dictionary] = []
	var s := _leer()
	if s.is_empty() or (s["av"] as Array).is_empty():
		return res
	var _m: MotorTurno = _ref.get_ref()
	var hora := String(cfg()["promesa"]["hora"])
	for a in s["av"]:
		var p: Dictionary = _m.coalicion.partidos[a["b"]]
		var reg := nombre_region(_m, String(a["region"]))
		var pj := personaje(String(a["b"]))
		var ok := bool(a["ok"])
		res.append({"id": "promesa_bancada_%s_%d" % [a["b"], _sem()], "hora": hora, "votacion": null, "menor": true, "personaje": pj,
			"titulo": ("Cumpliste la obra prometida a %s" if ok else "%s recuerda una promesa rota") % String(p["sigla"]),
			"descripcion": ("La obra en %s partió y la bancada lo agradece." % reg) if ok else ("La caja no alcanzó para la obra en %s. La bancada no lo olvidará en la próxima votación." % reg),
			"linea": ("Cumplió con %s. Así se puede conversar." % reg) if ok else ("Nos prometió una obra en %s y no cumplió. Lo vamos a recordar." % reg),
			"efectos": []})
	s["av"] = []
	return res


static func nombre_region(_m: MotorTurno, id: String) -> String:
	## Nombre legible de una región ("su región" si no existe).
	for r in _m.regiones.catalogo:
		if String(r["id"]) == id:
			return String(r["nombre"])
	return "su región"


func personaje(bid: String) -> Dictionary:
	## Jefatura de una bancada para la cabecera de un evento: {id, nombre, rol, grupo, retrato}.
	var p: Dictionary = (_ref.get_ref() as MotorTurno).coalicion.partidos.get(bid, _NADA)
	var l: Dictionary = p.get("lider", _NADA)
	return {"id": String(l.get("id", "")), "nombre": String(l.get("nombre", "")), "rol": "Jefatura de bancada · %s" % String(p.get("sigla", "")),
		"grupo": "partido", "retrato": l.get("retrato", {})}
