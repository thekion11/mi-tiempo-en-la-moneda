class_name AgendasEventos
extends RefCounted
## Eventos que AgendasElenco suma al catálogo, uno por agenda con tipo conocido del elenco ampliado (salió de AgendasElenco por su tope
## de líneas). Solo dependen de los datos (elenco y leyes.json › agendas_elenco): un motor nuevo con los mismos datos (cada guardado que se
## reproduce) recibe los mismos objetos de evento que el anterior en vez de volver a armarlos (~2,5 ms por motor; dueño, 15-dic-2026:
## «baja a 1.7 ms y con eso estamos»). Son de solo lectura, como los del catálogo de data/eventos.json.

static var _ultima: Array = []  # [personajes, cfg, eventos, agendas] de la última carga


static func armar(_ag: AgendasElenco, personajes: Array, cfg: Dictionary) -> Array:
	## [eventos (en el orden del archivo), agendas [{evento, pid, tipo}]] del elenco `personajes` con la sección `cfg`.
	if not _ultima.is_empty() and is_same(_ultima[0], personajes) and is_same(_ultima[1], cfg):
		return [_ultima[2], _ultima[3]]
	var evts: Array = []
	var agendas: Array[Dictionary] = []
	for p in personajes:
		var ag: Array = p["agenda"]
		for k in range(ag.size()):
			var t: Dictionary = cfg["tipos"].get(String(ag[k]["tipo"]), {})
			if t.is_empty():
				continue
			var evt := _evento(cfg, p, ag[k], t, "ag_%s_%d" % [String(p["id"]), k])
			evts.append(evt)
			agendas.append({"evento": String(evt["id"]), "pid": String(p["id"]), "tipo": String(ag[k]["tipo"])})
	_ultima = [personajes, cfg, evts, agendas]
	return [evts, agendas]


static func _evento(cfg: Dictionary, p: Dictionary, a: Dictionary, t: Dictionary, id: String) -> Dictionary:
	var esc := float(cfg["escala_competencia"]["base"]) + float(cfg["escala_competencia"]["por_punto"]) * float(p["competencia"])
	var ops: Array = []
	var r := float(cfg["redondeo_efectos"])
	for o in t["opciones"]:
		var c: Dictionary = (o as Dictionary).duplicate(true)
		_escalar(c["efectos"], esc, r)
		if c.has("riesgo"):
			_escalar(c["riesgo"]["efectos"], esc, r)
		if c.has("diferido"):
			_escalar(c["diferido"]["efectos"], esc, r)
		ops.append(c)
	var ficha := {"id": String(p["id"]), "nombre": String(p["nombre"]), "rol": String(p["rol"]), "grupo": String(p["grupo"]), "retrato": p["retrato"]}
	return {"id": id, "tipo": "agenda", "dia_objetivo": null, "hora_etiqueta": String(cfg["hora"]), "peso_sorteo": 0.0,
			"titulo": String(t["titulo"]).replace("{nombre}", AgendasElenco.nombre_corto(String(p["nombre"]))),
			"descripcion": "%s. %s." % [String(p["rol"]), String(a["texto"]).trim_suffix(".")], "votacion": null, "efectos_base": [],
			"etapa": "gobierno", "fuente": "fuentes.json#ficticio_2026", "familia": "elenco", "fuera_ritmo": true, "opciones": ops,
			"actor": {"id": "el_" + String(p["id"]), "nombre": String(p["nombre"])}, "personaje": ficha, "situacion": String(t["situacion"])}


static func _escalar(efectos: Array, esc: float, r: float) -> void:
	for ef in efectos:
		ef["delta"] = snappedf(float(ef["delta"]) * esc, r)
