class_name OposicionGobierno
extends RefCounted
## Oposición que actúa cuando gobiernas (dueño, 23-dic-2026: «Las cinco, en orden»; docs/DECISIONES.md §C5-2). Cada cierto número de
## semanas la oposición hace una jugada de verdad contra tu gobierno, o contigo: presenta un proyecto alternativo al tuyo, crea una comisión
## investigadora, interpela o acusa constitucionalmente a un ministerio, se une para frenar tu agenda o te ofrece un acuerdo. Qué hace y cada
## cuánto depende de su fuerza de hoy (`fuerza()`: escaños, tu aprobación, tu relación con ella y cuántas te ha ganado), el blanco sale de lo
## que pasó en tu partida (OposicionBlanco) y tu respuesta tiene efecto en los votos de tus proyectos, en el informe o en la votación que viene.
##
## Datos: data/oposicion_gobierno.json (leyes › oposicion_gobierno). Estado: estado.extra["opos_gob"] = {c: ciclo, prox: semana de la próxima
## jugada, act: jugada sin responder, seg: seguimientos, esc: {slot, sem} escalada, u: {accion: semana}, r: racha, h: historial, resp}.
## Tu respuesta se guarda como entrada «ext» (módulo «opos_gob»). El sorteo es propio (semilla + semana): no gasta m.rng salvo la votación de
## la acusación. Casi todas las semanas el costo es una comparación: solo trabaja la semana que toca.

const MODULO := "opos_gob"
const PREFIJO := "opg_"
const _NADA := {}

var _ref: WeakRef
var cat := {}  # memoria de OposicionBlanco.categorias: categorías de las cartas jugadas en gobierno, cuántas se miraron y de qué lista
var cat_n := 0
var cat_de: Array = []


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func cfg() -> Dictionary:
	## data/oposicion_gobierno.json, dentro de leyes.
	return (_ref.get_ref() as MotorTurno).catalogo_leyes.get("oposicion_gobierno", _NADA)


func activo() -> bool:
	## ¿Hay oposición que actúe? (en gobierno, con Congreso y con sus personajes en el elenco)
	var _m: MotorTurno = _ref.get_ref()
	return _m.estado.etapa == "gobierno" and not cfg().is_empty() and not _m.legal.sin_congreso() and _m.mod.profundidad.activo()


func estado() -> Dictionary:
	## Estado del gobierno en curso, o {} si todavía no hay (solo lectura).
	var s: Dictionary = (_ref.get_ref() as MotorTurno).estado.extra.get("opos_gob", _NADA)
	return s if not s.is_empty() and int(s["c"]) == (_ref.get_ref() as MotorTurno).estado.ciclo else _NADA


func azar(sal: String) -> float:
	## Azar propio de 0 a 1 con la semilla y `sal`: no gasta el de la partida.
	return float(Huella.fnv32("%d:opos_gob:%s" % [(_ref.get_ref() as MotorTurno).estado.semilla, sal]) % 10000) / 10000.0


# ---------------------------------------------------------------- fuerza
func fuerza() -> float:
	## Fuerza de la oposición hoy (0 a 100): escaños de la Cámara que no son tuyos, tu aprobación, tu relación con ella y su racha. Solo lectura.
	var _m: MotorTurno = _ref.get_ref()
	var f: Dictionary = cfg()["fuerza"]
	var cam := _m.legal.composicion(_m.estado, true)
	var x := float(f["base"]) + float(f["por_escanos"]) * (float(cam["oposicion"]) / maxf(1.0, float(cam["total"])) - float(f["escanos_centro"]))
	x += float(f["por_aprobacion"]) * (float(f["aprobacion_centro"]) - _m.estado.ind("aprobacion"))
	x += float(f["por_relacion"]) * (float(f["relacion_centro"]) - SectoresCadena.relacion(_m, "oposicion"))
	x += float(f["por_racha"]) * float(estado().get("r", 0))
	return clampf(x, float(f["min"]), float(f["max"]))


func nivel(x: float) -> String:
	## Nombre del nivel de esa fuerza («Dividida», «Atenta», «Fuerte», «A la ofensiva»).
	var n := ""
	for v in cfg()["niveles"]:
		if x >= float(v["desde"]):
			n = String(v["nombre"])
	return n


func _espera(sal: String) -> int:
	var i: Dictionary = cfg()["intervalo"]
	return roundi(lerpf(float(i["suave"]), float(i["duro"]), fuerza() / 100.0) + (azar("espera:" + sal) * 2.0 - 1.0) * float(i["azar"]))


# ---------------------------------------------------------------- semana
func eventos_semana(ocurridos: Array) -> Array[Dictionary]:
	## Paso 2 del turno de gobierno: resultados que vencen y, si toca y la semana está libre, la jugada nueva (gasta ficha del ritmo).
	var _m: MotorTurno = _ref.get_ref()
	var res: Array[Dictionary] = []
	var sem := _m.eventos.semana_abs()
	var s: Dictionary = _m.estado.extra.get("opos_gob", _NADA)
	if s.is_empty() or int(s["c"]) != _m.estado.ciclo:
		if not activo():
			return res
		s = {"c": _m.estado.ciclo, "prox": 0, "act": {}, "seg": [], "esc": {}, "u": {}, "r": 0, "h": [], "resp": {}}
		_m.estado.extra["opos_gob"] = s
		s["prox"] = sem + int(cfg()["inicio_semana"]) + roundi(azar("inicio:%d" % _m.estado.ciclo) * float(cfg()["intervalo"]["azar"]))
	if s.has("frente"):
		_frente(s, sem)
	if sem < int(s["prox"]) and (s["seg"] as Array).is_empty() and (s["act"] as Dictionary).is_empty():
		return res
	if not (s["act"] as Dictionary).is_empty() and sem - int(s["act"]["sem"]) >= int(cfg()["omision"]["semanas"]):
		_omitida(_m, s)
	for g in (s["seg"] as Array).duplicate():
		if int(g["sem"]) <= sem:
			(s["seg"] as Array).erase(g)
			var ev := _resultado(_m, s, g)
			if not ev.is_empty():
				res.append(ev)
	if sem < int(s["prox"]) or not res.is_empty() or not (s["act"] as Dictionary).is_empty():
		return res
	if RitmoEventos.pantallas(ocurridos) > 0 or not activo():
		s["prox"] = sem + int(cfg()["reintento"])
		return res
	if _m.estado.turno_actual > _semanas_mandato(_m) - int(cfg()["cierre_semanas"]):
		s["prox"] = sem + int(cfg()["intervalo"]["suave"])  # el final del mandato es de la campaña
		return res
	var x := OposicionBlanco.elegir(self, _m, s, sem)
	if x.is_empty():
		s["prox"] = sem + int(cfg()["reintento"]) * 2
		return res
	res.append(_abrir(_m, s, x, sem))
	s["prox"] = sem + _espera(str(sem))
	return res


static func _semanas_mandato(_m: MotorTurno) -> int:
	var h: Dictionary = _m.catalogo_leyes["hemiciclo"]
	return int(h["duracion_mandato_dias"]) / int(h["dias_por_turno"])


# ---------------------------------------------------------------- textos
func proyectos() -> Array[Dictionary]:
	## Tus proyectos que todavía se votan (agenda y cartas), del más cercano al más nuevo.
	var res: Array[Dictionary] = []
	for x in (_ref.get_ref() as MotorTurno).mod.bancadas.negociables():
		res.append((_ref.get_ref() as MotorTurno).mod.bancadas.proyecto(String(x["carta_id"])))
	return res


func cartera(slot: String) -> String:
	## «Salud», «Obras Públicas»… del ministerio (los nombres cortos de los datos; en una época con otros ministerios, el de su cartera).
	var ficha: Dictionary = (_ref.get_ref() as MotorTurno).catalogo_ministros.get(slot, _NADA)
	var corto := String((cfg()["carteras"] as Dictionary).get(slot, ""))
	var largo := String(ficha.get("cartera", slot))
	for p in ["Ministerio del ", "Ministerio de ", "Ministerio "]:
		if largo.begins_with(p):
			largo = largo.trim_prefix(p)
			break
	return corto if corto != "" and largo.contains(corto) else largo


func llenar(t: String, x: Dictionary) -> String:
	## Reemplaza las marcas de un texto con los datos de la jugada.
	var _m: MotorTurno = _ref.get_ref()
	if t.contains("{motivo}"):
		t = t.replace("{motivo}", String(cfg()["motivos"][int(x["motivo"])]["texto"]) if int(x["motivo"]) >= 0 else "")
	if t.contains("{ley}"):
		t = t.replace("{ley}", String((_m._cartas_por_id.get(String(x["carta"]), _NADA) as Dictionary).get("titulo", "")))
	return t.replace("{cartera}", cartera(String(x["slot"]))).replace("{area}", String(cfg()["areas"].get(String(x["area"]), ""))).replace("{n}", str(int(x["n"]))).strip_edges()


func _de(lista: Array, sal: String) -> String:
	return String(lista[Huella.fnv32("%d:opg_txt:%s" % [(_ref.get_ref() as MotorTurno).estado.semilla, sal]) % lista.size()])


func persona(id: String) -> Dictionary:
	## Quien encabeza la jugada: {id, nombre, rol, grupo, retrato} ({} si no está en el elenco de este escenario).
	var p := (_ref.get_ref() as MotorTurno).mod.agendas.personaje(id)
	return {} if p.is_empty() else {"id": id, "nombre": String(p["nombre"]), "rol": String(p["rol"]), "grupo": String(p["grupo"]), "retrato": p.get("retrato", {})}


# ---------------------------------------------------------------- abrir y resolver
func _abrir(_m: MotorTurno, s: Dictionary, x: Dictionary, sem: int) -> Dictionary:
	var id := String(x["a"])
	var a: Dictionary = cfg()["acciones"][id]
	x["id"] = "%s%s_%d" % [PREFIJO, id, sem]
	x["sem"] = sem
	x["f"] = roundi(fuerza())
	for o in a["opciones"].values():
		if o.has("seguimiento") and id != "acusacion" and int(x["n"]) == 0:
			x["n"] = int(o["seguimiento"]["semanas"])  # el plazo que dice el texto
	if a.has("inmediato"):
		for p in proyectos():
			if id != "alternativa" or String(p["carta_id"]) == String(x["carta"]):  # el proyecto rival le quita votos solo al que enfrenta
				_votos(p, _escalar(a["inmediato"], float(x["f"])))
				p["frente"] = sem
	if a.has("dura"):  # el frente común sigue: lo que presentes en esas semanas también parte con menos votos
		s["frente"] = {"sem": sem, "hasta": sem + int(a["dura"]), "v": _escalar(a["inmediato"], float(x["f"]))}
	s["act"] = x
	s["u"][id] = sem
	_m.estado.registrar_accion("oposicion_gob", {"accion": id, "slot": x["slot"], "carta": x["carta"]}, true)
	return evento(x)


func evento(x: Dictionary) -> Dictionary:
	## Hoja de la jugada abierta, con sus opciones (los efectos y el riesgo que muestra la carta son los que aplica _resolver).
	var a: Dictionary = cfg()["acciones"][String(x["a"])]
	var eid := String(x["id"])
	var ops: Array = []
	for oid in a["opciones"]:
		var o: Dictionary = a["opciones"][oid]
		var v := {"texto": llenar(String(o["texto"]), x), "efectos": (o["efectos"] as Array).duplicate(true), "relacion": signf(float(o["relacion"]))}
		if o.has("votos"):
			v["votos"] = o["votos"]
		if o.has("riesgo"):
			v["riesgo"] = {"prob": prob(o["riesgo"], float(x["f"])), "efectos": (o["riesgo"]["efectos"] as Array).duplicate(true)}
		if o.has("seguimiento"):
			v["diferido"] = {"semanas": int(o["seguimiento"]["semanas"]), "efectos": [], "texto": ""}
		ops.append(v)
	var res := {"id": eid, "titulo": llenar(_de(a["titulo"], eid + "t"), x), "descripcion": llenar(_de(a["descripcion"], eid + "d"), x), "hora": String(cfg()["hora"]),
		"votacion": null, "efectos": [], "menor": false, "familia": "oposicion", "opciones": ops, "oposicion": {"accion": x["a"], "fuerza": int(x["f"])}}
	var pj := persona(String(a["lider"]))
	if not pj.is_empty():
		res["personaje"] = pj
		res["linea"] = llenar(_de(a["linea"], eid + "l"), x)
	return res


func prob(r: Dictionary, f: float) -> float:
	## Probabilidad de que salga mal: crece con la fuerza de la oposición sobre 50.
	var c: Dictionary = cfg()["prob"]
	return clampf(float(r["prob"]) + float(r.get("por_fuerza", 0.0)) * (f - float(c["centro"])) / float(c["centro"]), float(c["min"]), float(c["max"]))


func _escalar(v: Array, f: float) -> Array:
	## Votos en juego según la fuerza de la oposición: completos con la del centro.
	var centro := float(cfg()["prob"]["centro"])
	return v.map(func(x: Variant) -> int: return roundi(float(x) * f / centro))


func _frente(s: Dictionary, sem: int) -> void:
	## Mientras dura el frente común, cada proyecto nuevo pierde esos votos una vez.
	var fr: Dictionary = s.get("frente", _NADA)
	if fr.is_empty():
		return
	if sem > int(fr["hasta"]):
		s.erase("frente")
		return
	for p in proyectos():
		if int(p.get("frente", -1)) < int(fr["sem"]):
			_votos(p, fr["v"])
			p["frente"] = sem


static func _votos(p: Dictionary, v: Array) -> void:
	var neg: Dictionary = p.get_or_add("neg", {"camara": 0, "senado": 0, "por": {}, "ofertas": [], "cambio": false})
	neg["camara"] = int(neg["camara"]) + int(v[0])
	neg["senado"] = int(neg["senado"]) + int(v[1])


func _efectos(_m: MotorTurno, efs: Array, causa: String) -> void:
	_m.fx.causa_en_curso = causa
	for ef in efs:
		_m.fx.aplicar_efecto(ef, 1.0, "")
	_m.fx.causa_en_curso = ""


func _relacion(_m: MotorTurno, lider: String, d: float, ref: String) -> void:
	## Cambia tu trato con la oposición entera y un poco más con quien encabezó la jugada.
	if d == 0.0:
		return
	SectoresCadena.aplicar(_m, {"oposicion": d}, ref)
	var c := SectoresCadena.cfg(_m)
	if _m.mod.profundidad.activo() and not persona(lider).is_empty() and not c.is_empty():
		_m.mod.profundidad.hecho(lider, String(c["hecho_a_favor"] if d > 0.0 else c["hecho_en_contra"]), ref, true, absf(d) / float(cfg()["relacion_personal"]) / float(c["relacion_por_hecho"]))


func decidir(evento_id: String, idx: int) -> Dictionary:
	## Tu respuesta a la jugada abierta (ids «opg_», desde MotorEventos.decidir). Mismo formato que MotorEventos.decidir.
	var act: Dictionary = estado().get("act", _NADA)
	if act.is_empty() or String(act["id"]) != evento_id:
		return {"ok": false, "razon": "evento_sin_decision"}
	if idx < 0 or idx >= (cfg()["acciones"][String(act["a"])]["opciones"] as Dictionary).size():
		return {"ok": false, "razon": "opcion_invalida"}
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": MODULO, "accion": "decidir", "a": evento_id, "b": str(idx)})
	return _resolver(idx)


func reproducir(ent: Dictionary) -> void:
	## Replay de una respuesta.
	var act: Dictionary = estado().get("act", _NADA)
	if String(ent["accion"]) == "decidir" and not act.is_empty() and String(act["id"]) == String(ent["a"]) and int(ent["b"]) < (cfg()["acciones"][String(act["a"])]["opciones"] as Dictionary).size():
		_resolver(int(ent["b"]))


func _resolver(idx: int) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var s := estado()
	var x: Dictionary = s["act"]
	s["act"] = {}
	var id := String(x["a"])
	var a: Dictionary = cfg()["acciones"][id]
	var o: Dictionary = (a["opciones"] as Dictionary).values()[idx]
	var causa := "la oposición: %s" % String(a["nombre"]).to_lower()
	_efectos(_m, o["efectos"], causa)
	var mal := false
	if o.has("riesgo"):
		mal = azar("riesgo:" + String(x["id"])) < prob(o["riesgo"], float(x["f"]))
		if mal:
			_efectos(_m, o["riesgo"]["efectos"], causa)
			if bool(o["riesgo"].get("escala", false)):
				s["esc"] = {"slot": x["slot"], "sem": _m.eventos.semana_abs()}
	if bool(o.get("fin_frente", false)):
		s.erase("frente")
	var votos: Array = o["riesgo"]["votos"] if mal and o["riesgo"].has("votos") else o.get("votos", [])
	if not votos.is_empty():
		for p in proyectos():
			if id != "alternativa" or String(p["carta_id"]) == String(x["carta"]):
				_votos(p, votos)
				if o.has("escala"):
					p["escala"] = float(p["escala"]) * float(o["escala"])
	var ren := {}
	if bool(o.get("sale", false)):
		ren = _sale(_m, String(x["slot"]))
		s["esc"] = {}
	var futuro := 0
	if o.has("seguimiento"):
		var g: Dictionary = (o["seguimiento"] as Dictionary).duplicate()
		futuro = int(g["semanas"])
		if g.has("prob"):
			g["prob"] = prob({"prob": g["prob"], "por_fuerza": cfg()["prob"]["seguimiento_por_fuerza"]}, float(x["f"]))
		g.merge({"sem": _m.eventos.semana_abs() + futuro, "slot": x["slot"], "area": x["area"], "motivo": x["motivo"], "carta": x["carta"], "n": futuro, "id": x["id"], "desde": _m.estado.registro_acciones.size()}, true)
		(s["seg"] as Array).append(g)
	_relacion(_m, String(a["lider"]), float(o["relacion"]), String(a["nombre"]))
	s["r"] = clampi(int(s["r"]) + (1 if mal else (-1 if o.has("riesgo") else 0)), int(cfg()["racha"]["min"]), int(cfg()["racha"]["max"]))
	s["resp"] = {"id": x["id"], "idx": idx, "lider": a["lider"], "rel": o["relacion"], "mal": mal}
	if not o.has("seguimiento"):  # si queda algo por venir (informe, votación, plazo), se anota cuando llegue
		_anotar(s, x, String((a["opciones"] as Dictionary).keys()[idx]), "mal" if mal else "bien")
	_m.estado.decisiones[String(x["id"])] = idx
	_m.estado.registrar_accion("decision", {"evento": String(x["id"]), "idx": idx, "mal": mal}, true)
	return {"ok": true, "renuncia": ren, "efectos": o["efectos"], "salio_mal": mal, "efectos_riesgo": o["riesgo"]["efectos"] if mal else [], "futuro": futuro,
		"congreso": false, "rapida": [], "votos": votos}


func _anotar(s: Dictionary, x: Dictionary, op: String, como: String) -> void:
	var h: Array = s["h"]
	h.append({"a": x["a"], "slot": x["slot"], "area": x["area"], "carta": x["carta"], "op": op, "como": como, "sem": (_ref.get_ref() as MotorTurno).eventos.semana_abs()})
	if h.size() > int(cfg()["historial"]):
		h.remove_at(0)


func _sale(_m: MotorTurno, slot: String) -> Dictionary:
	## La persona a cargo del ministerio deja el gabinete y asume el mejor reemplazo.
	var id := _m.gabinete.de_ministerio(slot)
	if id == "":
		return {}
	_m.mod.profundidad.salida(id, true)
	var r := _m.gabinete.revisar_renuncia(slot, true)
	_m.mazo.refiltrar_mano()
	return r


func _omitida(_m: MotorTurno, s: Dictionary) -> void:
	## Nadie respondió: la oposición lo aprovecha.
	var x: Dictionary = s["act"]
	var om: Dictionary = cfg()["omision"]
	s["act"] = {}
	_efectos(_m, om["efectos"], "la oposición: sin respuesta tuya")
	_relacion(_m, String(cfg()["acciones"][String(x["a"])]["lider"]), float(om["relacion"]), "Sin respuesta")
	_anotar(s, x, "", "omitida")


func _resultado(_m: MotorTurno, s: Dictionary, g: Dictionary) -> Dictionary:
	## Vence un seguimiento: el informe de la comisión, la votación de la acusación o el plazo del acuerdo.
	var clave := ""
	var tipo := String(g["tipo"])
	var mal := false
	match tipo:
		"informe":
			mal = azar("informe:" + String(g["id"])) < float(g["prob"])
			clave = "informe_mal" if mal else "informe_bien"
		"compromiso":
			mal = not OposicionBlanco.categorias(_m, int(g["desde"])).has(String(g["area"]))
			clave = "compromiso_mal" if mal else "compromiso_bien"
		_:
			clave = "voto"
	if tipo != "compromiso" and not _m.gabinete.tiene_ministerio(String(g["slot"])):
		return {}
	var r: Dictionary = cfg()["resultados"][clave]
	var efs: Array = r["efectos"]
	var res := {"id": "%sres_%s" % [PREFIJO, String(g["id"]).trim_prefix(PREFIJO)], "titulo": llenar(String(r["titulo"]), g), "descripcion": llenar(String(r["descripcion"]), g), "hora": String(cfg()["hora"]),
		"votacion": null, "efectos": efs, "menor": bool(r["menor"]), "familia": "oposicion"}
	if tipo == "voto":
		var cong: Dictionary = cfg()["quorum_acusacion"]
		var ac := _m.legal.acusacion(_m.estado, cong["camara"], cong["senado"], float(g["recargo"]))
		mal = bool(ac["culpable"])
		ac["destituido"] = _sale(_m, String(g["slot"])) if mal else {}
		efs = r["efectos_culpable"] if mal else efs
		res["efectos"] = efs
		res["votacion"] = {"voto": ac, "tc": {"recurso": false, "cae": false}, "aprobada": not mal, "origen": "camara", "modo": "acusacion", "ministerio": String(g["slot"]), "oficialismo": _m.legal.oficialismo(_m.estado)}
		s["esc"] = {}
	elif bool(r.get("escala", false)):
		s["esc"] = {"slot": g["slot"], "sem": _m.eventos.semana_abs()}
	_efectos(_m, efs, "la oposición: %s" % String(cfg()["acciones"][_accion_de(g)]["nombre"]).to_lower())
	_relacion(_m, String(cfg()["acciones"][_accion_de(g)]["lider"]), float(r["relacion"]), String(res["titulo"]))
	s["r"] = clampi(int(s["r"]) + (1 if mal else -1), int(cfg()["racha"]["min"]), int(cfg()["racha"]["max"]))
	_anotar(s, {"a": _accion_de(g), "slot": g["slot"], "area": g["area"], "carta": g["carta"]}, clave, "mal" if mal else "bien")
	_m.estado.registrar_accion("oposicion_gob", {"accion": clave, "slot": g["slot"], "mal": mal}, true)
	return res


static func _accion_de(g: Dictionary) -> String:
	return String({"informe": "investigadora", "compromiso": "acuerdo", "voto": "acusacion"}[String(g["tipo"])])


# ---------------------------------------------------------------- lectura para la interfaz
func reaccion(evento_id: String, idx: int) -> Dictionary:
	## Lo que dice quien encabezó la jugada tras tu respuesta: {quien, cargo, grupo, retrato, personaje, texto, emocion, gesto}; {} si no.
	var u: Dictionary = estado().get("resp", _NADA)
	if String(u.get("id", "")) != evento_id or int(u.get("idx", -1)) != idx:
		return {}
	var p := persona(String(u["lider"]))
	if p.is_empty():
		return {}
	var bien := float(u["rel"]) > 0.0
	var clave := "gana" if bool(u["mal"]) else ("cede" if bien else "firme")
	return {"quien": p["nombre"], "cargo": p["rol"], "grupo": p["grupo"], "retrato": p["retrato"], "personaje": p["id"],
		"texto": _de(cfg()["replicas"][clave], "%s:%d" % [evento_id, idx]),
		"emocion": "feliz" if bien or bool(u["mal"]) else "molesto", "gesto": "asentir" if bien else "negar"}


func sin_responder() -> Array[Dictionary]:
	## La hoja de la jugada que sigue abierta, para volver a mostrarla al continuar la partida.
	var res: Array[Dictionary] = []
	if not (estado().get("act", _NADA) as Dictionary).is_empty():
		res.append(evento(estado()["act"]))
	return res


func vista() -> Dictionary:
	## Resumen para la pestaña Congreso: {fuerza, nivel, relacion, pendientes: [{tipo, slot, area, semanas}], cerca, historial}; {} si no aplica.
	if not activo() or estado().is_empty():
		return {}
	var _m: MotorTurno = _ref.get_ref()
	var s := estado()
	var sem := _m.eventos.semana_abs()
	var x := fuerza()
	var pend: Array = (s["seg"] as Array).map(func(g: Dictionary) -> Dictionary: return {"tipo": g["tipo"], "slot": g["slot"], "area": g["area"], "semanas": maxi(0, int(g["sem"]) - sem)})
	return {"fuerza": x, "nivel": nivel(x), "relacion": SectoresCadena.relacion(_m, "oposicion"), "pendientes": pend,
		"cerca": int(s["prox"]) - sem <= int(cfg()["aviso_semanas"]), "historial": s["h"]}
