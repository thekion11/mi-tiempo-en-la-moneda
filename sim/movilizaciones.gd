class_name Movilizaciones
extends RefCounted
## Paros y marchas (dueño, 16-dic-2026, «Súmalas todas»: «Paros y marchas: gremios que se movilizan si una ley los golpea, y negocias o
## resistes»). Cifras en leyes.json › movilizaciones; textos en data/lineas_personajes.json › movilizaciones.
## 1. Detonante: una ley de la lista curada de un gremio (`gremios.<id>.cartas`) aprobada o presentada al Congreso la semana pasada.
##    Probabilidad: base (más alta si ya se aprobó) más un poco por cada punto de aprobación bajo el umbral y por cada punto de relación
##    del dirigente del gremio bajo lo neutro, por la «fuerza» del gremio, con tope. Una tirada por ley y gobierno; una movilización a la vez,
##    con separación y enfriamiento por gremio.
## 2. Escalada: marcha, paro y paro nacional; cada `semanas_por_fase` semanas sin acuerdo sube una fase. Cada semana cuesta lo de su fase
##    (aprobación nacional y de las regiones del gremio, riesgo de ejecución, caja, cohesión) por la fuerza del gremio. El paro nacional se
##    agota solo tras `semanas_paro_nacional` semanas. Si la ley en trámite cae en el Congreso, el gremio se declara ganador y se va.
## 3. Respuesta (en cada fase, cinco cartas): negociar (mesa con resultado incierto, sim/mesa_gremio.gd), cambiar la ley (retirar el proyecto si sigue en trámite o revertir parte de sus efectos si ya
##    rige), compensar con un bono (caja según la fase), resistir (cada semana que resistes el gremio se puede desgastar y terminar) o
##    reprimir (aprobación según la fase; puede terminar o hacerlo escalar de inmediato). Sin respuesta en `plazo_semanas`, resistes.
## Cada respuesta es una entrada «ext» (módulo «movil»). Estado: estado.extra["movil"] = {act: {id, g, carta, ley (aprobada | tramite),
## fase, desde, sem_fase, pend, vence, postura, resistidas, mesa}, ult, ciclo, vistas: {carta: 1}, gremios: {g: semana en que terminó}, n, hist}.
## La prensa (HechosPrensa) lee del registro «movilizacion» las claves «prensa» (tipo de hecho) y «ref» (titular corto del gremio).
## Sorteos sin el RNG del motor (Huella.mezcla32 de la semilla, la semana y una sal).

const MODULO := "movil"
const CUPO := "conflicto"  # comparte las cuotas del cupo de eventos con los casos de corrupción (RitmoEventos.hay_lugar)
const OPCIONES := ["negociar", "cambiar", "compensar", "resistir", "reprimir"]
const _NADA := {}
const _VACIO: Array = []

var _ref: WeakRef
var _eventos: Array[Dictionary] = []
var _gremio_de: Dictionary = {}  # carta -> gremio (se arma una vez por sección de datos)
var _gremio_de_cfg: Variant = null


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func cfg() -> Dictionary:
	## Sección leyes.json › movilizaciones ({} si no existe: el módulo queda apagado).
	return (_ref.get_ref() as MotorTurno).catalogo_leyes.get("movilizaciones", _NADA)


func estado() -> Dictionary:
	## Estado del módulo (solo lectura: si aún no existe, uno vacío que no se guarda).
	var e: Dictionary = (_ref.get_ref() as MotorTurno).estado.extra.get(MODULO, _NADA)
	return e if not e.is_empty() else {"act": {}, "ult": -1000, "ciclo": 0, "vistas": {}, "gremios": {}, "n": 0, "hist": []}


func _st() -> Dictionary:
	var e := (_ref.get_ref() as MotorTurno).estado
	if not e.extra.has(MODULO):
		e.extra[MODULO] = estado()
	return e.extra[MODULO]


func activa() -> Dictionary:
	## Movilización en curso: {id, g, carta, ley, fase, desde, sem_fase, pend, vence, postura, resistidas} o {}.
	return estado()["act"]


func gremio(g: String) -> Dictionary:
	## Datos de un gremio (leyes.json › movilizaciones › gremios).
	return cfg().get("gremios", _NADA).get(g, _NADA)


func gremio_de(carta: String) -> String:
	## Gremio al que golpea una ley ("" si ninguno): el primero de la sección que la tiene en su lista.
	var c := cfg()
	if not is_same(_gremio_de_cfg, c):
		_gremio_de_cfg = c
		_gremio_de = {}
		var gs: Dictionary = c.get("gremios", _NADA)
		for g in gs:
			for cid in gs[g]["cartas"]:
				if not _gremio_de.has(cid):
					_gremio_de[cid] = String(g)
	return String(_gremio_de.get(carta, ""))


func relacion_lider(g: String) -> float:
	## Relación del dirigente del gremio contigo (relacion_neutra si el gremio no tiene dirigente en el elenco).
	var _m: MotorTurno = _ref.get_ref()
	var lid := String(gremio(g).get("lider", ""))
	if lid == "" or not _m.mod.profundidad.activo():
		return float(cfg()["prob"]["relacion_neutra"])
	return _m.mod.profundidad.relacion(lid)


func probabilidad(g: String, aprobada: bool) -> float:
	## Probabilidad de que el gremio se movilice por una ley (aprobada o en trámite).
	var _m: MotorTurno = _ref.get_ref()
	var p: Dictionary = cfg()["prob"]
	var r := float(p["aprobada"] if aprobada else p["en_tramite"])
	r += float(p["por_punto_bajo"]) * maxf(0.0, EquilibrioAprobacion.umbral(_m.catalogo_leyes, p["umbral_rel"]) - _m.estado.ind("aprobacion"))
	r += float(p["por_punto_relacion"]) * maxf(0.0, float(p["relacion_neutra"]) - relacion_lider(g))
	r += float(cfg()["opciones"]["compensar"]["precedente"]["prob"]) * float(bonos())  # pagar bonos enseña que movilizarse rinde
	return clampf(r * float(gremio(g).get("fuerza", 1.0)), 0.0, float(p["tope"]))


func bonos() -> int:
	## Bonos pagados a gremios en este gobierno (con tope): cada uno encarece el siguiente y hace más probable movilizarse.
	var e := estado()
	var n := int(e.get("bonos", 0)) if int(e["ciclo"]) == (_ref.get_ref() as MotorTurno).estado.ciclo else 0
	return mini(n, int(cfg()["opciones"]["compensar"]["precedente"]["tope"]))


func azar(sem: int, sal: int) -> float:
	## Sorteo determinista 0..1 de la semilla, la semana y `sal` (Huella.mezcla32; sin tocar el RNG del motor).
	var _m: MotorTurno = _ref.get_ref()
	var x: int = (0x3C6EF372 ^ (_m.estado.semilla * 0x9E3779B1) ^ (sem * 0x85EBCA6B) ^ (sal * 0xC2B2AE35)) & 0xFFFFFFFF
	return float(Huella.mezcla32(x) % 10000) / 10000.0


# ---------------------------------------------------------------- amanecer
func amanecer() -> void:
	## Cada semana de gobierno: avanza la movilización en curso (ley, plazo, desgaste, escalada y costo) o, si no hay, mira las leyes de la
	## semana pasada que golpean a un gremio.
	var _m: MotorTurno = _ref.get_ref()
	var c := cfg()
	var est := _m.estado
	if c.is_empty() or est.etapa != "gobierno":
		return
	var e: Dictionary = est.extra.get(MODULO, _NADA)
	if not e.is_empty() and int(e["ciclo"]) != est.ciclo:  # gobierno nuevo: lo del anterior no sigue
		e["act"] = {}
		e["ult"] = -1000
		e["vistas"] = {}
		e["gremios"] = {}
		e["bonos"] = 0
		e["ciclo"] = _m.estado.ciclo
	var sem := est.dias_carrera / est.dias_por_turno + est.turno_actual  # = semana_abs()
	if not e.is_empty() and not (e["act"] as Dictionary).is_empty():
		_semana(_m, c, e, sem)
		return
	if _m.estado.turno_actual < int(c["primera_semana"]) or sem - int(e.get("ult", -1000)) < int(c["separacion_semanas"]):
		return
	for ley in leyes_semana_pasada(_m):
		var g := gremio_de(String(ley[0]))
		if g == "":
			continue
		var st := _st()
		if int(st["ciclo"]) != _m.estado.ciclo:
			st["ciclo"] = _m.estado.ciclo
		if (st["vistas"] as Dictionary).has(ley[0]):
			continue
		st["vistas"][ley[0]] = 1
		if sem - int(st["gremios"].get(g, -1000)) < int(c["enfriamiento_gremio"]):
			continue
		if azar(sem, Huella.fnv32(String(ley[0])) & 0xFFFF) < probabilidad(g, bool(ley[1])) and _m.eventos.ritmo.hay_lugar(CUPO):
			_abrir(_m, c, st, g, String(ley[0]), bool(ley[1]), sem)
			_m.eventos.ritmo.contar(CUPO)
			return


func leyes_semana_pasada(_m: MotorTurno) -> Array:
	## [[carta, aprobada], …] de las leyes aprobadas (votación) o presentadas al Congreso (agenda) en el turno anterior de gobierno.
	var reg := _m.estado.registro_acciones
	var t := _m.estado.turno_actual - 1
	var res: Array = []
	var idx := _m.mod.reg_idx.al_dia(reg)
	for tipo in ["votacion", "presentar"]:
		var pos := idx.de(tipo)
		var j := pos.size() - 1
		while j >= 0:
			var a: Dictionary = reg[pos[j]]
			var ta: int = a["turno"]
			if ta < t:
				break
			j -= 1
			if ta != t or a["etapa"] != "gobierno":
				continue
			var d: Dictionary = a["detalle"]
			if tipo == "votacion" and bool(d.get("aprobada", false)):
				res.append([String(d.get("carta", "")), true])
			elif tipo == "presentar":
				res.append([String(d.get("id", "")), false])
	return res


func _abrir(_m: MotorTurno, c: Dictionary, st: Dictionary, g: String, carta: String, aprobada: bool, sem: int) -> void:
	var act := {"id": "", "g": g, "carta": carta, "ley": "aprobada" if aprobada else "tramite", "fase": 0, "desde": sem, "sem_fase": sem,
		"pend": true, "vence": sem + int(c["plazo_semanas"]), "postura": "", "resistidas": 0, "mesa": 0}
	act["id"] = "mov_%d_0" % sem
	st["act"] = act
	st["n"] = int(st["n"]) + 1
	_m.estado.registrar_accion("movilizacion", {"fase": "abre", "g": g, "carta": carta, "ley": act["ley"], "prensa": "crisis",
		"ref": MovilizacionesTextos.ref_prensa(g, 0)}, true)
	_costo(_m, act)
	_eventos.append(MovilizacionesTextos.evento(_m, self, act))


func _semana(_m: MotorTurno, c: Dictionary, st: Dictionary, sem: int) -> void:
	## Una semana de movilización: estado de la ley, plazo vencido (se resiste), desgaste, escalada y costo de la fase.
	var act: Dictionary = st["act"]
	if String(act["ley"]) == "tramite" and not _en_agenda(_m, String(act["carta"])):
		if _m.estado.cartas_ejecutadas.has(String(act["carta"])):
			act["ley"] = "aprobada"
		else:
			_relacion(_m, act, float(c["ley_caida_relacion"]))
			_terminar(_m, st, sem, "ley_caida")
			return
	if int(act.get("mesa", 0)) > 0:
		MesaGremio.semana(self, _m, c, st, sem)
		return
	if bool(act["pend"]) and sem >= int(act["vence"]):
		act["pend"] = false
		act["postura"] = "resistir"
		_relacion(_m, act, float(c["opciones"]["resistir"]["relacion"]))
	if String(act["postura"]) == "resistir" and not bool(act["pend"]):
		act["resistidas"] = int(act["resistidas"]) + 1
		if azar(sem, 21) < prob_desgaste(int(act["resistidas"])):
			_aplicar(_m, c["opciones"]["resistir"]["desgaste_efectos"], 1.0, _causa(act))
			_terminar(_m, st, sem, "desgaste")
			return
	var fase := int(act["fase"])
	if fase < 2 and sem - int(act["sem_fase"]) >= int(c["semanas_por_fase"]):
		_escalar(_m, c, act, sem)
	elif fase >= 2 and sem - int(act["sem_fase"]) >= int(c["semanas_paro_nacional"]):
		_aplicar(_m, c["agotado_efectos"], 1.0, _causa(act))
		_terminar(_m, st, sem, "agotado")
		return
	_costo(_m, act)


func prob_desgaste(semanas_resistidas: int) -> float:
	## Probabilidad de que el gremio se desgaste y levante la movilización tras `semanas_resistidas` semanas en que resististe.
	var d: Dictionary = cfg()["opciones"]["resistir"]["desgaste"]
	return minf(float(d["base"]) + float(d["por_semana"]) * float(maxi(0, semanas_resistidas - 1)), float(d["tope"]))


func _escalar(_m: MotorTurno, c: Dictionary, act: Dictionary, sem: int) -> void:
	act["fase"] = mini(int(act["fase"]) + 1, 2)
	act["sem_fase"] = sem
	act["pend"] = true
	act["vence"] = sem + int(c["plazo_semanas"])
	act["postura"] = ""
	act["id"] = "mov_%d_%d" % [sem, int(act["fase"])]
	_m.estado.registrar_accion("movilizacion", {"fase": "escala", "g": act["g"], "nivel": act["fase"], "prensa": "crisis",
		"ref": MovilizacionesTextos.ref_prensa(String(act["g"]), int(act["fase"]))}, true)
	_eventos.append(MovilizacionesTextos.evento(_m, self, act))


func costo_semana(act: Dictionary) -> Array:
	## Efectos de una semana en la fase actual (por la fuerza del gremio), sin el componente regional.
	var f := float(gremio(String(act["g"])).get("fuerza", 1.0))
	var res: Array = []
	for ef in cfg()["fases"][int(act["fase"])]["semanal"]:
		res.append({"ind": ef["ind"], "delta": snappedf(float(ef["delta"]) * f, 0.01)})
	return res


func costo_regional(act: Dictionary) -> float:
	## Aprobación que pierde cada región del gremio por semana en la fase actual.
	return snappedf(float(cfg()["fases"][int(act["fase"])]["regional"]) * float(gremio(String(act["g"])).get("fuerza", 1.0)), 0.01)


func _costo(_m: MotorTurno, act: Dictionary) -> void:
	_aplicar(_m, costo_semana(act), 1.0, _causa(act))
	_regional(_m, String(act["g"]), costo_regional(act), _causa(act))


func _causa(act: Dictionary) -> String:
	return "movilización de %s" % MovilizacionesTextos.nombre_gremio(String(act["g"]), true).to_lower()  # causa en el estado: en español


func _aplicar(_m: MotorTurno, efs: Array, escala: float, causa: String) -> void:
	_m.fx.causa_en_curso = causa
	for ef in efs:
		_m.fx.aplicar_efecto(ef, escala, "")
	_m.fx.causa_en_curso = ""


func _regional(_m: MotorTurno, g: String, delta: float, causa: String) -> void:
	if delta == 0.0:
		return
	_m.fx.causa_en_curso = causa
	for r in gremio(g).get("regiones", _VACIO):
		_m.fx.aplicar_efecto({"ind": "aprobacion", "delta": delta, "alcance": "regional"}, 1.0, String(r))
	_m.fx.causa_en_curso = ""


func _relacion(_m: MotorTurno, act: Dictionary, veces: float) -> void:
	## Hecho a favor o en contra en la ficha del dirigente del gremio (si tiene uno en el elenco); su memoria recuerda la ley.
	var lid := String(gremio(String(act["g"])).get("lider", ""))
	if lid == "" or veces == 0.0 or not _m.mod.profundidad.activo():
		return
	var h: Dictionary = _m.catalogo_leyes.get("cadena_debates", _NADA).get("sectores", _NADA)
	var tipo := String(h.get("hecho_a_favor", "agenda_a_favor") if veces > 0.0 else h.get("hecho_en_contra", "agenda_en_contra"))
	_m.mod.profundidad.hecho(lid, tipo, String(_m._cartas_por_id.get(String(act["carta"]), _NADA).get("titulo", act["carta"])), true, absf(veces))


static func _en_agenda(_m: MotorTurno, carta: String) -> bool:
	for p in _m.estado.agenda:
		if String(p["carta_id"]) == carta:
			return true
	return false


# ---------------------------------------------------------------- respuesta
func efectos_opcion(opcion: String, act: Dictionary) -> Array:
	## Efectos inmediatos de una opción en la fase actual (lo que muestra la carta; el cambio de ley y la represión fallida van aparte).
	var o: Dictionary = cfg()["opciones"][opcion]
	var efs: Array = (o.get("efectos", _VACIO) as Array).duplicate(true)
	var fase := int(act["fase"])
	var f := float(gremio(String(act["g"])).get("fuerza", 1.0))
	if opcion == "compensar":  # cada bono anterior de este gobierno encarece este (precedente)
		var k := 1.0 + float(o["precedente"]["costo"]) * float(bonos())
		efs.append({"ind": "fiscal", "delta": snappedf(float(o["fiscal_por_fase"][fase]) * f * k, 0.01)})
	elif opcion == "reprimir":
		efs.push_front({"ind": "aprobacion", "delta": float(o["aprobacion_por_fase"][fase])})
	elif opcion == "cambiar" and String(act["ley"]) == "aprobada":
		efs.append_array(reversion(String(act["carta"])))
	return MesaGremio.juntar(efs)


func reversion(carta: String) -> Array:
	## Lo que se devuelve al suavizar una ley vigente: una fracción de sus efectos con el signo contrario (sin la aprobación).
	var _m: MotorTurno = _ref.get_ref()
	var k := float(cfg()["opciones"]["cambiar"]["revertir"])
	var res: Array = []
	for ef in _m._cartas_por_id.get(carta, _NADA).get("efectos", _VACIO):
		if ef.has("ind") and String(ef["ind"]) != "aprobacion" and _m.estado.indicadores.has(String(ef["ind"])):
			res.append({"ind": ef["ind"], "delta": snappedf(-float(ef["delta"]) * k, 0.01)})
	return res


func riesgo_opcion(opcion: String, act: Dictionary) -> Dictionary:
	## Lo que puede salir mal (para la carta y los bots): si resistes o reprimes y el gremio sigue, dos semanas de la fase siguiente.
	var p := 0.0
	if opcion == "negociar":
		p = 1.0 - MesaGremio.prob_acuerdo(self, act)
	elif opcion == "resistir":
		p = 1.0 - prob_desgaste(int(act["resistidas"]) + 1)
	elif opcion == "reprimir":
		p = 1.0 - float(cfg()["opciones"]["reprimir"]["prob_termina"][int(act["fase"])])
	else:
		return {}
	var sig := act.duplicate()
	sig["fase"] = mini(int(act["fase"]) + 1, 2)
	var efs: Array = []
	for ef in costo_semana(sig):
		efs.append({"ind": ef["ind"], "delta": snappedf(float(ef["delta"]) * 2.0, 0.01)})
	return {"prob": snappedf(p, 0.01), "efectos": efs}


func eventos_semana() -> Array[Dictionary]:
	## Avisos de la semana (movilización que empieza o escala, y cómo terminó); se entregan una vez.
	var r := _eventos.duplicate()
	_eventos.clear()
	return r


func decidir(evento_id: String, idx: int) -> Dictionary:
	## Tu respuesta a la fase abierta (índice en OPCIONES): la aplica y la registra (entrada «ext»). Mismo formato que MotorEventos.decidir.
	var act := activa()
	if act.is_empty() or not bool(act["pend"]) or String(act["id"]) != evento_id:
		return {"ok": false, "razon": "evento_sin_decision"}
	if idx < 0 or idx >= OPCIONES.size():
		return {"ok": false, "razon": "opcion_invalida"}
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": MODULO, "accion": "decidir", "a": evento_id, "b": str(idx)})
	return _resolver(idx)


func reproducir(ent: Dictionary) -> void:
	## Replay de una respuesta a una movilización.
	var act := activa()
	if String(ent["accion"]) == "decidir" and not act.is_empty() and bool(act["pend"]) and String(act["id"]) == String(ent["a"]) \
			and int(ent["b"]) < OPCIONES.size():
		_resolver(int(ent["b"]))


func _resolver(idx: int) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var c := cfg()
	var st := _st()
	var act: Dictionary = st["act"]
	var op := String(OPCIONES[clampi(idx, 0, OPCIONES.size() - 1)])
	var g := String(act["g"])
	var o: Dictionary = c["opciones"][op]
	var sem := _m.eventos.semana_abs()
	var efs := efectos_opcion(op, act)
	_aplicar(_m, efs, 1.0, "tu respuesta a la movilización de %s" % MovilizacionesTextos.nombre_gremio(g, true).to_lower())
	_relacion(_m, act, float(o["relacion"]))
	act["pend"] = false
	var mal := false
	match op:
		"negociar":
			MesaGremio.abrir(self, act, sem)
		"cambiar":
			if String(act["ley"]) == "tramite" and _en_agenda(_m, String(act["carta"])):
				_retirar(_m, String(act["carta"]))
			_regional(_m, g, float(o["regional"]), _causa(act))
			_terminar(_m, st, sem, "cambio")
		"compensar":
			st["bonos"] = int(st.get("bonos", 0)) + 1
			_regional(_m, g, float(o["regional"]), _causa(act))
			_terminar(_m, st, sem, "bono")
		"resistir":
			act["postura"] = "resistir"
		"reprimir":
			if azar(sem, 31 + int(act["fase"])) < float(o["prob_termina"][int(act["fase"])]):
				_terminar(_m, st, sem, "reprimida")
			else:
				mal = true
				act["postura"] = "resistir"
				if int(act["fase"]) < 2:
					_escalar(_m, c, act, sem)
				else:
					act["sem_fase"] = sem  # el paro nacional se alarga
	var reg := {"fase": "respuesta", "g": g, "opcion": op, "nivel": act["fase"], "mal": mal}
	if mal:  # la represión que no resulta es noticia
		reg.merge({"prensa": "respuesta_fallida", "ref": MovilizacionesTextos.ref_prensa(g, int(act["fase"]))})
	_m.estado.registrar_accion("movilizacion", reg, true)
	return {"ok": true, "renuncia": {}, "efectos": efs, "salio_mal": mal, "efectos_riesgo": [], "futuro": 0, "congreso": false, "rapida": []}


func _retirar(_m: MotorTurno, carta: String) -> void:
	## Retira un proyecto de la agenda legislativa: deja de tramitarse y no cuenta como ejecutado (puede volver a presentarse).
	var libre := RetiroLey.semana_libre(_m, carta)
	if libre > _m.eventos.semana_abs():  # una versión reducida: la espera de su rechazo sigue
		_m.estado.agenda_rechazos[carta] = libre
	_m.estado.agenda.assign(_m.estado.agenda.filter(func(p: Dictionary) -> bool: return String(p["carta_id"]) != carta))
	_m.agenda.anular_carta(carta)
	_m.estado.registrar_accion("ley_retirada", {"carta": carta, "motivo": "movilizacion"}, true)


func _terminar(_m: MotorTurno, st: Dictionary, sem: int, como: String) -> void:
	var act: Dictionary = st["act"]
	var g := String(act["g"])
	st["act"] = {}
	st["ult"] = sem
	st["gremios"][g] = sem
	var h: Array = st["hist"]
	h.append({"g": g, "carta": act["carta"], "como": como, "sem": sem, "fase": act["fase"]})
	while h.size() > 5:
		h.pop_front()
	var reg := {"fase": "fin", "g": g, "carta": act["carta"], "como": como}
	if como in ["cambio", "bono", "acuerdo"]:  # el acuerdo también es noticia
		reg.merge({"prensa": "evento_bueno", "ref": MovilizacionesTextos.ref_prensa(g, -1)})
	_m.estado.registrar_accion("movilizacion", reg, true)
	if como in ["desgaste", "agotado", "ley_caida", "acuerdo"]:
		_eventos.append(MovilizacionesTextos.fin(_m, act, como))


func avisar(ev: Dictionary) -> void:
	## Suma un aviso a los de la semana (lo usa la mesa de negociación).
	_eventos.append(ev)
