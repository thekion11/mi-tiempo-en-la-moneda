class_name RebajaEmpresas
extends RefCounted
## Bajar impuestos con lo que ganan las empresas del Estado (registro de contenido perdido, entrada 31; docs/DECISIONES.md «Las empresas del
## Estado permiten bajar impuestos»). Cada rebaja es una ley simple que se paga con el aporte de tu gestión (MotorEmpresas.aporte_anual ›
## gestion): solo se aprueba si ese aporte la cubre con `holgura`, junto con las que ya rigen. Después cuesta caja cada periodo, rinda o no
## la empresa: si el aporte cae, la rebaja sigue y la caja la paga. Quitarla se puede, y se nota en la aprobación.
## Las acciones son entradas «ext» del módulo empresas («rebaja» y «quitar_rebaja»). Estado en estado.extra["rebaja"] = {act: {id: semana
## absoluta}, ult: semana absoluta}; vive en la carrera, así que tu próximo gobierno la hereda. Cifras: data/leyes.json › empresas_estado › rebaja.

const ACCIONES: Array[String] = ["rebaja", "quitar_rebaja"]
const _NADA := {}
const SEGUNDOS_DIA := 86400

var _ref: WeakRef


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func cfg() -> Dictionary:
	## Reglas de las rebajas (data/leyes.json › empresas_estado › rebaja).
	return (_ref.get_ref() as MotorTurno).catalogo_leyes.get("empresas_estado", _NADA).get("rebaja", _NADA)


func activas() -> Dictionary:
	## Rebajas vigentes en este gobierno: {id: semana en que partió}.
	return (_ref.get_ref() as MotorTurno).estado.extra.get("rebaja", _NADA).get("act", _NADA)


func costo_anual() -> float:
	## Lo que cuestan al año, en puntos de caja, las rebajas que rigen.
	var s := 0.0
	for id in activas():
		s += float(cfg()["tipos"][id]["costo_anual"])
	return s


func pagan() -> float:
	## Parte del gasto público del año que cubre hoy el resultado de las empresas (0 a 1; cifra ilustrativa).
	return maxf(0.0, float((_ref.get_ref() as MotorTurno).mod.empresas.resumen()["total_hoy"])) / float(cfg()["gasto_publico"])


func falta(id: String) -> float:
	## Aporte de gestión que falta para poder aprobar esa rebaja (0 si alcanza).
	var necesario := (costo_anual() + float(cfg()["tipos"][id]["costo_anual"])) * float(cfg()["holgura"])
	return maxf(0.0, necesario - float((_ref.get_ref() as MotorTurno).mod.empresas.aporte_anual()["gestion"]))


func descubierto() -> float:
	## Puntos de caja al año que las rebajas cuestan por sobre lo que aporta hoy tu gestión.
	return maxf(0.0, costo_anual() - float((_ref.get_ref() as MotorTurno).mod.empresas.aporte_anual()["gestion"]))


func disponibles() -> Array:
	## Rebajas que existen en el año en que empezó este gobierno (en una época anterior al impuesto, no; una carrera larga llega a verlas).
	var c := cfg()
	var m: MotorTurno = _ref.get_ref()
	var anio := EpocaPropias.anio(Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_datetime_string(String(m.catalogo_leyes["calendario"]["fecha_inicio_mandato"]) + "T00:00:00")) + m.estado.dias_carrera * SEGUNDOS_DIA))
	return c.get("orden", []).filter(func(id: String) -> bool: return int(c["tipos"][id].get("desde", 0)) <= anio)


func espera() -> int:
	## Semanas que faltan para poder pedir otro cambio de impuestos (0 si ya se puede).
	var m: MotorTurno = _ref.get_ref()
	var st: Dictionary = m.estado.extra.get("rebaja", _NADA)
	return maxi(0, int(cfg()["espera_semanas"]) - m.eventos.semana_abs() + int(st["ult"])) if st.has("ult") else 0


func verificar(accion: String, id: String) -> Dictionary:
	## ¿Se puede dar o quitar esta rebaja hoy? {ok, razon}.
	var m: MotorTurno = _ref.get_ref()
	if not disponibles().has(id):
		return {"ok": false, "razon": "empresa_parametro"}
	if m.estado.etapa != "gobierno":
		return {"ok": false, "razon": "empresa_sin_gobierno"}
	if activas().has(id) != (accion == "quitar_rebaja"):
		return {"ok": false, "razon": "empresa_parametro"}
	if espera() > 0:
		return {"ok": false, "razon": "rebaja_espera"}
	if accion == "quitar_rebaja":
		return {"ok": true}
	if falta(id) > 0.0:
		return {"ok": false, "razon": "rebaja_sin_aporte"}
	if m.estado.ind("capital") < float(cfg()["costo_capital"]):
		return {"ok": false, "razon": "empresa_sin_capital"}
	return {"ok": true}


func aplicar(accion: String, id: String) -> String:
	## Ya verificada (MotorEmpresas.actuar o el replay).
	var m: MotorTurno = _ref.get_ref()
	var c := cfg()
	var t: Dictionary = c["tipos"][id]
	if not m.estado.extra.has("rebaja"):
		m.estado.extra["rebaja"] = {"act": {}}
	var st: Dictionary = m.estado.extra["rebaja"]
	st["ult"] = m.eventos.semana_abs()
	var pone := accion == "rebaja"
	if pone:
		st["act"][id] = m.eventos.semana_abs()
		m.fx.sumar_ind("capital", -float(c["costo_capital"]), String(c["texto_motivo"]))
		m.economia.ajustar(t.get("economia", _NADA))
	else:
		(st["act"] as Dictionary).erase(id)
		m.fx.sumar_ind("aprobacion", float(c["quitar_aprobacion"]), String(c["texto_motivo_quita"]))
	m.estado.registrar_accion("rebaja", {"id": id, "pone": pone}, true)
	return String(c["texto_pone"] if pone else c["texto_quita"])


func periodo(semanas: float) -> void:
	## Cada periodo de las empresas: la rebaja cuesta caja y la gente la nota.
	if activas().is_empty():
		return
	var m: MotorTurno = _ref.get_ref()
	var c := cfg()
	m.fx.sumar_ind("fiscal", -costo_anual() * semanas, String(c["texto_motivo"]))
	var gente := 0.0
	for id in activas():
		gente += float(c["tipos"][id]["aprobacion_periodo"])
	m.fx.sumar_ind("aprobacion", gente, String(c["texto_motivo"]))
