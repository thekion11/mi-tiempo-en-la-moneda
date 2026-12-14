class_name VozRegionalEventos
extends RefCounted
## Eventos de las voces regionales (VozRegional): pedidos de obra, protestas (paro regional o toma y marcha comunal), respaldo público y
## crisis regionales, cada uno con la cara, el cargo y una línea de la autoridad que lo encabeza. El pase deja en cola los candidatos
## (en orden: crisis, protesta, pedido, respaldo) y cada semana se entrega a lo más uno, con separación mínima, tope por ventana y
## enfriamiento por autoridad; uno con decisión nunca sale en una semana que ya trae otra decisión o votación (el respaldo es un aviso y
## sí puede). La decisión pendiente se guarda en el estado (pend) y vence a las `plazo_semanas` con un costo en la relación. Las
## respuestas se registran como entradas «ext» del módulo «voz»; el riesgo de una opción sale de la semilla (sin RNG del motor).
## También arma las declaraciones (cambios grandes de relación), el relevo de gobernadores tras las regionales y la vista de la ficha.

var _ref: WeakRef
var _vr: WeakRef
var _eventos: Array[Dictionary] = []  # eventos de esta semana (se entregan una vez)
var _vacio: Array[Dictionary] = []  # respuesta sin eventos (no se modifica: evita crear un arreglo cada semana)


func _init(p_motor: MotorTurno, p_voz: VozRegional) -> void:
	_ref = weakref(p_motor)
	_vr = weakref(p_voz)


func _v() -> VozRegional:
	return _vr.get_ref() as VozRegional


# ---------------------------------------------------------------- textos

static func contraer(t: String) -> String:
	## «de el Maule» -> «del Maule», «a el Biobío» -> «al Biobío» (los lugares con artículo van dentro de frases hechas).
	return t.replace(" de el ", " del ").replace(" a el ", " al ")


func lugar(i: int) -> String:
	## Cómo nombra la gente a la región i en una frase («el Maule», «la Región Metropolitana»).
	var v := _v()
	return String(v.datos["regiones"].get(v.ids[i], {}).get("lugar", v.ids[i]))


func ficha(id: String) -> Dictionary:
	## {id, nombre, rol, grupo, retrato, temperamento, partido, lugar, region} para la interfaz.
	var v := _v()
	var f := v.autoridad(id)
	if f.is_empty():
		return {}
	var k: Array = v._por_aut[id]
	var tx: Dictionary = v.datos["textos"]
	var fem := bool(f.get("retrato", {}).get("fem", false))
	var rol := ""
	var lug := ""
	if k[0] == "g":
		rol = String(tx["cargo_gobernadora" if fem else "cargo_gobernador"]).replace("{region}", String(v.datos["regiones"][v.ids[k[1]]]["cargo_de"]))
		lug = lugar(k[1])
	else:
		var ag := (_ref.get_ref() as MotorTurno).mod.agendas.personaje(id)
		rol = String(ag.get("rol", tx["cargo_alcaldesa" if fem else "cargo_alcalde"])).replace("{comuna}", String(f["comuna"]))
		lug = String(f["comuna"])
	var p: Dictionary = (_ref.get_ref() as MotorTurno).coalicion.partidos.get(String(f.get("partido", "")), {})
	return {"id": id, "nombre": String(f["nombre"]), "rol": rol, "grupo": "gobernadores" if k[0] == "g" else "alcaldes", "retrato": f.get("retrato", {}),
		"temperamento": String(tx["temperamentos"].get(String(f.get("temperamento", "")), "")), "partido": String(p.get("nombre", "")),
		"sigla": String(p.get("sigla", "")), "lugar": lug, "region": v.ids[k[1]]}


func linea(id: String, situacion: String, sal: String) -> String:
	## Una línea del banco de la autoridad (su temperamento o, si es del elenco, sus propias frases), elegida con la semilla y `sal`.
	var v := _v()
	var f := v.autoridad(id)
	if f.is_empty():
		return ""
	var _m: MotorTurno = _ref.get_ref()
	if bool(f.get("elenco", false)):
		var sit := situacion if situacion != "pide" else "negociacion"
		return _m.mod.agendas.linea(id, sit, sal)
	var banco: Array = v.datos["lineas"].get(String(f["temperamento"]), {}).get(situacion, [])
	if banco.is_empty():
		return ""
	var t := String(banco[Huella.fnv32("%d:%s:%s:%s" % [_m.estado.semilla, id, situacion, sal]) % banco.size()])
	return contraer(t.replace("{lugar}", String(ficha(id)["lugar"])))


# ---------------------------------------------------------------- pase: relevo, declaraciones y candidatos

func relevo(s: Dictionary) -> void:
	## Tras las regionales de la partida (estado.intermedias), el gobernador de cada región pasa a ser el de su bloque: con «oficialismo»
	## el más afín de los dos, con «oposición» el menos afín. Si cambia, su relación parte de nuevo (con un pequeño bono).
	var _m: MotorTurno = _ref.get_ref()
	var v := _v()
	var it: Dictionary = _m.estado.intermedias
	var filas: Array = it.get("regiones", [])
	var clave := "%s:%d:%d" % [String(it.get("fecha_iso", "")), int(it.get("vuelta", 0)), _m.estado.ciclo]
	if filas.is_empty() or String(s["elec"]) == clave:
		return
	s["elec"] = clave
	for fila in filas:
		var i := v.ids.find(String(fila.get("id", "")))
		var g := String(fila.get("gobernador", ""))
		if i < 0 or (g != "oficialismo" and g != "oposicion") or (v.gob[i] as Array).size() < 2:
			continue
		var b0 := v.base(v.gob[i][0])
		var b1 := v.base(v.gob[i][1])
		var nuevo := (0 if b0 >= b1 else 1) if g == "oficialismo" else (0 if b0 < b1 else 1)
		if nuevo != int(s["gi"][i]):
			s["gi"][i] = nuevo
			s["g"][i] = minf(100.0, (b0 if nuevo == 0 else b1) + float(v.cfg()["relacion"]["relevo_bono"]))
			s["rd"][i] = s["g"][i]
			_m.estado.registrar_accion("voz_relevo", {"region": v.ids[i], "gobernador": String(v.gob[i][nuevo]["id"])}, true)


func declarar(s: Dictionary, ahora: int) -> void:
	## Cuando la relación de una autoridad cambió al menos `cambio_min` desde su última declaración, deja una nueva (apoyo o crítica).
	var v := _v()
	var dc: Dictionary = v.cfg()["declaraciones"]
	var n := v.ids.size()
	for i in range(n):
		var auts: Array = [[String(v.gobernador(i)["id"]), float(s["g"][i]), i]]
		for k in range((v.alc[i] as Array).size()):
			auts.append([String(v.alc[i][k]["id"]), float(s["a"][2 * i + k]), n + 2 * i + k])
		for a in auts:
			var dif := float(a[1]) - float(s["rd"][int(a[2])])
			if absf(dif) < float(dc["cambio_min"]):
				continue
			s["rd"][int(a[2])] = a[1]
			anotar(s, i, String(a[0]), "apoyo" if dif > 0.0 else "critica", ahora)


func anotar(s: Dictionary, i: int, aut: String, situacion: String, ahora: int) -> void:
	## Agrega una declaración a la región i (las más recientes primero, hasta `max`).
	var l: Array = s["decl"][i]
	l.push_front([ahora, aut, situacion])
	while l.size() > int(_v().cfg()["declaraciones"]["max"]):
		l.pop_back()


func candidatos(s: Dictionary, ahora: int) -> void:
	## Cola de eventos posibles hasta el próximo pase: crisis, protestas, pedidos y respaldos, cada grupo del más urgente al menos.
	var _m: MotorTurno = _ref.get_ref()
	var v := _v()
	var c := v.cfg()
	var n := v.ids.size()
	var cand: Array = []
	var aprob := PackedFloat64Array()
	for i in range(n):
		aprob.append(_m.regiones.aprobacion_de(_m.estado, v.ids[i]))
	var mes := _m.eventos.director.mes_actual()
	for clave in c["crisis"]:  # crisis: la región más molesta de las suyas, una vez por gobierno
		var cr: Dictionary = c["crisis"][clave]
		if s["cri"].has("%s:%d" % [clave, _m.estado.ciclo]) or (not (cr["meses"] as Array).is_empty() and not (cr["meses"] as Array).has(float(mes))):
			continue
		var mejor := -1
		for rid in cr["regiones"]:
			var i := v.ids.find(String(rid))
			if i >= 0 and float(s["g"][i]) < float(cr["relacion_max"]) and aprob[i] < float(cr["aprobacion_max"]) and (mejor < 0 or float(s["g"][i]) < float(s["g"][mejor])):
				mejor = i
		if mejor >= 0:
			cand.append(["crisis", String(v.gobernador(mejor)["id"]), mejor, String(clave), float(s["g"][mejor])])
	var pr: Dictionary = c["protesta"]
	var prot: Array = []
	var apoyos: Array = []
	var ap: Dictionary = c["apoyo"]
	for i in range(n):
		var auts: Array = [[v.gobernador(i), float(s["g"][i])]]
		for k in range((v.alc[i] as Array).size()):
			auts.append([v.alc[i][k], float(s["a"][2 * i + k])])
		for a in auts:
			var f: Dictionary = a[0]
			var tope := float(pr["relacion_max"]) + float(c["temperamentos"].get(String(f.get("temperamento", "")), {}).get("protesta", 0.0))
			if float(a[1]) < tope and aprob[i] < float(pr["aprobacion_max"]):
				prot.append(["protesta", String(f["id"]), i, "", float(a[1])])
			elif float(a[1]) >= float(ap["relacion_min"]) and aprob[i] >= float(ap["aprobacion_min"]) and ahora - int(s["aut"].get("apoyo:" + String(f["id"]), -1000)) >= int(ap["enfriamiento"]):
				apoyos.append(["apoyo", String(f["id"]), i, "", -float(a[1])])
	var ped: Array = []
	for i in range(n):
		if ahora < int(s["ped"][i]):
			continue
		var turno := int(s["oi"][i]) % (1 + (v.alc[i] as Array).size())  # piden por turno: el gobernador y luego cada alcalde
		var quien := v.gobernador(i)
		var rq := float(s["g"][i])
		var lista: Array = v.datos["regiones"][v.ids[i]]["obras"]
		var obra := String(lista[(int(s["oi"][i]) / (1 + (v.alc[i] as Array).size())) % lista.size()])
		if turno > 0:
			quien = v.alc[i][turno - 1]
			rq = float(s["a"][2 * i + turno - 1])
			obra = String(quien["obra"])
		if rq >= float(c["pedido"]["relacion_min"]):
			ped.append(["pedido", String(quien["id"]), i, obra, float(s["ped"][i])])
	var orden := func(x: Array, y: Array) -> bool:
		if float(x[4]) != float(y[4]):
			return float(x[4]) < float(y[4])
		return Huella.fnv32("%d:%d:%s" % [_m.estado.semilla, ahora, x[1]]) < Huella.fnv32("%d:%d:%s" % [_m.estado.semilla, ahora, y[1]])
	cand.sort_custom(orden)
	prot.sort_custom(orden)
	ped.sort_custom(orden)
	apoyos.sort_custom(orden)
	s["cand"] = cand + prot + ped + apoyos


# ---------------------------------------------------------------- semana y decisiones

func semana(ocurridos: Array) -> Array[Dictionary]:
	## A lo más un evento por semana desde la cola del pase (ver el encabezado). Vence la decisión pendiente si pasó su plazo.
	var _m: MotorTurno = _ref.get_ref()
	if _m.estado.etapa != "gobierno" or not _m.estado.extra.has("voz_regional"):
		return _vacio
	var s: Dictionary = _m.estado.extra["voz_regional"]
	var ahora := _m.eventos.semana_abs()
	var pend: Dictionary = s["pend"]
	if not pend.is_empty():
		if ahora < int(pend["vence"]):
			return _vacio
		_vencer(s)
	var cola: Array = s["cand"]
	var c := _v().cfg()
	var ev: Dictionary = c["eventos"]
	if cola.is_empty() or _m.estado.turno_actual <= int(c["semana_minima"]):
		return _vacio
	var en_ventana := 0
	for u in s["u"]:
		if ahora - int(u) < int(ev["separacion_min"]):
			return _vacio
		if ahora - int(u) < int(ev["ventana_semanas"]):
			en_ventana += 1
	if en_ventana >= int(ev["max_por_ventana"]):
		return _vacio
	var con_decision := false
	for e in ocurridos:
		if e.get("opciones", null) != null or e.get("votacion", null) != null:
			con_decision = true
			break
	for k in range(cola.size()):
		var x: Array = cola[k]
		if (con_decision and String(x[0]) != "apoyo") or ahora - int(s["aut"].get(String(x[1]), -1000)) < int(ev["enfriamiento_autoridad"]):
			continue
		cola.remove_at(k)
		s["u"].append(ahora)
		while (s["u"] as Array).size() > int(ev["max_por_ventana"]):
			(s["u"] as Array).remove_at(0)
		s["aut"][String(x[1])] = ahora
		return [_abrir(s, x, ahora)]
	return _vacio


func _opciones_cfg(tipo: String, clave: String) -> Dictionary:
	var c := _v().cfg()
	return (c["crisis"][clave] if tipo == "crisis" else c[tipo])["opciones"] if tipo != "apoyo" else {}


func _abrir(s: Dictionary, x: Array, ahora: int) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var v := _v()
	var tipo := String(x[0])
	var aut := String(x[1])
	var i := int(x[2])
	var clave := String(x[3])
	var f := ficha(aut)
	var tx: Dictionary = v.datos["textos"]
	var t: Dictionary = tx["pedido"]
	var obra := ""
	if tipo == "pedido":
		obra = clave
	elif tipo == "protesta":
		t = tx["protesta_gob" if String(f["grupo"]) == "gobernadores" else "protesta_alc"]
	elif tipo == "apoyo":
		t = tx["apoyo"]
	else:
		for cr in tx["crisis"]:
			if String(cr["clave"]) == clave:
				t = cr
	var nombre := AgendasElenco.nombre_corto(String(f["nombre"]))
	var sit := String({"pedido": "pide", "protesta": "amenaza", "apoyo": "apoyo", "crisis": "critica"}[tipo])
	var evid := "vrg_%s_%s_%d" % [tipo, aut, ahora]
	var res := {"id": evid, "titulo": contraer(String(t["titulo"]).replace("{nombre}", nombre).replace("{lugar}", String(f["lugar"]))),
		"descripcion": contraer(String(t["descripcion"]).replace("{nombre}", nombre).replace("{lugar}", String(f["lugar"])).replace("{obra}", obra)),
		"hora": String(v.cfg()["eventos"]["hora"]), "votacion": null, "efectos": [], "menor": false, "region": v.ids[i], "voz": tipo,
		"personaje": {"id": aut, "nombre": f["nombre"], "rol": f["rol"], "grupo": f["grupo"], "retrato": f["retrato"]},
		"linea": linea(aut, sit, evid), "animo": v.animo(aut)}
	var cfg_t: Dictionary = v.cfg()["crisis"][clave] if tipo == "crisis" else v.cfg().get(tipo, {})
	_m.fx.causa_en_curso = String(res["titulo"])
	for ef in cfg_t.get("inmediato", []) if tipo != "apoyo" else cfg_t["efectos"]:
		_m.fx.aplicar_efecto(ef, 1.0, v.ids[i])
	_m.fx.causa_en_curso = ""
	if tipo == "crisis":
		s["cri"]["%s:%d" % [clave, _m.estado.ciclo]] = ahora
	elif tipo == "pedido":
		clave = ""
	if tipo == "apoyo":
		s["aut"]["apoyo:" + aut] = ahora
		res["efectos"] = cfg_t["efectos"]
		res["menor"] = true
		anotar(s, i, aut, "apoyo", ahora)
	else:
		var ops: Dictionary = _opciones_cfg(tipo, clave)
		var vista: Array = []
		for k in ops:
			vista.append({"texto": String(t["opciones"][k]), "efectos": (ops[k]["efectos"] as Array).duplicate(true)})
		res["opciones"] = vista
		s["pend"] = {"id": evid, "tipo": tipo, "aut": aut, "i": i, "clave": clave, "obra": obra, "ops": ops.keys(), "vence": ahora + int(v.cfg()["eventos"]["plazo_semanas"])}
		anotar(s, i, aut, sit, ahora)
	_m.estado.registrar_accion("voz_regional", {"tipo": tipo, "autoridad": aut, "region": v.ids[i], "clave": clave}, true)
	return res


func _vencer(s: Dictionary) -> void:
	## Nadie respondió a tiempo: la autoridad lo toma como un desaire (y un pedido vuelve a la fila más adelante).
	var _m: MotorTurno = _ref.get_ref()
	var p: Dictionary = s["pend"]
	var c := _v().cfg()
	var tipo := String(p["tipo"])
	_relacion(s, String(p["aut"]), float(c.get(tipo, {}).get("vencido", c["protesta"]["vencido"])))
	if tipo == "pedido":
		s["ped"][int(p["i"])] = _m.eventos.semana_abs() + int(c["pedido"]["cada_semanas"]) / 2
	s["pend"] = {}


func _relacion(s: Dictionary, aut: String, delta: float) -> void:
	var k: Array = _v()._por_aut.get(aut, [])
	if k.is_empty():
		return
	if k[0] == "g":
		s["g"][k[1]] = clampf(float(s["g"][k[1]]) + delta, 0.0, 100.0)
	else:
		var j := 2 * int(k[1]) + int(k[2])
		s["a"][j] = clampf(float(s["a"][j]) + delta, 0.0, 100.0)


func decidir(evento_id: String, idx: int) -> Dictionary:
	## Tu respuesta al evento pendiente: aplica la opción y la registra (entrada «ext»). Mismo formato que MotorEventos.decidir.
	var _m: MotorTurno = _ref.get_ref()
	var p: Dictionary = _v().st().get("pend", {})
	if p.is_empty() or String(p["id"]) != evento_id:
		return {"ok": false, "razon": "evento_sin_decision"}
	if idx < 0 or idx >= (p["ops"] as Array).size():
		return {"ok": false, "razon": "opcion_invalida"}
	_m.estado.registrar_entrada("ext", {"modulo": "voz", "accion": "decidir", "a": evento_id, "b": str(idx)})
	return _resolver(idx)


func reproducir(ent: Dictionary) -> void:
	## Replay de una respuesta.
	var p: Dictionary = _v().st().get("pend", {})
	if String(ent["accion"]) == "decidir" and not p.is_empty() and String(p["id"]) == String(ent["a"]) and int(ent["b"]) < (p["ops"] as Array).size():
		_resolver(int(ent["b"]))


func _resolver(idx: int) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var v := _v()
	var s: Dictionary = _m.estado.extra["voz_regional"]
	var p: Dictionary = s["pend"]
	s["pend"] = {}
	var tipo := String(p["tipo"])
	var i := int(p["i"])
	var oid := String(p["ops"][idx])
	var o: Dictionary = _opciones_cfg(tipo, String(p["clave"]))[oid]
	_m.fx.causa_en_curso = "tu respuesta a %s" % String(v.autoridad(String(p["aut"])).get("nombre", ""))
	for ef in o["efectos"]:
		_m.fx.aplicar_efecto(ef, 1.0, v.ids[i])
	var mal := false
	if o.has("riesgo") and float(Huella.fnv32("%d:voz_riesgo:%s" % [_m.estado.semilla, String(p["id"])]) % 10000) / 10000.0 < float(o["riesgo"]["prob"]):
		mal = true
		for ef in o["riesgo"]["efectos"]:
			_m.fx.aplicar_efecto(ef, 1.0, v.ids[i])
	_m.fx.causa_en_curso = ""
	_relacion(s, String(p["aut"]), float(o["relacion"]))
	s["resp"] = {"id": String(p["id"]), "idx": idx, "aut": String(p["aut"]), "rel": float(o["relacion"])}
	var obra := {}
	if tipo == "pedido":
		var pc: Dictionary = v.cfg()["pedido"]
		s["ped"][i] = _m.eventos.semana_abs() + int(pc["cada_semanas"])
		if o.has("obra"):
			var dias := int(pc["dias_obra"] if String(o["obra"]) == "completa" else pc["dias_cofinanciada"])
			obra = _m.obras.iniciar(_m.estado, String(p["obra"]), dias, v.ids[i], "", pc["efectos_final"], {"voz": String(p["aut"])})
			s["oi"][i] = int(s["oi"][i]) + 1
		else:
			s["ped"][i] = _m.eventos.semana_abs() + int(pc["cada_semanas"]) / 2
	_m.estado.decisiones[String(p["id"])] = idx
	_m.estado.registrar_accion("decision", {"evento": String(p["id"]), "idx": idx, "mal": mal}, true)
	return {"ok": true, "renuncia": {}, "efectos": o["efectos"], "salio_mal": mal, "efectos_riesgo": o["riesgo"]["efectos"] if mal else [], "futuro": 0,
		"congreso": false, "rapida": [], "obra": String(obra.get("nombre", ""))}


func reaccion(evento_id: String, idx: int) -> Dictionary:
	## Lo que dice la autoridad tras tu respuesta (la última resuelta): {quien, cargo, grupo, retrato, personaje, texto, emocion, gesto}; {} si no.
	var u: Dictionary = _v().st().get("resp", {})
	if String(u.get("id", "")) != evento_id or int(u.get("idx", -1)) != idx:
		return {}
	var aut := String(u["aut"])
	var f := ficha(aut)
	if f.is_empty():
		return {}
	var bien := float(u["rel"]) > 0.0
	return {"quien": f["nombre"], "cargo": f["rol"], "grupo": f["grupo"], "retrato": f["retrato"], "personaje": aut,
		"texto": linea(aut, "apoyo" if bien else "critica", "%s:%d" % [evento_id, idx]), "emocion": "feliz" if bien else "preocupado",
		"gesto": "asentir" if bien else "negar"}


func vista(region: String) -> Dictionary:
	## Para la ficha de la región: gobernador y alcaldes (ficha, relación, ánimo y lo que piden) y sus declaraciones recientes.
	var _m: MotorTurno = _ref.get_ref()
	var v := _v()
	var i := v.ids.find(region)
	if i < 0 or not v.activo():
		return {}
	var s := v.st()
	var lista: Array = v.datos["regiones"][region]["obras"]
	var nal := (v.alc[i] as Array).size()
	var oi := int(s["oi"][i]) if not s.is_empty() else 0
	var auts: Array = []
	for f in [v.gobernador(i)] + (v.alc[i] as Array):
		var fi := ficha(String(f["id"]))
		fi["relacion"] = v.relacion(String(f["id"]))
		fi["animo"] = v.animo(String(f["id"]))
		fi["pide"] = String(f.get("obra", lista[(oi / (1 + nal)) % lista.size()]))
		auts.append(fi)
	var decl: Array = []
	for d in (s.get("decl", []) as Array)[i] if not s.is_empty() else []:
		var fi := ficha(String(d[1]))
		decl.append({"semana": int(d[0]), "quien": String(fi.get("nombre", "")), "situacion": String(d[2]),
			"texto": linea(String(d[1]), String(d[2]), "decl:%d" % int(d[0]))})
	var coop := float(s.get("coop", {}).get(region, 0.0)) if not s.is_empty() else 0.0
	return {"lugar": lugar(i), "gobernador": auts[0], "alcaldes": auts.slice(1), "declaraciones": decl, "cooperacion": coop,
		"pendiente": String(s.get("pend", {}).get("id", "")) if not s.is_empty() else "", "semana": _m.eventos.semana_abs()}
