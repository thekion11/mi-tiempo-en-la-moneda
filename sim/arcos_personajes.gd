class_name ArcosPersonajes
extends RefCounted
## Arcos cortos de los personajes (máquina de estados por personaje): ascenso, escándalo, renuncia, traición y reconciliación. Cada
## amanecer de gobierno, si no hay otro arco abierto y pasó la separación mínima, busca en orden de prioridad (renuncia, escándalo marcado,
## traición, reconciliación, ascenso, escándalo al azar) al primer personaje que cumple las condiciones de leyes.json ›
## personajes_profundidad › arcos y abre un aviso con decisión (las opciones son cartas, como los demás eventos con decisión). Cada tipo
## de arco ocurre a lo más una vez por gobierno y personaje. Si no respondes en plazo_semanas, se aplica la opción por defecto.
## Consecuencias: efectos en los indicadores, un hecho en la ficha y la memoria del personaje, salida del gabinete (el mejor candidato
## restante asume, como en MotorGabinete.revisar_renuncia) o una carta de su área al tope del mazo. La respuesta es una entrada «ext»
## (módulo «personajes»); los sorteos usan Huella.fnv32 de la semilla (sin tocar el RNG del motor).
## Estado del personaje: arco = tipo abierto ("" estable), herida (pendiente de reconciliación), esc (escándalo por abrir).

const PRIORIDAD := ["renuncia", "escandalo_marcado", "traicion", "reconciliacion", "ascenso", "escandalo"]

var _ref: WeakRef
var _p: WeakRef
var _eventos: Array[Dictionary] = []


func _init(p_motor: MotorTurno, p_prof: ProfundidadPersonajes) -> void:
	_ref = weakref(p_motor)
	_p = weakref(p_prof)


func _prof() -> ProfundidadPersonajes:
	return _p.get_ref() as ProfundidadPersonajes


func _cfg() -> Dictionary:
	return _prof().cfg()["arcos"]


func marcar_escandalo(id: String) -> void:
	## Un escándalo del ministro (al jugar o delegar una carta) deja su arco de escándalo por abrir.
	## Se sortea en el momento (Huella de la semilla, la semana y el personaje) si el escándalo crece hasta un arco: así un escándalo
	## viejo no queda esperando turno.
	var _m: MotorTurno = _ref.get_ref()
	var st := _prof().estado_de(id, true)
	var c: Dictionary = _cfg()["escandalo"]
	if not st.is_empty() and _azar(_m, _m.eventos.semana_abs(), "esc_marca", id) < float(c["prob_marcado"]) * float(c["mult_rasgo"].get(String(st["rasgo"]), 1.0)):
		st["esc"] = true


func pendiente() -> Dictionary:
	## Arco abierto esperando tu respuesta: {id, pj, arco, vence, ops} o {}.
	return (_ref.get_ref() as MotorTurno).estado.extra.get("personajes_arcos", {}).get("pend", {})


func vividos(id: String) -> Array:
	## Arcos que el personaje ya vivió en este gobierno.
	var _m: MotorTurno = _ref.get_ref()
	return _m.estado.extra.get("personajes_arcos", {}).get("vividos", {}).get(str(_m.estado.ciclo), {}).get(id, [])


func amanecer(buscar: bool) -> void:
	## Cada semana vence el arco abierto si pasó su plazo (opción por defecto); con `buscar` (semanas de pase) abre uno nuevo si toca.
	var _m: MotorTurno = _ref.get_ref()
	var mt := _prof().meta()
	var sem := _m.eventos.semana_abs()
	var pend: Dictionary = mt["pend"]
	if not pend.is_empty():
		if sem < int(pend["vence"]):
			return
		_resolver(int(_cfg()[String(pend["arco"])]["defecto"]))
	if not buscar:
		return
	var c := _cfg()
	if _m.estado.turno_actual < int(c["primera_semana"]) or sem - int(mt["ult"]) < int(c["separacion_semanas"]):
		return
	var todos: Dictionary = _m.estado.extra.get("personajes", _NADA)
	var viv: Dictionary = mt["vividos"].get(str(_m.estado.ciclo), _NADA)
	var mejor := PRIORIDAD.size()
	var quien := ""
	for id in _prof().elenco():  # una pasada: a cada personaje se le busca su arco de mayor prioridad (antes que el mejor ya encontrado)
		var st: Variant = todos.get(id)
		if st == null or (st as Dictionary).has("fuera"):
			continue
		for i in range(mejor):
			if _califica(_m, PRIORIDAD[i], id, sem, st, viv.get(id, _VACIO)):
				mejor = i
				quien = id
				break
		if mejor == 0:
			break
	if quien != "":
		_abrir(_m, "escandalo" if PRIORIDAD[mejor] == "escandalo_marcado" else String(PRIORIDAD[mejor]), quien, sem)


const _TIPO_AZAR := {"traicion": 1, "ascenso": 2, "escandalo": 3, "esc_marca": 4}
var _hid: Dictionary = {}  # id -> fnv32(id): los ids no cambian (el FNV en GDScript recorre cada byte y se consulta muchas veces)


func _azar(_m: MotorTurno, sem: int, tipo: String, id: String) -> float:
	## Sorteo determinista 0..1 de la semilla, la semana, el tipo y el personaje (mezcla entera tipo murmur; sin tocar el RNG del motor).
	var h: Variant = _hid.get(id)
	if h == null:
		h = Huella.fnv32(id)
		_hid[id] = h
	var x: int = (int(h) ^ (_m.estado.semilla * 0x9E3779B1) ^ (sem * 0x85EBCA6B) ^ (int(_TIPO_AZAR.get(tipo, 0)) * 0xC2B2AE35)) & 0xFFFFFFFF
	x = ((x ^ (x >> 16)) * 0x7FEB352D) & 0xFFFFFFFF
	x = ((x ^ (x >> 15)) * 0x846CA68B) & 0xFFFFFFFF
	x ^= x >> 16
	return float(x % 10000) / 10000.0


const _VACIO: Array = []
const _NADA := {}


func _califica(_m: MotorTurno, tipo: String, id: String, sem: int, st: Dictionary, viv: Array) -> bool:
	## ¿Abre `id` el arco `tipo` esta semana? `st` es su estado vivo y `viv` los arcos que ya vivió en este gobierno.
	var arco := "escandalo" if tipo == "escandalo_marcado" else tipo
	if viv.has(arco):
		return false
	var es_min := _m.estado.gabinete.has(id)
	var c: Dictionary = _cfg()[arco]
	var leal := float(st["lealtad"])
	var rasgo := String(st["rasgo"])
	match tipo:
		"renuncia":
			return es_min and (leal <= float(c["lealtad_max"]) or float(st["relacion"]) <= float(c["relacion_max"]))
		"escandalo_marcado":
			return es_min and bool(st.get("esc", false))
		"traicion":
			return not (c["grupos_excluidos"] as Array).has(String(FichasPersonajes.base(_m, id).get("grupo", ""))) and leal <= float(c["lealtad_max"]) and float(st["ambicion"]) >= float(c["ambicion_min"]) \
					and _azar(_m, sem, tipo, id) < float(c["prob"]) * float(c["mult_rasgo"].get(rasgo, 1.0))
		"reconciliacion":
			return bool(st.get("herida", false)) and float(st["relacion"]) >= float(c["relacion_min"]) and leal >= float(c["lealtad_min"])
		"ascenso":
			var rebaja := float(c["rebaja_ambicioso"]) if rasgo == "ambicioso" else 0.0
			return es_min and float(st["competencia"]) >= float(c["competencia_min"]) and float(st["ambicion"]) >= float(c["ambicion_min"]) - rebaja \
					and leal >= float(c["lealtad_min"]) and int(st["exitos"]) >= int(c["exitos_min"]) and _azar(_m, sem, tipo, id) < float(c["prob"])
		"escandalo":
			var riesgo := float(_m.catalogo_ministros[id].get("riesgo_escandalo", 0.0)) if es_min else 0.0
			return es_min and _azar(_m, sem, tipo, id) < (float(c["prob_base"]) + float(c["prob_por_riesgo"]) * riesgo) * float(c["mult_rasgo"].get(rasgo, 1.0))
	return false


func _opciones(_m: MotorTurno, tipo: String, id: String) -> Array:
	## Opciones del arco para este personaje: «remover» solo si tiene cargo (ministro o asesor).
	var res: Array = []
	var con_cargo := _m.estado.gabinete.has(id) or _m.estado.asesores.has(id)
	for o in _cfg()[tipo]["opciones"]:
		if bool(o.get("salida", false)) and not con_cargo:
			continue
		res.append(o)
	return res


func _abrir(_m: MotorTurno, tipo: String, id: String, sem: int) -> void:
	var mt := _prof().meta()
	var st := _prof().estado_de(id, true)
	st["arco"] = tipo
	st.erase("esc")
	var c: Dictionary = _cfg()[tipo]
	var f := _prof().ficha(id)
	_m.fx.causa_en_curso = "%s de %s" % [LineasPersonajes.nombre_arco(tipo), String(f["nombre"])]
	for ef in c.get("inmediato", []):
		_m.fx.aplicar_efecto(ef, 1.0, "")
	_m.fx.causa_en_curso = ""
	var ops := _opciones(_m, tipo, id)
	var ids: Array = []
	var vista: Array = []
	for o in ops:
		ids.append(String(o["id"]))
		vista.append({"texto": LineasPersonajes.texto_opcion(tipo, String(o["id"])), "efectos": (o["efectos"] as Array).duplicate(true)})
	var evid := "pjp_%s_%s_%d" % [tipo, id, sem]
	mt["pend"] = {"id": evid, "pj": id, "arco": tipo, "vence": sem + int(_cfg()["plazo_semanas"]), "ops": ids}
	mt["ult"] = sem
	var viv: Dictionary = mt["vividos"]
	var k := str(_m.estado.ciclo)
	if not viv.has(k):
		viv[k] = {}
	if not viv[k].has(id):
		viv[k][id] = []
	(viv[k][id] as Array).append(tipo)
	st["animo"] = "molesto" if tipo == "traicion" else ("contento" if tipo in ["ascenso", "reconciliacion"] else "preocupado")
	var txt := LineasPersonajes.evento_arco(_m, tipo, id)
	_eventos.append({"id": evid, "titulo": txt["titulo"], "descripcion": txt["descripcion"], "hora": "11:00", "votacion": null, "efectos": [],
		"menor": false, "opciones": vista, "personaje": id, "arco": tipo, "animo": String(st["animo"])})
	_m.estado.registrar_accion("personaje_arco", {"pj": id, "arco": tipo, "fase": "abre"}, true)


func eventos_semana() -> Array[Dictionary]:
	## Avisos abiertos esta semana; se entregan una vez.
	var r := _eventos.duplicate()
	_eventos.clear()
	return r


func decidir(evento_id: String, idx: int) -> Dictionary:
	## Tu respuesta a un arco abierto: aplica la opción y la registra (entrada «ext»). Mismo formato que MotorEventos.decidir.
	var _m: MotorTurno = _ref.get_ref()
	var pend := pendiente()
	if pend.is_empty() or String(pend["id"]) != evento_id:
		return {"ok": false, "razon": "evento_sin_decision"}
	if idx < 0 or idx >= (pend["ops"] as Array).size():
		return {"ok": false, "razon": "opcion_invalida"}
	_m.estado.registrar_entrada("ext", {"modulo": "personajes", "accion": "decidir", "a": evento_id, "b": str(idx)})
	return _resolver(idx)


func reproducir(ent: Dictionary) -> void:
	## Replay de una respuesta a un arco.
	var pend := pendiente()
	if String(ent["accion"]) == "decidir" and not pend.is_empty() and String(pend["id"]) == String(ent["a"]) and int(ent["b"]) < (pend["ops"] as Array).size():
		_resolver(int(ent["b"]))


func _resolver(idx: int) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var mt := _prof().meta()
	var pend: Dictionary = mt["pend"]
	var tipo := String(pend["arco"])
	var id := String(pend["pj"])
	var oid := String(pend["ops"][clampi(idx, 0, (pend["ops"] as Array).size() - 1)])
	var o: Dictionary = {}
	for x in _cfg()[tipo]["opciones"]:
		if String(x["id"]) == oid:
			o = x
	mt["pend"] = {}
	var st := _prof().estado_de(id, true)
	st["arco"] = ""
	var f := _prof().ficha(id)
	_m.fx.causa_en_curso = "tu decisión sobre %s" % String(f["nombre"])
	for ef in o["efectos"]:
		_m.fx.aplicar_efecto(ef, 1.0, "")
	_m.fx.causa_en_curso = ""
	if String(o["hecho"]) != "":
		_prof().hecho(id, String(o["hecho"]), String(f["cargo"]))
	if tipo == "traicion" or oid in ["silencio", "retener", "paciencia"]:
		st["herida"] = true  # queda una herida que puede sanar en una reconciliación
	elif tipo == "reconciliacion":
		st.erase("herida")
	var renuncia := {}
	if bool(o.get("salida", false)):
		renuncia = _sacar(_m, id, tipo != "renuncia")
	if bool(o.get("carta", false)):
		_carta_al_tope(_m, String(f.get("categoria", "")))
	_m.estado.registrar_accion("personaje_arco", {"pj": id, "arco": tipo, "opcion": oid}, true)
	return {"ok": true, "renuncia": renuncia, "efectos": o["efectos"], "salio_mal": false, "efectos_riesgo": [], "futuro": 0, "congreso": false, "rapida": []}


func _sacar(_m: MotorTurno, id: String, despedido: bool) -> Dictionary:
	## Sale del cargo: un ministro deja el ministerio (asume el mejor candidato restante); un asesor deja el equipo.
	if despedido:
		_prof().salida(id, true)
	if _m.estado.gabinete.has(id):
		return _m.gabinete.revisar_renuncia(_m.gabinete.slot_de(id), true)
	if _m.estado.asesores.has(id):
		_m.estado.asesores.erase(id)
		_m.estado.registrar_accion("asesor_despedido", {"id": id}, true)
	return {}


func _carta_al_tope(_m: MotorTurno, cat: String) -> void:
	## Ascenso: la primera carta disponible de su área (desde el tope del mazo) sube al tope para robarse pronto.
	if cat == "":
		return
	var mazo := _m.estado.mazo
	_m.gabinete.abrir_contexto()
	var elegida := ""
	for i in range(mazo.size() - 1, -1, -1):
		var c: Dictionary = _m._cartas_por_id.get(String(mazo[i]), _NADA)
		if not c.is_empty() and String(c["categoria"]) == cat and _m.gabinete.disponible(c):
			elegida = String(mazo[i])
			break
	_m.gabinete.cerrar_contexto()
	if elegida != "" and not _m.mazo.incorporar([elegida]).is_empty():
		_m.estado.registrar_accion("carta_por_personaje", {"carta": elegida, "titulo": String(_m._cartas_por_id[elegida]["titulo"])}, true)
