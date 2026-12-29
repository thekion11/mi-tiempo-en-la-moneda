class_name FocoSemana
extends RefCounted
## Foco de la semana (ronda 17, 22-dic-2026; dueño: «profunidzar en mecanicas»). Casi la mitad de las semanas de gobierno no traían ninguna
## decisión en pantalla y no caben más eventos (el ritmo está en su tope). En esas semanas eliges, con un toque y sin pantalla de evento,
## en qué tema pones la agenda del gobierno: uno de los temas de las encuestas (seguridad, economía, costo de la vida, salud, educación).
## - Prensa y encuestas: el tema elegido cuenta como `peso_prensa` cartas de su categoría en lo que mira la prensa (estado.extra["prensa"]
##   ["cats"], la misma ventana de semanas que ya sube la aprobación por tema en las encuestas; lo leen igual GDScript y el núcleo C++).
## - Acierto: si eliges el tema peor evaluado hoy (lo que más preocupa), la aprobación sube `bono_acierto` y el rival pierde el tema.
## - Descuido: si eliges `semanas_descuido` veces seguidas otro tema que el que más preocupa, el rival con nombre lo aprovecha.
## No es un evento ni gasta fichas del ritmo: se ofrece solo cuando la semana no trae decisiones en pantalla. Estado: estado.extra["foco"] =
## {ciclo, sem, t, peor, desc}. Decisión: entrada «ext» (módulo «foco»). Sin azar. Cifras ilustrativas en leyes.json › foco_semana.

const MODULO := "foco"
const CLAVE := "foco"
const _NADA := {}

var _ref: WeakRef


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func cfg() -> Dictionary:
	## leyes.json › foco_semana ({} si no existe).
	return (_ref.get_ref() as MotorTurno).catalogo_leyes.get("foco_semana", _NADA)


func activo() -> bool:
	## ¿Hay foco en esta partida? En gobierno, con la sección encendida y la prensa activa (los temas son los de sus encuestas).
	var _m: MotorTurno = _ref.get_ref()
	var c := cfg()
	return not c.is_empty() and bool(c.get("activo", false)) and _m.estado.etapa == "gobierno" and _m.mod.prensa.activa()


func estado() -> Dictionary:
	## Estado del módulo (solo lectura; {} si aún no hay foco).
	return (_ref.get_ref() as MotorTurno).estado.extra.get(CLAVE, _NADA)


func _st() -> Dictionary:
	var e := (_ref.get_ref() as MotorTurno).estado
	var st: Dictionary = e.extra.get(CLAVE, _NADA)
	if st.is_empty() or int(st["ciclo"]) != e.ciclo:
		st = {"ciclo": e.ciclo, "sem": -1, "t": "", "peor": "", "desc": 0}
		e.extra[CLAVE] = st
	return st


func elegido() -> String:
	## Tema elegido esta semana («» si todavía no).
	var st := estado()
	return String(st["t"]) if not st.is_empty() and int(st["sem"]) == (_ref.get_ref() as MotorTurno).eventos.semana_abs() and int(st["ciclo"]) == (_ref.get_ref() as MotorTurno).estado.ciclo else ""


func ofrecido() -> bool:
	## ¿Se puede elegir el foco ahora? En gobierno, si esta semana no hay decisiones en pantalla (eventos con opciones ni sala de crisis) y
	## aún no elegiste.
	var _m: MotorTurno = _ref.get_ref()
	if not activo() or elegido() != "" or not _m.mod.sala.pendiente().is_empty():
		return false
	for ev in _m.ultimos_eventos:
		if ev.has("opciones") and not (ev["opciones"] as Array).is_empty():
			return false
	return true


func temas() -> Array[Dictionary]:
	## Los temas que se pueden elegir con su aprobación de hoy: [{id, categoria, valor, peor}] en el orden de las encuestas (solo lectura).
	var _m: MotorTurno = _ref.get_ref()
	var res: Array[Dictionary] = []
	var reales := _m.mod.prensa.encuestas.reales()
	var p := sugerido()
	for t in _m.catalogo_leyes["prensa"]["temas"]:
		var id := String(t["id"])
		res.append({"id": id, "categoria": String(t["categoria"]), "valor": float(reales.get(id, 0.0)), "peor": id == p})
	return res


func sugerido() -> String:
	## El tema peor evaluado hoy (lo que más preocupa); en empate, el primero en el orden de las encuestas.
	var _m: MotorTurno = _ref.get_ref()
	var reales := _m.mod.prensa.encuestas.reales()
	var mejor := ""
	for t in _m.catalogo_leyes["prensa"]["temas"]:
		var id := String(t["id"])
		if mejor == "" or float(reales.get(id, 100.0)) < float(reales.get(mejor, 100.0)):
			mejor = id
	return mejor


func verificar(tema: String, estricto: bool = true) -> Dictionary:
	## ¿Se puede elegir ese tema? {ok} o {ok: false, razon}. Sin `estricto` (al reproducir) no mira los eventos de la semana.
	var _m: MotorTurno = _ref.get_ref()
	if not activo():
		return {"ok": false, "razon": "solo_en_gobierno"}
	if elegido() != "":
		return {"ok": false, "razon": "foco_ya_elegido"}
	if estricto and not ofrecido():
		return {"ok": false, "razon": "foco_semana_con_decisiones"}
	if not (_m.catalogo_leyes["prensa"]["temas"] as Array).any(func(t: Dictionary) -> bool: return String(t["id"]) == tema):
		return {"ok": false, "razon": "foco_tema_invalido"}
	return {"ok": true}


func elegir(tema: String) -> Dictionary:
	## Pone el foco de la semana en ese tema y lo registra («ext», módulo «foco»). {ok, acierto, peor} o {ok: false, razon}.
	var v := verificar(tema)
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": MODULO, "accion": "elegir", "a": tema, "b": ""})
	return _aplicar(tema)


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo «foco».
	if bool(verificar(String(ent["a"]), false)["ok"]):
		_aplicar(String(ent["a"]))


func _aplicar(tema: String) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var c := cfg()
	var st := _st()
	var peor := sugerido()
	var acierto := tema == peor
	st["sem"] = _m.eventos.semana_abs()
	st["t"] = tema
	st["peor"] = peor
	var cat := ""
	for t in _m.catalogo_leyes["prensa"]["temas"]:
		if String(t["id"]) == tema:
			cat = String(t["categoria"])
	var lc: Array = _m.estado.extra.get("prensa", _NADA).get("cats", [])
	if not lc.is_empty():
		var ult: Dictionary = lc[-1]
		ult[cat] = int(ult.get(cat, 0)) + int(c["peso_prensa"])
	if acierto:
		var a0 := _m.estado.ind("aprobacion")
		_m.fx.delta_aprobacion(float(c["bono_acierto"]), "")
		_m.fx.anotar("aprobacion", String(c["texto_motivo"]), _m.estado.ind("aprobacion") - a0)
	_m.estado.registrar_accion("foco", HechosPrensa.con_prensa(_m.estado, {"accion": "elegir", "tema": tema, "acierto": acierto, "peor": peor}, "foco", "@tema_" + tema), true)
	return {"ok": true, "acierto": acierto, "peor": peor}


func amanecer() -> void:
	## Cada semana de gobierno: si el foco de la semana pasada no fue lo que más preocupaba, suma descuido; al llegar a `semanas_descuido`
	## seguidas, el rival lo aprovecha (registro «foco», acción «descuido»). Acertar lo reinicia.
	var _m: MotorTurno = _ref.get_ref()
	var st := estado()
	if st.is_empty() or not activo():
		return
	if int(st["ciclo"]) != _m.estado.ciclo or int(st["sem"]) != _m.eventos.semana_abs() - 1:
		return
	if String(st["t"]) == String(st["peor"]):
		st["desc"] = 0
		return
	st["desc"] = int(st["desc"]) + 1
	if int(st["desc"]) >= int(cfg()["semanas_descuido"]):
		st["desc"] = 0
		_m.estado.registrar_accion("foco", HechosPrensa.con_prensa(_m.estado, {"accion": "descuido", "tema": st["peor"]}, "foco_descuido", "@tema_" + String(st["peor"])), true)


func descuido() -> int:
	## Semanas seguidas en que tu foco no fue lo que más preocupaba (para el aviso de la asistente).
	return int(estado().get("desc", 0))
