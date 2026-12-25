class_name TendenciaRedes
extends RefCounted
## Tendencia del día del muro de redes (dueño, 15-dic-2026, idea 5 aprobada: «una tendencia del día que puede volver viral un error»).
## Cada semana de gobierno, al sacar la foto del muro (MotorRedes.foto), la tendencia sale de los hechos desde la foto anterior: un traspié
## de la vocería o de las redes, una carta que resta aprobación, un escándalo de ministro, una respuesta fallida, una protesta regional, un
## incidente con un vecino, una crisis, una ley que cae o se aprueba, una obra terminada. Gana el hecho de más peso (leyes.json › redes ›
## tendencia › tipos); sin ninguno, a veces un rumor falso (bulo) o un tema liviano sin riesgo. Puede volverse viral con una probabilidad
## que sube si la aprobación es baja y que cambia según tu respuesta (desmentir, pedir disculpas, contraatacar o ignorar, una por semana).
## Al amanecer de la semana siguiente se resuelve: si es viral, aplica los efectos del tipo × el de la respuesta, con tope por indicador,
## y queda en el registro para la prensa (hecho «viral»). Azar propio (Huella.fnv32 de la semilla y la semana): no toca el de la partida.
## Solo guarda claves y referencias; los textos (etiqueta, origen, reacciones) los arma la interfaz desde data/prensa.json › tendencia.
## Estado: estado.extra["tendencia"] = {s: semana, cur: cursor del registro, t: {tipo, ref, cat, iso, reg, h, a}, r: respuesta,
## ant: {tipo, ref, h, viral, resp, efectos}}.

const _NADA := {}
var _ref: WeakRef


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


var _cfg_c: Dictionary = {}


func cfg() -> Dictionary:
	## Sección leyes.json › redes › tendencia ({} si no existe: sin tendencia).
	if _cfg_c.is_empty():
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes["redes"].get("tendencia", {})
	return _cfg_c


func activa() -> bool:
	## ¿Hay tendencia? (datos encendidos, redes activas y etapa de gobierno).
	var c := cfg()
	var _m: MotorTurno = _ref.get_ref()
	return not c.is_empty() and bool(c["activo"]) and _m.estado.etapa == "gobierno" and _m.redes.activa()


func st() -> Dictionary:
	## Estado de la tendencia (solo lectura; {} antes de la primera).
	return (_ref.get_ref() as MotorTurno).estado.extra.get("tendencia", _NADA)


func actual() -> Dictionary:
	## Tendencia de esta semana: {tipo, ref, cat, iso, reg, h, a} o {} si no hay.
	var s := st()
	if s.is_empty() or int(s["s"]) != (_ref.get_ref() as MotorTurno).eventos.semana_abs():
		return _NADA
	return s["t"]


func respuesta() -> String:
	## Respuesta dada esta semana («» si aún no respondes).
	return String(st().get("r", "")) if not actual().is_empty() else ""


func anterior() -> Dictionary:
	## Cómo terminó la tendencia de la semana pasada: {tipo, ref, h, viral, resp, efectos} o {}.
	return st().get("ant", _NADA)


func tipo_cfg(tipo: String) -> Dictionary:
	## Ficha numérica de un tipo de tendencia ({} si no existe).
	return cfg().get("tipos", _NADA).get(tipo, _NADA)


func clase() -> String:
	## Clase de la tendencia actual: error, crisis, bulo, positivo o neutro («» sin tendencia).
	var t := actual()
	return String(tipo_cfg(String(t["tipo"])).get("clase", "")) if not t.is_empty() else ""


func _resp_cfg(id: String) -> Dictionary:
	for r in cfg().get("respuestas", []):
		if String(r["id"]) == id:
			return r
	return _NADA


func _mult(resp: String, cl: String, k: String) -> float:
	## Multiplicador de una respuesta para la clase (prob o efecto); 1 sin respuesta o si la clase no lo cambia.
	return float(_resp_cfg(resp).get("clases", _NADA).get(cl, _NADA).get(k, 1.0))


func prob_viral(resp: String = "-") -> float:
	## Probabilidad de volverse viral de la tendencia actual con la respuesta `resp` («-» = la que ya diste o ninguna).
	var t := actual()
	if t.is_empty():
		return 0.0
	var c := cfg()
	var tp := tipo_cfg(String(t["tipo"]))
	if float(tp.get("prob", 0.0)) <= 0.0:
		return 0.0
	var r := respuesta() if resp == "-" else resp
	var p := float(tp["prob"]) + float(c["prob_por_desaprobacion"]) * maxf(0.0, float(c["aprobacion_neutra"]) - float(t["a"])) / float(c["aprobacion_neutra"])
	return clampf(p * _mult(r, String(tp["clase"]), "prob"), float(c["prob_min"]), float(c["prob_max"]))


func efectos_viral(resp: String = "-") -> Array:
	## Efectos si se vuelve viral con la respuesta `resp`, ya con su tope: [{ind, delta[, alcance]}] (vista y resolución usan lo mismo).
	var t := actual()
	return _efectos(t, respuesta() if resp == "-" else resp) if not t.is_empty() else []


func _efectos(t: Dictionary, resp: String) -> Array:
	var c := cfg()
	var tp := tipo_cfg(String(t["tipo"]))
	var k := _mult(resp, String(tp.get("clase", "")), "efecto")
	var res: Array = []
	var suma := {}
	for ef in tp.get("efectos", []):
		var ind := String(ef["ind"])
		var tope := float(c["tope_aprobacion"] if ind == "aprobacion" else c["tope_otros"])
		if ind == "tension":
			tope = absf(float(ef["delta"])) * 2.0
		var d := clampf(float(ef["delta"]) * k, -tope - float(suma.get(ind, 0.0)), tope - float(suma.get(ind, 0.0)))
		suma[ind] = float(suma.get(ind, 0.0)) + d
		var x := {"ind": ind, "delta": d}
		if ef.has("alcance"):
			x["alcance"] = ef["alcance"]
		res.append(x)
	return res


func verificar(resp: String) -> Dictionary:
	## ¿Se puede responder ahora? {ok} o {ok:false, razon}.
	if not activa() or actual().is_empty():
		return {"ok": false, "razon": "tendencia_sin_tendencia"}
	if clase() in ["positivo", "neutro"]:
		return {"ok": false, "razon": "tendencia_sin_riesgo"}
	if respuesta() != "":
		return {"ok": false, "razon": "tendencia_ya_respondida"}
	if _resp_cfg(resp).is_empty():
		return {"ok": false, "razon": "tendencia_respuesta_invalida"}
	return {"ok": true}


func responder(resp: String) -> Dictionary:
	## Responde a la tendencia: aplica el costo inmediato de la respuesta y cambia su riesgo. {ok, prob, efectos} o {ok:false, razon}.
	var v := verificar(resp)
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": "tendencia", "accion": "responder", "a": resp, "b": ""})
	return _responder(resp)


func _responder(resp: String) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var s: Dictionary = _m.estado.extra["tendencia"]
	s["r"] = resp
	var inm: Array = _resp_cfg(resp)["inmediato"]
	for ef in inm:
		_m.fx.sumar_ind(String(ef["ind"]), float(ef["delta"]), String(cfg()["texto_motivo"]))
	_m.estado.registrar_accion("tendencia_respuesta", {"tipo": String(s["t"]["tipo"]), "resp": resp}, true)
	return {"ok": true, "prob": prob_viral(), "efectos": inm}


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo «tendencia».
	if String(ent["accion"]) == "responder" and bool(verificar(String(ent["a"]))["ok"]):
		_responder(String(ent["a"]))


func amanecer() -> void:
	## Al amanecer de gobierno: resuelve la tendencia de la semana anterior (¿se volvió viral?) y aplica sus efectos.
	var _m: MotorTurno = _ref.get_ref()
	var e := _m.estado
	var s: Dictionary = e.extra.get("tendencia", _NADA)
	if s.is_empty():
		return
	var t: Dictionary = s["t"]
	if t.is_empty() or int(s["s"]) >= e.dias_carrera / e.dias_por_turno + e.turno_actual or not activa():  # (la suma = semana_abs())
		return
	var c := cfg()
	var resp := String(s["r"])
	var p := 0.0
	var tp := tipo_cfg(String(t["tipo"]))
	if float(tp.get("prob", 0.0)) > 0.0:
		p = clampf((float(tp["prob"]) + float(c["prob_por_desaprobacion"]) * maxf(0.0, float(c["aprobacion_neutra"]) - float(t["a"])) / float(c["aprobacion_neutra"])) * _mult(resp, String(tp["clase"]), "prob"),
				float(c["prob_min"]), float(c["prob_max"]))
	var viral := float(Huella.fnv32("%d:%d:tendencia_viral" % [e.semilla, int(s["s"])]) % 10000) / 10000.0 < p
	var efs: Array = _efectos(t, resp) if viral else []
	var motivo := String(c["texto_motivo"])
	for ef in efs:
		var ind := String(ef["ind"])
		var d := float(ef["delta"])
		if ind == "tension":
			_m.mod.exterior.sumar_tension(String(t["iso"]), d)
		elif ind == "aprobacion" and String(ef.get("alcance", "")) == "regional" and String(t["reg"]) != "":
			_m.fx.delta_aprobacion(d, String(t["reg"]))
			_m.fx.anotar("aprobacion", motivo, d * float(_m.regiones.pesos.get(String(t["reg"]), 0.0)))
		else:
			_m.fx.sumar_ind(ind, d, motivo)
	s["ant"] = {"tipo": t["tipo"], "ref": t["ref"], "h": t["h"], "viral": viral, "resp": resp, "efectos": efs}
	s["t"] = {}
	if viral and String(tp["clase"]) in ["error", "crisis", "bulo"]:
		_m.estado.registrar_accion("tendencia_viral", {"tipo": t["tipo"], "ref": String(t["ref"]) if String(t["ref"]) != "" else "@traspie_redes"}, true)


func semana(_eventos: Array) -> void:
	## Arma la tendencia de la semana (llamada desde MotorRedes.foto, ya con los eventos de la semana en el registro).
	var _m: MotorTurno = _ref.get_ref()
	if not activa():
		return
	var e := _m.estado
	var s: Dictionary = e.extra.get("tendencia", _NADA)
	if s.is_empty():
		s = {"s": -1, "cur": 0, "t": {}, "r": "", "ant": {}}
		e.extra["tendencia"] = s
	var sem := e.dias_carrera / e.dias_por_turno + e.turno_actual  # = semana_abs()
	if int(s["s"]) == sem:
		return
	var reg := e.registro_acciones
	var cur := int(s["cur"])
	if cur > reg.size():
		cur = 0  # el registro se reinició (periodo nuevo)
	if not is_same(_imp_de, _m._cartas_por_id):
		_imp_de = _m._cartas_por_id
		_imp = {}
	if not _nat_visto:  # ruta nativa (sim/nativo.gd, docs/NATIVO.md): se decide una vez por motor
		_nat_visto = true
		_nat = Nativo.crear("NucleoTendencia")
		if _nat != null and not bool(_nat.configurar(cfg(), _m.catalogo_leyes, _m.regiones.catalogo)):
			_nat = null  # datos que la ruta nativa no conoce: sigue la de GDScript
	if _nat != null:  # = lo de abajo, en C++ (mismo resultado)
		var mundo := _m.mod.mundo
		if mundo._por_iso.is_empty():
			mundo.pais("")  # arma su índice por código (solo caché)
		_nat.semana(s, reg, cur, sem, e.semilla, e.ind("aprobacion"), _imp, [_m._cartas_por_id, _m.catalogo_ministros, _m.eventos._por_id, mundo._por_iso])
		return
	var tipos: Dictionary = cfg()["tipos"]
	var mejor := {}
	var peso := 0.0
	var p_imp := float(tipos["carta_impopular"]["peso"])
	for i in range(cur, reg.size()):
		var a: Dictionary = reg[i]
		var ta: String = a["tipo"]
		if not _CAND.has(ta) or a["etapa"] != "gobierno":
			continue  # = _candidato(…) vacío: la mayoría de las acciones no pueden ser tendencia
		if ta == "carta":  # lo más frecuente: solo se arma el candidato si la carta resta aprobación y ganaría (mismo resultado, sin un diccionario por carta)
			var cid: String = a["detalle"]["id"]
			var imp: Variant = _imp.get(cid)
			if imp == null:
				imp = _impopular(_m, cid)
				_imp[cid] = imp
			if not imp or p_imp < peso:
				continue
		var c := _candidato(_m, ta, a["detalle"])
		if not c.is_empty() and String(c["ref"]) != "" and float(tipos[c["tipo"]]["peso"]) >= peso:
			peso = float(tipos[c["tipo"]]["peso"])
			mejor = c
	var h := Huella.fnv32("%d:%d:tendencia" % [e.semilla, sem])
	if mejor.is_empty():
		mejor = {"tipo": "bulo" if float(h % 10000) / 10000.0 < float(cfg()["prob_bulo"]) else "tema_libre", "ref": ""}
	for k in ["cat", "iso", "reg"]:
		if not mejor.has(k):
			mejor[k] = ""
	mejor["h"] = h
	mejor["a"] = e.ind("aprobacion")
	s["s"] = sem
	s["cur"] = reg.size()
	s["t"] = mejor
	s["r"] = ""


const _CAND := {"red_social": true, "voceria": true, "carta": true, "escandalo_ministro": true, "decision": true, "votacion": true,
	"obra_terminada": true, "voz_regional": true, "exterior_incidente": true, "evento": true}  # tipos de acción con caso en _candidato
var _imp: Dictionary = {}  # carta -> ¿resta aprobación? (caché del catálogo; no es estado; la comparten las dos rutas)
var _nat: Object = null  # NucleoTendencia (C++) o null: ruta GDScript
var _nat_visto := false
var _imp_de: Variant = null


static func _impopular(_m: MotorTurno, cid: String) -> bool:
	var suma := 0.0
	for ef in _m._cartas_por_id.get(cid, _NADA).get("efectos", []):
		if String(ef.get("ind", "")) == "aprobacion":
			suma += float(ef["delta"])
	return suma < 0.0


func _candidato(_m: MotorTurno, tipo: String, d: Dictionary) -> Dictionary:
	## Hecho del registro que puede ser tendencia ({} si no): {tipo, ref[, cat, iso, reg]}.
	match tipo:
		"red_social":
			return {"tipo": "traspie", "ref": "@traspie_redes"} if bool(d.get("mal", false)) else _NADA
		"voceria":
			return {"tipo": "traspie", "ref": "@traspie_voceria"} if bool(d.get("mal", false)) else _NADA
		"carta":
			var cc: Dictionary = _m._cartas_por_id.get(String(d["id"]), _NADA)
			var suma := 0.0
			for ef in cc.get("efectos", []):
				if String(ef.get("ind", "")) == "aprobacion":
					suma += float(ef["delta"])
			return {"tipo": "carta_impopular", "ref": String(cc["titulo"]), "cat": String(cc.get("categoria", ""))} if suma < 0.0 else _NADA
		"escandalo_ministro":
			return {"tipo": "escandalo", "ref": String(_m.catalogo_ministros.get(String(d["ministro"]), _NADA).get("cartera", ""))}
		"decision":
			if bool(d.get("mal", false)):
				return {"tipo": "respuesta_fallida", "ref": String(_m.eventos._por_id.get(String(d["evento"]), _NADA).get("titulo", ""))}
		"votacion":
			var cv: Dictionary = _m._cartas_por_id.get(String(d["carta"]), _NADA)
			return {"tipo": "ley_aprobada" if bool(d["aprobada"]) else "ley_rechazada", "ref": String(cv.get("titulo", ""))} if not cv.is_empty() else _NADA
		"obra_terminada":
			return {"tipo": "obra_terminada", "ref": String(d.get("nombre", ""))}
		"voz_regional":
			if String(d.get("tipo", "")) in ["protesta", "crisis"]:
				return {"tipo": "protesta_regional", "ref": _region(_m, String(d["region"])), "reg": String(d["region"])}
		"exterior_incidente":
			return {"tipo": "incidente_exterior", "ref": String(_m.mod.mundo.pais(String(d["iso"])).get("nombre", "")), "iso": String(d["iso"])}
		"evento":
			if bool(d.get("aplicado", true)):
				var evt: Dictionary = _m.eventos._por_id.get(String(d["id"]), _NADA)
				if not evt.is_empty() and evt.get("votacion") == null and HechosPrensa._tipo_evento(evt, float(_m.catalogo_leyes["prensa"]["umbral_evento"])) == "crisis":
					return {"tipo": "crisis", "ref": String(evt.get("titulo", ""))}
	return _NADA


static func _region(_m: MotorTurno, id: String) -> String:
	for r in _m.regiones.catalogo:
		if String(r["id"]) == id:
			return String(r["nombre"])
	return id


func sentimiento() -> int:
	## Ánimo de la conversación de −100 (furia) a 100 (celebración): el del tipo, corrido por la aprobación y por tu respuesta.
	var t := actual()
	if t.is_empty():
		return 0
	var tp := tipo_cfg(String(t["tipo"]))
	var c := cfg()
	var v := float(tp["sentimiento"]) + (float(t["a"]) - float(c["aprobacion_neutra"])) * float(c["sentimiento_por_aprobacion"])
	var r := respuesta()
	if r != "":
		v += float(c["sentimiento_por_respuesta"]) * (_mult("ignorar", String(tp["clase"]), "prob") - _mult(r, String(tp["clase"]), "prob"))
	var tope := int(c["sentimiento_max"])
	return clampi(roundi(v), -tope, tope)


func volumen() -> int:
	## Publicaciones de la tendencia en miles (ilustrativo; varía con la semana).
	var t := actual()
	if t.is_empty():
		return 0
	var c := cfg()
	return int(float(tipo_cfg(String(t["tipo"]))["volumen"]) * (float(c["volumen_min"]) + float(c["volumen_rango"]) * float(int(t["h"]) % 10000) / 10000.0))


func reacciones(n: int = 3) -> Array:
	## Cómo reaccionan los medios con periodista a la tendencia y a tu respuesta: [{medio, personaje, tono}] (el más crítico, el más afín y
	## uno neutro). Sin estado: postura de MotorPrensa + lo que la respuesta le gusta o no a la prensa.
	var _m: MotorTurno = _ref.get_ref()
	var t := actual()
	var pr := _m.mod.prensa
	if t.is_empty() or pr.cfg().is_empty():
		return []
	var r := respuesta()
	var rc := _resp_cfg(r)
	var extra := float(rc.get("medios_bulo" if clase() == "bulo" else "medios", 0.0))
	var lista: Array = []
	for md in pr.cfg()["medios"]:
		if String(md.get("personaje", "")) == "":
			continue
		var p := pr.postura(md) + extra
		var u := float(pr.cfg()["columna_umbral"])  # mismo umbral con que un columnista se declara a favor o en contra
		var tono := "sin_respuesta" if r == "" else ("favorable" if p >= u else ("hostil" if p <= -u else "neutral"))
		lista.append({"medio": String(md["id"]), "personaje": String(md["personaje"]), "tono": tono, "p": p})
	lista.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["p"]) < float(b["p"]))
	var res: Array = []
	for k in [0, lista.size() - 1, lista.size() / 2]:
		if k >= 0 and k < lista.size() and not res.has(lista[k]) and res.size() < n:
			res.append(lista[k])
	return res
