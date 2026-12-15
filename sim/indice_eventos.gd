class_name IndiceEventos
extends RefCounted
## Índices del catálogo de eventos de un motor (MotorEventos._indice): por id, por etapa (programados y aleatorios con y sin decisión, con
## sus datos fijos en arreglos paralelos), con actor y con ventana. Salió de MotorEventos (tope de líneas). Rendimiento (dueño, 15-dic-2026:
## «baja a 1.7 ms y con eso estamos»): armarlos cuesta ~2 ms y cada guardado reproducido crea un motor nuevo con el mismo catálogo (los
## mismos objetos de evento, en el mismo orden): ese motor comparte los índices del anterior, que son de solo lectura.


static func armar(ev: MotorEventos, cat: Array[Dictionary]) -> void:
	## Deja en `ev` los índices de `cat` (el catálogo del motor), armados o compartidos con el último motor que los armó.
	var c: Array = _indice_compartido
	if not c.is_empty() and _mismos_eventos(c[0], cat):  # el motor anterior tenía el mismo catálogo (los mismos eventos):
		ev._por_id = c[1]  # comparte su índice (de solo lectura). Armarlo cuesta ~2 ms y se hacía en cada guardado reproducido
		ev._por_etapa = c[2]
		ev._decisiones_alea = c[3]
		ev._con_actor = c[4]
		ev._ca_ids = c[5]
		ev._ca_rel = c[6]
		ev._ca_pos = c[7]
		ev._con_ventana = c[8]
		ev._ventana_cat = c[9]
		return
	ev._por_id = {}  # objetos nuevos (no clear): el índice anterior puede estar compartido con otro motor
	ev._por_etapa = {}
	ev._decisiones_alea = []
	ev._con_actor = []
	ev._ca_ids = PackedStringArray()
	ev._ca_rel = []
	ev._ca_pos = {}
	var ca_repetido := false
	ev._con_ventana = []
	ev._ventana_cat = {}
	for evt in cat:
		ev._por_id[String(evt["id"])] = evt
		if evt.has("ventana"):
			ev._con_ventana.append(evt)
			var vc := String(evt["ventana"]["categoria"])
			if not ev._ventana_cat.has(vc):
				ev._ventana_cat[vc] = []
			ev._ventana_cat[vc].append(evt)
		if evt.has("actor"):
			ev._con_actor.append(evt)
			ca_repetido = ca_repetido or ev._ca_pos.has(String(evt["id"]))
			ev._ca_pos[String(evt["id"])] = ev._ca_ids.size()
			ev._ca_ids.append(String(evt["id"]))
			var rels := PackedFloat64Array()
			for op in evt.get("opciones", []):
				rels.append(float(op.get("relacion", 0)))
			ev._ca_rel.append(rels)
		var et := String(evt.get("etapa", "gobierno"))
		if not ev._por_etapa.has(et):
			var prog: Array[Dictionary] = []
			var con: Array[Dictionary] = []
			var sin: Array[Dictionary] = []
			ev._por_etapa[et] = {"prog": prog, "alea_dec": con, "alea_sin": sin}
		if evt["tipo"] == "programado":
			ev._por_etapa[et]["prog"].append(evt)
		elif evt["tipo"] == "aleatorio_semilla":
			if evt.has("opciones"):
				ev._por_etapa[et]["alea_dec"].append(evt)
				ev._decisiones_alea.append(String(evt["id"]))
			else:
				ev._por_etapa[et]["alea_sin"].append(evt)
	if ca_repetido:
		ev._ca_pos.clear()
	for et in ev._por_etapa.keys():
		var dias := PackedInt32Array()
		for evt in ev._por_etapa[et]["prog"]:
			dias.append(int(evt["dia_objetivo"]))
		ev._por_etapa[et]["dias"] = dias
		ev._por_etapa[et]["reg_dec"] = _registros(ev._por_etapa[et]["alea_dec"])
		ev._por_etapa[et]["reg_sin"] = _registros(ev._por_etapa[et]["alea_sin"])
	_indice_compartido = [cat.duplicate(), ev._por_id, ev._por_etapa, ev._decisiones_alea, ev._con_actor, ev._ca_ids, ev._ca_rel, ev._ca_pos,
			ev._con_ventana, ev._ventana_cat]


static var _indice_compartido: Array = []  # [catálogo, índices…] del último motor que armó el índice


static func _mismos_eventos(a: Array, b: Array) -> bool:
	## ¿Los dos catálogos tienen exactamente los mismos objetos de evento, en el mismo orden?
	if a.size() != b.size():
		return false
	for i in range(a.size()):
		if not is_same(a[i], b[i]):
			return false
	return true


static func _registros(pool: Array) -> Dictionary:
	## Datos fijos de cada evento de un pool, en arrays paralelos (se arman una vez con el índice): id, familia, peso y banderas
	## (1: tiene requisitos; 2: su peso depende de la estación o del contexto).
	var ids := PackedStringArray()
	var fams := PackedStringArray()
	var pesos := PackedFloat64Array()
	var flags := PackedInt32Array()
	for evt in pool:
		ids.append(String(evt["id"]))
		fams.append(String(evt.get("familia", "?")))
		pesos.append(float(evt.get("peso_sorteo", 0.0)))
		flags.append((1 if evt.get("requiere", null) != null else 0) | (2 if (evt.has("meses") or evt.has("contexto")) else 0))
	return {"ids": ids, "fams": fams, "pesos": pesos, "flags": flags}


