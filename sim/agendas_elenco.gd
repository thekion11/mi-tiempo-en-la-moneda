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
	_t_cfg = null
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


# Tablas fijas de las agendas para el paso semanal (por costo: cada operación cuenta en el turno). Se arman una vez, en la primera semana
# de gobierno (la dificultad ya ajustó la sección), en arreglos paralelos al orden de _agendas.
var _t_cfg: Variant = null  # sección con que se armaron las tablas
var _t_ev := PackedStringArray()  # id de evento de cada agenda
var _t_af := PackedFloat64Array()  # avance del tipo × factor de ambición y lealtad del personaje
var _t_tipo := PackedInt32Array()  # índice del tipo usado (orden de primera aparición)
var _t_rel := PackedStringArray()  # actor «el_<pid>» de cada agenda
var _t_emp := PackedByteArray()  # 1 si su tipo es de «empuje» (jefes de instituciones y delegados: salen por la fuente «estado» del cupo)
var _t_de_pid: Dictionary = {}  # pid -> PackedInt32Array con sus agendas
var _t_x := PackedFloat64Array()  # multiplicador de condiciones de cada tipo en la semana en curso
var _c_desde := PackedInt32Array()  # condiciones del tipo k: de _c_desde[k] a _c_desde[k + 1] (arreglos planos de abajo)
var _c_eco := PackedByteArray()  # 1 si la condición lee un indicador económico, 0 si un indicador del estado
var _c_clave := PackedStringArray()
var _c_bajo := PackedFloat64Array()  # -INF si la condición no tiene «bajo»
var _c_alto := PackedFloat64Array()  # INF si no tiene «alto»
var _c_mult := PackedFloat64Array()
var _t_crece := true  # avances y multiplicadores no negativos: una agenda en el tope no se mueve


func _tablas(cfg: Dictionary) -> void:
	if is_same(_t_cfg, cfg) and _t_af.size() == _agendas.size():
		return
	_t_cfg = cfg
	_nat_ag = 0  # la ruta nativa se vuelve a configurar con las tablas nuevas
	var fa: Dictionary = cfg["factor_ambicion"]
	var fl: Dictionary = cfg["factor_lealtad"]
	var tipos := {}
	var n := _agendas.size()
	_t_ev.resize(n)
	_t_af.resize(n)
	_t_tipo.resize(n)
	_t_rel.resize(n)
	_t_emp.resize(n)
	_t_de_pid.clear()
	for arr: Variant in [_c_desde, _c_eco, _c_clave, _c_bajo, _c_alto, _c_mult]:
		arr.clear()
	for i in range(n):
		var a: Dictionary = _agendas[i]
		var p: Dictionary = _por_id[a["pid"]]
		var t: Dictionary = cfg["tipos"][a["tipo"]]
		var f := (float(fa["base"]) + float(fa["por_punto"]) * float(p["ambicion"])) * (float(fl["base"]) + float(fl["por_punto"]) * float(p["lealtad"]))
		_t_ev[i] = String(a["evento"])
		_t_af[i] = float(t["avance"]) * f  # mismo orden de las multiplicaciones que avance × f × multiplicador
		if not tipos.has(a["tipo"]):
			tipos[a["tipo"]] = _c_desde.size()
			_c_desde.append(_c_clave.size())
			for c: Dictionary in t["condiciones"]:
				_c_eco.append(0 if c.has("ind") else 1)
				_c_clave.append(String(c["ind"]) if c.has("ind") else String(c["eco"]))
				_c_bajo.append(float(c["bajo"]) if c.has("bajo") else -INF)
				_c_alto.append(float(c["alto"]) if c.has("alto") else INF)
				_c_mult.append(float(c["mult"]))
		_t_tipo[i] = int(tipos[a["tipo"]])
		_t_emp[i] = 1 if bool(t.get("empuje", false)) else 0
		_t_rel[i] = "el_" + String(a["pid"])
		if not _t_de_pid.has(a["pid"]):
			_t_de_pid[a["pid"]] = PackedInt32Array()
		var v: PackedInt32Array = _t_de_pid[a["pid"]]
		v.append(i)
		_t_de_pid[a["pid"]] = v
	_t_x.resize(_c_desde.size())
	_c_desde.append(_c_clave.size())
	var r: Dictionary = cfg["relacion"]
	_t_crece = float(r["mult_bajo"]) >= 0.0 and float(r["mult_alto"]) >= 0.0
	for x in _t_af:
		_t_crece = _t_crece and x >= 0.0
	for x in _c_mult:
		_t_crece = _t_crece and x >= 0.0


var _vivas := PackedInt32Array()  # agendas bajo el tope (las del tope no se mueven); se rearma si cambia el diccionario de avances
var _vivas_de: Variant = null
var _t_gen := PackedInt32Array()  # semana (contador de llamadas) en que se calculó _t_x de cada tipo: se calcula solo si hace falta
var _gen := 0


func _avanzar(st: Dictionary) -> void:
	## Avance semanal de cada agenda aún no disparada: avance × factor del personaje × condiciones de su tipo (una vez por tipo y
	## semana) × relación contigo (indicador bajo o alto multiplica; la relación baja o alta también).
	var _m: MotorTurno = _ref.get_ref()
	var cfg := _cfg()
	_tablas(cfg)
	var e := _m.estado
	var pm: Dictionary = st["p"]
	if _nat_ag == 1 or (_nat_ag == 0 and _nativo(_m, cfg) != null):  # = lo de abajo, en C++ (la lista de vivas vive allá)
		var rearmar := not is_same(_vivas_de, pm)
		_vivas_de = pm
		_m.eventos.nat.avanzar(pm, e.eventos_ocurridos, e.indicadores, e.semilla, rearmar, _m.eventos.rel, _m.economia)
		return
	var tope := int(cfg["tope_avance"])
	if not is_same(_vivas_de, pm):
		_vivas_de = pm
		_vivas.clear()
		for i in range(_t_ev.size()):
			if _t_af[i] != 0.0 and (not _t_crece or int(pm.get(_t_ev[i], -1)) < tope):  # las de «empuje» (avance 0) solo se mueven con empujar
				_vivas.append(i)
	if _vivas.is_empty():
		return
	_gen += 1
	if _t_gen.size() != _t_x.size():
		_t_gen.resize(_t_x.size())
		_t_gen.fill(0)
	var r: Dictionary = cfg["relacion"]
	var r_bajo := float(r["bajo"])
	var r_alto := float(r["alto"])
	var m_bajo := float(r["mult_bajo"])
	var m_alto := float(r["mult_alto"])
	var rel := _m.eventos.rel.mapa()  # una vez por semana: las decisiones no cambian mientras avanzan las agendas
	var rel_base := _m.eventos.rel.base()
	var ind := e.indicadores
	var eco: Variant = null
	var oc := e.eventos_ocurridos
	var ini_max := int(cfg["avance_inicial_max"]) + 1
	var llegan := 0
	for i in _vivas:
		var id := _t_ev[i]
		if oc.has(id):
			continue
		var actual: Variant = pm.get(id)
		if actual == null:  # punto de partida distinto por agenda y semilla: no maduran todas a la vez
			actual = Huella.fnv32("%d:agenda:%s" % [e.semilla, id]) % ini_max
		var k := _t_tipo[i]
		if _t_gen[k] != _gen:
			_t_gen[k] = _gen
			var x0 := 1.0
			for j in range(_c_desde[k], _c_desde[k + 1]):
				if _c_eco[j] == 1 and eco == null:
					eco = _m.economia.valores()
				var v := float((eco if _c_eco[j] == 1 else ind).get(_c_clave[j], 0.0))
				if v < _c_bajo[j] or v > _c_alto[j]:
					x0 *= _c_mult[j]
			_t_x[k] = x0
		var x := _t_x[k]
		var rv := float(rel.get(_t_rel[i], rel_base))
		if rv < r_bajo:
			x *= m_bajo
		elif rv > r_alto:
			x *= m_alto
		var nuevo := mini(tope, int(actual) + roundi(_t_af[i] * x))
		pm[id] = nuevo
		if nuevo >= tope:
			llegan += 1
	if llegan > 0 and _t_crece:  # las que llegaron al tope salen de la lista
		var quedan := PackedInt32Array()
		for i in _vivas:
			if int(pm.get(_t_ev[i], -1)) < tope:
				quedan.append(i)
		_vivas = quedan


var _nat_ag := 0  # NucleoEventos con las tablas de las agendas: 0 sin configurar, 1 listo, -1 ruta GDScript


func _nativo(_m: MotorTurno, cfg: Dictionary) -> Object:
	if _nat_ag == 0:
		var pids := PackedStringArray()
		for a in _agendas:
			pids.append(String(a["pid"]))
		var t := {"ev": _t_ev, "af": _t_af, "tipo": _t_tipo, "rel": _t_rel, "pid": pids, "emp": _t_emp, "c_desde": _c_desde, "c_eco": _c_eco,
				"c_clave": _c_clave, "c_bajo": _c_bajo, "c_alto": _c_alto, "c_mult": _c_mult, "crece": _t_crece}
		_nat_ag = 1 if _m.eventos.nativo() != null and bool(_m.eventos.nat.configurar_agendas(t, cfg)) else -1
		if _nat_ag == 1:
			_vivas_de = null  # la lista de vivas de C++ empieza vacía: se rearma en la primera llamada
	return _m.eventos.nat if _nat_ag == 1 else null


func _cupo(st: Dictionary, ahora: int, clave: String) -> bool:
	var cfg := _cfg()
	var en_ventana := 0
	for u in st.get(clave, []):
		if ahora - int(u) < int(cfg["separacion_min"]):
			return false
		if ahora - int(u) < int(cfg["ventana_semanas"]):
			en_ventana += 1
	return en_ventana < int(cfg["max_por_ventana"])


func _reciente(pid: String, ahora: int) -> bool:
	## ¿El personaje ya tuvo un evento de agenda hace menos de separacion_personaje semanas?
	var oc: Dictionary = (_ref.get_ref() as MotorTurno).estado.eventos_ocurridos
	var sep := int(_cfg()["separacion_personaje"])
	for i in _t_de_pid[pid]:
		var ev: String = _agendas[i]["evento"]
		if oc.has(ev) and ahora - int(oc[ev]) < sep:
			return true
	return false


func eventos_semana(ocurridos: Array) -> Array[Dictionary]:
	## Avanza las agendas y, si hay cupo y ninguna otra decisión esta semana, dispara la más madura (avanzar + disparar).
	avanzar()
	return disparar(ocurridos)


func avanzar() -> void:
	## Cada semana de gobierno (sim/ritmo_eventos.gd la llama aunque esa semana no haya cupo): avanza las agendas aún no disparadas.
	if not _agendas.is_empty() and (_ref.get_ref() as MotorTurno).estado.etapa == "gobierno":
		_avanzar(_st())


func disparar(ocurridos: Array, empuje := false) -> Array[Dictionary]:
	## Con el cupo de la semana (sim/ritmo_eventos.gd): si hay cupo propio y ninguna otra decisión esta semana, dispara la agenda más madura.
	## `empuje`: solo las agendas de tipos con «empuje» (fuente «estado» del cupo, con su propia ventana); si no, solo las demás.
	var _m: MotorTurno = _ref.get_ref()
	var res: Array[Dictionary] = []
	var cfg := _cfg()
	if _agendas.is_empty() or _m.estado.etapa != "gobierno":
		return res
	var st := _st()
	var ahora := _m.eventos.semana_abs()
	var clave_u := "ue" if empuje else "u"
	_tablas(cfg)
	if _m.estado.turno_actual <= int(cfg["semana_minima"]) or not _cupo(st, ahora, clave_u):
		return res
	for e in ocurridos:
		if e.get("opciones", null) != null or e.get("votacion", null) != null:
			return res  # una decisión o votación por semana basta
	var mejor := ""
	var mejor_p := -1
	var mejor_n := 0  # veces que ya apareció su personaje en la partida: entre agendas igual de maduras gana quien menos ha aparecido
	var mejor_h := -1  # desempate final (se calcula solo si hay empate en avance y apariciones)
	var umbral := int(cfg["umbral"])
	var pm: Dictionary = st["p"]
	var veces: Dictionary = st.get("n", {})
	var oc := _m.estado.eventos_ocurridos
	var pre := -1  # prefijo «semilla:semana:» del desempate (FNV-1a en GDScript recorre cada byte)
	var por_nat := _nat_ag == 1 and is_same(_vivas_de, pm)
	if por_nat:  # = el recorrido de abajo, en C++ (con el avance que guarda avanzar)
		var k: int = _m.eventos.nat.elegir_agenda(pm, oc, veces, _m.estado.semilla, ahora, empuje, umbral, int(cfg["separacion_personaje"]))
		mejor = _t_ev[k] if k >= 0 else ""
	for i in range(0 if por_nat else _t_ev.size()):
		var id := _t_ev[i]
		var p := int(pm.get(id, 0))
		if p < umbral or p < mejor_p or oc.has(id) or _t_emp[i] != int(empuje):
			continue
		var pid := String(_agendas[i]["pid"])
		var n := int(veces.get(pid, 0))
		if p == mejor_p and n > mejor_n:
			continue
		if _reciente(pid, ahora):
			continue
		if p > mejor_p or n < mejor_n:
			mejor = id
			mejor_p = p
			mejor_n = n
			mejor_h = -1
			continue
		if pre < 0:
			pre = Huella.fnv32("%d:%d:" % [_m.estado.semilla, ahora])
		if mejor_h < 0:
			mejor_h = Huella.mezcla32(Huella.fnv32_mas(pre, mejor))
		var h := Huella.mezcla32(Huella.fnv32_mas(pre, id))  # desempate que rota entre semanas; mezclado para que ninguna agenda quede siempre atrás
		if h > mejor_h:
			mejor = id
			mejor_h = h
	if mejor == "":
		return res
	pm[mejor] = 0
	var pid_m := String(_por_evento[mejor]["personaje"]["id"])
	veces[pid_m] = int(veces.get(pid_m, 0)) + 1
	st["n"] = veces
	_vivas_de = null  # vuelve a avanzar desde cero: se rearma la lista de agendas bajo el tope
	if not st.has(clave_u):
		st[clave_u] = []
	st[clave_u].append(ahora)
	while st[clave_u].size() > int(cfg["max_por_ventana"]):
		st[clave_u].remove_at(0)
	_m.estado.decisiones.erase(mejor)  # en un gobierno nuevo la agenda vuelve a empezar
	var evt: Dictionary = _por_evento[mejor]
	var r := _m.eventos.aplicar_evento(evt)
	r["personaje"] = evt["personaje"]
	r["linea"] = linea(String(evt["personaje"]["id"]), String(evt["situacion"]), mejor)
	res.append(r)
	return res


func empujar(pid: String, tipo: String, puntos: int) -> bool:
	## Suma `puntos` al avance de la agenda `tipo` del personaje (tipos con «empuje», avance 0: los mueven AutoridadesEstado y
	## DelegadosPresidenciales según lo que pasa en la partida). false si no la tiene o ya disparó en este gobierno.
	var _m: MotorTurno = _ref.get_ref()
	var e := _m.estado
	for a in _agendas:
		if a["pid"] == pid and a["tipo"] == tipo:
			var id := String(a["evento"])
			if e.eventos_ocurridos.has(id) or e.etapa != "gobierno":
				return false
			var pm: Dictionary = _st()["p"]
			var actual: Variant = pm.get(id)
			if actual == null:  # el mismo punto de partida que en _avanzar
				actual = Huella.fnv32("%d:agenda:%s" % [e.semilla, id]) % (int(_cfg()["avance_inicial_max"]) + 1)
			pm[id] = mini(int(_cfg()["tope_avance"]), int(actual) + puntos)
			if _nat_ag == 1 and float(_cfg()["tipos"][tipo].get("avance", 0)) != 0.0:
				_vivas_de = null  # C++ guarda el avance de las agendas que avanzan solas: se vuelve a leer
			return true
	return false


func linea(pid: String, situacion: String, sal: String = "") -> String:
	## Una línea del banco `situacion` del personaje, elegida con la semilla y `sal` (misma partida, misma línea). "" si no hay.
	var p := personaje(pid)
	if p.is_empty():
		return ""
	var banco: Array = p["lineas"].get(situacion, p["lineas"].get("saludo", []))  # sin ese banco (jefes de instituciones), el saludo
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
