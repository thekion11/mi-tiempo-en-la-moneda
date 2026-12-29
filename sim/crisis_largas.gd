class_name CrisisLargas
extends RefCounted
## Crisis largas (dueño, 23-dic-2026: «Las cinco, en orden»; docs/DECISIONES.md §C5-3): diez crisis del juego ya no terminan en el segundo
## aviso. Cada una sigue tres o cuatro capítulos, y el capítulo que llega depende de lo que elegiste y de cómo está el gobierno. Los
## capítulos son eventos «cadena» en data/eventos_crisis.json; data/crisis_largas.json trae los `enlaces` (qué opción de un evento de
## data/eventos.json lleva a cuál) y agrupa cada crisis con su nombre. Cada gobierno vive
## dos o tres (`por_gobierno`). Funciones estáticas; las semanas sin capítulo cuestan una comparación.

const _NADA := {}


static func sumar(d: Dictionary, base: String) -> void:
	## Al cargar los datos: suma los capítulos al catálogo y pone los enlaces en las opciones que no llevaban cadena.
	var x: Variant = (d["leyes"] as Dictionary).get("crisis_largas") if d.get("leyes") is Dictionary else null
	var caps: Variant = Datos.leer_json(base + "eventos_crisis.json") if FileAccess.file_exists(base + "eventos_crisis.json") else null
	if not x is Dictionary or not caps is Array or not d.get("eventos") is Array:
		return
	d["eventos"] = Array(d["eventos"]) + Array(caps)
	var por_id := {}
	for e in d["eventos"]:
		por_id[e["id"]] = e
	for l in x["enlaces"]:
		var op: Dictionary = por_id[l["evento"]]["opciones"][int(l["opcion"])]
		if not op.has("cadena"):
			op["cadena"] = l["cadena"]


static func enteras(datos: Dictionary, fuera: Array) -> void:
	## Si a `fuera` (eventos que una época quita) le toca un capítulo de una crisis, suma los demás: ninguna queda a medias.
	for c in (datos["leyes"].get("crisis_largas", _NADA) as Dictionary).get("crisis", _NADA).values():
		if (c["eventos"] as Array).any(func(e: Variant) -> bool: return fuera.has(String(e))):
			for e in c["eventos"]:
				if not fuera.has(String(e)):
					fuera.append(String(e))


static func en_cupo(m: MotorTurno) -> Array[Dictionary]:
	## Con el cupo opcional de la semana abierto (RitmoEventos._abrir_cupo): si toca, parte una crisis larga que este gobierno aún no vive.
	## Ocupa el lugar de otro evento opcional, así que no carga la semana, y respeta los descansos del director. El azar de los eventos
	## sueltos trae muy pocas: así cada gobierno vive al menos dos. Estado: estado.extra["crisis_l"] = {c: ciclo, s: semanas que faltan}.
	var res: Array[Dictionary] = []
	var s: Dictionary = m.estado.extra.get("crisis_l", _NADA)
	if s.is_empty() or int(s["c"]) != m.estado.ciclo:
		var pg: Array = (m.catalogo_leyes.get("crisis_largas", _NADA) as Dictionary).get("por_gobierno", [])
		if pg.is_empty():
			return res
		s = {"c": m.estado.ciclo, "s": pg.map(func(x: Dictionary) -> int: return int(x["semana"]) + Huella.fnv32("%d:crisis_larga:%d:%d" % [m.estado.semilla, m.estado.ciclo, int(x["semana"])]) % (int(x["azar"]) + 1))}
		m.estado.extra["crisis_l"] = s
	var w: Array = s["s"]
	if w.is_empty() or m.estado.turno_actual < int(w[0]):
		return res
	var evt := _parte(m, m.eventos._por_id)
	if not evt.is_empty():
		w.pop_front()
		res.append(m.eventos.aplicar_evento(evt))
	return res


static func _parte(m: MotorTurno, por_id: Dictionary) -> Dictionary:
	## Primer aviso de una crisis no vivida en este gobierno, sorteado con el peso de su contexto (la caja baja trae la del cobre…).
	var cs: Dictionary = m.catalogo_leyes["crisis_largas"]["crisis"]
	var inicio := m.eventos.semana_abs() - m.estado.turno_actual
	var lista: Array = []
	var total := 0.0
	for k in cs:
		var evt: Dictionary = por_id.get(String(cs[k]["inicio"]), _NADA)  # una época puede no traerlo
		if evt.is_empty() or String(evt["etapa"]) != "gobierno" or int(m.estado.eventos_ocurridos.get(evt["id"], -1)) > inicio or not m.eventos.director.descansado(evt):
			continue
		var p := 1.0
		for x in evt.get("contexto", []):
			if m.estado.ind(String(x["ind"])) < float(x.get("bajo", -INF)):
				p *= float(x["mult"])
		total += p
		lista.append([evt, total])
	var t := float(Huella.fnv32("%d:crisis_parte:%d" % [m.estado.semilla, m.eventos.semana_abs()]) % 10000) / 10000.0 * total
	for v in lista:
		if t < float(v[1]):
			return v[0]
	return _NADA


static func rama(m: MotorTurno, por_id: Dictionary, id: String) -> Dictionary:
	## Evento que llega de verdad: el pedido o la primera de sus `ramas` cuya condición se cumple hoy; {} si esa rama trae evento "" (no llega).
	var evt: Dictionary = por_id[id]
	for r in evt.get("ramas", []):
		var a := String(r["evento"])
		if (a == "" or por_id.has(a)) and _cumple(m, r["si"]):
			return por_id[a] if a != "" else _NADA
	return evt


static func _cumple(m: MotorTurno, si: Dictionary) -> bool:
	## `si`: {ind, bajo | sobre}, {decision: {evento, idx}}, {elefante} o {recintos} (la carpeta de la sede del jugador,
	## sim/sede_juegos.gd); con «cadena» (jugador o ministro), solo si la sede que corre es de ese origen. Con
	## `ocurrio`, además ese capítulo tiene que haber llegado en esta misma crisis (así no se hereda lo que elegiste en otro gobierno).
	if si.has("ocurrio") and not _ocurrio(m, String(si["ocurrio"])):
		return false
	if si.has("cadena") and m.mod.sede.cadena_sede() != String(si["cadena"]):
		return false
	if si.has("recintos"):
		return m.mod.sede.recintos_cadena() == String(si["recintos"])
	if si.has("elefante"):
		return m.mod.sede.elefante_cadena() == bool(si["elefante"])
	if si.has("decision"):
		return int(m.estado.decisiones.get(String(si["decision"]["evento"]), -1)) == int(si["decision"]["idx"])
	if not si.has("ind"):
		return true
	var v := m.estado.ind(String(si["ind"]))
	return (si.has("bajo") and v < float(si["bajo"])) or (si.has("sobre") and v > float(si["sobre"]))


static func _ocurrio(m: MotorTurno, id: String) -> bool:
	## ¿Ese capítulo llegó desde el último primer aviso de su crisis?
	var oc := m.estado.eventos_ocurridos
	var cuando := int(oc.get(id, -1))
	var c := crisis_de(m, id)
	return cuando >= 0 and (c.is_empty() or cuando >= int(oc.get(String(c["inicio"]), 0)))


static var _de := {}
static var _de_cs := {}


static func crisis_de(m: MotorTurno, id: String) -> Dictionary:
	## Crisis a la que pertenece ese evento ({nombre, inicio, eventos}) o {}.
	var cs: Dictionary = (m.catalogo_leyes.get("crisis_largas", _NADA) as Dictionary).get("crisis", _NADA)
	if not is_same(cs, _de_cs):  # índice evento → crisis, armado una vez por juego de datos (se consulta en cada evento)
		_de_cs = cs
		_de = {}
		for k in cs:
			for e in cs[k]["eventos"]:
				if not _de.has(String(e)):
					_de[String(e)] = cs[k]
	return _de.get(id, _NADA)


static func capitulo(m: MotorTurno, id: String, res: Dictionary) -> void:
	## Anota en la hoja del evento qué crisis sigue y qué capítulo es (cuántos vinieron antes desde que empezó). El primero no lo dice.
	var c := crisis_de(m, id)
	if c.is_empty() or id == String(c["inicio"]):
		return
	var oc := m.estado.eventos_ocurridos
	var desde := int(oc.get(String(c["inicio"]), -1))
	if desde < 0:
		return
	var n := 2
	for e in c["eventos"]:
		if String(e) != id and String(e) != String(c["inicio"]) and int(oc.get(String(e), -1)) >= desde:
			n += 1
	res["crisis"] = {"nombre": String(c["nombre"]), "capitulo": n}
