class_name CadenaNacional
extends RefCounted
## Cadena nacional (dueño, 14-dic-2026: «Cadena nacional y debates: discursos donde eliges el tono y eso mueve aprobación y tu relación con
## cada sector»). En gobierno puedes pedir los canales cuando quieras (cuesta capital y luego hay que esperar) o el país te los ofrece gratis
## por unas semanas tras una crisis, la Cuenta Pública o una promesa de campaña hecha ley. El discurso se arma con tres decisiones: el tema
## (qué destacas), el tono (empático, firme, técnico, combativo, conciliador) y el cierre (anuncio con costo fiscal, llamado a un acuerdo o
## mensaje breve). Resultado: aprobación nacional (más si el tono va con el tema y el tema con el motivo, menos si repites cadenas seguidas),
## extra en las regiones del perfil del tema, indicadores del tono y del cierre, y relación con cada sector (SectoresCadena) repartida entre
## sus personajes del elenco ampliado. Un tono arriesgado o la baja credibilidad pueden hacer que salga mal.
## Estado: estado.extra["cadena"] = {ult, hist: [semanas], op: {motivo, ref, sem, vence}, cur, ult_op}. Cada discurso es una entrada «ext» (módulo
## «cadena»); el azar es propio (Huella de la semilla y la semana): no toca el RNG de la partida y el replay da lo mismo.

var _ref: WeakRef
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


var _cfg_c: Dictionary = {}


func cfg() -> Dictionary:
	## leyes.json › cadena_debates › cadena ({} si no hay sección o está apagada).
	if _cfg_c.is_empty():
		var s: Dictionary = (_ref.get_ref() as MotorTurno).catalogo_leyes.get("cadena_debates", {})
		if bool(s.get("activo", false)):
			_cfg_c = s.get("cadena", {})
	return _cfg_c


func activo() -> bool:
	## ¿Hay cadena nacional en esta partida?
	return not cfg().is_empty()


func _st() -> Dictionary:
	var e := (_ref.get_ref() as MotorTurno).estado
	if not e.extra.has("cadena"):
		e.extra["cadena"] = {"ult": -1000, "hist": [], "op": {}, "cur": 0}
	return e.extra["cadena"]


func _de(lista_id: String, id: String) -> Dictionary:
	for x in cfg().get(lista_id, []):
		if String(x["id"]) == id:
			return x
	return {}


func tema(id: String) -> Dictionary:
	## Datos de un tema ({} si no existe).
	return _de("temas", id)


func tono(id: String) -> Dictionary:
	## Datos de un tono ({} si no existe).
	return _de("tonos", id)


func cierre(id: String) -> Dictionary:
	## Datos de un cierre ({} si no existe).
	return _de("cierres", id)


func oportunidad() -> Dictionary:
	## Cadena ofrecida por el país y aún vigente: {motivo, ref, sem, vence} ({} si no hay).
	var _m: MotorTurno = _ref.get_ref()
	if not activo() or _m.estado.etapa != "gobierno":
		return {}
	var op: Dictionary = _st()["op"]
	if op.is_empty() or _m.eventos.semana_abs() > int(op["vence"]):
		return {}
	return op


func motivo() -> String:
	## «propia» o el motivo de la oportunidad vigente («crisis», «cuenta_publica», «ley»).
	var op := oportunidad()
	return "propia" if op.is_empty() else String(op["motivo"])


func espera() -> int:
	## Semanas que faltan para poder pedir una cadena propia (0 = ya se puede).
	var _m: MotorTurno = _ref.get_ref()
	return maxi(0, int(_st()["ult"]) + int(cfg().get("semanas_espera", 0)) - _m.eventos.semana_abs())


func temas() -> Array[Dictionary]:
	## Temas que se pueden elegir ahora: los generales y los del motivo vigente (primero estos).
	var mot := motivo()
	var propios: Array[Dictionary] = []
	var generales: Array[Dictionary] = []
	for t in cfg().get("temas", []):
		var mots: Array = t["motivos"]
		if mots.is_empty():
			generales.append(t)
		elif mots.has(mot):
			propios.append(t)
	return propios + generales


func verificar() -> Dictionary:
	## ¿Se puede hablar en cadena nacional ahora? {ok, motivo, costo, gratis} o {ok: false, razon[, semanas]}.
	var _m: MotorTurno = _ref.get_ref()
	if not activo():
		return {"ok": false, "razon": "cadena_inactiva"}
	if _m.estado.etapa != "gobierno":
		return {"ok": false, "razon": "mundo_fuera_de_etapa"}
	var mot := motivo()
	if mot != "propia":
		return {"ok": true, "motivo": mot, "costo": 0.0, "gratis": true}
	if espera() > 0:
		return {"ok": false, "razon": "cadena_espera", "semanas": espera()}
	var costo := float(cfg()["costo_capital"])
	if _m.estado.ind("capital") < costo:
		return {"ok": false, "razon": "capital_insuficiente", "costo": costo}
	return {"ok": true, "motivo": mot, "costo": costo, "gratis": false}


func fatiga() -> float:
	## Multiplicador por cadenas recientes: fatiga^n con n las cadenas de las últimas ventana_fatiga semanas.
	var _m: MotorTurno = _ref.get_ref()
	var ahora := _m.eventos.semana_abs()
	var n := 0
	for s in _st()["hist"]:
		if ahora - int(s) < int(cfg()["ventana_fatiga"]):
			n += 1
	return pow(float(cfg()["fatiga"]), n)


func vista(tema_id: String, tono_id: String, cierre_id: String) -> Dictionary:
	## Lo que se espera del discurso antes de darlo: {ok, aprob, riesgo, mal, sectores: {sector: delta}, efectos, regiones: {perfil: extra}}
	## o {ok: false, razon}. Mismo cálculo que emitir (sin el sorteo).
	var _m: MotorTurno = _ref.get_ref()
	var t := tema(tema_id)
	var to := tono(tono_id)
	var ci := cierre(cierre_id)
	if t.is_empty() or to.is_empty() or ci.is_empty() or not temas().has(t):
		return {"ok": false, "razon": "cadena_invalida"}
	var c := cfg()
	var f := fatiga()
	var base := float(t["base"])
	if t.has("por_promesa"):
		var cumplidas := _m.estado.promesas_campana.size() - _m.estado.promesas_pendientes().size()
		base += float(t["por_promesa"]) * mini(cumplidas, int(t["tope_promesas"]))
	if (t["afines"] as Array).has(tono_id):
		base += float(c["bono_afin"])
	if (t["motivos"] as Array).has(motivo()):
		base *= float(c["encaje_motivo"])
	var aprob := base * float(to["mult"]) * f + float(ci["aprob"]) * f
	var riesgo := float(to["riesgo"]) + float(ci["riesgo"])
	if _m.estado.ind("aprobacion") < float(c["umbral_credibilidad"]):
		riesgo += float(c["riesgo_extra_baja_credibilidad"])
	var acc := {}
	SectoresCadena.sumar(acc, t["sectores"])
	SectoresCadena.sumar(acc, to["sectores"])
	SectoresCadena.sumar(acc, ci["sectores"])
	var reg := {}
	for p in t["regiones"]:
		reg[p] = float(t["regiones"][p]) * f
	return {"ok": true, "aprob": aprob, "riesgo": clampf(riesgo, 0.0, 1.0), "mal": float(to["mal"]), "sectores": acc,
		"efectos": (to["efectos"] as Array) + (ci["efectos"] as Array), "regiones": reg}


func emitir(tema_id: String, tono_id: String, cierre_id: String) -> Dictionary:
	## Da el discurso: {ok, salio_mal, delta, motivo, cambios: [{sector, nombre, delta, antes, despues}], reacciones, regiones} o
	## {ok: false, razon} sin cambiar nada. Queda en el guardado como entrada «ext» del módulo «cadena».
	var v := verificar()
	if not bool(v["ok"]):
		return v
	var vi := vista(tema_id, tono_id, cierre_id)
	if not bool(vi["ok"]):
		return vi
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": "cadena", "accion": "emitir", "a": "%s|%s" % [tema_id, tono_id], "b": cierre_id})
	return _ejecutar(tema_id, tono_id, cierre_id, v, vi)


func _ejecutar(tema_id: String, tono_id: String, cierre_id: String, v: Dictionary, vi: Dictionary) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var e := _m.estado
	var c := cfg()
	var st := _st()
	var sem := _m.eventos.semana_abs()
	var az := RandomNumberGenerator.new()
	az.seed = Huella.fnv32("%d:%d:cadena:%s:%s:%s" % [e.semilla, sem, tema_id, tono_id, cierre_id])
	var mal := az.randf() < float(vi["riesgo"])
	var texto := String(c["texto_motivo"])
	if not bool(v["gratis"]):
		_m.fx.sumar_ind("capital", -float(v["costo"]), texto)
		st["ult"] = sem
	(st["hist"] as Array).append(sem)
	while (st["hist"] as Array).size() > 8:
		(st["hist"] as Array).remove_at(0)
	var antes := e.ind("aprobacion")
	var delta := float(vi["mal"]) if mal else float(vi["aprob"])
	_m.fx.delta_aprobacion(delta, "", true)
	if not mal and not _m.regiones.pesos.is_empty():
		var perfiles: Dictionary = c["perfiles_region"]
		for p in vi["regiones"]:
			for rid in perfiles.get(p, []):
				_m.regiones.aplicar_delta(e, float(vi["regiones"][p]), String(rid), 0.0)
	_m.fx.anotar("aprobacion", texto, e.ind("aprobacion") - antes)
	for ef in vi["efectos"]:
		_m.fx.aplicar_efecto(ef, 1.0, "")
	var acc: Dictionary = vi["sectores"]
	if mal:
		for k in acc:
			if float(acc[k]) > 0.0:
				acc[k] = float(acc[k]) * float(c["mal_escala_favor"])
		SectoresCadena.sumar(acc, c["mal_sectores"])
	var t := tema(tema_id)
	var cambios := SectoresCadena.aplicar(_m, acc, String(t["ref"]))
	var mot := String(v["motivo"])
	st["op"] = {}
	e.registrar_accion("cadena_nacional", {"tema": tema_id, "tono": tono_id, "cierre": cierre_id, "motivo": mot, "mal": mal})
	return {"ok": true, "salio_mal": mal, "delta": e.ind("aprobacion") - antes, "motivo": mot, "cambios": cambios,
		"reacciones": SectoresCadena.reacciones(_m, cambios, "cadena:%d" % sem), "regiones": vi["regiones"] if not mal else {}}


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo «cadena».
	var p := String(ent["a"]).split("|")
	if p.size() != 2:
		return
	var v := verificar()
	if not bool(v["ok"]):
		return
	var vi := vista(p[0], p[1], String(ent["b"]))
	if bool(vi["ok"]):
		_ejecutar(p[0], p[1], String(ent["b"]), v, vi)


# ---------------------------------------------------------------- oportunidades
func eventos_semana(ocurridos: Array) -> Array[Dictionary]:
	## Paso 2 del turno (al final): si esta semana hubo una crisis, la Cuenta Pública o una promesa hecha ley, el país te ofrece la
	## cadena gratis por semanas_oportunidad semanas y aparece un aviso «cadena» en la cola. Sin decisión: si no hablas, vence.
	var res: Array[Dictionary] = []
	var _m: MotorTurno = _ref.get_ref()
	var e := _m.estado
	var c := cfg()
	if c.is_empty() or e.etapa != "gobierno":
		return res
	var st := _st()
	var g: Dictionary = c["gatillos"]
	var nueva := {}
	var ley := _ley_promesa(_m, st) if bool(g["ley_promesa"]) else ""
	if ley != "":
		nueva = {"motivo": "ley", "ref": ley}
	var crisis: Array = g["crisis"]
	var cuenta := String(g["cuenta_publica"])
	for ev in ocurridos:
		var id := String(ev.get("id", ""))
		if bool(ev.get("memoria", false)) or EscenarioEventos.de_escenario(id):
			continue  # ni un aviso de memoria ni las palabras del id de un evento de escenario ofrecen la cadena (EscenarioEventos)
		if id.begins_with(cuenta):
			nueva = {"motivo": "cuenta_publica", "ref": String(ev.get("titulo", ""))}
		var hubo := false
		for w: String in crisis:
			if id.contains(w):
				hubo = true
				break
		if hubo:
			nueva = {"motivo": "crisis", "ref": String(ev.get("titulo", ""))}
			break
	if nueva.is_empty():
		return res
	var sem := e.dias_carrera / e.dias_por_turno + e.turno_actual  # = semana_abs()
	if sem - int(st.get("ult_op", -1000)) < int(c["separacion_oportunidad"]):
		return res  # sin avalancha: una oferta cada separacion_oportunidad semanas
	st["ult_op"] = sem
	nueva["sem"] = sem
	nueva["vence"] = sem + int(c["semanas_oportunidad"]) - 1
	st["op"] = nueva
	var mo: Dictionary = c["motivos"][nueva["motivo"]]
	var menor: bool = String(nueva["motivo"]) != "cuenta_publica" and RitmoEventos.pantallas(ocurridos) > 0  # ritmo (la Cuenta Pública siempre se arma en su semana): en una semana que ya trae su evento, la oferta es un aviso breve que manda al Despacho
	if String(nueva["motivo"]) == "cuenta_publica":  # ritmo: la cadena con los anuncios es la pantalla de la Cuenta; su evento del calendario queda como aviso breve
		for ev in ocurridos:
			if String(ev.get("id", "")).begins_with(String(g["cuenta_publica"])):
				ev["menor"] = true
	var desc := String(mo["descripcion"]).replace("{ref}", String(nueva["ref"]))
	res.append({"id": "cadena_op_%d" % sem, "titulo": String(mo["titulo"]), "descripcion": (desc + " " + String(c["aviso_despacho"])) if menor else desc,
		"hora": String(c["hora"]), "votacion": null, "efectos": [], "menor": menor, "cadena": nueva.duplicate()})
	return res


func _ley_promesa(_m: MotorTurno, st: Dictionary) -> String:
	## Título de la última promesa de campaña aprobada como ley desde la lectura anterior del registro ("" si no hubo).
	var reg := _m.estado.registro_acciones
	var desde := int(st["cur"])
	if desde > reg.size():
		desde = 0
	st["cur"] = reg.size()
	var res := ""
	var pos := _m.mod.reg_idx.posiciones(reg, "votacion")  # solo las votaciones nuevas, en orden (IndiceRegistro)
	if pos.is_empty() or pos[-1] < desde:
		return res
	for j in range(IndiceRegistro.desde_pos(pos, desde), pos.size()):
		var a: Dictionary = reg[pos[j]]
		if a["etapa"] != "gobierno" or not bool(a["detalle"].get("aprobada", false)):
			continue
		var cid := String(a["detalle"].get("carta", ""))
		for p in _m.estado.promesas_campana:
			if p["carta_id"] == cid:
				res = String(p["titulo"])
	return res
