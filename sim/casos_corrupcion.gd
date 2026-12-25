class_name CasosCorrupcion
extends RefCounted
## Casos de corrupción con decisión (dueño, 16-dic-2026, «Súmalas todas»: «Escándalos de corrupción: un ministro aparece en un caso y
## eliges entre defenderlo, sacarlo o investigar»). Cifras en leyes.json › casos_corrupcion; textos en data/lineas_personajes.json › casos.
## 1. Detonante: un escándalo de un ministro la semana pasada (registro «escandalo_ministro» al delegar o jugar una carta; no todos crecen
##    hasta un caso: `prob_desde_escandalo`) o, sin eso, un
##    sorteo semanal según el riesgo de escándalo del gabinete. No abre si hay otro caso, si pasó poco desde el anterior, si el ministro ya
##    tiene abierto su arco de escándalo o ya lo vivió en este gobierno. El caso cuenta como su escándalo del gobierno (el arco de escándalo
##    de ArcosPersonajes no se abre además).
## 2. Culpa oculta: al abrirse se sortea si es responsable (base más su riesgo de escándalo, más si viene de un escándalo, por su rasgo).
##    No se muestra; mientras el caso está abierto o en investigación, cuesta un poco de aprobación cada semana (sigue en la prensa).
## 3. Decisión: defenderlo (respaldo; si era responsable, pruebas nuevas pueden volver en unas semanas), sacarlo (si era inocente, la
##    justicia lo sobresee después), auditoría de la Contraloría (3 semanas, acierta 75 %) o comisión independiente (5 semanas, 97 %). Sin
##    respuesta en plazo, guardas silencio (como defender sin respaldo y con más costo). Un responsable que se confirma o vuelve sale del
##    gabinete (asume el mejor candidato) y su partido se molesta.
## La prensa (HechosPrensa) lee del registro «caso_corrupcion» las claves «prensa» y «ref»: el caso abierto es un escándalo del ministerio y
## un resultado sin responsabilidad, una buena noticia; la salida de un responsable llega como renuncia.
## Cada respuesta es una entrada «ext» (módulo «casos»). Estado: estado.extra["casos"] = {act: {id, min, slot, caso, medio, pj, culpa,
## origen, desde, pend, vence, inv, fin}, seg: [{min, caso, tipo, sem}], ult, ciclo, n, hist}.

const MODULO := "casos"
const OPCIONES := ["defender", "sacar", "auditoria", "comision"]
const _NADA := {}
const _VACIO: Array = []

var _ref: WeakRef
var _eventos: Array[Dictionary] = []


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func cfg() -> Dictionary:
	## Sección leyes.json › casos_corrupcion ({} si no existe: el módulo queda apagado).
	return (_ref.get_ref() as MotorTurno).catalogo_leyes.get("casos_corrupcion", _NADA)


func estado() -> Dictionary:
	## Estado del módulo (solo lectura: si aún no existe, uno vacío que no se guarda).
	var e: Dictionary = (_ref.get_ref() as MotorTurno).estado.extra.get(MODULO, _NADA)
	return e if not e.is_empty() else {"act": {}, "seg": [], "ult": -1000, "ciclo": 0, "n": 0, "hist": []}


func _st() -> Dictionary:
	var e := (_ref.get_ref() as MotorTurno).estado
	if not e.extra.has(MODULO):
		e.extra[MODULO] = estado()
	return e.extra[MODULO]


func abierto() -> Dictionary:
	## Caso abierto: {id, min, slot, caso, medio, pj, origen, desde, pend, vence, inv, fin} (más la culpa oculta) o {}.
	return estado()["act"]


func azar(sem: int, sal: int) -> float:
	## Sorteo determinista 0..1 de la semilla, la semana y `sal` (Huella.mezcla32; sin tocar el RNG del motor).
	var _m: MotorTurno = _ref.get_ref()
	var x: int = (0x1B873593 ^ (_m.estado.semilla * 0x9E3779B1) ^ (sem * 0x85EBCA6B) ^ (sal * 0xC2B2AE35)) & 0xFFFFFFFF
	return float(Huella.mezcla32(x) % 10000) / 10000.0


# ---------------------------------------------------------------- amanecer
func amanecer() -> void:
	## Cada semana de gobierno (después de la profundidad de personajes): seguimientos que vencen, la semana del caso abierto o, si no hay,
	## un caso nuevo por un escándalo de la semana pasada o por sorteo.
	var _m: MotorTurno = _ref.get_ref()
	var c := cfg()
	if c.is_empty() or _m.estado.etapa != "gobierno":
		return
	var e: Dictionary = _m.estado.extra.get(MODULO, _NADA)
	if not e.is_empty() and int(e["ciclo"]) != _m.estado.ciclo:  # gobierno nuevo: lo del anterior no sigue
		e["act"] = {}
		e["seg"] = []
		e["ult"] = -1000
		e["ciclo"] = _m.estado.ciclo
	var sem := _m.eventos.semana_abs()
	if not e.is_empty():
		_seguimientos(_m, c, e, sem)
		if not (e["act"] as Dictionary).is_empty():
			_semana(_m, c, e, sem)
			return
	if _m.estado.turno_actual < int(c["primera_semana"]) or sem - int(e.get("ult", -1000)) < int(c["separacion_semanas"]):
		return
	var quien := _escandalo_semana_pasada(_m)
	var origen := "escandalo"
	if quien != "" and azar(sem, 7) >= float(c["prob_desde_escandalo"]):
		quien = ""  # no todo escándalo crece hasta un caso
	if quien == "":
		quien = _sorteo(_m, c, sem)
		origen = "azar"
	if quien != "" and _m.eventos.ritmo.hay_lugar(Movilizaciones.CUPO):  # comparte las cuotas del cupo de eventos (ritmo, ronda 14)
		_abrir(_m, c, quien, origen, sem)
		_m.eventos.ritmo.contar(Movilizaciones.CUPO)


func puede_caer(id: String) -> bool:
	## ¿Puede abrirse un caso sobre este ministro? (en el gabinete, sin arco de escándalo abierto ni vivido en este gobierno)
	var _m: MotorTurno = _ref.get_ref()
	if not _m.estado.gabinete.has(id):
		return false
	var pr := _m.mod.profundidad
	if not pr.activo():
		return true
	var pa := pr.arcos.pendiente()
	if not pa.is_empty() and String(pa.get("pj", "")) == id:
		return false
	return not pr.arcos.vividos(id).has("escandalo")


func _escandalo_semana_pasada(_m: MotorTurno) -> String:
	## Ministro con un escándalo registrado el turno anterior (el más reciente que pueda caer en un caso; los que abre este módulo no cuentan).
	var reg := _m.estado.registro_acciones
	var t := _m.estado.turno_actual - 1
	var pos := _m.mod.reg_idx.posiciones(reg, "escandalo_ministro")
	for j in range(pos.size() - 1, -1, -1):
		var a: Dictionary = reg[pos[j]]
		if int(a["turno"]) < t:
			break
		var d: Dictionary = a["detalle"]
		if int(a["turno"]) == t and not d.has("caso") and puede_caer(String(d.get("ministro", ""))):
			return String(d["ministro"])
	return ""


func prob_semanal() -> float:
	## Probabilidad de un caso por sorteo esta semana: la suma del riesgo de escándalo de los ministros que pueden caer, por un factor, con tope.
	var _m: MotorTurno = _ref.get_ref()
	var p: Dictionary = cfg()["prob_semanal"]
	var s := 0.0
	for id in _m.estado.gabinete:
		s += float(_m.catalogo_ministros.get(id, _NADA).get("riesgo_escandalo", 0.0))
	return minf(s * float(p["por_riesgo"]) * TomaRazon.factor_casos(_m), float(p["tope"]))  # §IN: un Contralor cercano deja pasar más


func _sorteo(_m: MotorTurno, c: Dictionary, sem: int) -> String:
	## Caso por sorteo: es opcional como los eventos al azar, así que solo sale si el cupo compartido de la semana tiene fichas (ritmo).
	if float(_m.eventos.ritmo.st().get("f", 0.0)) < float(c["prob_semanal"]["fichas_min"]):
		return ""
	var u := azar(sem, 1)
	if u >= float(c["prob_semanal"]["tope"]) or u >= prob_semanal():
		return ""
	var cand: Array = []  # [id, riesgo] de quienes pueden caer
	var total := 0.0
	for id in _m.estado.gabinete:
		if puede_caer(String(id)):
			var r := float(_m.catalogo_ministros.get(id, _NADA).get("riesgo_escandalo", 0.0))
			cand.append([String(id), r])
			total += r
	if total <= 0.0:
		return ""
	var v := azar(sem, 2) * total
	for x in cand:
		v -= float(x[1])
		if v < 0.0:
			return String(x[0])
	return String(cand[cand.size() - 1][0])


func prob_culpa(id: String, origen: String) -> float:
	## Probabilidad (oculta) de que el ministro sea responsable: base más su riesgo de escándalo, más si viene de un escándalo, por su rasgo.
	var _m: MotorTurno = _ref.get_ref()
	var cu: Dictionary = cfg()["culpa"]
	var p := float(cu["base"]) + float(cu["por_riesgo"]) * float(_m.catalogo_ministros.get(id, _NADA).get("riesgo_escandalo", 0.0))
	if origen == "escandalo":
		p += float(cu["desde_escandalo"])
	var rasgo := String(_m.mod.profundidad.estado_de(id).get("rasgo", ""))
	return clampf(p * float(cu["rasgo"].get(rasgo, 1.0)), 0.0, float(cu["tope"]))


func _abrir(_m: MotorTurno, c: Dictionary, id: String, origen: String, sem: int) -> void:
	var st := _st()
	if int(st["ciclo"]) != _m.estado.ciclo:
		st["ciclo"] = _m.estado.ciclo
	var act := {"id": "caso_%d" % sem, "min": id, "slot": _m.gabinete.slot_de(id), "caso": int(st["n"]), "medio": Huella.fnv32("m%d" % sem),
		"pj": Huella.fnv32("p%d" % sem), "culpa": azar(sem, 3) < prob_culpa(id, origen), "origen": origen, "desde": sem, "pend": true,
		"vence": sem + int(c["plazo_semanas"]), "inv": "", "fin": 0}
	st["act"] = act
	st["n"] = int(st["n"]) + 1
	_marcar_vivido(_m, id)
	if origen == "azar":  # el caso sale en la prensa: cuenta como escándalo del ministro (prensa, fiscalía, crisis de gabinete, finales)
		_m.estado.registrar_accion("escandalo_ministro", {"ministro": id, "caso": true}, true)
	_m.estado.registrar_accion("caso_corrupcion", {"fase": "abre", "min": id, "origen": origen, "prensa": "escandalo",
		"ref": String(_m.catalogo_ministros.get(String(act["slot"]), _NADA).get("cartera", ""))}, true)  # la prensa lo cubre (HechosPrensa)
	var v := _m.mod.profundidad.estado_de(id, true)
	if not v.is_empty():
		v["animo"] = "preocupado"
	_eventos.append(CasosTextos.evento(_m, self, act))


func _marcar_vivido(_m: MotorTurno, id: String) -> void:
	## El caso es el escándalo del ministro en este gobierno: su arco de escándalo no se abre además (ArcosPersonajes mira «vividos» y «esc»).
	var pr := _m.mod.profundidad
	if not pr.activo():
		return
	var viv: Dictionary = pr.meta()["vividos"]
	var k := str(_m.estado.ciclo)
	if not viv.has(k):
		viv[k] = {}
	if not viv[k].has(id):
		viv[k][id] = []
	if not (viv[k][id] as Array).has("escandalo"):
		(viv[k][id] as Array).append("escandalo")
	pr.estado_de(id, true).erase("esc")


func _semana(_m: MotorTurno, c: Dictionary, st: Dictionary, sem: int) -> void:
	## Una semana del caso abierto: si el ministro ya salió se cierra; si venció el plazo, silencio; si la investigación terminó, su resultado.
	var act: Dictionary = st["act"]
	if not _m.estado.gabinete.has(String(act["min"])):
		_cerrar(_m, st, sem, "salio")
		return
	if bool(act["pend"]) and sem >= int(act["vence"]):
		act["pend"] = false
		_aplicar(_m, c["opciones"]["silencio"]["efectos"], "silencio del gobierno en un caso")
		_tras_respaldo(_m, c, st, act, sem)
		_cerrar(_m, st, sem, "silencio")
		return
	if String(act["inv"]) != "" and sem >= int(act["fin"]):
		_resultado(_m, c, st, act, sem)
		return
	_aplicar(_m, c["semanal_abierto"], "un caso de corrupción en la prensa")


func _resultado(_m: MotorTurno, c: Dictionary, st: Dictionary, act: Dictionary, sem: int) -> void:
	## Fin de la auditoría o la comisión: si era responsable y la investigación acierta, sale; si no, queda limpio (y si era responsable,
	## las pruebas pueden volver más adelante).
	var tipo := String(act["inv"])
	var r: Dictionary = c["resultado"]
	var hf := _m.mod.nom.huella_fiscal()  # §IN: el Fiscal Nacional que nombraste (independiente: acierta más; cercano: menos, y pega el doble)
	var hallado := bool(act["culpa"]) and azar(sem, 4) < float(c["opciones"][tipo]["acierto"]) + float(hf["acierto"])
	if hallado:
		_aplicar(_m, r["culpable_" + tipo], "resultado de la investigación de un caso", float(hf["escala"]))
		_salida(_m, String(act["min"]), float(r["satisfaccion_culpable"]))
		_eventos.append(CasosTextos.resultado(_m, act, "culpable"))
		_cerrar(_m, st, sem, "culpable")
		return
	_aplicar(_m, r["limpio_" + tipo], "resultado de la investigación de un caso")
	_m.estado.registrar_accion("caso_corrupcion", {"fase": "limpio", "min": act["min"], "prensa": "evento_bueno", "ref": CasosTextos.ref_limpio(_m, act)}, true)
	_m.mod.profundidad.hecho(String(act["min"]), "respaldo", "", true, float(c["opciones"]["defender"].get("veces_limpio", 0.5)))
	if bool(act["culpa"]):
		_seguir(_m, c, st, act, sem, "reaparece")
	_eventos.append(CasosTextos.resultado(_m, act, "limpio"))
	_cerrar(_m, st, sem, "limpio")


func _tras_respaldo(_m: MotorTurno, c: Dictionary, st: Dictionary, act: Dictionary, sem: int) -> void:
	## Lo que viene después de defenderlo o callar: si era responsable, puede reaparecer con pruebas nuevas; si no, el caso se archiva.
	if bool(act["culpa"]) and azar(sem, 5) < float(c["reaparece"]["prob"]):
		_seguir(_m, c, st, act, sem, "reaparece")
	elif not bool(act["culpa"]):
		_seguir(_m, c, st, act, sem, "archiva_def")


func _seguir(_m: MotorTurno, c: Dictionary, st: Dictionary, act: Dictionary, sem: int, tipo: String) -> void:
	var t: Dictionary = c["reaparece" if tipo == "reaparece" else "archiva"]
	var k := int(t["semanas_min"]) + int(azar(sem, 6) * float(int(t["semanas_max"]) - int(t["semanas_min"]) + 1))
	(st["seg"] as Array).append({"min": act["min"], "slot": act["slot"], "caso": act["caso"], "medio": act["medio"], "pj": act["pj"], "tipo": tipo,
		"sem": sem + k})


func _seguimientos(_m: MotorTurno, c: Dictionary, st: Dictionary, sem: int) -> void:
	var seg: Array = st["seg"]
	var i := 0
	while i < seg.size():
		var s: Dictionary = seg[i]
		if sem < int(s["sem"]):
			i += 1
			continue
		seg.remove_at(i)
		var id := String(s["min"])
		match String(s["tipo"]):
			"reaparece":
				var dentro := _m.estado.gabinete.has(id)
				_aplicar(_m, c["reaparece"]["efectos"], "pruebas nuevas en un caso de corrupción", 1.0 if dentro else 0.5)
				_m.estado.registrar_accion("escandalo_ministro", {"ministro": id, "caso": true}, true)
				if dentro:
					_salida(_m, id, float(c["reaparece"]["satisfaccion"]))
			"archiva_def":
				_aplicar(_m, c["archiva"]["defendido"], "un caso archivado")
			"archiva_sac":
				_aplicar(_m, c["archiva"]["sacado"], "un caso archivado tras la salida del ministro")
		_m.estado.registrar_accion("caso_corrupcion", {"fase": String(s["tipo"]), "min": id}, true)
		_eventos.append(CasosTextos.seguimiento(_m, s))


func _aplicar(_m: MotorTurno, efs: Array, causa: String, escala: float = 1.0) -> void:
	_m.fx.causa_en_curso = causa
	for ef in efs:
		_m.fx.aplicar_efecto(ef, escala, "")
	_m.fx.causa_en_curso = ""


func _salida(_m: MotorTurno, id: String, satisfaccion: float) -> Dictionary:
	## El ministro sale del gabinete (asume el mejor candidato restante) y su partido aliado se molesta.
	if not _m.estado.gabinete.has(id):
		return {}
	_m.mod.choques._satisfaccion(_m, id, satisfaccion)
	_m.mod.profundidad.salida(id, true)
	var r := _m.gabinete.revisar_renuncia(_m.gabinete.slot_de(id), true)
	_m.mazo.refiltrar_mano()
	return r


func _cerrar(_m: MotorTurno, st: Dictionary, sem: int, como: String) -> void:
	var act: Dictionary = st["act"]
	st["act"] = {}
	st["ult"] = sem
	var h: Array = st["hist"]
	h.append({"min": act["min"], "caso": act["caso"], "como": como, "sem": sem})
	while h.size() > 5:
		h.pop_front()
	_m.estado.registrar_accion("caso_corrupcion", {"fase": "cierra", "min": act["min"], "como": como}, true)


# ---------------------------------------------------------------- respuesta
func efectos_opcion(opcion: String) -> Array:
	## Efectos inmediatos de una opción (lo que muestra la carta).
	return (cfg()["opciones"][opcion]["efectos"] as Array).duplicate(true)


func riesgo_opcion(opcion: String, act: Dictionary) -> Dictionary:
	## Lo que puede salir mal, con la probabilidad a priori de que sea responsable (no la culpa oculta): defenderlo y que vuelvan las
	## pruebas, investigar y que se confirme, o sacarlo y que resulte inocente. Para la carta («con riesgo») y los bots.
	var c := cfg()
	var p := prob_culpa(String(act["min"]), String(act["origen"]))
	match opcion:
		"defender":
			return {"prob": snappedf(p * float(c["reaparece"]["prob"]), 0.01), "efectos": (c["reaparece"]["efectos"] as Array).duplicate(true)}
		"auditoria", "comision":
			return {"prob": snappedf(p * float(c["opciones"][opcion]["acierto"]), 0.01), "efectos": (c["resultado"]["culpable_" + opcion] as Array).duplicate(true)}
		"sacar":
			return {"prob": snappedf(1.0 - p, 0.01), "efectos": (c["archiva"]["sacado"] as Array).duplicate(true)}
	return {}


func eventos_semana() -> Array[Dictionary]:
	## Avisos de la semana (caso que se abre, resultados y seguimientos); se entregan una vez.
	var r := _eventos.duplicate()
	_eventos.clear()
	return r


func decidir(evento_id: String, idx: int) -> Dictionary:
	## Tu respuesta al caso abierto (índice en OPCIONES): la aplica y la registra (entrada «ext»). Mismo formato que MotorEventos.decidir.
	var act := abierto()
	if act.is_empty() or not bool(act["pend"]) or String(act["id"]) != evento_id:
		return {"ok": false, "razon": "evento_sin_decision"}
	if idx < 0 or idx >= OPCIONES.size():
		return {"ok": false, "razon": "opcion_invalida"}
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": MODULO, "accion": "decidir", "a": evento_id, "b": str(idx)})
	return _resolver(idx)


func reproducir(ent: Dictionary) -> void:
	## Replay de una respuesta a un caso.
	var act := abierto()
	if String(ent["accion"]) == "decidir" and not act.is_empty() and bool(act["pend"]) and String(act["id"]) == String(ent["a"]) \
			and int(ent["b"]) < OPCIONES.size():
		_resolver(int(ent["b"]))


func _resolver(idx: int) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var c := cfg()
	var st := _st()
	var act: Dictionary = st["act"]
	var op := String(OPCIONES[clampi(idx, 0, OPCIONES.size() - 1)])
	var sem := _m.eventos.semana_abs()
	var efs := efectos_opcion(op)
	_aplicar(_m, efs, "tu decisión en un caso de corrupción")
	act["pend"] = false
	var ren := {}
	match op:
		"defender":
			_m.mod.profundidad.hecho(String(act["min"]), String(c["opciones"]["defender"]["hecho"]), "", true)
			_tras_respaldo(_m, c, st, act, sem)
			_cerrar(_m, st, sem, "defendido")
		"sacar":
			ren = _salida(_m, String(act["min"]), float(c["opciones"]["sacar"]["satisfaccion"]))
			if not bool(act["culpa"]):
				_seguir(_m, c, st, act, sem, "archiva_sac")
			_cerrar(_m, st, sem, "sacado")
		"auditoria", "comision":
			act["inv"] = op
			act["fin"] = sem + maxi(1, int(c["opciones"][op]["semanas"]) + int(_m.mod.nom.huella_fiscal()["semanas"]))  # §IN: más rápido o más lento según tu Fiscal
	_m.estado.registrar_accion("caso_corrupcion", {"fase": "respuesta", "min": act["min"], "opcion": op}, true)
	return {"ok": true, "renuncia": ren, "efectos": efs, "salio_mal": false, "efectos_riesgo": [], "futuro": 0, "congreso": false, "rapida": []}
