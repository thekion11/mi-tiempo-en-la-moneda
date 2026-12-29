class_name MotorTecnologias
extends RefCounted
## Investigación de tecnologías (docs/DISENO_SISTEMAS_V3.md §B, paso V3-24; autorizado por el dueño el 4-dic-2026). El gobierno financia
## programas de I+D con un costo fiscal semanal; tras sus semanas el programa se completa: sus cartas pasan al tope del mazo (MotorMazo.incorporar),
## empuja una vez la economía (MotorEconomia.ajustar), aplica sus efectos y un titular de aprobación. Hay `cupos_base` programas a la vez (uno más con el nodo «Ciencia» de C, V3-25); cada
## semana un programa puede retrasarse (`prob_retraso_semanal`, azar propio sembrado con la semilla, el ciclo, la semana y el id). Cancelar no
## devuelve lo gastado. Cifras ilustrativas en data/leyes.json › tecnologias.
## Estado: estado.extra["tec"] = {activos: {id: semanas_avanzadas}, completas: [ids], impulso: {id: días sueltos ganados con presupuesto extra}}. Cada decisión es una entrada «ext» (módulo «tec»).

var _ref: WeakRef
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno
var _azar := RandomNumberGenerator.new()


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


var _cfg_c: Dictionary = {}  # caché de la sección de leyes (los datos no se reemplazan durante la partida; solo se ajustan en su lugar)


func _cfg() -> Dictionary:
	if _cfg_c.is_empty():
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes.get("tecnologias", {})
	return _cfg_c


const _SIN_TEC := {"activos": {}, "completas": []}  # = estado.extra.tec antes del primer programa (solo lectura)


func _est() -> Dictionary:
	## Estado de lectura (no crea la clave en estado.extra).
	return (_ref.get_ref() as MotorTurno).estado.extra.get("tec", _SIN_TEC)


func _est_rw() -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if not _m.estado.extra.has("tec"):
		_m.estado.extra["tec"] = {"activos": {}, "completas": []}
	return _m.estado.extra["tec"]


func definicion(id: String) -> Dictionary:
	## Tecnología del catálogo por id, o {} si no existe.
	for t: Dictionary in _cfg().get("catalogo", []):
		if String(t["id"]) == id:
			return t
	return {}


func cupos() -> int:
	## Programas que pueden investigarse a la vez: cupos_base más los del nodo «Ciencia» del árbol de habilidades (V3-25), con tope cupos_max.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var c := _cfg()
	var extra := int(_m.mod.habilidad.mod("cupos_tecnologia")) if _m.mod != null and _m.mod.habilidad != null else 0
	return mini(int(c.get("cupos_base", 0)) + extra, int(c.get("cupos_max", c.get("cupos_base", 0))))


func activos() -> Dictionary:
	## {id: semanas avanzadas} de los programas en curso.
	return _est()["activos"]


func completas() -> Array:
	## Ids de las tecnologías ya completadas.
	return _est()["completas"]


func estado_de(id: String) -> String:
	## «completa», «activa», «disponible» o «bloqueada» (le falta un requisito).
	if completas().has(id):
		return "completa"
	if activos().has(id):
		return "activa"
	return "disponible" if _requisitos_ok(definicion(id)) else "bloqueada"


func _requisitos_ok(t: Dictionary) -> bool:
	for r in t.get("requisitos", []):
		if not completas().has(String(r)):
			return false
	for h in t.get("requisitos_habilidad", []):  # §R14: la rama Frontera pide un nodo del árbol de habilidades
		if not (_ref.get_ref() as MotorTurno).mod.habilidad.comprados().has(String(h)):
			return false
	return true


func faltan(id: String) -> Array[String]:
	## §R14, para la interfaz: nombres de lo que falta para investigar `id` (tecnologías y nodos de habilidad).
	var res: Array[String] = []
	var t := definicion(id)
	for r in t.get("requisitos", []):
		if not completas().has(String(r)):
			res.append(String(definicion(String(r)).get("nombre", r)))
	var nodos: Dictionary = (_ref.get_ref() as MotorTurno).catalogo_leyes.get("puntos_habilidad", {}).get("nodos", {})
	for h in t.get("requisitos_habilidad", []):
		if not (_ref.get_ref() as MotorTurno).mod.habilidad.comprados().has(String(h)):
			res.append(String(nodos.get(h, {}).get("nombre", h)))
	return res


func abre(id: String) -> Array[String]:
	## §R14, para la interfaz: nombres de las tecnologías que piden `id`.
	var res: Array[String] = []
	for t: Dictionary in _cfg().get("catalogo", []):
		if (t.get("requisitos", []) as Array).has(id):
			res.append(String(t["nombre"]))
	return res


func semanas_restantes(id: String) -> int:
	## Semanas que le faltan a un programa activo (o su duración total si no ha empezado).
	return int(definicion(id).get("semanas", 0)) - int(activos().get(id, 0))


func verificar_inicio(id: String) -> Dictionary:
	## ¿Se puede iniciar este programa ahora? {ok} o {ok:false, razon}.
	var t := definicion(id)
	if t.is_empty():
		return {"ok": false, "razon": "tec_desconocida"}
	if (_ref.get_ref() as MotorTurno).estado.etapa != "gobierno":
		return {"ok": false, "razon": "tec_solo_gobierno"}
	if completas().has(id) or activos().has(id):
		return {"ok": false, "razon": "tec_ya_investigada"}
	if not _requisitos_ok(t):
		return {"ok": false, "razon": "tec_sin_requisitos"}
	if activos().size() >= cupos():
		return {"ok": false, "razon": "tec_sin_cupo"}
	return {"ok": true}


func iniciar(id: String) -> Dictionary:
	## Inicia un programa de investigación. {ok} o {ok:false, razon} sin cambiar nada.
	var v := verificar_inicio(id)
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": "tec", "accion": "iniciar", "a": id, "b": ""})
	_iniciar(id)
	return v


func cancelar(id: String) -> Dictionary:
	## Cancela un programa en curso: lo gastado no se devuelve. {ok} o {ok:false, razon}.
	if not activos().has(id):
		return {"ok": false, "razon": "tec_no_activa"}
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": "tec", "accion": "cancelar", "a": id, "b": ""})
	_cancelar(id)
	return {"ok": true}


func _iniciar(id: String) -> void:
	_est_rw()["activos"][id] = 0
	(_ref.get_ref() as MotorTurno).estado.registrar_accion("tec", {"id": id, "accion": "iniciar"})


func _cancelar(id: String) -> void:
	_est_rw()["activos"].erase(id)
	(_est_rw().get("impulso", {}) as Dictionary).erase(id)
	(_ref.get_ref() as MotorTurno).estado.registrar_accion("tec", {"id": id, "accion": "cancelar"})


func recurrente(clave: String) -> float:
	## Suma de bono.recurrente[clave] de las tecnologías completadas (§DU: fiscal_semanal, rendimiento_empresas). Siguen en otros gobiernos.
	var suma := 0.0
	for id in completas():
		suma += float(definicion(String(id)).get("bono", {}).get("recurrente", {}).get(clave, 0.0))
	return suma


func amanecer() -> void:
	## Paso semanal en gobierno: suma el aporte recurrente a la caja, cobra el costo de cada programa, avanza (salvo retraso) y completa los que llegan a su plazo.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if _cfg().is_empty() or _m.estado.etapa != "gobierno":
		return
	var c := _cfg()
	var rec := recurrente("fiscal_semanal")
	if rec != 0.0:
		_m.fx.sumar_ind("fiscal", rec, String(c["texto_motivo"]))
	if activos().is_empty():
		_extra = {}
		return
	var ids: Array = activos().keys()
	ids.sort()
	for id in ids:
		var t := definicion(String(id))
		if _m.estado.ind("fiscal") < float(t["costo_fiscal_semanal"]):
			continue  # revisión 16-dic (A3): sin caja para la semana, el programa se pausa (no avanza gratis)
		_m.fx.sumar_ind("fiscal", -float(t["costo_fiscal_semanal"]), String(c["texto_motivo"]))
		impulsar(String(id), float(_extra.get(String(id), 0.0)))  # n.º 40: el extra acelera solo lo que esta semana se pagó
		if not activos().has(id):
			continue
		_azar.seed = Huella.fnv32("%d:%d:%d:%s:tec" % [_m.estado.semilla, _m.estado.ciclo, _m.estado.turno_actual, String(id)])
		if _azar.randf() < float(c["prob_retraso_semanal"]):
			continue
		var est := _est_rw()
		est["activos"][id] = int(est["activos"][id]) + 1
		if int(est["activos"][id]) >= int(t["semanas"]):
			_completar(t)
	_extra = {}


func para_presupuesto() -> Dictionary:
	## {ministerio: [{carta_id, titulo, tipo, tec}]}: las investigaciones en curso como proyectos que el presupuesto extra puede acelerar
	## (registro de pendientes n.º 40; docs/DISENO_SISTEMAS_V3.md §B: «puede acelerarse con presupuesto ministerial del sector»).
	var c: Dictionary = _cfg().get("impulso", _SIN_TEC)
	if activos().is_empty() or not c.has("ministerio") or not ReglasGuardado.rige((_ref.get_ref() as MotorTurno).estado, ReglasGuardado.GABINETE):
		return {}
	var ids: Array = activos().keys()
	ids.sort()
	return {String(c["ministerio"]): ids.map(func(id: Variant) -> Dictionary: return {"carta_id": "tec:" + String(id), "titulo": String(definicion(String(id))["nombre"]), "tipo": "investigacion", "tec": String(id)})}


func dias_impulso(id: String) -> float:
	## Días por semana que hoy adelanta el presupuesto extra, ya con el tope (para la interfaz).
	return minf((_ref.get_ref() as MotorTurno).presupuesto.dias_investigacion(id), tope_impulso())


func tope_impulso() -> float:
	## Lo más que el presupuesto extra adelanta una investigación en una semana, en días.
	return float(_cfg().get("impulso", {}).get("max_dias_semana", 0.0))


func dias_posibles() -> float:
	## Lo más que hoy podría adelantar una investigación por semana el mejor refuerzo que se le puede dar a su ministerio.
	var pre := (_ref.get_ref() as MotorTurno).presupuesto
	var slot := String(_cfg().get("impulso", _SIN_TEC).get("ministerio", ""))
	return pre.niveles_posibles(slot).reduce(func(s: float, n: String) -> float: return maxf(s, pre.dias_investigacion_nivel(slot, n)), 0.0)


func con_caja(id: String) -> bool:
	## La caja de hoy alcanza para el costo semanal del programa; si al empezar la semana no alcanza, queda en pausa (como en amanecer).
	return (_ref.get_ref() as MotorTurno).estado.ind("fiscal") >= float(definicion(id).get("costo_fiscal_semanal", 0.0))


func aviso_impulso(id: String) -> String:
	## Qué decir hoy de su avance con presupuesto extra: «gana» (días por semana), «sin_caja» (puede quedar en pausa), «puede» (se le puede dar extra a
	## Ciencia) o "" (no se puede: sin ese ministerio, con el extra recién terminado, sin fondos).
	if not activos().has(id):
		return ""
	if not con_caja(id):
		return "sin_caja"
	if dias_impulso(id) > 0.0:
		return "gana"
	var slot := String(_cfg().get("impulso", _SIN_TEC).get("ministerio", ""))
	return "puede" if slot != "" and not (_ref.get_ref() as MotorTurno).presupuesto.niveles_posibles(slot).is_empty() else ""


var _extra: Dictionary = {}  # días que el presupuesto extra da esta semana a cada programa: los anota MotorPresupuesto y los usa amanecer


func anotar_extra(id: String, dias: float) -> void:
	## Anota los días que el presupuesto extra le da esta semana a un programa; se suman en amanecer, si la semana se paga.
	_extra[id] = dias


func impulsar(id: String, dias: float) -> void:
	## Suma días de avance a un programa en curso (con tope semanal); los que completan una semana la suman, y puede terminarlo.
	if dias <= 0.0 or not activos().has(id):
		return
	var est := _est_rw()
	var imp: Dictionary = est.get_or_add("impulso", {})
	imp[id] = float(imp.get(id, 0.0)) + minf(dias, tope_impulso())
	var semana := float((_ref.get_ref() as MotorTurno).estado.dias_por_turno)
	if float(imp[id]) < semana:
		return
	imp[id] = float(imp[id]) - semana
	est["activos"][id] = int(est["activos"][id]) + 1
	if semanas_restantes(id) <= 0:
		_completar(definicion(id))


func _completar(t: Dictionary) -> void:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var id := String(t["id"])
	var est := _est_rw()
	est["activos"].erase(id)
	(est.get("impulso", {}) as Dictionary).erase(id)
	est["completas"].append(id)
	if _m.mod != null and _m.mod.reglas != null:
		_m.mod.reglas.invalidar()  # ReglasVigentes: la tecnología cambia en su lugar
	var bono: Dictionary = t.get("bono", {})
	if not (bono.get("economia", {}) as Dictionary).is_empty():
		_m.economia.ajustar(bono["economia"])
	for ef in bono.get("efectos", []):
		var e2 := {"ind": ef["ind"], "delta": float(ef["delta"])}
		if String(ef["ind"]) == "aprobacion":
			e2["alcance"] = "nacional"
		_m.fx.aplicar_efecto(e2, 1.0, "")
	_m.fx.delta_aprobacion(float(_cfg()["aprobacion_titular"]), "")
	var nuevas := _m.mazo.incorporar(t.get("desbloquea", []))
	_m.estado.registrar_accion("tec", {"id": id, "accion": "completa", "cartas": nuevas})


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo tec.
	var id := String(ent["a"])
	if String(ent["accion"]) == "iniciar" and bool(verificar_inicio(id)["ok"]):
		_iniciar(id)
	elif String(ent["accion"]) == "cancelar" and activos().has(id):
		_cancelar(id)
	elif String(ent["accion"]) == "jugar" and bool(verificar_carta(id)["ok"]):
		_jugar_carta(id)


# --- Cartas permanentes (dueño, 7-dic-2026: «deben estar como agregado al mazo pudiendo ejecutarlas siempre») ---
# Cada tecnología completada deja una carta fija fuera de la mano: no se baraja ni ocupa cupo; se juega con movimientos
# y entra en recarga (estado.extra["tec"]["recarga"] = {id: semana_abs en que vuelve}).

func _cfg_carta() -> Dictionary:
	return _cfg().get("carta", {})


func cartas_permanentes() -> Array:
	## Ids de las cartas permanentes (una por tecnología completada, en orden de completado).
	return completas() if not _cfg_carta().is_empty() else []


func recarga_restante(id: String) -> int:
	## Semanas que faltan para volver a jugar la carta permanente `id` (0 si está lista).
	return maxi(0, int(_est().get("recarga", {}).get(id, 0)) - (_ref.get_ref() as MotorTurno).eventos.semana_abs())


func efectos_carta(id: String) -> Array:
	## Efectos de la carta permanente según la rama de la tecnología.
	return _cfg_carta().get("efectos_rama", {}).get(String(definicion(id).get("rama", "")), [])


func costo_carta() -> int:
	## Movimientos que cuesta jugar una carta permanente.
	return int(_cfg_carta().get("costo_movimientos", 0))


func verificar_carta(id: String) -> Dictionary:
	## ¿Se puede jugar la carta permanente `id`? {ok, costo} o {ok:false, razon}.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if not cartas_permanentes().has(id):
		return {"ok": false, "razon": "tec_carta_no_tuya"}
	if _m.estado.etapa != "gobierno":
		return {"ok": false, "razon": "tec_solo_gobierno"}
	if recarga_restante(id) > 0:
		return {"ok": false, "razon": "tec_carta_recargando", "semanas": recarga_restante(id)}
	if _m.estado.pa_actual < costo_carta():
		return {"ok": false, "razon": "pa_insuficiente", "costo": costo_carta()}
	return {"ok": true, "costo": costo_carta()}


func jugar_carta(id: String) -> Dictionary:
	## Juega la carta permanente de una tecnología: cobra movimientos, aplica sus efectos y la deja en recarga.
	var v := verificar_carta(id)
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": "tec", "accion": "jugar", "a": id, "b": ""})
	_jugar_carta(id)
	return v


func _jugar_carta(id: String) -> void:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var c := _cfg_carta()
	_m.estado.pa_actual -= costo_carta()
	for ef in efectos_carta(id):
		var e2 := {"ind": ef["ind"], "delta": float(ef["delta"])}
		if String(ef["ind"]) == "aprobacion":
			e2["alcance"] = "nacional"
		_m.fx.aplicar_efecto(e2, 1.0, "")
		_m.fx.anotar(String(ef["ind"]), String(c["texto_motivo"]), float(ef["delta"]))
	var est := _est_rw()
	if not est.has("recarga"):
		est["recarga"] = {}
	est["recarga"][id] = _m.eventos.semana_abs() + int(c["recarga_semanas"])
	_m.estado.registrar_accion("tec", {"id": id, "accion": "jugar"})


func titular_nueva(id: String) -> String:
	## Titular breve al completar una tecnología: «Nueva tecnología: …».
	return String(_cfg_carta().get("titular", "%s")) % String(definicion(id).get("nombre", id))
