class_name HechosPersonajes
extends RefCounted
## Lectura del registro de acciones para la profundidad de personajes (ProfundidadPersonajes): cada acción nueva de gobierno se
## convierte en un hecho para el personaje que le toca. Cartas de su área (juntas por semana), delegaciones (falla si en la misma
## jugada hubo anulación o escándalo), leyes aprobadas o rechazadas (para el titular del área), vetos y promulgaciones (para el ministro
## que impulsaba la moción, leyes.json › personajes_profundidad › mociones), consultas, presupuesto extra, escándalos, renuncias,
## remociones (los aliados del que sale lo recuerdan) y promesas de campaña cumplidas. El elenco ampliado reacciona por su grupo y su agenda.

static func _titular(_m: MotorTurno, carta_id: String, tit: Dictionary) -> String:
	var c: Dictionary = _m._cartas_por_id.get(carta_id, ProfundidadPersonajes._NADA)
	if c.is_empty():
		return ""
	var t: Variant = tit.get(c["categoria"])
	if t == null:
		t = _m.gabinete.titular(String(c["categoria"]))
		tit[c["categoria"]] = t
	return t


static func titulo(_m: MotorTurno, carta_id: String) -> String:
	## Título de una carta (su id si no está en el catálogo).
	return String(_m._cartas_por_id.get(carta_id, ProfundidadPersonajes._NADA).get("titulo", carta_id))


static func leer(p: ProfundidadPersonajes, _m: MotorTurno) -> void:
	## Aplica los hechos de las acciones nuevas del registro (desde el cursor guardado) y las promesas recién cumplidas.
	var mt := p.meta()
	var reg := _m.estado.registro_acciones
	var desde := int(mt["cursor"])
	if desde > reg.size():
		desde = 0
	mt["cursor"] = reg.size()
	var fallos := {}
	var cartas := {}  # ministro -> [cartas de su área esta semana, título de la última]: se aplican juntas, con un solo recuerdo
	var tit := {}  # categoría -> titular durante esta lectura (el gabinete solo cambia con una renuncia o remoción)
	for i in range(desde, reg.size()):
		var a: Dictionary = reg[i]
		if String(a["etapa"]) != "gobierno":
			continue
		var d: Dictionary = a["detalle"]
		match String(a["tipo"]):
			"carta":
				_carta(p, _m, d, fallos, cartas, tit)
			"delegacion_anulada":
				fallos[String(d["ministro"])] = true
			"escandalo_ministro":
				fallos[String(d["ministro"])] = true
				p.hecho(String(d["ministro"]), "escandalo", String(_m.catalogo_ministros.get(String(d["ministro"]), {}).get("cartera", "")))
				p.arcos.marcar_escandalo(String(d["ministro"]))
			"presupuesto_incidente":
				var mid := _m.gabinete.de_ministerio(String(d["slot"]))
				if mid != "":
					p.hecho(mid, "escandalo", "el presupuesto extra")
			"votacion":
				var sp := _titular(_m, String(d["carta"]), tit)
				if sp != "":
					p.hecho(sp, "ley_aprobada" if bool(d["aprobada"]) else "ley_rechazada", titulo(_m, String(d["carta"])))
				_grupos(p, "ley_aprobada" if bool(d["aprobada"]) else "ley_rechazada")
			"veto":
				_veto(p, _m, d)
			"consulta":
				var tipo := String({"aprobar": "consejo_aceptado", "presupuesto": "presupuesto", "posponer": "consejo_ignorado"}.get(String(d["opcion"]), ""))
				if tipo != "" and _m.estado.gabinete.has(String(d["ministro"])):
					p.hecho(String(d["ministro"]), String(tipo), String(_m.catalogo_ministros[String(d["ministro"])]["cartera"]))
			"presupuesto_asignado":
				var mp := _m.gabinete.de_ministerio(String(d["slot"]))
				if mp != "":
					p.hecho(mp, "presupuesto", String(_m.catalogo_ministros[mp]["cartera"]))
			"renuncia":
				tit.clear()
				p.salida(String(d["ministro"]), false)
			"remocion_ministro":
				tit.clear()
				p.salida(String(d["sale"]), true)
			"asesor_despedido":
				p.salida(String(d["id"]), false)
	for t in cartas:
		p.hecho(String(t), "carta", String(cartas[t][1]), true, float(cartas[t][0]))
	_promesas(p, _m)


static func _carta(p: ProfundidadPersonajes, _m: MotorTurno, d: Dictionary, fallos: Dictionary, cartas: Dictionary, tit: Dictionary) -> void:
	var cid := String(d["id"])
	var mid := String(d.get("ministro", ""))
	if bool(d.get("delegada", false)) and mid != "":
		p.hecho(mid, "delegacion_fallida" if fallos.has(mid) else "delegacion", titulo(_m, cid))
		fallos.erase(mid)
	else:
		var t := mid if mid != "" else _titular(_m, cid, tit)
		if t != "":
			cartas[t] = [int(cartas.get(t, [0])[0]) + 1, titulo(_m, cid)]
	var ag := FichasPersonajes.agendas()
	if ag.is_empty():
		return
	var cat: Variant = _m._cartas_por_id.get(cid, ProfundidadPersonajes._NADA).get("categoria", "")
	for par in ag:
		var s := int(par[1].get(cid, par[1].get(cat, 0)))
		if s != 0:
			p.hecho(String(par[0]), "agenda_a_favor" if s > 0 else "agenda_en_contra", titulo(_m, cid))


static func _veto(p: ProfundidadPersonajes, _m: MotorTurno, d: Dictionary) -> void:
	var res := String(d["resultado"])
	var slot := String(p.cfg()["mociones"].get(String(d["mocion"]), ""))
	var mid := _m.gabinete.de_ministerio(slot) if slot != "" else ""
	var tit := String(d["mocion"])
	for mo in _m.catalogo_leyes.get("veto", {}).get("mociones", []):
		if String(mo["id"]) == String(d["mocion"]):
			tit = String(mo["titulo"])
	if res in ["vetada", "insistida"]:
		if mid != "":
			p.hecho(mid, "veto", tit)
		_grupos(p, "veto")
	elif res == "promulgada" and mid != "":
		p.hecho(mid, "promulgo", tit)


static func _grupos(p: ProfundidadPersonajes, tipo: String) -> void:
	## El elenco ampliado reacciona por su grupo (la oposición celebra una ley tuya rechazada, la prensa un escándalo).
	var g: Dictionary = p.cfg()["grupos"]
	var hmax := float(p.cfg()["deriva"]["humor_max"])
	for pj in FichasPersonajes.ampliado():
		var dl := float(g.get(String(pj.get("grupo", "")), ProfundidadPersonajes._NADA).get(tipo, 0.0))
		if dl == 0.0:
			continue
		var st := p.estado_de(String(pj["id"]), true)
		st["humor"] = clampf(float(st["humor"]) + dl, -hmax, hmax)
		st["animo"] = p.animo_de(st, String(pj["id"]))


static func _promesas(p: ProfundidadPersonajes, _m: MotorTurno) -> void:
	## Promesa de campaña cumplida: el ministro de su área lo celebra.
	var mt := p.meta()
	var vistas: Array = mt["prom"]
	for pr in _m.estado.promesas_campana:
		var k := "%d:%s" % [_m.estado.ciclo, String(pr["carta_id"])]  # la misma promesa puede volver en otro gobierno
		if bool(pr.get("cumplida", false)) and not vistas.has(k):
			vistas.append(k)
			var t := _titular(_m, String(pr["carta_id"]), {})
			if t != "":
				p.hecho(t, "promesa", String(pr.get("titulo", "")))
