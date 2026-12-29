class_name EncargosMinistros
extends RefCounted
## Ministros con cartas propias (26-dic-2026; dueño: «Sí, prepáralo», para que delegar valga la pena). Cada ministerio trae un
## encargo que solo puede ejecutar el ministro que lo ocupa, por delegación: usa el cupo de delegacion.max_por_turno y
## encargos_ministros.costo_mov movimientos, puede fallar como cualquier delegación (MotorGabinete.resolver_delegacion, con la carta de
## su propia área: rinde 1 + bono_ejecucion, o escala_si_falla si falla) y se repite cada espera_semanas. El estilo del ministro suma un
## remate. Cifras en data/leyes.json › encargos_ministros (escala multiplica todo). Estado: estado.extra["encargos"] = {ministro: semana
## del último encargo}. Entrada «ext» del módulo «encargo» (accion «encargar», a = ministro). El azar es el del motor, como al delegar.

const MODULO := "encargo"
var _ref: WeakRef
const _NADA := {}


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func cfg() -> Dictionary:
	## Sección leyes.json › encargos_ministros ({} si no existe: el módulo queda apagado).
	return (_ref.get_ref() as MotorTurno).catalogo_leyes.get("encargos_ministros", _NADA)


func activo() -> bool:
	## ¿Sección activa en leyes.json? En una época histórica se apaga, como la hoja de ruta: los encargos nombran instituciones de hoy
	## (delegaciones presidenciales regionales, Gendarmería…) que no existían (repaso del 27-dic-2026).
	return bool(cfg().get("activo", false)) and not (_ref.get_ref() as MotorTurno).mod.ruta.historico()


func de_ministro(ministro_id: String) -> Dictionary:
	## El encargo propio del ministro (según su ministerio) con el remate de su estilo: {titulo, texto, efectos, estilo, remate}; {} si no tiene.
	var _m: MotorTurno = _ref.get_ref()
	var mi: Dictionary = _m.catalogo_ministros.get(ministro_id, _NADA)
	var c := cfg()
	var base: Dictionary = c.get("por_ministerio", _NADA).get(String(mi.get("ministerio", "")), _NADA)
	if base.is_empty():
		return {}
	var est: Dictionary = c.get("estilos", _NADA).get(String(mi.get("estilo", "")), _NADA)
	return {"titulo": String(base["titulo"]), "texto": String(base["texto"]), "efectos": base["efectos"], "estilo": String(mi.get("estilo", "")),
		"remate": String(est.get("texto", "")), "remate_efectos": est.get("efectos", [])}


func espera(ministro_id: String) -> int:
	## Semanas que faltan para que el ministro pueda volver a hacer su encargo (0 = ya puede).
	var _m: MotorTurno = _ref.get_ref()
	var u: Variant = _m.estado.extra.get("encargos", _NADA).get(ministro_id)
	return 0 if u == null else maxi(0, int(u) + int(cfg()["espera_semanas"]) - _m.eventos.semana_abs())


func verificar(ministro_id: String) -> Dictionary:
	## ¿Puede el ministro hacer su encargo ahora? {ok, razon}.
	var _m: MotorTurno = _ref.get_ref()
	var e := _m.estado
	if not activo() or e.etapa != "gobierno":
		return {"ok": false, "razon": "ministro_no_disponible"}
	if not e.gabinete.has(ministro_id) or de_ministro(ministro_id).is_empty():
		return {"ok": false, "razon": "ministro_fuera_del_gabinete"}
	if e.delegadas_turno >= int(_m.catalogo_leyes["delegacion"]["max_por_turno"]):
		return {"ok": false, "razon": "limite_delegaciones"}
	if e.pa_actual < int(cfg()["costo_mov"]):
		return {"ok": false, "razon": "pa_insuficiente", "costo": int(cfg()["costo_mov"])}
	if espera(ministro_id) > 0:
		return {"ok": false, "razon": "encargo_en_espera", "semanas": espera(ministro_id)}
	return {"ok": true, "razon": ""}


func disponibles() -> Array[String]:
	## Ministros del gabinete que pueden hacer su encargo ahora, en el orden del gabinete.
	var res: Array[String] = []
	if not activo():
		return res
	for id in (_ref.get_ref() as MotorTurno).estado.gabinete:
		if bool(verificar(String(id))["ok"]):
			res.append(String(id))
	return res


func prob_fallo(ministro_id: String) -> float:
	## Probabilidad de que el encargo salga mal (la de una carta de su propia área).
	var _m: MotorTurno = _ref.get_ref()
	return _m.gabinete.prob_fallo({"categoria": _m.catalogo_ministros[ministro_id]["categoria_afin"]}, ministro_id)


func encargar(ministro_id: String) -> Dictionary:
	## El ministro hace su encargo propio. Se guarda como entrada «ext».
	var v := verificar(ministro_id)
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": MODULO, "accion": "encargar", "a": ministro_id, "b": ""})
	return _aplicar(ministro_id)


func reproducir(ent: Dictionary) -> void:
	## Replay de un encargo.
	if String(ent["accion"]) == "encargar" and bool(verificar(String(ent["a"]))["ok"]):
		_aplicar(String(ent["a"]))


func _aplicar(ministro_id: String) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var e := _m.estado
	var c := cfg()
	var enc := de_ministro(ministro_id)
	e.pa_actual -= int(c["costo_mov"])
	e.delegadas_turno += 1
	if not e.extra.has("encargos"):
		e.extra["encargos"] = {}
	e.extra["encargos"][ministro_id] = _m.eventos.semana_abs()
	var d := _m.gabinete.resolver_delegacion({"categoria": _m.catalogo_ministros[ministro_id]["categoria_afin"]}, ministro_id)
	var escala := 0.0 if bool(d["anulada"]) else float(d["escala"]) * float(c["escala"])  # anulada: el ministro lo deja sin hacer
	if escala > 0.0:
		_m.fx.causa_en_curso = String(enc["titulo"])
		for ef in enc["efectos"]:
			_m.fx.aplicar_efecto(ef, escala, "")
		for ef in enc["remate_efectos"]:
			_m.fx.aplicar_efecto(ef, escala, "")
		_m.fx.causa_en_curso = ""
		_m.mod.vitrina.encargo(String(_m.catalogo_ministros[ministro_id].get("ministerio", "")), escala)  # entrada 4: Deporte, Ciencia y Culturas
	e.registrar_accion("encargo", {"ministro": ministro_id, "titulo": enc["titulo"], "fallo": bool(d["fallo"])}, true)
	return {"ok": true, "razon": "", "fallo": bool(d["fallo"]), "escandalo": bool(d["escandalo"]), "anulada": bool(d["anulada"]), "escala": escala, "titulo": enc["titulo"]}
