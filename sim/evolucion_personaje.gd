class_name EvolucionPersonaje
extends RefCounted
## Evolución del personaje en la carrera (sistemas v3, A+C; V3-23 de docs/PENDIENTES_USUARIO.md; docs/DISENO_SISTEMAS_V3.md §A «Evolución
## durante la carrera»). Solo con personaje propio (MotorPersonaje.activo). Experiencia por hechos vividos: promesas de campaña cumplidas
## (leyes emblemáticas), crisis superadas, escándalos sobrevividos y gobiernos completos. La experiencia desbloquea los nodos de personaje
## del árbol de habilidades («Curtido», «Estadista»; exp_min en MotorHabilidades.verificar), paga el cambio de estilo entre gobiernos
## (entrada «ext», módulo «evolucion») y los rasgos maduran: tras N semanas sin que salga a la luz un esqueleto, su contra se atenúa al
## empezar el gobierno siguiente (MotorPersonaje.mods). Reputación y relaciones se arrastran solas (estado.extra.personaje).
## Estado: estado.extra["evolucion"] = {exp: {ciclo: n}, crisis: {ciclo: n}, esc: {ciclo: n}, rev: n, ult_rev: semana, en_crisis: bool,
## gastada: n, cambio: ciclo}; se crea solo cuando ocurre algo. Cifras en data/leyes.json › evolucion_personaje.

var _ref: WeakRef
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


var _cfg_c: Dictionary = {}  # caché de la sección de leyes (los datos no se reemplazan durante la partida; solo se ajustan en su lugar)


func _cfg() -> Dictionary:
	if _cfg_c.is_empty():
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes.get("evolucion_personaje", {})
	return _cfg_c


func _ext() -> Dictionary:
	return (_ref.get_ref() as MotorTurno).estado.extra.get("evolucion", {})


func _asegurar() -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if not _m.estado.extra.has("evolucion"):
		_m.estado.extra["evolucion"] = {"exp": {}, "crisis": {}, "esc": {}, "rev": 0, "ult_rev": 0, "en_crisis": false, "gastada": 0, "cambio": 0}
	return _m.estado.extra["evolucion"]


func _activa() -> bool:
	return not _cfg().is_empty() and (_ref.get_ref() as MotorTurno).mod.personaje.activo()


func experiencia() -> int:
	## Experiencia ganada en toda la carrera (gobiernos completos + hechos de cada gobierno, con tope por gobierno). 0 sin personaje propio.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if not _activa():
		return 0
	var suma := 0
	for c in _m.estado.carrera:
		if String(c["resultado"]) == "fin_mandato":
			suma += int(_cfg()["exp_por_evento"]["gobierno_completo"])
	var ex: Dictionary = _ext().get("exp", {})
	for k in ex:
		suma += int(ex[k])
	return suma


func disponible() -> int:
	## Experiencia que aún puedes gastar (cambios de estilo entre gobiernos).
	return experiencia() - int(_ext().get("gastada", 0))


func exp_gobierno() -> int:
	## Experiencia del gobierno en curso según lo vivido hasta ahora (acotada a tope_por_gobierno).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var c := _cfg()
	if not _activa() or _m.estado.etapa != "gobierno":
		return 0
	var ev: Dictionary = c["exp_por_evento"]
	var clave := str(_m.estado.ciclo)
	var cumplidas := _m.estado.promesas_campana.size() - _m.estado.promesas_pendientes().size()
	var n := cumplidas * int(ev["ley_emblematica"]) + int(_ext().get("crisis", {}).get(clave, 0)) * int(ev["crisis_superada"]) \
			+ int(_ext().get("esc", {}).get(clave, 0)) * int(ev["escandalo_sobrevivido"])
	return mini(n, int(c["tope_por_gobierno"]))


func semanas_sin_tropiezo() -> int:
	## Semanas de la carrera desde que salió a la luz el último esqueleto (o desde el inicio).
	return (_ref.get_ref() as MotorTurno).eventos.semana_abs() - int(_ext().get("ult_rev", 0))


func madurado() -> bool:
	## ¿Los rasgos ya maduraron (su contra se atenúa)?
	return _activa() and semanas_sin_tropiezo() >= int(_cfg()["semanas_madurar_rasgo"])


func factor_contra() -> float:
	## Multiplicador del contra de los rasgos: factor_contra_madurado si maduraron, 1 si no.
	return float(_cfg()["factor_contra_madurado"]) if madurado() else 1.0


func amanecer() -> void:
	## Cada semana de gobierno: anota crisis superadas, escándalos sobrevividos y la experiencia del gobierno en curso.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if not _activa() or _m.estado.etapa != "gobierno":
		return
	var clave := str(_m.estado.ciclo)
	if _m.estado.semanas_en_crisis > 0 and not bool(_ext().get("en_crisis", false)):
		_asegurar()["en_crisis"] = true
	elif _m.estado.semanas_en_crisis == 0 and bool(_ext().get("en_crisis", false)):
		var st := _asegurar()
		st["en_crisis"] = false
		st["crisis"][clave] = int(st["crisis"].get(clave, 0)) + 1
		_m.estado.registrar_accion("evolucion", {"hecho": "crisis_superada"})
	var rev := _m.mod.personaje.revelados().size()
	if rev > int(_ext().get("rev", 0)):
		var st := _asegurar()
		st["esc"][clave] = int(st["esc"].get(clave, 0)) + rev - int(st["rev"])
		st["rev"] = rev
		st["ult_rev"] = _m.eventos.semana_abs()
		_m.estado.registrar_accion("evolucion", {"hecho": "escandalo_sobrevivido"})
	var n := exp_gobierno()
	if n > int(_ext().get("exp", {}).get(clave, 0)):
		_asegurar()["exp"][clave] = n


func verificar_cambio(nuevo: String) -> Dictionary:
	## ¿Se puede cambiar al estilo `nuevo` entre gobiernos? Una vez por periodo, pagando experiencia. En gobierno se usa MotorPersonaje.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if not _activa() or _m.estado.etapa == "gobierno":
		return {"ok": false, "razon": "evo_solo_entre_gobiernos"}
	if not _m.catalogo_leyes["personaje"]["estilos"].has(nuevo) or nuevo == _m.mod.personaje.estilo():
		return {"ok": false, "razon": "personaje_estilo"}
	if int(_ext().get("cambio", 0)) == _m.estado.ciclo:
		return {"ok": false, "razon": "evo_estilo_usado"}
	if disponible() < int(_cfg()["costo_cambio_estilo_exp"]):
		return {"ok": false, "razon": "evo_sin_experiencia"}
	return {"ok": true}


func cambiar_estilo(nuevo: String) -> Dictionary:
	## Cambia el estilo entre gobiernos pagando experiencia (entrada «ext», módulo «evolucion»). {ok} o {ok:false, razon} sin cambiar nada.
	var v := verificar_cambio(nuevo)
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": "evolucion", "accion": "estilo", "a": nuevo, "b": ""})
	_aplicar(nuevo)
	return {"ok": true}


func _aplicar(nuevo: String) -> void:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var st := _asegurar()
	st["gastada"] = int(st["gastada"]) + int(_cfg()["costo_cambio_estilo_exp"])
	st["cambio"] = _m.estado.ciclo
	_m.mod.personaje.fijar_estilo(nuevo)
	_m.estado.registrar_accion("personaje_estilo", {"estilo": nuevo})


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo evolucion.
	if String(ent["accion"]) == "estilo" and bool(verificar_cambio(String(ent["a"]))["ok"]):
		_aplicar(String(ent["a"]))
