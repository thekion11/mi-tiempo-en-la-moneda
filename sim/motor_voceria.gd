class_name MotorVoceria
extends RefCounted
## Vocería de gobierno (P07-03, dueño 7-dic-2026: «la vocería debería de buscar subir la aprobación»). Una acción por semana en
## gobierno: instalar un mensaje, desmentir una crítica o defender un logro (este último solo con una promesa cumplida u obra
## terminada). Cuesta movimientos; repetir el mismo tipo seguido rinde menos; con baja credibilidad (aprobación bajo el umbral) es
## más arriesgado, y si sale mal resta. Cifras en data/leyes.json › voceria.
## Estado: estado.extra["voceria"] = {sem, tipo, racha}. Cada uso es una entrada «ext» (módulo «voceria»); el azar es propio
## (sembrado con la semilla, la semana y el tipo), así que no toca el RNG de la partida y el replay da lo mismo.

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
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes.get("voceria", {})
	return _cfg_c


func _st() -> Dictionary:
	return (_ref.get_ref() as MotorTurno).estado.extra.get("voceria", {"sem": -1000, "tipo": "", "racha": 0})


func tipo(id: String) -> Dictionary:
	## Datos de un tipo de vocería ({} si no existe).
	for t in _cfg().get("tipos", []):
		if String(t["id"]) == id:
			return t
	return {}


## Verdadero si ya se usó la vocería en la semana actual (una por semana).
func usada_esta_semana() -> bool:
	return int(_st()["sem"]) == (_ref.get_ref() as MotorTurno).eventos.semana_abs()


func hay_logro() -> bool:
	## ¿Hay algo que defender? Una promesa cumplida o una obra terminada.
	var e := (_ref.get_ref() as MotorTurno).estado
	return e.promesas_pendientes().size() < e.promesas_campana.size() or not e.obras_terminadas.is_empty()


func rendimiento(id: String) -> float:
	## Multiplicador por repetir: 1 la primera vez, decaimiento^n si se repite n semanas seguidas.
	var st := _st()
	var n := int(st["racha"]) if String(st["tipo"]) == id and (_ref.get_ref() as MotorTurno).eventos.semana_abs() - int(st["sem"]) <= 1 else 0
	return pow(float(_cfg()["decaimiento"]), n)


func riesgo(id: String) -> float:
	## Probabilidad de que salga mal ahora.
	var t := tipo(id)
	var r := float(t["riesgo"])
	if (_ref.get_ref() as MotorTurno).estado.ind("aprobacion") < float(_cfg()["umbral_credibilidad"]):
		r += float(_cfg()["riesgo_extra_baja_credibilidad"])
	return clampf(r, 0.0, 1.0)


func verificar(id: String) -> Dictionary:
	## ¿Se puede usar la vocería de tipo `id` ahora? {ok, costo, efecto, riesgo} o {ok:false, razon}.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var t := tipo(id)
	if t.is_empty():
		return {"ok": false, "razon": "voceria_invalida"}
	if _m.estado.etapa != "gobierno":
		return {"ok": false, "razon": "mundo_fuera_de_etapa"}
	if usada_esta_semana():
		return {"ok": false, "razon": "voceria_usada"}
	if bool(t.get("requiere_logro", false)) and not hay_logro():
		return {"ok": false, "razon": "voceria_sin_logro"}
	if _m.estado.pa_actual < int(_cfg()["costo_movimientos"]):
		return {"ok": false, "razon": "pa_insuficiente", "costo": int(_cfg()["costo_movimientos"])}
	return {"ok": true, "costo": int(_cfg()["costo_movimientos"]), "efecto": float(t["efecto"]) * rendimiento(id), "riesgo": riesgo(id)}


func usar(id: String) -> Dictionary:
	## Usa la vocería. {ok, salio_mal, delta} o {ok:false, razon} sin cambiar nada.
	var v := verificar(id)
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": "voceria", "accion": id, "a": "", "b": ""})
	return _ejecutar(id, v)


func _ejecutar(id: String, v: Dictionary) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var e := _m.estado
	var sem := _m.eventos.semana_abs()
	var st := _st()
	var racha := int(st["racha"]) + 1 if String(st["tipo"]) == id and sem - int(st["sem"]) <= 1 else 1
	e.extra["voceria"] = {"sem": sem, "tipo": id, "racha": racha}
	e.pa_actual -= int(v["costo"])
	_azar.seed = Huella.fnv32("%d:%d:voceria:%s" % [e.semilla, sem, id])
	var mal := _azar.randf() < float(v["riesgo"])
	var delta := float(tipo(id)["mal"]) if mal else float(v["efecto"])
	_m.fx.delta_aprobacion(delta, "")
	_m.fx.anotar("aprobacion", String(_cfg()["texto_motivo"]), delta)
	e.registrar_accion("voceria", {"tipo": id, "mal": mal})
	return {"ok": true, "salio_mal": mal, "delta": delta}


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo vocería.
	var v := verificar(String(ent["accion"]))
	if bool(v["ok"]):
		_ejecutar(String(ent["accion"]), v)
