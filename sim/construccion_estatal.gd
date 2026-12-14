class_name ConstruccionEstatal
extends RefCounted
## Constructoras del Estado (§FB, dueño 12-dic-2026: «con la empresa de construcion o el banco de suelo debe segun su tamaño poder poner mas
## construciones y mas rapido y de mejor ejecucion»). Las empresas de los sectores de empresas_estado › obras › sectores (bajo control total y vigentes)
## aceleran las obras, bajan su probabilidad de retraso y permiten más obras simultáneas sin sumar riesgo, en proporción a su tamaño
## (MotorEmpresas.multiplicador: 1 + capacidad ganada con aportes, modernizaciones y expansiones). Sin estado propio: se calcula de las empresas.

var _ref: WeakRef
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func cfg() -> Dictionary:
	## Configuración ({} si los datos no la traen).
	if _cfg_c.is_empty():  # caché de la sección (los datos no se reemplazan durante la partida; solo se ajustan en su lugar)
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes.get("empresas_estado", {}).get("obras", {})
	return _cfg_c


var _cfg_c: Dictionary = {}


func bono() -> Dictionary:
	## {velocidad, calidad, obras_extra, empresas: [nombres]}: lo que aportan hoy las constructoras del Estado.
	## Solo cuentan las creadas en la partida (el catálogo real no trae constructoras): se leen directo del estado, sin armar la lista de empresas.
	var c := cfg()
	var r := {"velocidad": 0.0, "calidad": 0.0, "obras_extra": 0, "empresas": []}
	var _m: MotorTurno = _ref.get_ref()
	var st: Dictionary = _m.estado.extra.get("empresas_prop", {})
	var creadas: Dictionary = st.get("creadas", {})
	if c.is_empty() or creadas.is_empty():
		return r
	var me: MotorEmpresas = _m.mod.empresas
	var extra := 0.0
	for id in creadas.keys():
		var sec := String(creadas[id])
		if not c["sectores"].has(sec) or st.get("cerradas", {}).has(id) or float(st.get("vendida", {}).get(id, 0.0)) > 0.0:
			continue  # cerrada o vendida en parte: ya no es una constructora bajo control total
		var t := maxf(me.multiplicador(String(id)), 0.0)
		var s: Dictionary = c["sectores"][sec]
		r["velocidad"] = float(r["velocidad"]) + float(s["velocidad"]) * t
		r["calidad"] = float(r["calidad"]) + float(s["calidad"]) * t
		extra += float(s["obras_extra"]) * t
		(r["empresas"] as Array).append(String(me.prop.cfg()["sectores"][sec]["nombre"]))
	r["velocidad"] = minf(float(r["velocidad"]), float(c["tope_velocidad"]))
	r["calidad"] = minf(float(r["calidad"]), float(c["tope_calidad"]))
	r["obras_extra"] = int(floor(extra))
	return r


func bono_obras() -> Dictionary:
	## Lo que MotorObras usa al avanzar las obras (solo en gobierno): {velocidad, calidad}.
	return bono() if m != null and (_ref.get_ref() as MotorTurno).estado.etapa == "gobierno" else {}


func obras_extra() -> int:
	## Obras simultáneas adicionales sin recargo de riesgo (0 fuera del gobierno).
	if (_ref.get_ref() as MotorTurno).estado.etapa != "gobierno":
		return 0
	return int(bono()["obras_extra"])
