class_name MediosAccion
extends RefCounted
## Medios interactivos (dueño, 23-dic-2026: «medios de comunicación más interactivos»; docs/DECISIONES.md › «Medios interactivos»). La
## prensa ya titula sola cada semana (MotorPrensa); aquí el gobierno actúa con cada medio y eso tiene consecuencias: derecho a réplica
## ante un titular hostil (bien o recortada, según la relación con su periodista y el estilo del medio); filtraciones con fuente anónima,
## ciertas o no (se ve la solidez), que se desmienten (rinde ya; si era cierta sale a la luz después), se explican con datos (moderado)
## o se dejan pasar (si era cierta puede crecer); y avisaje estatal, que mejora la relación con un medio y, concentrado, trae escrutinio.
## La relación con cada medio es la de su periodista del elenco (ProfundidadPersonajes), la misma que MotorPrensa usa para la postura:
## lo que hagas aquí cambia cómo te titulan las semanas siguientes (por GDScript y por la ruta nativa por igual).
## Números en data/leyes.json › medios_accion; textos en data/medios_accion.json (solo presentación).
## Estado: estado.extra["medios"] = {ciclo, rep: {s, m: {medio: 1|-1}}, fil: {t, medio, s, vence, c, sol[, r]}, fil_ult, pend: [{s, medio,
## t}], av: [[semana, medio]], blo, hist: [{s, k, medio, r}]}. Cada acción es una entrada «ext» (módulo «medios»); el azar es propio
## (Huella de la semilla y la semana): no toca el RNG de la partida y el replay da lo mismo. No agrega eventos de pantalla.

const MODULO := "medios"
const RESPUESTAS := ["desmentir", "explicar", "ignorar"]
const _NADA := {}
var _ref: WeakRef


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


var _cfg_c: Dictionary = {}


func cfg() -> Dictionary:
	## leyes.json › medios_accion ({} si no hay sección o está apagada).
	if _cfg_c.is_empty():
		var s: Dictionary = (_ref.get_ref() as MotorTurno).catalogo_leyes.get("medios_accion", _NADA)
		if bool(s.get("activo", false)):
			_cfg_c = s
	return _cfg_c


func activo() -> bool:
	## ¿Se puede actuar con los medios? (sección encendida y prensa en curso: solo en gobierno).
	var _m: MotorTurno = _ref.get_ref()
	return not cfg().is_empty() and _m.mod.prensa.activa()


func _st() -> Dictionary:
	var e := (_ref.get_ref() as MotorTurno).estado
	if not e.extra.has("medios"):
		e.extra["medios"] = {"ciclo": e.ciclo, "rep": {"s": -1, "m": {}}, "fil": {}, "fil_ult": -1000, "pend": [], "av": [], "blo": -1000, "hist": []}
	var st: Dictionary = e.extra["medios"]
	if int(st["ciclo"]) != e.ciclo:  # periodo nuevo: lo pendiente del gobierno anterior no sigue
		st["ciclo"] = e.ciclo
		st["fil"] = {}
		st["pend"] = []
		st["rep"] = {"s": -1, "m": {}}
	return st


func _sem() -> int:
	return (_ref.get_ref() as MotorTurno).eventos.semana_abs()


func _azar(clave: String) -> float:
	## Número en [0, 1) fijo para la semilla y la clave.
	var e := (_ref.get_ref() as MotorTurno).estado
	return float(Huella.fnv32("%d:%s" % [e.semilla, clave]) % 10000) / 10000.0


func historial() -> Array:
	## Lo último que pasó con los medios, del más antiguo al más reciente: [{s, k, medio, r}] (k: replica, desmentir, explicar, ignorar,
	## revelada, crece, avisaje, escrutinio; r: 1 bien, -1 mal, 0 sin efecto).
	return (_ref.get_ref() as MotorTurno).estado.extra.get(MODULO, _NADA).get("hist", [])


func _anotar(st: Dictionary, k: String, medio: String, r: int) -> void:
	var h: Array = st["hist"]
	h.append({"s": _sem(), "k": k, "medio": medio, "r": r})
	while h.size() > int(cfg()["historial"]):
		h.pop_front()


# ---------------------------------------------------------------- relación
func periodista(medio: String) -> String:
	## Id del periodista del medio en el elenco ampliado ("" si no tiene).
	return String((_ref.get_ref() as MotorTurno).mod.prensa.medio(medio).get("personaje", ""))


func relacion(medio: String) -> float:
	## Relación con el medio (0 a 100): la de su periodista.
	return (_ref.get_ref() as MotorTurno).mod.prensa.relacion(periodista(medio))


func trato(medio: String) -> String:
	## «aliado», «neutral» u «hostil»: la postura del medio hacia el gobierno (sesgo, afinidad y relación), con los umbrales de los datos.
	var _m: MotorTurno = _ref.get_ref()
	var md := _m.mod.prensa.medio(medio)
	if md.is_empty():
		return "neutral"
	var p := _m.mod.prensa.postura(md)
	var u := float(cfg()["umbral_trato"])
	return "aliado" if p >= u else ("hostil" if p <= -u else "neutral")


func _mover_relacion(medio: String, d: float, ref: String) -> void:
	## Cambia la relación con el periodista del medio con los hechos de la agenda (con su rasgo y su memoria).
	var _m: MotorTurno = _ref.get_ref()
	var per := periodista(medio)
	var sc: Dictionary = _m.catalogo_leyes.get("cadena_debates", _NADA).get("sectores", _NADA)
	if d == 0.0 or per == "" or sc.is_empty() or not _m.mod.profundidad.activo():
		return
	_m.mod.profundidad.hechos(per, [[String(sc["hecho_a_favor"] if d > 0.0 else sc["hecho_en_contra"]), absf(d) / float(sc["relacion_por_hecho"]), ref]])


func _efectos(ef: Dictionary, medio: String, alcance: float, causa: String) -> float:
	## Aplica {aprob, capital, relacion} (la aprobación escalada por el alcance del medio). Devuelve el cambio de aprobación pedido.
	var _m: MotorTurno = _ref.get_ref()
	var a := float(ef.get("aprob", 0.0)) * alcance
	if a != 0.0:
		_m.fx.sumar_ind("aprobacion", a, causa)
	if float(ef.get("capital", 0.0)) != 0.0:
		_m.fx.sumar_ind("capital", float(ef["capital"]), causa)
	_mover_relacion(medio, float(ef.get("relacion", 0.0)), causa)
	return a


func _cobrar(costo: int) -> void:
	(_ref.get_ref() as MotorTurno).estado.pa_actual -= costo


func _sin_mov(costo: int) -> bool:
	return (_ref.get_ref() as MotorTurno).estado.pa_actual < costo


# ---------------------------------------------------------------- derecho a réplica
func replicas() -> Dictionary:
	## Réplicas pedidas en la semana en curso: {medio: 1 publicada bien, -1 recortada}.
	var st: Dictionary = (_ref.get_ref() as MotorTurno).estado.extra.get(MODULO, _NADA)
	var r: Dictionary = st.get("rep", _NADA)
	return r.get("m", _NADA) if int(r.get("s", -1)) == _sem() else _NADA


func _titular(medio: String) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var ed := _m.mod.prensa.ultima()
	if ed.is_empty() or int(ed["semana"]) != _sem():
		return _NADA
	for t in _m.mod.prensa.titulares(ed):
		if String(t["medio"]) == medio:
			return t
	return _NADA


func replica_vista(medio: String) -> Dictionary:
	## ¿Se puede pedir réplica a este medio ahora? {ok, prob, bien, mal, costo} o {ok: false, razon}.
	var _m: MotorTurno = _ref.get_ref()
	if not activo():
		return {"ok": false, "razon": "medios_inactivos"}
	var c: Dictionary = cfg()["replica"]
	var t := _titular(medio)
	if t.is_empty() or not (c["tonos"] as Array).has(String(t["tono"])):
		return {"ok": false, "razon": "medios_sin_titular_hostil"}
	if replicas().has(medio):
		return {"ok": false, "razon": "medios_replica_hecha"}
	if replicas().size() >= int(c["max_semana"]):
		return {"ok": false, "razon": "medios_tope_semana"}
	if _sin_mov(int(c["costo_mov"])):
		return {"ok": false, "razon": "medios_sin_movimientos", "costo": int(c["costo_mov"])}
	var md := _m.mod.prensa.medio(medio)
	var p := float(c["prob_base"]) + float(c["peso_relacion"]) * (relacion(medio) - float(_m.mod.prensa.cfg()["relacion_neutra"])) / float(_m.mod.prensa.cfg()["relacion_neutra"])
	p += float(c["por_estilo"].get(String(md.get("estilo", "")), 0.0))
	var al := float(md.get("alcance", 1.0))
	return {"ok": true, "prob": clampf(p, float(c["prob_min"]), float(c["prob_max"])), "costo": int(c["costo_mov"]),
		"bien": float(c["bien"]["aprob"]) * al, "mal": float(c["mal"]["aprob"]) * al}


func replicar(medio: String) -> Dictionary:
	## Pide derecho a réplica al medio: {ok, exito, delta} o {ok: false, razon} sin cambiar nada. Entrada «ext» (medios/replica).
	var v := replica_vista(medio)
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": MODULO, "accion": "replica", "a": medio, "b": ""})
	return _replicar(medio, v)


func _replicar(medio: String, v: Dictionary) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var c: Dictionary = cfg()["replica"]
	var st := _st()
	var sem := _sem()
	if int(st["rep"]["s"]) != sem:
		st["rep"] = {"s": sem, "m": {}}
	var exito := _azar("%d:replica:%s" % [sem, medio]) < float(v["prob"])
	_cobrar(int(v["costo"]))
	st["rep"]["m"][medio] = 1 if exito else -1
	var antes := _m.estado.ind("aprobacion")
	_efectos(c["bien"] if exito else c["mal"], medio, float(_m.mod.prensa.medio(medio).get("alcance", 1.0)), String(c["texto_motivo"]))
	_anotar(st, "replica", medio, 1 if exito else -1)
	return {"ok": true, "exito": exito, "delta": _m.estado.ind("aprobacion") - antes}


# ---------------------------------------------------------------- filtraciones
func filtracion() -> Dictionary:
	## Filtración abierta ({} si no hay): {t: tema, medio, s, vence, sol: «alta», «media» o «baja», resta: semanas para responder,
	## r: respuesta ya dada o ""}. La verdad (c) no se muestra.
	var st: Dictionary = (_ref.get_ref() as MotorTurno).estado.extra.get(MODULO, _NADA)
	var f: Dictionary = st.get("fil", _NADA)
	if f.is_empty() or not activo():
		return _NADA
	var c: Dictionary = cfg()["filtracion"]
	var s := float(f["sol"])
	return {"t": f["t"], "medio": f["medio"], "s": f["s"], "vence": f["vence"], "r": String(f.get("r", "")), "resta": maxi(0, int(f["vence"]) - _sem()),
		"sol": "alta" if s >= float(c["solidez_alta"]) else ("media" if s >= float(c["solidez_media"]) else "baja")}


func filtracion_vista(op: String) -> Dictionary:
	## ¿Se puede responder así? {ok, costo} o {ok: false, razon}.
	if not activo():
		return {"ok": false, "razon": "medios_inactivos"}
	var f := filtracion()
	if f.is_empty() or String(f["r"]) != "":
		return {"ok": false, "razon": "medios_sin_filtracion"}
	if not RESPUESTAS.has(op):
		return {"ok": false, "razon": "medios_respuesta_invalida"}
	var costo := int(cfg()["filtracion"][op].get("costo_mov", 0))
	if _sin_mov(costo):
		return {"ok": false, "razon": "medios_sin_movimientos", "costo": costo}
	return {"ok": true, "costo": costo}


func responder(op: String) -> Dictionary:
	## Responde la filtración abierta: «desmentir», «explicar» (con datos) o «ignorar». {ok, op, delta[, cierta]} o {ok: false, razon}
	## sin cambiar nada. La verdad solo se revela al explicar. Entrada «ext» (medios/filtracion).
	var v := filtracion_vista(op)
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": MODULO, "accion": "filtracion", "a": op, "b": ""})
	return _responder(op, int(v["costo"]))


func _responder(op: String, costo: int) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var c: Dictionary = cfg()["filtracion"]
	var st := _st()
	var f: Dictionary = st["fil"]
	var medio := String(f["medio"])
	var al := float(_m.mod.prensa.medio(medio).get("alcance", 1.0))
	var cierta := bool(f["c"])
	var causa := String(c["texto_motivo"])
	var antes := _m.estado.ind("aprobacion")
	_cobrar(costo)
	f["r"] = op
	var res := {"ok": true, "op": op}
	match op:
		"desmentir":  # rinde ahora como si fuera falsa; si era cierta, sale a la luz después
			_efectos(c["desmentir"]["falsa"], medio, al, causa)
			if cierta:
				(st["pend"] as Array).append({"s": _sem() + int(c["semanas_revelar"]), "medio": medio, "t": f["t"]})
			st["fil"] = {}
			_anotar(st, "desmentir", medio, 1)
		"explicar":
			_efectos(c["explicar"]["cierta" if cierta else "falsa"], medio, al, causa)
			res["cierta"] = cierta
			st["fil"] = {}
			_anotar(st, "explicar", medio, -1 if cierta else 1)
		_:  # ignorar: se resuelve al vencer el plazo
			_anotar(st, "ignorar", medio, 0)
	res["delta"] = _m.estado.ind("aprobacion") - antes
	return res


func _nueva_filtracion(st: Dictionary, sem: int) -> void:
	## Cada cada_semanas, con probabilidad prob y separación mínima, un medio (pesado por su gusto por las filtraciones y el rasgo de
	## su periodista) prepara una nota sobre un tema; la probabilidad de que sea cierta sube si el indicador del tema anda mal.
	var _m: MotorTurno = _ref.get_ref()
	var c: Dictionary = cfg()["filtracion"]
	if _m.estado.turno_actual < int(c["semana_min"]) or sem - int(st["fil_ult"]) < int(c["separacion"]) or sem % int(c["cada_semanas"]) != 0:
		return
	if _azar("%d:fil" % sem) >= float(c["prob"]):
		return
	var pesos: Dictionary = c["pesos_medio"]
	var total := 0.0
	var lista: Array = []
	for md in _m.mod.prensa.cfg()["medios"]:
		var w := float(pesos.get(String(md["id"]), 0.0))
		var per := String(md.get("personaje", ""))
		if per != "" and _m.mod.profundidad.activo() and String(_m.mod.profundidad.ficha(per).get("rasgo", "")) == String(c["rasgo_filtrador"]):
			w *= float(c["mult_filtrador"])
		if w > 0.0:
			total += w
			lista.append([String(md["id"]), total])
	if lista.is_empty():
		return
	var x := _azar("%d:fil_medio" % sem) * total
	var medio := String(lista.back()[0])
	for par in lista:
		if x < float(par[1]):
			medio = String(par[0])
			break
	var temas: Array = c["temas"]
	var t: Dictionary = temas[int(_azar("%d:fil_tema" % sem) * temas.size()) % temas.size()]
	var p := float(t["cierta"]) + float(c["solidez_medio"].get(medio, 0.0))
	if _m.estado.ind(String(t["ind"])) < float(t["bajo"]):
		p += float(t["extra"])
	p = clampf(p, 0.0, 1.0)
	st["fil"] = {"t": String(t["id"]), "medio": medio, "s": sem, "vence": sem + int(c["plazo"]), "c": _azar("%d:fil_c" % sem) < p, "sol": p}
	st["fil_ult"] = sem


func _vencer(st: Dictionary, sem: int) -> void:
	## Filtración sin respuesta (o ignorada) al vencer el plazo: si era cierta, puede crecer y otros medios la recogen.
	var _m: MotorTurno = _ref.get_ref()
	var f: Dictionary = st["fil"]
	if f.is_empty() or sem < int(f["vence"]):
		return
	var c: Dictionary = cfg()["filtracion"]
	var medio := String(f["medio"])
	st["fil"] = {}
	if bool(f["c"]) and _azar("%d:fil_crece" % int(f["s"])) < float(c["ignorar"]["prob_crece"]):
		_efectos(c["ignorar"]["crece"], medio, float(_m.mod.prensa.medio(medio).get("alcance", 1.0)), String(c["texto_motivo"]))
		_anotar(st, "crece", medio, -1)
	else:
		_anotar(st, "apagada", medio, 0)


func _revelar(st: Dictionary, sem: int) -> void:
	## Desmentidos de filtraciones ciertas que salen a la luz: castigo y traspié de la vocería (la prensa y las redes lo recogen).
	var _m: MotorTurno = _ref.get_ref()
	var pend: Array = st["pend"]
	if pend.is_empty() or int(pend[0]["s"]) > sem:
		return
	var c: Dictionary = cfg()["filtracion"]
	while not pend.is_empty() and int(pend[0]["s"]) <= sem:
		var p: Dictionary = pend.pop_front()
		var medio := String(p["medio"])
		_efectos(c["desmentir"]["cierta"], medio, float(_m.mod.prensa.medio(medio).get("alcance", 1.0)), String(c["texto_revelado"]))
		_m.estado.registrar_accion("voceria", {"tipo": "desmentido", "mal": true})
		_anotar(st, "revelada", medio, -1)


# ---------------------------------------------------------------- avisaje estatal
func _avisos(st: Dictionary, sem: int) -> Array:
	## Avisos de la ventana (los más viejos se descartan del estado).
	var c: Dictionary = cfg()["avisaje"]
	var av: Array = st["av"]
	while not av.is_empty() and sem - int(av[0][0]) >= int(c["ventana"]):
		av.pop_front()
	return av


func cuota(medio: String, extra := 0) -> float:
	## Parte del avisaje de la ventana que va a este medio (contando `extra` avisos más).
	var st: Dictionary = (_ref.get_ref() as MotorTurno).estado.extra.get(MODULO, _NADA)
	var c: Dictionary = cfg()["avisaje"]
	var n := extra
	var tot := extra
	for a in st.get("av", []):
		if _sem() - int(a[0]) < int(c["ventana"]):
			tot += 1
			n += 1 if String(a[1]) == medio else 0
	return float(n) / float(tot) if tot > 0 else 0.0


func avisaje_vista(medio: String) -> Dictionary:
	## ¿Se puede poner avisaje estatal en este medio? {ok, costo, fiscal, relacion, cuota, escrutinio} o {ok: false, razon[, semanas]}.
	var _m: MotorTurno = _ref.get_ref()
	if not activo():
		return {"ok": false, "razon": "medios_inactivos"}
	if _m.mod.prensa.medio(medio).is_empty():
		return {"ok": false, "razon": "medios_medio_invalido"}
	var c: Dictionary = cfg()["avisaje"]
	var st: Dictionary = _m.estado.extra.get(MODULO, _NADA)
	var blo := int(st.get("blo", -1000)) - _sem()
	if blo > 0:
		return {"ok": false, "razon": "medios_avisaje_bloqueado", "semanas": blo}
	var sem := _sem()
	for a in st.get("av", []):
		if int(a[0]) == sem:
			return {"ok": false, "razon": "medios_tope_semana"}
	if _sin_mov(int(c["costo_mov"])):
		return {"ok": false, "razon": "medios_sin_movimientos", "costo": int(c["costo_mov"])}
	if _m.estado.ind("fiscal") < float(c["costo_fiscal"]):
		return {"ok": false, "razon": "medios_sin_caja"}
	var n := 1
	for a in st.get("av", []):
		n += 1 if sem - int(a[0]) < int(c["ventana"]) else 0
	var q := cuota(medio, 1)
	return {"ok": true, "costo": int(c["costo_mov"]), "fiscal": float(c["costo_fiscal"]), "relacion": float(c["relacion"]), "cuota": q,
		"escrutinio": n >= int(c["min_avisos"]) and q >= float(c["umbral_cuota"])}


func avisar(medio: String) -> Dictionary:
	## Pone avisaje estatal en el medio: {ok, escrutinio} o {ok: false, razon} sin cambiar nada. Entrada «ext» (medios/avisaje).
	var v := avisaje_vista(medio)
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": MODULO, "accion": "avisaje", "a": medio, "b": ""})
	return _avisar(medio, v)


func _avisar(medio: String, v: Dictionary) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var c: Dictionary = cfg()["avisaje"]
	var st := _st()
	var sem := _sem()
	_cobrar(int(v["costo"]))
	_avisos(st, sem).append([sem, medio])
	var causa := String(c["texto_motivo"])
	_m.fx.sumar_ind("fiscal", -float(v["fiscal"]), causa)
	_mover_relacion(medio, float(v["relacion"]), causa)
	_anotar(st, "avisaje", medio, 1)
	if bool(v["escrutinio"]):  # avisaje concentrado: escrutinio público, molestia de los demás medios y avisaje en pausa
		var e: Dictionary = c["escrutinio"]
		_efectos({"aprob": e["aprob"], "capital": e["capital"]}, medio, 1.0, String(e["texto_motivo"]))
		for md in _m.mod.prensa.cfg()["medios"]:
			if String(md["id"]) != medio:
				_mover_relacion(String(md["id"]), float(e["relacion_otros"]), String(e["texto_motivo"]))
		st["blo"] = sem + int(c["bloqueo"])
		_anotar(st, "escrutinio", medio, -1)
	return {"ok": true, "escrutinio": bool(v["escrutinio"])}


# ---------------------------------------------------------------- semana y replay
func amanecer() -> void:
	## Después de la edición de la semana: desmentidos que salen a la luz, filtraciones que vencen y, a veces, una nueva.
	if not activo():
		return
	var _m: MotorTurno = _ref.get_ref()
	var sem := _sem()
	var c: Dictionary = cfg()["filtracion"]
	if not _m.estado.extra.has(MODULO) and (sem % int(c["cada_semanas"]) != 0 or _m.estado.turno_actual < int(c["semana_min"])):
		return  # sin acciones todavía: solo hace falta el estado el día que puede llegar una filtración
	var st := _st()
	_revelar(st, sem)
	_vencer(st, sem)
	if (st["fil"] as Dictionary).is_empty():
		_nueva_filtracion(st, sem)


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo «medios».
	match String(ent["accion"]):
		"replica":
			var v := replica_vista(String(ent["a"]))
			if bool(v["ok"]):
				_replicar(String(ent["a"]), v)
		"filtracion":
			var v := filtracion_vista(String(ent["a"]))
			if bool(v["ok"]):
				_responder(String(ent["a"]), int(v["costo"]))
		"avisaje":
			var v := avisaje_vista(String(ent["a"]))
			if bool(v["ok"]):
				_avisar(String(ent["a"]), v)
