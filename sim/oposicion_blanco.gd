class_name OposicionBlanco
extends RefCounted
## Qué jugada hace la oposición y contra quién (OposicionGobierno, docs/DECISIONES.md §C5-2): el blanco sale de lo que pasó en tu partida
## (un escándalo, obras atrasadas, la caja, las viviendas, un área que no has tocado) y la jugada, de lo que sus escaños y su fuerza le
## permiten. Funciones de solo lectura sobre el motor; el sorteo es propio (semilla + semana).

const _NADA := {}


static func elegir(og: OposicionGobierno, _m: MotorTurno, s: Dictionary, sem: int) -> Dictionary:
	## {a: acción, slot, motivo, area, carta, n} con peso × novedad, o {} si nada se puede.
	var c := og.cfg()
	var f := og.fuerza()
	var cam := _m.legal.composicion(_m.estado, true)
	var proy := og.proyectos()
	var esc: Dictionary = s["esc"]
	var escala := not esc.is_empty() and sem - int(esc["sem"]) <= int(c["escalada_semanas"]) and _m.gabinete.tiene_ministerio(String(esc["slot"]))
	var rel := SectoresCadena.relacion(_m, "oposicion")
	var lista: Array = []
	var total := 0.0
	var libre: Variant = null  # el blanco sin ministerio fijado es el mismo para todas las jugadas: se busca una vez
	for id in c["acciones"]:
		var a: Dictionary = c["acciones"][id]
		if f < float(a["fuerza_min"]) or f > float(a["fuerza_max"]) or rel < float(a.get("relacion_min", 0.0)):
			continue
		if a.has("camara") and float(cam["oposicion"]) * float(a["camara"][1]) < float(cam["total"]) * float(a["camara"][0]):
			continue
		var x := {"a": id, "slot": "", "motivo": -1, "area": "", "carta": "", "n": 0}
		var ok := true
		for r in a["requiere"]:
			match String(r):
				"proyecto":
					ok = ok and not proy.is_empty()
					if not proy.is_empty():
						x["carta"] = String(proy[Huella.fnv32("%d:proy:%d" % [_m.estado.semilla, sem]) % proy.size()]["carta_id"])
						x["n"] = proy.size()
				"ministerio":
					var fijo := String(esc["slot"]) if id == "acusacion" and escala else ""
					if fijo == "" and libre == null:
						libre = _motivo(og, _m, sem, "")
					var mo: Dictionary = libre if fijo == "" else _motivo(og, _m, sem, fijo)
					ok = ok and not mo.is_empty()
					x.merge(mo, true)
				"escalada":
					ok = ok and escala
				"area":
					x["area"] = _area(og, _m, sem)
					ok = ok and x["area"] != ""
		if not ok:
			continue
		var p := float(a["peso"])
		if (s["u"] as Dictionary).has(id) and sem - int(s["u"][id]) < int(c["repetir_semanas"]):
			p *= float(c["peso_repetida"])
		total += p
		lista.append([x, total])
	var t := og.azar("accion:%d" % sem) * total
	for v in lista:
		if t < float(v[1]):
			return v[0]
	return {}


static func _motivo(og: OposicionGobierno, _m: MotorTurno, sem: int, fijo: String) -> Dictionary:
	## Blanco de la oposición: {slot, motivo}. Mira lo que pasó de verdad (escándalos, obras atrasadas, caja, viviendas, áreas olvidadas). Con
	## `fijo`, ese ministerio y el motivo que le calce.
	var lista: Array = og.cfg()["motivos"]
	var g := _m.gabinete
	var hay := {}  # ministerios ocupados
	for id in _m.estado.gabinete:
		hay[g.slot_de(String(id))] = true
	var res: Array[Dictionary] = []
	for i in range(lista.size()):
		var mo: Dictionary = lista[i]
		var slot := ""
		match String(mo["id"]):
			"escandalo":
				var reg := _m.estado.registro_acciones
				var pos := _m.mod.reg_idx.al_dia(reg).de("escandalo_ministro")
				if not pos.is_empty() and _m.estado.turno_actual - int(reg[pos[-1]]["turno"]) <= int(mo["semanas"]) and _m.estado.gabinete.has(String(reg[pos[-1]]["detalle"]["ministro"])):
					slot = g.slot_de(String(reg[pos[-1]]["detalle"]["ministro"]))
			"olvido":
				if _m.estado.turno_actual >= int(mo["desde_turno"]):
					var vistas := categorias(_m)
					var faltan: Array = (mo["categorias"] as Dictionary).keys().filter(func(k: String) -> bool: return not vistas.has(k) and hay.has(String(mo["categorias"][k])))
					if not faltan.is_empty():
						slot = String(mo["categorias"][_fijo_o(faltan, mo["categorias"], fijo, sem)])
			"demora":
				var ms: Array = (mo["ministerios"] as Array).filter(func(k: String) -> bool: return hay.has(k))
				slot = fijo if fijo != "" else (String(ms[Huella.fnv32("%d:demora:%d" % [_m.estado.semilla, sem]) % ms.size()]) if not ms.is_empty() else "")
			_:
				var v := _m.estado.ind(String(mo["ind"]))
				if (mo.has("sobre") and v > float(mo["sobre"])) or (mo.has("bajo") and v < float(mo["bajo"])):
					slot = String(mo["ministerio"])
		if slot != "" and hay.has(slot) and (fijo == "" or slot == fijo):
			res.append({"slot": slot, "motivo": i})
	if res.is_empty():
		return {}
	if fijo != "" or res.size() == 1:
		return res[0]
	return res[Huella.fnv32("%d:motivo:%d" % [_m.estado.semilla, sem]) % (res.size() - 1)]  # la «demora» genérica solo si no hay nada más


static func _fijo_o(faltan: Array, cats: Dictionary, fijo: String, sem: int) -> String:
	for k in faltan:
		if String(cats[k]) == fijo:
			return String(k)
	return String(faltan[sem % faltan.size()])


static func categorias(_m: MotorTurno, desde := 0) -> Dictionary:
	## Categorías de las cartas jugadas en este gobierno (desde la posición `desde` del registro): {categoria: true}.
	var reg := _m.estado.registro_acciones
	var pos: Array = _m.mod.reg_idx.al_dia(reg).de("carta")
	var og := _m.mod.opos_gob
	if desde > 0:
		return _sumar_categorias(_m, reg, pos, pos.bsearch(desde), {})
	if not is_same(pos, og.cat_de) or pos.size() < og.cat_n:  # memoria de trabajo: solo se miran las cartas nuevas (no va al guardado)
		og.cat_de = pos
		og.cat_n = 0
		og.cat = {}
	if pos.size() > og.cat_n:
		_sumar_categorias(_m, reg, pos, og.cat_n, og.cat)
		og.cat_n = pos.size()
	return og.cat


static func _sumar_categorias(_m: MotorTurno, reg: Array, pos: Array, desde: int, res: Dictionary) -> Dictionary:
	for k in range(desde, pos.size()):
		var a: Dictionary = reg[pos[k]]
		if String(a["etapa"]) == "gobierno":
			res[String((_m._cartas_por_id.get(String(a["detalle"]["id"]), _NADA) as Dictionary).get("categoria", ""))] = true
	return res


static func _area(og: OposicionGobierno, _m: MotorTurno, sem: int) -> String:
	## Área del acuerdo: una en la que aún no has hecho nada, si queda; si no, cualquiera.
	var vistas := categorias(_m)
	var todas: Array = (og.cfg()["areas"] as Dictionary).keys()
	var libres := todas.filter(func(k: String) -> bool: return not vistas.has(k))
	var de := libres if not libres.is_empty() else todas
	return String(de[Huella.fnv32("%d:area:%d" % [_m.estado.semilla, sem]) % de.size()])
