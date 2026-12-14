class_name AgendasElenco
extends RefCounted
## Agendas del elenco ampliado (dueño, 14-dic-2026: «se necesitan agregar más [personajes] y que tengan cara y textos, profundidad,
## desarrollo»). Los personajes de data/elenco_ampliado.json (oposición, prensa, gremios, sindicatos, alcaldes, asesores, partido,
## estudiantes, sociedad civil y academia; todos ficticios) persiguen objetivos propios. Cada agenda avanza cada semana de gobierno
## según el tipo (data/leyes.json › agendas_elenco › tipos), la ambición y la lealtad del personaje, el estado del país y tu
## relación con él; al llegar al umbral dispara un evento con decisión que lo nombra. Cada agenda dispara a lo más una vez por
## gobierno y hay topes por semana y por ventana (sin avalancha de eventos).
## Los eventos se arman al cargar el elenco (uno por agenda, tipo «agenda», fuera del sorteo del director) y se suman al catálogo
## del motor: la decisión del jugador es una entrada «decision» normal y el replay da lo mismo. Estado: estado.extra["agendas"] =
## {p: {id de evento: avance entero}, u: [semanas de los últimos disparos]}. Sin azar del motor: los desempates salen de la semilla.

var _ref: WeakRef
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno

var personajes: Array = []  # data/elenco_ampliado.json › personajes (lo entrega Partida.armar con cargar)
var _por_id: Dictionary = {}  # id de personaje -> ficha
var _agendas: Array[Dictionary] = []  # [{evento, pid, tipo}] en el orden del archivo
var _por_evento: Dictionary = {}  # id de evento -> evento armado


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


var _cfg_c: Dictionary = {}  # caché de la sección de leyes (los datos no se reemplazan durante la partida)


func _cfg() -> Dictionary:
	if _cfg_c.is_empty():
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes.get("agendas_elenco", {})
	return _cfg_c


func cargar(elenco: Variant) -> void:
	## Lee el elenco y suma al catálogo de eventos del motor uno por cada agenda con tipo conocido (sin sección en leyes, no suma nada).
	var _m: MotorTurno = _ref.get_ref()
	personajes = (elenco as Dictionary).get("personajes", []) if elenco is Dictionary else []
	_por_id.clear()
	_agendas.clear()
	_por_evento.clear()
	for p in personajes:
		_por_id[String(p["id"])] = p
	var cfg := _cfg()
	if cfg.is_empty() or not bool(cfg.get("activo", false)):
		return
	for p in personajes:
		var ag: Array = p["agenda"]
		for k in range(ag.size()):
			var t: Dictionary = cfg["tipos"].get(String(ag[k]["tipo"]), {})
			if t.is_empty():
				continue
			var evt := _evento(p, ag[k], t, "ag_%s_%d" % [String(p["id"]), k])
			_m.catalogo_eventos.append(evt)
			_por_evento[String(evt["id"])] = evt
			_agendas.append({"evento": String(evt["id"]), "pid": String(p["id"]), "tipo": String(ag[k]["tipo"])})


static func nombre_corto(nombre: String) -> String:
	## Nombre para los títulos: sin el segundo apellido (cuatro palabras o más, o tres sin tratamiento como «Don»).
	var pal := nombre.split(" ", false)
	if pal.size() >= 4 or (pal.size() == 3 and not ["Don", "Doña", "Padre", "Madre"].has(pal[0])):
		pal.remove_at(pal.size() - 1)
	return " ".join(pal)


func _evento(p: Dictionary, a: Dictionary, t: Dictionary, id: String) -> Dictionary:
	var cfg := _cfg()
	var esc := float(cfg["escala_competencia"]["base"]) + float(cfg["escala_competencia"]["por_punto"]) * float(p["competencia"])
	var ops: Array = []
	for o in t["opciones"]:
		var c: Dictionary = (o as Dictionary).duplicate(true)
		_escalar(c["efectos"], esc)
		if c.has("riesgo"):
			_escalar(c["riesgo"]["efectos"], esc)
		if c.has("diferido"):
			_escalar(c["diferido"]["efectos"], esc)
		ops.append(c)
	var ficha := {"id": String(p["id"]), "nombre": String(p["nombre"]), "rol": String(p["rol"]), "grupo": String(p["grupo"]), "retrato": p["retrato"]}
	return {"id": id, "tipo": "agenda", "dia_objetivo": null, "hora_etiqueta": String(cfg["hora"]), "peso_sorteo": 0.0,
			"titulo": String(t["titulo"]).replace("{nombre}", nombre_corto(String(p["nombre"]))),
			"descripcion": "%s. %s." % [String(p["rol"]), String(a["texto"]).trim_suffix(".")], "votacion": null, "efectos_base": [],
			"etapa": "gobierno", "fuente": "fuentes.json#ficticio_2026", "familia": "elenco", "fuera_ritmo": true, "opciones": ops,
			"actor": {"id": "el_" + String(p["id"]), "nombre": String(p["nombre"])}, "personaje": ficha, "situacion": String(t["situacion"])}


func _escalar(efectos: Array, esc: float) -> void:
	var r := float(_cfg()["redondeo_efectos"])
	for ef in efectos:
		ef["delta"] = snappedf(float(ef["delta"]) * esc, r)


func personaje(id: String) -> Dictionary:
	## Ficha de un personaje del elenco ampliado ({} si no existe).
	return _por_id.get(id, {})


func evento_de(evento_id: String) -> Dictionary:
	## Evento armado de una agenda ({} si el id no es de una agenda).
	return _por_evento.get(evento_id, {})


func agendas() -> Array[Dictionary]:
	## [{evento, pid, tipo, avance, umbral, disparada}] de todas las agendas (para la interfaz y las pruebas).
	var _m: MotorTurno = _ref.get_ref()
	var st := _st()
	var res: Array[Dictionary] = []
	for a in _agendas:
		var d := a.duplicate()
		d["avance"] = int(st["p"].get(a["evento"], 0))
		d["umbral"] = int(_cfg()["umbral"])
		d["disparada"] = _m.estado.eventos_ocurridos.has(a["evento"])
		res.append(d)
	return res


func _st() -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	if not _m.estado.extra.has("agendas"):
		_m.estado.extra["agendas"] = {"p": {}, "u": []}
	return _m.estado.extra["agendas"]


func _mult(t: Dictionary, pid: String) -> float:
	## Multiplicador del avance semanal: condiciones del tipo (indicador bajo o alto) y relación contigo.
	var _m: MotorTurno = _ref.get_ref()
	var x := 1.0
	for c in t["condiciones"]:
		var v := _m.estado.ind(String(c["ind"])) if c.has("ind") else _m.economia.valor(String(c["eco"]))
		if (c.has("bajo") and v < float(c["bajo"])) or (c.has("alto") and v > float(c["alto"])):
			x *= float(c["mult"])
	var r: Dictionary = _cfg()["relacion"]
	var rel := _m.eventos.relacion_actor("el_" + pid)
	if rel < float(r["bajo"]):
		x *= float(r["mult_bajo"])
	elif rel > float(r["alto"]):
		x *= float(r["mult_alto"])
	return x


func _avanzar(st: Dictionary) -> void:
	var _m: MotorTurno = _ref.get_ref()
	var cfg := _cfg()
	var fa: Dictionary = cfg["factor_ambicion"]
	var fl: Dictionary = cfg["factor_lealtad"]
	for a in _agendas:
		var id := String(a["evento"])
		if _m.estado.eventos_ocurridos.has(id):
			continue
		var p: Dictionary = _por_id[a["pid"]]
		var t: Dictionary = cfg["tipos"][a["tipo"]]
		if not st["p"].has(id):  # punto de partida distinto por agenda y semilla: no maduran todas a la vez
			st["p"][id] = Huella.fnv32("%d:agenda:%s" % [_m.estado.semilla, id]) % (int(cfg["avance_inicial_max"]) + 1)
		var f := (float(fa["base"]) + float(fa["por_punto"]) * float(p["ambicion"])) * (float(fl["base"]) + float(fl["por_punto"]) * float(p["lealtad"]))
		st["p"][id] = mini(int(cfg["tope_avance"]), int(st["p"][id]) + roundi(float(t["avance"]) * f * _mult(t, String(a["pid"]))))


func _cupo(st: Dictionary, ahora: int) -> bool:
	var cfg := _cfg()
	var en_ventana := 0
	for u in st["u"]:
		if ahora - int(u) < int(cfg["separacion_min"]):
			return false
		if ahora - int(u) < int(cfg["ventana_semanas"]):
			en_ventana += 1
	return en_ventana < int(cfg["max_por_ventana"])


func _reciente(pid: String, ahora: int) -> bool:
	## ¿El personaje ya tuvo un evento de agenda hace menos de separacion_personaje semanas?
	var oc: Dictionary = (_ref.get_ref() as MotorTurno).estado.eventos_ocurridos
	for a in _agendas:
		if a["pid"] == pid and oc.has(a["evento"]) and ahora - int(oc[a["evento"]]) < int(_cfg()["separacion_personaje"]):
			return true
	return false


func eventos_semana(ocurridos: Array) -> Array[Dictionary]:
	## Paso 2 del turno (después del director): avanza las agendas y, si hay cupo y ninguna otra decisión esta semana, dispara la más madura.
	var _m: MotorTurno = _ref.get_ref()
	var res: Array[Dictionary] = []
	var cfg := _cfg()
	if _agendas.is_empty() or _m.estado.etapa != "gobierno":
		return res
	var st := _st()
	_avanzar(st)
	var ahora := _m.eventos.semana_abs()
	if _m.estado.turno_actual <= int(cfg["semana_minima"]) or not _cupo(st, ahora):
		return res
	for e in ocurridos:
		if e.get("opciones", null) != null or e.get("votacion", null) != null:
			return res  # una decisión o votación por semana basta
	var mejor := ""
	var mejor_p := -1
	var mejor_h := 0
	for a in _agendas:
		var id := String(a["evento"])
		var p := int(st["p"].get(id, 0))
		if p < int(cfg["umbral"]) or _m.estado.eventos_ocurridos.has(id) or _reciente(String(a["pid"]), ahora):
			continue
		var h := Huella.fnv32("%d:%d:%s" % [_m.estado.semilla, ahora, id])  # desempate que rota entre semanas
		if p > mejor_p or (p == mejor_p and h > mejor_h):
			mejor = id
			mejor_p = p
			mejor_h = h
	if mejor == "":
		return res
	st["p"][mejor] = 0
	st["u"].append(ahora)
	while st["u"].size() > int(cfg["max_por_ventana"]):
		st["u"].remove_at(0)
	_m.estado.decisiones.erase(mejor)  # en un gobierno nuevo la agenda vuelve a empezar
	var evt: Dictionary = _por_evento[mejor]
	var r := _m.eventos.aplicar_evento(evt)
	r["personaje"] = evt["personaje"]
	r["linea"] = linea(String(evt["personaje"]["id"]), String(evt["situacion"]), mejor)
	res.append(r)
	return res


func linea(pid: String, situacion: String, sal: String = "") -> String:
	## Una línea del banco `situacion` del personaje, elegida con la semilla y `sal` (misma partida, misma línea). "" si no hay.
	var p := personaje(pid)
	if p.is_empty():
		return ""
	var banco: Array = p["lineas"].get(situacion, [])
	if banco.is_empty():
		return ""
	return String(banco[Huella.fnv32("%d:%s:%s:%s" % [(_ref.get_ref() as MotorTurno).estado.semilla, pid, situacion, sal]) % banco.size()])


func reaccion(evento_id: String, idx: int) -> Dictionary:
	## Lo que dice el personaje tras tu respuesta a su agenda: {quien, cargo, grupo, retrato, texto, emocion, gesto} ({} si no es una agenda).
	var evt := evento_de(evento_id)
	if evt.is_empty() or idx < 0 or idx >= (evt["opciones"] as Array).size():
		return {}
	var rel := int(evt["opciones"][idx].get("relacion", 0))
	var sit := "negociacion"
	for k in _cfg()["reaccion"]:
		if int(_cfg()["reaccion"][k]) == signi(rel):
			sit = String(k)
	var pj: Dictionary = evt["personaje"]
	return {"quien": pj["nombre"], "cargo": pj["rol"], "grupo": pj["grupo"], "retrato": pj["retrato"], "personaje": pj["id"],
			"texto": linea(String(pj["id"]), sit, "%s:%d" % [evento_id, idx]),
			"emocion": "feliz" if rel > 0 else ("preocupado" if rel < 0 else "neutral"), "gesto": "asentir" if rel > 0 else ("negar" if rel < 0 else "")}
