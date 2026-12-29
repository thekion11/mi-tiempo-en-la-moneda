class_name MotorAcuerdos
extends RefCounted
## Acuerdos económicos y TLC (V3-13, V3-14 y P07-08; docs/DISENO_SISTEMAS_V3.md §F). Catálogo en data/acuerdos.json: los vigentes reales
## (lista oficial de SUBREI, con fuente) y otros inventados, rotulados así. Desde el gobierno se negocia un acuerdo nuevo o se moderniza un
## capítulo de uno vigente (movimientos, capital y semanas); al terminar, resulta según la relación con los socios y el Congreso lo ratifica.
## Los acuerdos nuevos y los capítulos modernizados empujan cada semana la inversión y el crecimiento (los reales de partida ya están en la
## economía inicial). Cada tanto un país propone un acuerdo: aceptarlo abre la negociación; rechazarlo baja la relación.
## Cifras en data/leyes.json › acuerdos. Estado: estado.extra["acuerdos"] = {vig: {id: semana}, caps: {id: [capitulo]}, neg: {} o
## {id, cap, fin, bono}, resp: {inicio: "aceptar"|"rechazar"}}. Cada acción es una entrada «ext» (módulo «acuerdos»); el azar del
## resultado y de quién propone es propio (semilla, semana e id), y la ratificación usa la votación del Congreso.

var catalogo: Dictionary = {}  # data/acuerdos.json (lo entrega Partida.armar)
var _ref: WeakRef
var _azar := RandomNumberGenerator.new()
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


var _cfg_c: Dictionary = {}  # caché de la sección de leyes (los datos no se reemplazan durante la partida; solo se ajustan en su lugar)


func _cfg() -> Dictionary:
	if _cfg_c.is_empty():
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes.get("acuerdos", {})
	return _cfg_c


func _st() -> Dictionary:
	return (_ref.get_ref() as MotorTurno).estado.extra.get("acuerdos", {"vig": {}, "caps": {}, "neg": {}, "resp": {}})


func _st_rw() -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if not _m.estado.extra.has("acuerdos"):
		_m.estado.extra["acuerdos"] = {"vig": {}, "caps": {}, "neg": {}, "resp": {}}
	return _m.estado.extra["acuerdos"]


func acuerdo(id: String) -> Dictionary:
	## Ficha del catálogo ({id, nombre, tipo, socios, vigor, peso, real, vigente, rotulo, fuente}) o {} si no existe.
	for a in catalogo.get("lista", []):
		if String(a["id"]) == id:
			return a
	return {}


func vigente(id: String) -> bool:
	## ¿Está vigente? Los reales desde el inicio, los demás si se ratificaron en esta partida.
	var a := acuerdo(id)
	return not a.is_empty() and (bool(a["vigente"]) or (_st()["vig"] as Dictionary).has(id))


func capitulos_de(id: String) -> Array:
	## Capítulos modernizados de un acuerdo en esta partida.
	return (_st()["caps"] as Dictionary).get(id, [])


func negociacion() -> Dictionary:
	## Negociación en curso ({id, cap, fin, bono}) o {} si no hay.
	return _st()["neg"]


func relacion_socios(id: String) -> float:
	## Relación media de Chile con los socios del acuerdo.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var socios: Array = acuerdo(id).get("socios", [])
	if socios.is_empty():
		return float(_cfg()["relacion_neutral"])
	var s := 0.0
	for iso in socios:
		s += _m.mod.mundo.relacion(String(iso))
	return s / float(socios.size())


func prob_exito(id: String, bono: float = 0.0) -> float:
	## Probabilidad de que la negociación resulte: sube con la relación media de los socios.
	var c := _cfg()
	return clampf(float(c["exito_base"]) + bono + float(c["exito_por_relacion"]) * (relacion_socios(id) - float(c["relacion_neutral"])), float(c["exito_min"]), float(c["exito_max"]))


func lista() -> Array[Dictionary]:
	## Catálogo con su situación: [{…ficha, esta_vigente, capitulos, negociando}].
	var out: Array[Dictionary] = []
	var neg := negociacion()
	for a in catalogo.get("lista", []):
		var f: Dictionary = a.duplicate()
		f["esta_vigente"] = vigente(String(a["id"]))
		f["capitulos"] = capitulos_de(String(a["id"]))
		f["negociando"] = not neg.is_empty() and String(neg["id"]) == String(a["id"])
		out.append(f)
	return out


func _capitulo_valido(cap: String) -> bool:
	for c in _cfg()["capitulos"]:
		if String(c["id"]) == cap:
			return true
	return false


func verificar(accion: String, id: String, cap: String = "", sin_costo_pa: bool = false) -> Dictionary:
	## ¿Se puede negociar (accion «negociar») o modernizar (accion «modernizar», con capítulo) ahora? {ok, costo, costo_capital} o {ok:false, razon}.
	var e := (_ref.get_ref() as MotorTurno).estado
	var c := _cfg()
	if c.is_empty() or e.etapa != "gobierno":
		return {"ok": false, "razon": "acuerdo_fuera_de_etapa"}
	var a := acuerdo(id)
	if a.is_empty() or (accion != "negociar" and accion != "modernizar"):
		return {"ok": false, "razon": "acuerdo_invalido"}
	if accion == "negociar" and vigente(id):
		return {"ok": false, "razon": "acuerdo_ya_vigente"}
	if accion == "modernizar":
		if not vigente(id):
			return {"ok": false, "razon": "acuerdo_no_vigente"}
		if SuspensionAcuerdos.suspendido(self, id):
			return {"ok": false, "razon": "acuerdo_suspendido"}
		if not _capitulo_valido(cap):
			return {"ok": false, "razon": "acuerdo_invalido"}
		if capitulos_de(id).has(cap):
			return {"ok": false, "razon": "acuerdo_capitulo_hecho"}
	if not negociacion().is_empty():
		return {"ok": false, "razon": "acuerdo_negociando"}
	var costo := 0 if sin_costo_pa else int(c["costo_movimientos"])
	if e.pa_actual < costo:
		return {"ok": false, "razon": "pa_insuficiente", "costo": costo}
	if e.ind("capital") < float(c["costo_capital"]):
		return {"ok": false, "razon": "acuerdo_sin_capital"}
	return {"ok": true, "costo": costo, "costo_capital": float(c["costo_capital"])}


func negociar(id: String) -> Dictionary:
	## Empieza a negociar un acuerdo nuevo. {ok, fin} o {ok:false, razon} sin cambiar nada.
	return _empezar("negociar", id, "")


func modernizar(id: String, cap: String) -> Dictionary:
	## Empieza a negociar un capítulo nuevo de un acuerdo vigente. {ok, fin} o {ok:false, razon} sin cambiar nada.
	return _empezar("modernizar", id, cap)


func _empezar(accion: String, id: String, cap: String, bono: float = 0.0) -> Dictionary:
	var v := verificar(accion, id, cap, bono > 0.0)
	if not bool(v["ok"]):
		return v
	if bono <= 0.0:
		(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": "acuerdos", "accion": accion, "a": id, "b": cap})
	return _iniciar(accion, id, cap, v, bono)


func _iniciar(accion: String, id: String, cap: String, v: Dictionary, bono: float) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var c := _cfg()
	_m.estado.pa_actual -= int(v["costo"])
	_m.fx.sumar_ind("capital", -float(v["costo_capital"]), String(c["texto_motivo"]))
	var fin := _m.eventos.semana_abs() + int(c["semanas_negociacion" if accion == "negociar" else "semanas_modernizacion"])
	_st_rw()["neg"] = {"id": id, "cap": cap, "fin": fin, "bono": bono}
	_m.estado.registrar_accion("acuerdo", {"accion": accion, "id": id, "capitulo": cap})
	return {"ok": true, "fin": fin}


func propuesta() -> Dictionary:
	## Propuesta de un país abierta ahora (P07-08): {inicio, id, iso, vence} o {} si no hay.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var c := _cfg()
	if c.is_empty() or _m.estado.etapa != "gobierno":
		return {}
	var p: Dictionary = c["propuestas"]
	var sem := _m.eventos.semana_abs()
	var ini := sem - posmod(sem, int(p["cada_semanas"]))
	if sem - ini >= int(p["plazo_semanas"]) or (_st()["resp"] as Dictionary).has(str(ini)):
		return {}
	var cands: Array = []
	var total := 0.0
	for a in catalogo.get("lista", []):
		if not bool(a["real"]) and not vigente(String(a["id"])) and not (a["socios"] as Array).is_empty():
			var neg := negociacion()
			if neg.is_empty() or String(neg["id"]) != String(a["id"]):
				cands.append(a)
				total += maxf(relacion_socios(String(a["id"])), 1.0)
	if cands.is_empty():
		return {}
	_azar.seed = Huella.fnv32("%d:%d:acuerdo_propuesta" % [_m.estado.semilla, ini])
	var r := _azar.randf() * total
	for a in cands:
		r -= maxf(relacion_socios(String(a["id"])), 1.0)
		if r <= 0.0:
			return {"inicio": ini, "id": String(a["id"]), "iso": String(a["socios"][0]), "vence": ini + int(p["plazo_semanas"])}
	var u: Dictionary = cands.back()
	return {"inicio": ini, "id": String(u["id"]), "iso": String(u["socios"][0]), "vence": ini + int(p["plazo_semanas"])}


func responder(aceptar: bool) -> Dictionary:
	## Acepta (empieza la negociación sin costo de movimientos y con bono de éxito) o rechaza (baja la relación) la propuesta abierta.
	## {ok, id} o {ok:false, razon} sin cambiar nada.
	var pr := propuesta()
	if pr.is_empty():
		return {"ok": false, "razon": "acuerdo_sin_propuesta"}
	var bono := float(_cfg()["propuestas"]["bono_exito"])
	if aceptar:
		var v := verificar("negociar", String(pr["id"]), "", true)
		if not bool(v["ok"]):
			return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": "acuerdos", "accion": "aceptar" if aceptar else "rechazar", "a": String(pr["id"]), "b": ""})
	return _responder(pr, aceptar, bono)


func _responder(pr: Dictionary, aceptar: bool, bono: float) -> Dictionary:
	var p: Dictionary = _cfg()["propuestas"]
	_st_rw()["resp"][str(int(pr["inicio"]))] = "aceptar" if aceptar else "rechazar"
	(_ref.get_ref() as MotorTurno).mod.mundo.sumar_relacion(String(pr["iso"]), float(p["relacion_aceptar" if aceptar else "relacion_rechazar"]))
	if aceptar:
		_iniciar("negociar", String(pr["id"]), "", verificar("negociar", String(pr["id"]), "", true), bono)
	return {"ok": true, "id": String(pr["id"])}


func efecto_semanal() -> Dictionary:
	## Empuje semanal a la economía de los acuerdos nuevos y capítulos modernizados, menos los reales suspendidos: {inversion, crecimiento}, con tope.
	var c := _cfg()
	var peso := 0.0
	var st := _st()
	for id in st["vig"]:
		peso += 0.0 if SuspensionAcuerdos.suspendido(self, String(id)) else float(acuerdo(String(id)).get("peso", 0.0))
	for id in st["caps"]:
		peso += 0.0 if SuspensionAcuerdos.suspendido(self, String(id)) else float(acuerdo(String(id)).get("peso", 0.0)) * float(c["peso_capitulo"]) * float((st["caps"][id] as Array).size())
	peso -= SuspensionAcuerdos.peso_suspendido(self)
	var out := {}
	for k in c["efecto_semanal"]:
		out[k] = clampf(peso * float(c["efecto_semanal"][k]), -float(c["tope_semanal"][k]), float(c["tope_semanal"][k]))
	return out


func amanecer() -> void:
	## Cierra la negociación que vence (resultado y ratificación) y aplica el empuje semanal a la economía.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if _cfg().is_empty() or _m.estado.etapa != "gobierno":
		return
	SuspensionAcuerdos.semana(self)
	if not _m.estado.extra.has("acuerdos"):
		return
	var st := _st_rw()
	var neg: Dictionary = st["neg"]
	if not neg.is_empty() and _m.eventos.semana_abs() >= int(neg["fin"]):
		_cerrar(neg)
	var ef := efecto_semanal()
	var hay := false
	for k in ef:
		hay = hay or float(ef[k]) != 0.0
	if hay:
		_m.economia.ajustar(ef)


func _cerrar(neg: Dictionary) -> void:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var c := _cfg()
	var e := _m.estado
	var st := _st_rw()
	var id := String(neg["id"])
	var cap := String(neg["cap"])
	st["neg"] = {}
	_azar.seed = Huella.fnv32("%d:%d:acuerdo:%s:%s" % [e.semilla, _m.eventos.semana_abs(), id, cap])
	var exito := _azar.randf() < prob_exito(id, float(neg["bono"]))
	var ratificado := false
	if exito:
		ratificado = bool(_m.legal.votar(e, String(c["tipo_ley"]))["aprobada"])
	var socios: Array = acuerdo(id)["socios"]
	for iso in socios:
		_m.mod.mundo.sumar_relacion(String(iso), float(c["relacion_ratificado" if ratificado else "relacion_fracaso"]) / float(socios.size()))
	if ratificado:
		if cap == "":
			st["vig"][id] = _m.eventos.semana_abs()
			SuspensionAcuerdos.al_firmar(self, id)
		else:
			var caps: Array = (st["caps"] as Dictionary).get(id, []).duplicate()
			caps.append(cap)
			st["caps"][id] = caps
	elif exito:
		_m.fx.sumar_ind("capital", float(c["capital_rechazo_congreso"]), String(c["texto_motivo"]))
	e.registrar_accion("acuerdo_cierre", {"id": id, "capitulo": cap, "exito": exito, "ratificado": ratificado})


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo acuerdos.
	var accion := String(ent["accion"])
	if accion == "negociar" or accion == "modernizar":
		var v := verificar(accion, String(ent["a"]), String(ent["b"]))
		if bool(v["ok"]):
			_iniciar(accion, String(ent["a"]), String(ent["b"]), v, 0.0)
	elif accion == "responder" or accion == "dejar":
		if bool(SuspensionAcuerdos.verificar(self, accion, String(ent["a"]), String(ent["b"]))["ok"]):
			SuspensionAcuerdos.aplicar(self, accion, String(ent["a"]), String(ent["b"]))
	elif accion == "aceptar" or accion == "rechazar":
		var pr := propuesta()
		if not pr.is_empty() and String(pr["id"]) == String(ent["a"]):
			_responder(pr, accion == "aceptar", float(_cfg()["propuestas"]["bono_exito"]))
