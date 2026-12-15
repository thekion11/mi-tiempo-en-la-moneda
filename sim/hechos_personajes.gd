class_name HechosPersonajes
extends RefCounted
## Lectura del registro de acciones para la profundidad de personajes (ProfundidadPersonajes): cada acción nueva de gobierno se
## convierte en un hecho para el personaje que le toca. Cartas de su área (juntas por semana), delegaciones (falla si en la misma
## jugada hubo anulación o escándalo), leyes aprobadas o rechazadas (para el titular del área), vetos y promulgaciones (para el ministro
## que impulsaba la moción, leyes.json › personajes_profundidad › mociones), consultas, presupuesto extra, escándalos, renuncias,
## remociones (los aliados del que sale lo recuerdan) y promesas de campaña cumplidas. El elenco ampliado reacciona por su grupo y su agenda.

const RELEVANTES := {"carta": true, "delegacion_anulada": true, "escandalo_ministro": true, "presupuesto_incidente": true, "votacion": true,
	"veto": true, "consulta": true, "presupuesto_asignado": true, "renuncia": true, "remocion_ministro": true, "asesor_despedido": true}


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


static func leer(p: ProfundidadPersonajes, _m: MotorTurno, con_promesas: bool) -> void:
	## Aplica los hechos de las acciones nuevas del registro (desde el cursor guardado), juntos por personaje y tipo de hecho (con las
	## veces que ocurrió y la referencia de la última: un solo recuerdo), y, con `con_promesas`, las promesas recién cumplidas. Por costo
	## (cada operación cuenta en el turno), las cartas jugadas sin delegar solo se cuentan en el recorrido y se reparten después, una vez por
	## carta distinta, y las reacciones de grupo del elenco ampliado se aplican una vez por tipo.
	var mt := p.meta()
	_hay_agendas = not FichasPersonajes.agendas().is_empty()
	var reg := _m.estado.registro_acciones
	var desde := int(mt["cursor"])
	if desde > reg.size():
		desde = 0
	mt["cursor"] = reg.size()
	var fallos := {}
	var acc := {}  # personaje -> {hecho: [veces, referencia (o id de carta), true si la referencia es una carta]}
	var tit := {}  # categoría -> titular durante esta lectura (el gabinete solo cambia con una renuncia o remoción)
	var cartas := {}  # carta jugada sin delegar -> [veces, ministro que la firmó ("" = el titular del área)]
	var grupos := {}  # hecho de grupo -> veces
	var marcar := {}  # ministros con escándalo en esta lectura (un sorteo de arco por ministro)
	for i in range(desde, reg.size()):
		var a: Dictionary = reg[i]
		var tipo_a: String = a["tipo"]
		if tipo_a == "carta":
			var dc: Dictionary = a["detalle"]
			if a["etapa"] != "gobierno":
				continue
			if not dc["delegada"]:
				var ya: Variant = cartas.get(dc["id"])
				if ya == null:
					cartas[dc["id"]] = [1, dc["ministro"]]
				else:
					ya[0] += 1
					ya[1] = dc["ministro"]
				continue
			var mid := String(dc.get("ministro", ""))  # carta delegada (ver _delegada)
			var cid := String(dc["id"])
			if mid != "":
				if fallos.has(mid):
					_sumar(acc, mid, "delegacion_fallida", cid, true)
					fallos.erase(mid)
				else:
					_sumar(acc, mid, "delegacion", cid, true)
			if _hay_agendas:
				_agenda(_m, FichasPersonajes.agendas(), cid, acc, 1)
			continue
		if not RELEVANTES.has(tipo_a) or a["etapa"] != "gobierno":
			continue  # la mayoría de las acciones (cierres, eventos, obras…) no tocan a nadie
		var d: Dictionary = a["detalle"]
		match tipo_a:
			"delegacion_anulada":
				fallos[String(d["ministro"])] = true
			"escandalo_ministro":
				fallos[String(d["ministro"])] = true
				_sumar(acc, String(d["ministro"]), "escandalo", _m.catalogo_ministros.get(String(d["ministro"]), ProfundidadPersonajes._NADA).get("cartera", ""))
				marcar[d["ministro"]] = true
			"presupuesto_incidente":
				var mid := _m.gabinete.de_ministerio(String(d["slot"]))
				if mid != "":
					_sumar(acc, mid, "escandalo", "el presupuesto extra")
			"votacion":
				var sp := _titular(_m, String(d["carta"]), tit)
				var tv := "ley_aprobada" if bool(d["aprobada"]) else "ley_rechazada"
				if sp != "":
					_sumar(acc, sp, tv, d["carta"], true)
				grupos[tv] = int(grupos.get(tv, 0)) + 1
			"veto":
				if _veto(p, _m, d, acc):
					grupos["veto"] = int(grupos.get("veto", 0)) + 1
			"consulta":
				var tipo := String(CONSULTA.get(d["opcion"], ""))
				if tipo != "" and _m.estado.gabinete.has(String(d["ministro"])):
					_sumar(acc, String(d["ministro"]), tipo, _m.catalogo_ministros[String(d["ministro"])]["cartera"])
			"presupuesto_asignado":
				var mp := _m.gabinete.de_ministerio(String(d["slot"]))
				if mp != "":
					_sumar(acc, mp, "presupuesto", _m.catalogo_ministros[mp]["cartera"])
			"renuncia":
				_repartir(_m, cartas, acc, tit)
				tit.clear()
				p.salida(String(d["ministro"]), false)
			"remocion_ministro":
				_repartir(_m, cartas, acc, tit)
				tit.clear()
				p.salida(String(d["sale"]), true)
			"asesor_despedido":
				p.salida(String(d["id"]), false)
	_repartir(_m, cartas, acc, tit)
	for mid in marcar:
		p.arcos.marcar_escandalo(String(mid))
	var acumulados: Dictionary = p.acumulados()
	var guardados: Dictionary = mt["acum"]  # hechos cotidianos que esperan al pase (DerivaPersonajes.pase)
	for id in acc:
		var lista: Array = []
		var de: Dictionary = acc[id]
		for tipo in de:
			var x: Array = de[tipo]
			if not acumulados.has(tipo):
				lista.append([tipo, x[0], titulo(_m, String(x[1])) if bool(x[2]) else String(x[1])])
				continue
			var g: Variant = guardados.get(id)
			if g == null:
				g = {}
				guardados[id] = g
			var ya: Variant = g.get(tipo)
			if ya == null:
				g[tipo] = x  # [veces, referencia, es carta]: el título se busca en el pase, solo para el que queda en la memoria
			else:
				ya[0] = int(ya[0]) + int(x[0])
				ya[1] = x[1]
				ya[2] = x[2]
		if not lista.is_empty():
			p.hechos(String(id), lista)
	for tg in grupos:
		_grupos(p, String(tg), int(grupos[tg]))
	if con_promesas:
		_promesas(p, _m)


static var _hay_agendas := false  # el elenco ampliado tiene agendas por carta o categoría (se revisa en cada lectura)


static func _repartir(_m: MotorTurno, cartas: Dictionary, acc: Dictionary, tit: Dictionary) -> void:
	## Las cartas contadas van al ministro que las firmó (o al titular de su área) y a las agendas del elenco ampliado; vacía `cartas`.
	if cartas.is_empty():
		return
	var ag := FichasPersonajes.agendas() if _hay_agendas else ProfundidadPersonajes._NADA
	for cid in cartas:
		var x: Array = cartas[cid]
		var mid := String(x[1])
		var t := mid if mid != "" else _titular(_m, String(cid), tit)
		if t != "":
			_sumar(acc, t, "carta", cid, true, int(x[0]))
		if not ag.is_empty():
			_agenda(_m, ag, String(cid), acc, int(x[0]))
	cartas.clear()


static func _agenda(_m: MotorTurno, ag: Dictionary, cid: String, acc: Dictionary, n: int) -> void:
	## Quienes tienen la carta (o su categoría) en su agenda: la postura por la carta manda sobre la de su categoría.
	var por_carta: Array = ag.get(cid, ProfundidadPersonajes._VACIO)
	for par in por_carta:
		_sumar(acc, String(par[0]), "agenda_a_favor" if int(par[1]) > 0 else "agenda_en_contra", cid, true, n)
	var cat: Variant = _m._cartas_por_id.get(cid, ProfundidadPersonajes._NADA).get("categoria", "")
	for par in ag.get(cat, ProfundidadPersonajes._VACIO):
		var ya := false
		for q in por_carta:
			ya = ya or q[0] == par[0]
		if not ya:
			_sumar(acc, String(par[0]), "agenda_a_favor" if int(par[1]) > 0 else "agenda_en_contra", cid, true, n)


const CONSULTA := {"aprobar": "consejo_aceptado", "presupuesto": "presupuesto", "posponer": "consejo_ignorado"}


static func _sumar(acc: Dictionary, id: String, tipo: String, ref: Variant, es_carta := false, n := 1) -> void:
	var de: Variant = acc.get(id)
	if de == null:
		acc[id] = {tipo: [n, ref, es_carta]}
		return
	var ya: Variant = de.get(tipo)
	if ya == null:
		de[tipo] = [n, ref, es_carta]
	else:  # el arreglo es de esta lectura (aún no pasa a meta › acum): se actualiza en su lugar
		ya[0] = int(ya[0]) + n
		ya[1] = ref
		ya[2] = es_carta


static func _delegada(_m: MotorTurno, d: Dictionary, fallos: Dictionary, acc: Dictionary) -> void:
	## Carta delegada: la delegación sale bien, o mal si en la misma jugada hubo anulación o escándalo de ese ministro. Las agendas del
	## elenco ampliado reaccionan igual que a una carta jugada por ti.
	var cid := String(d["id"])
	var mid := String(d.get("ministro", ""))
	if mid != "":
		if fallos.has(mid):
			_sumar(acc, mid, "delegacion_fallida", cid, true)
			fallos.erase(mid)
		else:
			_sumar(acc, mid, "delegacion", cid, true)
	if _hay_agendas:
		_agenda(_m, FichasPersonajes.agendas(), cid, acc, 1)


static var _mociones: Dictionary = {}  # moción de veto -> título
static var _mociones_de: Variant = null


static func _veto(p: ProfundidadPersonajes, _m: MotorTurno, d: Dictionary, acc: Dictionary) -> bool:
	## Veto o insistencia: lo resiente el ministro que impulsaba la moción (true: cuenta para las reacciones de grupo); promulgación: lo celebra.
	var res := String(d["resultado"])
	var slot := String(p.cfg()["mociones"].get(String(d["mocion"]), ""))
	var mid := _m.gabinete.de_ministerio(slot) if slot != "" else ""
	if not is_same(_mociones_de, _m.catalogo_leyes):
		_mociones_de = _m.catalogo_leyes
		_mociones = {}
		for mo in _m.catalogo_leyes.get("veto", {}).get("mociones", []):
			_mociones[String(mo["id"])] = String(mo["titulo"])
	var tit := String(_mociones.get(String(d["mocion"]), d["mocion"]))
	if res in ["vetada", "insistida"]:
		if mid != "":
			_sumar(acc, mid, "veto", tit)
		return true
	if res == "promulgada" and mid != "":
		_sumar(acc, mid, "promulgo", tit)
	return false


static var _por_grupo: Dictionary = {}  # hecho de grupo -> [[id, delta de humor], …] (el elenco ampliado y su sección no cambian)
static var _por_grupo_de: Variant = null


static func _grupos(p: ProfundidadPersonajes, tipo: String, n: int) -> void:
	## El elenco ampliado reacciona por su grupo (la oposición celebra una ley tuya rechazada, la prensa un escándalo), `n` veces; su
	## ánimo se fija al final de la lectura.
	var g: Dictionary = p.cfg()["grupos"]
	if not is_same(_por_grupo_de, g):
		_por_grupo_de = g
		_por_grupo = {}
	var lista: Variant = _por_grupo.get(tipo)
	if lista == null:
		lista = []
		for pj in FichasPersonajes.ampliado():
			var dl := float(g.get(String(pj.get("grupo", "")), ProfundidadPersonajes._NADA).get(tipo, 0.0))
			if dl != 0.0:
				lista.append([String(pj["id"]), dl])
		_por_grupo[tipo] = lista
	if (lista as Array).is_empty():
		return
	var hmax := float(p.cfg()["deriva"]["humor_max"])
	var todos: Dictionary = p._todos()
	for x in lista:
		var stv: Variant = todos.get(x[0])
		var st: Dictionary = stv if stv != null else p.estado_de(String(x[0]), true)
		st["humor"] = clampf(float(st["humor"]) + float(x[1]) * n, -hmax, hmax)
		if p._en_lote:
			p._tocados[x[0]] = true
		else:
			p.tocar(String(x[0]))


static func _promesas(p: ProfundidadPersonajes, _m: MotorTurno) -> void:
	## Promesa de campaña cumplida: el ministro de su área lo celebra.
	var mt := p.meta()
	var vistas: Dictionary = mt["prom"]  # carta de la promesa -> gobierno en que se celebró (la misma promesa puede volver en otro gobierno)
	var ciclo := _m.estado.ciclo
	for pr in _m.estado.promesas_campana:
		if not bool(pr.get("cumplida", false)) or int(vistas.get(pr["carta_id"], 0)) == ciclo:
			continue
		vistas[String(pr["carta_id"])] = ciclo
		var t := _titular(_m, String(pr["carta_id"]), {})
		if t != "":
			p.hecho(t, "promesa", String(pr.get("titulo", "")))
