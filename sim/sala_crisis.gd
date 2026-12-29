class_name SalaCrisis
extends RefCounted
## Sala de crisis: las primeras horas (idea 3 del dueño, 15-dic-2026: «crisis inspiradas en hechos reales —terremotos, incendios, pandemia,
## estallido social— donde las primeras horas pesan mucho»). Cuatro tipos novelizados (leyes.json › sala_crisis › tipos; hechos reales con
## fuente en data/fuentes.json, nombres y cifras del juego ficticios). Cada semana de gobierno, desde primera_semana, pasado el enfriamiento y
## bajo max_por_gobierno, una crisis estalla con prob_semana (sorteo con la semilla y la semana, sin el azar del motor) entre los tipos posibles
## (época «desde»/«hasta», meses y condición). Al estallar: golpe inmediato, choque económico y una carta para responder sube al mazo
## (hechos_cartas); el aviso va como evento urgente del ritmo compartido (gasta fichas). Luego, cuatro decisiones en horas (H+1, H+6,
## H+24, H+72): los efectos de cada opción se multiplican por peso_hora de su etapa (las primeras pesan más), algunas dejan un eco
## semanal, marcas que abren otras opciones (requiere), cambios en la relación del gobernador de la zona y hechos en el ministro a cargo (crisis_bien o crisis_mal). Lo que no se
## decide esa semana se resuelve solo al amanecer siguiente con la opción por defecto y el costo sin_conduccion. balance_semanas después llega
## un aviso con el balance según el puntaje (suma de calidad × peso). Cada decisión es una entrada «ext» (módulo «sala»).
## Estado: estado.extra["sala"] = {c: ciclo, n: crisis del gobierno, ult: semana de la última, act: {tipo, sem, etapa, dec: [índices],
## marcas: {marca: true}, pts, auto}, eco: [[indicador, delta, hasta]], bal: {tipo, sem, pts}, hist: [{tipo, sem, pts, auto}]}.

const MODULO := "sala"
const _NADA := {}
const _SIN_EVENTOS: Array[Dictionary] = []

var _ref: WeakRef
var _cfg_c: Dictionary = {}
var _epoca_c: Array = [null, false]  # [escenario, ¿de época?]: EpocaModos.de_epoca recorre el índice, se consulta una vez por escenario


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func cfg() -> Dictionary:
	## Sección leyes.json › sala_crisis ({} si no existe: el módulo queda apagado).
	if _cfg_c.is_empty():
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes.get("sala_crisis", _NADA)
	return _cfg_c


func activo() -> bool:
	## ¿Hay sala de crisis en esta partida (sección presente y activa)?
	return bool(cfg().get("activo", false))


func _st() -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var s: Variant = _m.estado.extra.get(MODULO)
	if s == null or int(s["c"]) != _m.estado.ciclo:
		var hist: Array = s["hist"] if s != null else []
		s = {"c": _m.estado.ciclo, "n": 0, "ult": -1000, "act": {}, "eco": [], "bal": {}, "hist": hist}
		_m.estado.extra[MODULO] = s
	return s


func estado() -> Dictionary:
	## Estado del módulo (solo lectura; {} si nunca hubo crisis).
	return (_ref.get_ref() as MotorTurno).estado.extra.get(MODULO, _NADA)


func tipo(id: String) -> Dictionary:
	## Datos de un tipo de crisis ({} si no existe).
	return cfg().get("tipos", _NADA).get(id, _NADA)


func fecha_semana() -> String:
	## Fecha ISO (AAAA-MM-DD) del primer día de la semana en curso, con el calendario de la partida (el de la época en un escenario histórico).
	return Time.get_date_string_from_unix_time((_ref.get_ref() as MotorTurno).mod.ley_presupuestos.dia_semana())


func vigente(t: String, fecha: String = "") -> bool:
	## ¿Cabe el tipo `t` en `fecha` (la de esta semana si va vacía)? Entre su «desde» y su «hasta» (leyes.json › sala_crisis › nota_epoca):
	## una crisis que nombra lo que aún no existía no estalla en un gobierno de otra época.
	return cabe(tipo(t), fecha if fecha != "" else fecha_semana())


static func cabe(c: Dictionary, fecha: String) -> bool:
	## ¿Cabe el tipo de crisis `c` (sus datos) en `fecha` (ISO)? Entre su «desde» y su «hasta», ambos incluidos; {} nunca cabe.
	return not c.is_empty() and fecha >= String(c.get("desde", "")) and (not c.has("hasta") or fecha <= String(c["hasta"]))


static func equivalente(cfg_sala: Dictionary, t: String, fecha: String) -> String:
	## El tipo `t` si cabe en `fecha`; si no, el primero de su «familia» que quepa (un terremoto de 1835 por el de hoy) o, sin ninguno, el
	## primero que quepa en el orden. "" si ninguno cabe. Para la crisis programada del desafío en un gobierno de época.
	var tipos: Dictionary = cfg_sala.get("tipos", _NADA)
	if cabe(tipos.get(t, _NADA), fecha):
		return t
	var fam := String((tipos.get(t, _NADA) as Dictionary).get("familia", ""))
	var primero := ""
	for x in cfg_sala.get("orden", []):
		var c: Dictionary = tipos.get(String(x), _NADA)
		if not cabe(c, fecha):
			continue
		if fam != "" and String(c.get("familia", "")) == fam:
			return String(x)
		if primero == "":
			primero = String(x)
	return primero


func persona(id: String, fecha: String = "") -> Dictionary:
	## Persona de la sala con el cargo que tenía en `fecha` (la semana en curso si va vacía): si trae «antes» (de lo más antiguo a lo más
	## nuevo) y la fecha cae hasta ese «hasta», el cargo con el nombre de la institución de entonces (ONEMI antes de SENAPRED).
	var p: Dictionary = cfg().get("personas", _NADA).get(id, _NADA)
	var antes: Array = p.get("antes", [])
	if antes.is_empty():
		return p
	var f := fecha if fecha != "" else fecha_semana()
	for a in antes:
		if f <= String(a["hasta"]):
			var q := p.duplicate()
			q["cargo"] = String(a["cargo"])
			return q
	return p


func cargo_gob(fecha: String = "") -> String:
	## Cargo de quien encabeza la región de la crisis en `fecha` (la semana en curso si va vacía), según sala_crisis › gob_antes: antes
	## de que asumieran los gobernadores regionales electos (14-jul-2021) era el intendente regional. "" si rige el de hoy.
	var f := fecha if fecha != "" else fecha_semana()
	for a in cfg().get("gob_antes", []):
		if f <= String(a["hasta"]):
			return String(a["cargo"])
	return ""


func pendiente() -> Dictionary:
	## Crisis en curso con decisiones por tomar esta semana: {tipo, sem, etapa, dec, marcas, pts} o {}.
	var s := estado()
	if s.is_empty() or (s["act"] as Dictionary).is_empty():
		return _NADA
	return s["act"]


func ultima() -> Dictionary:
	## Última crisis cerrada: {tipo, sem, pts, auto, dec} o {}.
	var s := estado()
	if s.is_empty() or (s["hist"] as Array).is_empty():
		return _NADA
	return (s["hist"] as Array)[-1]


func region_de(t: String) -> String:
	## Región principal de un tipo de crisis (la del gobernador que habla).
	return String(tipo(t).get("region", ""))


func opciones_etapa(t: String, etapa: int, marcas: Dictionary) -> Array[Dictionary]:
	## Opciones de una etapa con su índice en los datos (`idx`) y si están disponibles (las que piden una marca que no tienes no lo están).
	var res: Array[Dictionary] = []
	var ops: Array = tipo(t)["etapas"][etapa]["opciones"]
	for i in range(ops.size()):
		var o: Dictionary = ops[i]
		var x := o.duplicate()
		x["idx"] = i
		x["disponible"] = not o.has("requiere") or marcas.has(String(o["requiere"]))
		res.append(x)
	return res


func peso(etapa: int) -> float:
	## Cuánto pesan los efectos de una decisión en esa etapa (peso_hora: las primeras horas pesan más).
	var p: Array = cfg()["peso_hora"]
	return float(p[clampi(etapa, 0, p.size() - 1)])


# ---------------------------------------------------------------- acciones del jugador
func verificar(accion: String, a: String, b: String) -> Dictionary:
	## ¿Se puede? «decidir» (a = etapa en curso, b = índice de la opción) o «forzar» (a = tipo: abre una crisis ya, para pruebas y trucos).
	var _m: MotorTurno = _ref.get_ref()
	if not activo() or _m.estado.etapa != "gobierno":
		return {"ok": false, "razon": "sala_fuera_de_etapa"}
	if accion == "forzar":
		if tipo(a).is_empty():
			return {"ok": false, "razon": "sala_tipo_invalido"}
		return {"ok": true} if pendiente().is_empty() else {"ok": false, "razon": "sala_en_curso"}
	if accion != "decidir":
		return {"ok": false, "razon": "sala_accion_invalida"}
	var act := pendiente()
	if act.is_empty():
		return {"ok": false, "razon": "sala_sin_crisis"}
	if not a.is_valid_int() or int(a) != int(act["etapa"]) or not b.is_valid_int():
		return {"ok": false, "razon": "sala_etapa_invalida"}
	var ops: Array = tipo(String(act["tipo"]))["etapas"][int(act["etapa"])]["opciones"]
	var i := int(b)
	if i < 0 or i >= ops.size():
		return {"ok": false, "razon": "opcion_invalida"}
	if (ops[i] as Dictionary).has("requiere") and not (act["marcas"] as Dictionary).has(String(ops[i]["requiere"])):
		return {"ok": false, "razon": "sala_requiere"}
	return {"ok": true}


func decidir(idx: int) -> Dictionary:
	## Decide la etapa en curso con la opción `idx` (índice en los datos). {ok, etapa, opcion, efectos, reaccion, cerrada} o {ok:false, razon}.
	var act := pendiente()
	var e := str(int(act.get("etapa", -1)))
	var v := verificar("decidir", e, str(idx))
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": MODULO, "accion": "decidir", "a": e, "b": str(idx)})
	return _decidir(idx, false)


func forzar(t: String) -> Dictionary:
	## Abre ya una crisis del tipo `t` (consola de trucos y pruebas); queda en el guardado como entrada «ext».
	var v := verificar("forzar", t, "")
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": MODULO, "accion": "forzar", "a": t, "b": ""})
	_abrir(t)
	_st()["act"]["anunciada"] = true  # se abre ahora mismo en pantalla: no vuelve como aviso
	return {"ok": true, "tipo": t}


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo sala.
	var acc := String(ent["accion"])
	if not bool(verificar(acc, String(ent["a"]), String(ent["b"]))["ok"]):
		return
	if acc == "forzar":
		_abrir(String(ent["a"]))
		_st()["act"]["anunciada"] = true
	else:
		_decidir(int(ent["b"]), false)


# ---------------------------------------------------------------- motor
func _abrir(t: String) -> void:
	var _m: MotorTurno = _ref.get_ref()
	var s := _st()
	var c := tipo(t)
	var sem := _m.eventos.semana_abs()
	s["act"] = {"tipo": t, "sem": sem, "etapa": 0, "dec": [], "marcas": {}, "pts": 0.0, "anunciada": false}
	s["n"] = int(s["n"]) + 1
	s["ult"] = sem
	_m.fx.causa_en_curso = String(c["titulo"])
	for ef in c["inmediato"]:
		_m.fx.aplicar_efecto({"ind": ef["ind"], "delta": float(ef["delta"]), "alcance": "nacional"} if String(ef["ind"]) == "aprobacion" else ef, 1.0, "")
	_m.economia.ajustar(c.get("economia", _NADA))
	var sec: Dictionary = cfg().get("secuela", _NADA)  # §R7: toda crisis deja una secuela semanal, aunque se maneje bien
	if not sec.is_empty():
		(s["eco"] as Array).append([String(sec["ind"]), float(sec["delta"]) * float(_m.mod.exigencia.regla("crisis_golpe_mult", 1.0)), sem + int(sec["semanas"])])
	_m.estado.registrar_accion("sala_crisis", {"tipo": t, "fase": "inicio"}, true)


func _decidir(idx: int, auto: bool) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var s := _st()
	var act: Dictionary = s["act"]
	if act.is_empty():
		return {"ok": false, "razon": "sin_crisis"}  # §R7: el cierre de un periodo pudo vaciar la sala
	var t := String(act["tipo"])
	var c := tipo(t)
	var etapa := int(act["etapa"])
	var o: Dictionary = c["etapas"][etapa]["opciones"][idx]
	var w := peso(etapa)
	var reg := region_de(t)
	_m.fx.causa_en_curso = "tu decisión en la sala de crisis (%s)" % String(cfg()["horas"][etapa])
	var hechos: Array = []
	for ef in o["efectos"]:
		var e2 := {"ind": ef["ind"], "delta": float(ef["delta"]) * w}
		if String(ef["ind"]) == "aprobacion":
			e2["alcance"] = "nacional"
		_m.fx.aplicar_efecto(e2, 1.0, reg)
		hechos.append(e2)
	if o.has("eco"):
		(s["eco"] as Array).append([String(o["eco"]["ind"]), float(o["eco"]["delta"]), _m.eventos.semana_abs() + int(o["eco"]["semanas"])])
	if o.has("oculto"):  # §R12: costo que no se ve al decidir y llega «desde» semanas después (la opción tentadora se paga tarde)
		var oc: Dictionary = o["oculto"]
		var ini := _m.eventos.semana_abs() + int(oc["desde"])
		(s["eco"] as Array).append([String(oc["ind"]), float(oc["delta"]) * float(_m.mod.exigencia.regla("crisis_golpe_mult", 1.0)), ini + int(oc["semanas"]), ini])
	if o.has("marca"):
		act["marcas"][String(o["marca"])] = true
	var cal := int(o.get("calidad", 0))
	act["pts"] = float(act["pts"]) + float(cal) * w
	(act["dec"] as Array).append(idx)
	if o.has("ministro") and cal != 0:
		var mid := _m.gabinete.de_ministerio(String(o["ministro"]))
		if mid != "":
			_m.mod.profundidad.hecho(mid, String(cfg()["hecho_bien"] if cal > 0 else cfg()["hecho_mal"]), String(c["nombre"]))
	if o.has("gob"):
		_gobernador(reg, float(o["gob"]))
	_m.estado.registrar_accion("sala_crisis", {"tipo": t, "fase": "decision", "etapa": etapa, "opcion": String(o["id"]), "auto": auto}, true)
	act["etapa"] = etapa + 1
	var cerrada := int(act["etapa"]) >= (c["etapas"] as Array).size()
	if cerrada:
		_cerrar(auto)
	return {"ok": true, "etapa": etapa, "opcion": String(o["id"]), "efectos": hechos, "reaccion": o.get("reaccion", _NADA), "cerrada": cerrada}


func _gobernador(reg: String, delta: float) -> void:
	## Cambia la relación del gobernador de la región (y la declara si el cambio es grande). Sin voces regionales no hace nada.
	var _m: MotorTurno = _ref.get_ref()
	var voz := _m.mod.voz
	var vs := voz.st()
	var i: int = voz.idx.get(reg, -1)
	if vs.is_empty() or i < 0:
		return
	vs["g"][i] = clampf(float(vs["g"][i]) + delta, 0.0, 100.0)
	if absf(delta) >= float(cfg()["declaracion_min"]):
		vs["rd"][i] = vs["g"][i]
		voz.eventos.anotar(vs, i, String(voz.gobernador(i)["id"]), "apoyo" if delta > 0.0 else "critica", _m.eventos.semana_abs())


func _cerrar(auto: bool) -> void:
	var _m: MotorTurno = _ref.get_ref()
	var s := _st()
	var act: Dictionary = s["act"]
	var pts := float(act["pts"])
	var b: Dictionary = cfg()["balance"]
	if auto:
		for ef in cfg()["sin_conduccion"]:
			_m.fx.sumar_ind(String(ef["ind"]), float(ef["delta"]), String(cfg()["sin_respuesta"]))
	var interior := _m.gabinete.de_ministerio("min_interior")
	if interior != "" and (pts >= float(b["bueno"]) or pts <= float(b["malo"])):
		_m.mod.profundidad.hecho(interior, String(cfg()["hecho_bien"] if pts >= float(b["bueno"]) else cfg()["hecho_mal"]), String(tipo(String(act["tipo"]))["nombre"]))
	_resultado(_m, s, "bueno" if pts >= float(b["bueno"]) else ("malo" if pts <= float(b["malo"]) else "medio"))
	var fila := {"tipo": act["tipo"], "sem": act["sem"], "pts": pts, "auto": auto, "dec": act["dec"]}
	(s["hist"] as Array).append(fila)
	s["bal"] = {"tipo": act["tipo"], "sem": _m.eventos.semana_abs() + int(cfg()["balance_semanas"]), "pts": pts}
	s["act"] = {}
	_m.estado.registrar_accion("sala_crisis", {"tipo": fila["tipo"], "fase": "cierre", "pts": pts, "auto": auto}, true)


func _resultado(_m: MotorTurno, s: Dictionary, clave: String) -> void:
	## §R7: el país juzga cómo se manejó la crisis (sala_crisis › resultado): bien suma algo; mal cuesta caro y deja un eco largo que puede
	## tumbar a un gobierno débil. La dificultad agranda los golpes (regla «crisis_golpe_mult»).
	var r: Dictionary = cfg().get("resultado", _NADA).get(clave, _NADA)
	if r.is_empty():
		return
	var mult := float(_m.mod.exigencia.regla("crisis_golpe_mult", 1.0))
	var texto := String(cfg()["resultado"]["texto_motivo"])
	for ef in r.get("efectos", []):
		_m.fx.sumar_ind(String(ef["ind"]), float(ef["delta"]) * (mult if float(ef["delta"]) < 0.0 else 1.0), texto)
	if r.has("eco"):
		(s["eco"] as Array).append([String(r["eco"]["ind"]), float(r["eco"]["delta"]) * mult, _m.eventos.semana_abs() + int(r["eco"]["semanas"])])


func amanecer() -> void:
	## Paso semanal (gobierno): resuelve sola la crisis de la semana pasada si quedó a medias, aplica los ecos y sortea si estalla una nueva.
	var _m: MotorTurno = _ref.get_ref()
	var e := _m.estado
	if e.etapa != "gobierno" or not activo():
		return
	var sem := e.dias_carrera / e.dias_por_turno + e.turno_actual  # = semana_abs()
	var s: Variant = e.extra.get(MODULO)
	if s != null and int(s["c"]) == e.ciclo:
		if not (s["act"] as Dictionary).is_empty() and int(s["act"]["sem"]) < sem:
			while not (_st()["act"] as Dictionary).is_empty():  # nadie decidió: cada etapa toma su opción por defecto (§R7: se relee, el cierre puede abrir otro periodo)
				var t := String(_st()["act"]["tipo"])
				_decidir(int(tipo(t)["etapas"][int(_st()["act"]["etapa"])]["defecto"]), true)
		var eco: Array = s["eco"]
		if not eco.is_empty():
			for i in range(eco.size() - 1, -1, -1):
				var x: Array = eco[i]
				if sem > int(x[2]):
					eco.remove_at(i)
				elif x.size() < 4 or sem >= int(x[3]):  # §R12: el costo oculto espera hasta su semana de inicio
					_m.fx.sumar_ind(String(x[0]), float(x[1]))
		if not (s["act"] as Dictionary).is_empty() or sem - int(s["ult"]) < int(cfg()["enfriamiento_semanas"]) or int(s["n"]) >= int(_m.mod.exigencia.regla("crisis_max", cfg()["max_por_gobierno"])):
			return
	var prog := DesafioSemanal.crisis_programada(_m.estado.partido)
	if not prog.is_empty() and _m.estado.ciclo == 1:  # desafío de la semana (v2): la misma crisis, en la misma semana, para todos; ninguna al azar
		if _m.estado.turno_actual == int(prog["semana"]):
			var tp := equivalente(cfg(), String(prog["tipo"]), fecha_semana())  # en un gobierno de época, una de su familia que quepa
			if tp != "":
				_abrir(tp)
		return
	if _m.estado.turno_actual < int(cfg()["primera_semana"]):
		return
	var h := Huella.mezcla32(Huella.mezcla32(_m.estado.semilla) ^ sem)  # la semana absoluta ya distingue los gobiernos de la carrera
	if float(h % 10000) / 10000.0 >= float(cfg()["prob_semana"]) * float(_m.mod.exigencia.regla("crisis_prob_mult", 1.0)) and not _garantizada(_m, s):
		return
	var t2 := _elegir(h >> 16)
	if t2 != "":
		_abrir(t2)


func _garantizada(_m: MotorTurno, s: Variant) -> bool:
	## §R7: crisis seguras. Si el gobierno lleva menos de garantia.min crisis (o la regla «crisis_min» de la dificultad) y ya pasó
	## desde_semana + n × espacio, la crisis estalla esta semana aunque el sorteo no la diera (sigue respetando meses y condición).
	var g: Dictionary = cfg().get("garantia", _NADA)
	if g.is_empty():
		return false
	var n := int(s["n"]) if s != null and int(s["c"]) == _m.estado.ciclo else 0
	return n < int(_m.mod.exigencia.regla("crisis_min", g["min"])) and _m.estado.turno_actual >= int(g["desde_semana"]) + n * int(g["espacio"])


func _elegir(h: int) -> String:
	## Tipo de crisis entre los posibles hoy (época, meses y condición), con su peso. "" si ninguno cabe: esa semana no estalla ninguna.
	var _m: MotorTurno = _ref.get_ref()
	var hoy := fecha_semana()
	var mes := hoy.substr(5, 2).to_int()
	var cands: Array = []
	var total := 0.0
	var vistos := {}  # en un gobierno de época ninguna crisis se repite (Repaso conjunto, 28-dic-2026); en la partida de hoy, solo las de otra época
	var esc: Variant = _m.estado.partido.get("escenario")
	if not is_same(_epoca_c[0], esc):
		_epoca_c = [esc, EpocaModos.de_epoca(esc)]
	var inicio := _m.eventos.semana_abs() - _m.estado.turno_actual  # la semana 1 del gobierno es inicio + 1
	for f in _st()["hist"]:
		if int(f["sem"]) > inicio:
			vistos[String(f["tipo"])] = true
	_m.eventos._indice()
	for t in cfg()["orden"]:
		if not vigente(String(t), hoy):
			continue
		var c := tipo(String(t))
		if vistos.has(String(t)) and (bool(_epoca_c[1]) or c.has("hasta")):
			continue
		if _m.estado.ciclo == 1 and (c.get("lo_cubren", []) as Array).any(func(id: String) -> bool: return _m.eventos._por_id.has("esc_" + id)):
			continue  # el primer periodo ya trae ese hecho real (Chillán 1939, Valdivia 1960…); sus eventos no vuelven en el segundo
		var meses: Array = c.get("meses", [])
		if not meses.is_empty() and not meses.has(mes):
			continue
		var cond: Dictionary = c.get("condicion", _NADA)
		if cond.has("aprobacion_max") and _m.estado.ind("aprobacion") > float(cond["aprobacion_max"]):
			continue
		cands.append(t)
		total += float(c["peso"])
	if cands.is_empty():
		return ""
	var x := float(h % 10000) / 10000.0 * total
	for t in cands:
		x -= float(tipo(String(t))["peso"])
		if x < 0.0:
			return String(t)
	return String(cands[-1])


func eventos_semana() -> Array[Dictionary]:
	## Aviso de la crisis que estalló esta semana (urgente, de pantalla) y, a su tiempo, el aviso breve del balance.
	var s := estado()
	if s.is_empty() or ((s["act"] as Dictionary).is_empty() and (s["bal"] as Dictionary).is_empty()):
		return _SIN_EVENTOS  # la gran mayoría de las semanas: sin armar arreglos nuevos
	var res: Array[Dictionary] = []
	var _m: MotorTurno = _ref.get_ref()
	var act: Dictionary = s["act"]
	if not act.is_empty() and not bool(act.get("anunciada", true)):
		act["anunciada"] = true
		var c := tipo(String(act["tipo"]))
		var ev := {"id": "sala_%s_%d" % [String(act["tipo"]), int(act["sem"])], "titulo": String(c["titulo"]), "descripcion": String(c["descripcion"]),
			"hora": String(c["hora_inicio"]), "votacion": null, "efectos": c["inmediato"], "menor": false, "sala_crisis": String(act["tipo"]), "region": region_de(String(act["tipo"]))}
		_m.mazo.por_hecho(ev)  # una carta para responder sube al mazo (leyes.json › hechos_cartas)
		res.append(ev)
	var bal: Dictionary = s["bal"]
	if not bal.is_empty() and int(bal["sem"]) <= _m.eventos.semana_abs():
		s["bal"] = {}
		var tb: Dictionary = cfg()["textos_balance"]
		var b: Dictionary = cfg()["balance"]
		var pts := float(bal["pts"])
		var clave := "bueno" if pts >= float(b["bueno"]) else ("malo" if pts <= float(b["malo"]) else "medio")
		res.append({"id": "sala_balance_%s_%d" % [String(bal["tipo"]), int(bal["sem"])], "titulo": String(tb["titulo"]) % String(tipo(String(bal["tipo"]))["nombre"]),
			"descripcion": String(tipo(String(bal["tipo"])).get("textos_balance", tb)[clave]), "hora": "09:00", "votacion": null, "efectos": [], "menor": true})
	return res
