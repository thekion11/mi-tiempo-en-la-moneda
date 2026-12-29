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
	return TextoEs.contraer(t)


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
		rol = contraer(CargoRegional.gobernador(tx, fem, CargoRegional.fecha(_ref.get_ref() as MotorTurno)).replace("{region}", String(v.datos["regiones"][v.ids[k[1]]]["cargo_de"])))
		lug = lugar(k[1])
	else:
		var ag := (_ref.get_ref() as MotorTurno).mod.agendas.personaje(id)
		rol = String(ag.get("rol", tx["cargo_alcaldesa" if fem else "cargo_alcalde"])).replace("{comuna}", String(f["comuna"]))
		lug = String(f["comuna"])
	var p: Dictionary = (_ref.get_ref() as MotorTurno).coalicion.partidos.get(String(f.get("partido", "")), {})
	return {"id": id, "nombre": String(f["nombre"]), "rol": rol, "grupo": "gobernadores" if k[0] == "g" else "alcaldes", "retrato": f.get("retrato", {}),
		"temperamento": String(tx["temperamentos"].get(String(f.get("temperamento", "")), "")), "partido": String(p.get("nombre", "")),
		"sigla": String(p.get("sigla", "")), "lugar": lug, "region": v.ids[k[1]]}


func linea(id: String, situacion: String, sal: String, lugar_ya: String = "") -> String:
	## Una línea del banco de la autoridad (su temperamento o, si es del elenco, sus propias frases), elegida con la semilla y `sal`.
	## Solo texto: no toca el estado, así que se elige con el hash nativo (más barato que Huella, que asegura lo que entra a la huella).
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
	var t := String(banco[absi(("%d:%s:%s:%s" % [_m.estado.semilla, id, situacion, sal]).hash()) % banco.size()])
	return contraer(t.replace("{lugar}", lugar_ya if lugar_ya != "" else String(ficha(id)["lugar"])))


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
		var i: int = v.idx.get(String(fila.get("id", "")), -1)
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
	var minimo := float(v.cfg()["declaraciones"]["cambio_min"])
	var n := v.ids.size()
	var rd: Array = s["rd"]
	var sg: Array = s["g"]
	var sa: Array = s["a"]
	for x in range((1 + v.na) * n):  # 16 gobernadores y luego 48 alcaldes, como rd
		var rel := float(sg[x]) if x < n else float(sa[x - n])
		var dif := rel - float(rd[x])
		if absf(dif) < minimo:
			continue
		rd[x] = rel
		var i := x if x < n else (x - n) / v.na
		var aut := String(v.gobernador(i)["id"]) if x < n else String(v.alc[i][(x - n) % v.na]["id"])
		anotar(s, i, aut, "apoyo" if dif > 0.0 else "critica", ahora)


func anotar(s: Dictionary, i: int, aut: String, situacion: String, ahora: int) -> void:
	## Agrega una declaración a la región i (las más recientes primero, hasta `max`).
	var l: Array = s["decl"][i]
	l.push_front([ahora, aut, situacion])
	while l.size() > int(_v().cfg()["declaraciones"]["max"]):
		l.pop_back()


func candidatos(s: Dictionary, ahora: int) -> void:
	## Cola de eventos posibles hasta el próximo pase: crisis, protestas, pedidos y respaldos, cada grupo del más urgente al menos
	## (empates por la semilla). Entradas: [tipo, autoridad, región, clave de crisis u obra pedida, urgencia, desempate].
	var _m: MotorTurno = _ref.get_ref()
	var v := _v()
	var c := v.cfg()
	var n := v.ids.size()
	var sg: Array = s["g"]
	var sa: Array = s["a"]
	var aprob := _m.regiones.aprobaciones(_m.estado)
	var cand: Array = []
	var mes := float(_m.eventos.director.mes_actual())
	var ciclo := ":" + str(_m.estado.ciclo)
	var anio := int(String(_m.catalogo_leyes["calendario"]["fecha_inicio_mandato"]).left(4))
	for clave in c["crisis"]:  # crisis: la región más molesta de las suyas, una vez por gobierno y nunca en una época anterior a su «desde»
		var cr: Dictionary = c["crisis"][clave]
		var meses: Array = cr["meses"]
		if (not meses.is_empty() and not meses.has(mes)) or s["cri"].has(clave + ciclo) or int(cr.get("desde", 0)) > anio:
			continue
		var mejor := -1
		for rid in cr["regiones"]:
			var i: int = v.idx.get(rid, -1)
			if i >= 0 and float(sg[i]) < float(cr["relacion_max"]) and aprob[i] < float(cr["aprobacion_max"]) and (mejor < 0 or float(sg[i]) < float(sg[mejor])):
				mejor = i
		if mejor >= 0:
			cand.append(["crisis", String(v.gobernador(mejor)["id"]), mejor, String(clave), float(sg[mejor]), mejor])
	var pr: Dictionary = c["protesta"]
	var ap: Dictionary = c["apoyo"]
	var p_rel := float(pr["relacion_max"])
	var p_apr := float(pr["aprobacion_max"])
	var a_rel := float(ap["relacion_min"])
	var a_apr := float(ap["aprobacion_min"])
	var a_enf := int(ap["enfriamiento"])
	var prot: Array = []
	var apoyos: Array = []
	for x in range((1 + v.na) * n):  # gobernadores en ejercicio y luego alcaldes
		var i := x if x < n else (x - n) / v.na
		var rel := float(sg[x]) if x < n else float(sa[x - n])
		var tope := p_rel + (v.g_prot[2 * i + int(s["gi"][i])] if x < n else v.a_prot[x - n])
		if rel < tope and aprob[i] < p_apr:
			prot.append(["protesta", _aut(v, s, x), i, "", rel, x])
		elif rel >= a_rel and aprob[i] >= a_apr:
			var aut := _aut(v, s, x)
			if ahora - int(s["aut"].get("apoyo:" + aut, -1000)) >= a_enf:
				apoyos.append(["apoyo", aut, i, "", -rel, x])
	var ped: Array = []
	var rmin := float(c["pedido"]["relacion_min"])
	for i in range(n):
		if ahora < int(s["ped"][i]):
			continue
		var oi := int(s["oi"][i])
		var turno := oi % (1 + v.na)  # piden por turno: el gobernador y luego cada uno de sus alcaldes
		var rq := float(sg[i]) if turno == 0 else float(sa[v.na * i + turno - 1])
		if rq >= rmin:
			var quien: Dictionary = v.gob[i][int(s["gi"][i])] if turno == 0 else v.alc[i][turno - 1]
			var lista: Array = v.obras_de[i]
			var obra := (String(lista[(oi / (1 + v.na)) % lista.size()]) if not lista.is_empty() else "") if turno == 0 else String(quien.get("obra", ""))
			if obra != "":  # una época sin obras de hoy (cáscara «obras_voz», repaso conjunto 2) no tiene pedidos de obra
				ped.append(["pedido", String(quien["id"]), i, obra, float(s["ped"][i]), i])
	var res: Array = []
	var sal := Huella.fnv32("%d:%d" % [_m.estado.semilla, ahora]) & 0xffffff  # desempate que rota entre semanas y partidas (un solo hash)
	for grupo in [cand, prot, ped, apoyos]:
		if (grupo as Array).size() > 1:
			for x in grupo:
				x[5] = int(x[5]) ^ sal  # permutación de los puestos según `sal`
			(grupo as Array).sort_custom(func(x: Array, y: Array) -> bool: return x[4] < y[4] or (x[4] == y[4] and x[5] < y[5]))
		res.append_array(grupo)
	s["cand"] = res


func _aut(v: VozRegional, s: Dictionary, x: int) -> String:
	## Id de la autoridad del puesto x (0..n-1 gobernadores en ejercicio, luego alcaldes).
	var n := v.ids.size()
	if x < n:
		return String(v.gob[x][int(s["gi"][x])]["id"])
	return String(v.alc[(x - n) / v.na][(x - n) % v.na]["id"])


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
	var c := _v().cfg()
	var ev: Dictionary = c["eventos"]
	if _m.estado.turno_actual <= int(c["semana_minima"]):
		return _vacio
	var en_ventana := 0
	for u in s["u"]:
		if ahora - int(u) < int(ev["separacion_min"]):
			return _vacio
		if ahora - int(u) < int(ev["ventana_semanas"]):
			en_ventana += 1
	if en_ventana >= int(ev["max_por_ventana"]):
		return _vacio
	if bool(s.get("armar", false)):  # por costo, la cola del último pase se arma recién la primera semana con cupo
		s["armar"] = false
		candidatos(s, ahora)
	var cola: Array = s["cand"]
	if cola.is_empty():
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
		"linea": linea(aut, sit, evid, String(f["lugar"])), "animo": v.animo(aut)}
	var cfg_t: Dictionary = v.cfg()["crisis"][clave] if tipo == "crisis" else v.cfg().get(tipo, {})
	_m.fx.causa_en_curso = String(res["titulo"])
	for ef in cfg_t.get("inmediato", []) if tipo != "apoyo" else cfg_t["efectos"]:
		_m.fx.aplicar_efecto(ef, 1.0, v.ids[i])
	_m.fx.causa_en_curso = ""
	if tipo == "crisis":
		s["cri"][clave + ":" + str(_m.estado.ciclo)] = ahora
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
		var pc: Dictionary = v.cfg()["pedido"]
		for k in ops:  # la carta muestra efectos, riesgo y, si abre obra, su efecto al terminarla (solo vista: decide _resolver)
			var o: Dictionary = ops[k]
			var vo := {"texto": String(t["opciones"][k]), "efectos": (o["efectos"] as Array).duplicate(true), "relacion": signf(float(o["relacion"]))}
			if o.has("riesgo"):
				vo["riesgo"] = (o["riesgo"] as Dictionary).duplicate(true)
			if o.has("obra"):
				var dias := int(pc["dias_obra"] if String(o["obra"]) == "completa" else pc["dias_cofinanciada"])
				vo["diferido"] = {"semanas": ceili(float(dias) / float(_m.estado.dias_por_turno)), "efectos": (pc["efectos_final"] as Array).duplicate(true)}
			vista.append(vo)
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
		var j := _v().na * int(k[1]) + int(k[2])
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
	var oi := int(s["oi"][i]) if not s.is_empty() else 0
	var auts: Array = []
	for f in [v.gobernador(i)] + (v.alc[i] as Array):
		var fi := ficha(String(f["id"]))
		fi["relacion"] = v.relacion(String(f["id"]))
		fi["animo"] = v.animo(String(f["id"]))
		fi["pide"] = String(f.get("obra", lista[(oi / (1 + v.na)) % lista.size()] if not lista.is_empty() else ""))
		auts.append(fi)
	var decl: Array = []
	for d in (s.get("decl", []) as Array)[i] if not s.is_empty() else []:
		var fi := ficha(String(d[1]))
		decl.append({"semana": int(d[0]), "id": String(d[1]), "quien": String(fi.get("nombre", "")), "situacion": String(d[2]),
			"texto": linea(String(d[1]), String(d[2]), "decl:%d" % int(d[0]))})
	var coop := float(s.get("coop", {}).get(region, 0.0)) if not s.is_empty() else 0.0
	return {"lugar": lugar(i), "gobernador": auts[0], "alcaldes": auts.slice(1), "declaraciones": decl, "cooperacion": coop,
		"pendiente": String(s.get("pend", {}).get("id", "")) if not s.is_empty() else "", "semana": _m.eventos.semana_abs()}
