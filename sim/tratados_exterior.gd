class_name TratadosExterior
extends RefCounted
## Tratados con los vecinos (parte de MotorExterior; dueño, 15-dic-2026: «tratados que se negocian por semanas»). Migración, comercio,
## aguas y fronteras (leyes.json › exterior › tratados; acuerdos FICTICIOS e ilustrativos). Se negocian por rondas de `semanas_ronda`
## semanas, una negociación a la vez: en cada ronda eliges la postura (ceder, equilibrio o firme), que cambia la probabilidad de cerrarla,
## la tensión y tu imagen. La ronda resulta según la relación y la tensión con el vecino; con `fallos_max` rondas fallidas la negociación se
## cae (sube la tensión). Con todas las rondas cerradas el Congreso lo ratifica (Art. 54 n.º 1 CPR: con el quórum que corresponda, aquí
## ley simple) y entra en vigor: baja la tensión, sube la relación y aplica sus efectos. Azar de las rondas propio (Huella.fnv32);
## la votación usa el azar del Congreso, como los acuerdos comerciales. Estado en estado.extra["exterior"]["trat"] = {neg: {id, ronda,
## fin, post, fallos} o {}, hechos: {id: "vigente"|"fracaso"|"rechazado"}}.

const _NADA := {}
var _ref: WeakRef
var _ext: WeakRef


func _init(p_motor: MotorTurno, p_ext: MotorExterior) -> void:
	_ref = weakref(p_motor)
	_ext = weakref(p_ext)


func _x() -> MotorExterior:
	return _ext.get_ref() as MotorExterior


func cfg() -> Dictionary:
	## leyes.json › exterior › tratado (reglas comunes).
	return _x().cfg()["tratado"]


func tratado(id: String) -> Dictionary:
	## Ficha de un tratado ({} si no existe).
	for t in _x().cfg().get("tratados", []):
		if String(t["id"]) == id:
			return t
	return _NADA


func lista(iso: String = "") -> Array:
	## Tratados (de un vecino, o todos) con su situación: [{…ficha, estado: "libre"|"negociando"|"vigente"|"fracaso"|"rechazado"}].
	var out: Array = []
	var st: Dictionary = _st()
	for t in _x().cfg().get("tratados", []):
		if iso != "" and String(t["iso"]) != iso:
			continue
		var f: Dictionary = t.duplicate()
		var neg: Dictionary = st["neg"]
		f["estado"] = "negociando" if String(neg.get("id", "")) == String(t["id"]) else String(st["hechos"].get(String(t["id"]), "libre"))
		out.append(f)
	return out


func _st() -> Dictionary:
	return _x().st()["trat"]


func negociacion() -> Dictionary:
	## Negociación en curso ({id, ronda, fin, post, fallos}) o {}.
	return _st()["neg"]


func prob_ronda(post: String = "") -> float:
	## Probabilidad de cerrar la ronda en curso con la postura `post` («» = la elegida).
	var neg := negociacion()
	if neg.is_empty():
		return 0.0
	var c := cfg()
	var iso := String(tratado(String(neg["id"]))["iso"])
	var p := post if post != "" else String(neg["post"])
	var m: MotorTurno = _ref.get_ref()
	var neutral := float(m.catalogo_leyes["mundo"]["relacion_neutral"])
	var rel := m.eventos.relacion_exterior(iso, float(m.catalogo_leyes["mundo"]["relaciones_iniciales"].get(iso, neutral)))
	var x := float(c["exito_base"]) + float(c["exito_por_relacion"]) * (rel - neutral) + float(c["exito_por_tension"]) * _x().tension(iso)
	x += float(c["posturas"][p]["prob"])
	return clampf(x, float(c["exito_min"]), float(c["exito_max"]))


func verificar(id: String) -> Dictionary:
	## ¿Se puede empezar a negociar el tratado? {ok} o {ok:false, razon}.
	var e := (_ref.get_ref() as MotorTurno).estado
	if not _x().activo():
		return {"ok": false, "razon": "exterior_fuera_de_etapa"}
	var t := tratado(id)
	if t.is_empty():
		return {"ok": false, "razon": "exterior_invalido"}
	if _st()["hechos"].get(id, "") == "vigente":
		return {"ok": false, "razon": "tratado_vigente"}
	if not negociacion().is_empty():
		return {"ok": false, "razon": "tratado_negociando"}
	var c := cfg()
	if e.pa_actual < int(c["costo_movimientos"]):
		return {"ok": false, "razon": "pa_insuficiente", "costo": int(c["costo_movimientos"])}
	if e.ind("capital") < float(c["costo_capital"]):
		return {"ok": false, "razon": "exterior_sin_capital"}
	return {"ok": true}


func negociar(id: String) -> Dictionary:
	## Abre la negociación (primera ronda, postura «equilibrio»). {ok, fin} o {ok:false, razon} sin cambiar nada.
	var v := verificar(id)
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": "exterior", "accion": "tratado", "a": id, "b": ""})
	return _negociar(id)


func _negociar(id: String) -> Dictionary:
	var m: MotorTurno = _ref.get_ref()
	var c := cfg()
	m.estado.pa_actual -= int(c["costo_movimientos"])
	m.fx.sumar_ind("capital", -float(c["costo_capital"]), String(_x().cfg()["texto_motivo"]))
	var fin := m.eventos.semana_abs() + int(c["semanas_ronda"])
	_st()["neg"] = {"id": id, "ronda": 1, "fin": fin, "post": "equilibrio", "fallos": 0}
	_st()["hechos"].erase(id)
	m.estado.registrar_accion("tratado", {"id": id, "accion": "negociar"}, true)
	return {"ok": true, "fin": fin}


func postura(post: String) -> Dictionary:
	## Cambia la postura de la ronda en curso. {ok} o {ok:false, razon}.
	var neg := negociacion()
	if neg.is_empty():
		return {"ok": false, "razon": "tratado_sin_negociacion"}
	if not cfg()["posturas"].has(post):
		return {"ok": false, "razon": "exterior_invalido"}
	if String(neg["post"]) == post:
		return {"ok": true}
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": "exterior", "accion": "postura", "a": String(neg["id"]), "b": post})
	neg["post"] = post
	return {"ok": true}


func amanecer() -> void:
	## Cierra la ronda que vence: la postura aplica su efecto, la ronda resulta o no, y con todas cerradas vota el Congreso.
	var m: MotorTurno = _ref.get_ref()
	var neg := negociacion()
	if neg.is_empty() or m.eventos.semana_abs() < int(neg["fin"]):
		return
	var c := cfg()
	var id := String(neg["id"])
	var t := tratado(id)
	var iso := String(t["iso"])
	var pc: Dictionary = c["posturas"][String(neg["post"])]
	var motivo := String(_x().cfg()["texto_motivo"])
	var p := prob_ronda()
	for ef in pc["efectos"]:
		m.fx.sumar_ind(String(ef["ind"]), float(ef["delta"]), motivo)
	_x().sumar_tension(iso, float(pc["tension"]))
	var ok := float(Huella.fnv32("%d:%s:%d:tratado" % [m.estado.semilla, id, int(neg["fin"])]) % 10000) / 10000.0 < p
	m.estado.registrar_accion("tratado_ronda", {"id": id, "ronda": int(neg["ronda"]), "ok": ok}, true)
	if not ok:
		neg["fallos"] = int(neg["fallos"]) + 1
		if int(neg["fallos"]) >= int(c["fallos_max"]):
			_cerrar(id, "fracaso")
			return
	elif int(neg["ronda"]) >= int(t["rondas"]):
		var aprobada := bool(m.legal.votar(m.estado, String(c["tipo_ley"]))["aprobada"])
		_cerrar(id, "vigente" if aprobada else "rechazado")
		return
	else:
		neg["ronda"] = int(neg["ronda"]) + 1
	neg["fin"] = m.eventos.semana_abs() + int(c["semanas_ronda"])


func _cerrar(id: String, fin: String) -> void:
	var m: MotorTurno = _ref.get_ref()
	var c := cfg()
	var t := tratado(id)
	var iso := String(t["iso"])
	var motivo := String(_x().cfg()["texto_motivo"])
	_st()["neg"] = {}
	_st()["hechos"][id] = fin
	if fin == "vigente":
		_x().sumar_tension(iso, float(t["tension"]))
		_x().sumar_relacion(iso, float(t["relacion"]))
		for ef in t["efectos"]:
			m.fx.sumar_ind(String(ef["ind"]), float(ef["delta"]), motivo)
		if not (t["economia"] as Dictionary).is_empty():
			m.economia.ajustar(t["economia"])
	elif fin == "fracaso":
		var f: Dictionary = c["fracaso"]
		_x().sumar_tension(iso, float(f["tension"]))
		_x().sumar_relacion(iso, float(f["relacion"]))
		m.fx.sumar_ind("capital", float(f["capital"]), motivo)
	else:
		var r: Dictionary = c["rechazo_congreso"]
		_x().sumar_relacion(iso, float(r["relacion"]))
		m.fx.sumar_ind("capital", float(r["capital"]), motivo)
	m.estado.registrar_accion("tratado_cierre", {"id": id, "resultado": fin, "iso": iso}, true)


func reproducir(ent: Dictionary) -> void:
	## Replay de las entradas «tratado» y «postura» del módulo «exterior».
	if String(ent["accion"]) == "tratado":
		if bool(verificar(String(ent["a"]))["ok"]):
			_negociar(String(ent["a"]))
	elif String(ent["accion"]) == "postura":
		var neg := negociacion()
		if not neg.is_empty() and String(neg["id"]) == String(ent["a"]) and cfg()["posturas"].has(String(ent["b"])):
			neg["post"] = String(ent["b"])
