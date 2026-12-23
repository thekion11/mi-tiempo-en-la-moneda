class_name FondoEstabilizacion
extends RefCounted
## Fondo de Estabilización Económica y Social (§FB, dueño 12-dic-2026: «si el estado genera mas ingresos de lo que es posible gastar, que pasa?»).
## Lo que la caja fiscal recibe por sobre su máximo no se pierde: MotorEfectos lo deja en estado.extra["fees_excedente"] y aquí entra al fondo.
## Cada semana de gobierno el fondo rinde, rescata la caja si cae bajo el umbral, da algo de tranquilidad (aprobación) y mueve la deuda pública.
## Estado en estado.extra["fees"] = {monto, rescates, depositos}. Cifras en data/leyes.json › fondo_estabilizacion (ilustrativas).

var _ref: WeakRef
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func cfg() -> Dictionary:
	## Configuración del fondo ({} si los datos no la traen).
	return (_ref.get_ref() as MotorTurno).catalogo_leyes.get("fondo_estabilizacion", {})


func _st() -> Dictionary:
	var e := (_ref.get_ref() as MotorTurno).estado
	if not e.extra.has("fees"):
		e.extra["fees"] = {"monto": float(cfg().get("inicial", 0.0)), "rescates": 0, "depositos": 0.0, "ultimo_rescate": 0.0, "ultimo_deposito": 0.0}
	return e.extra["fees"]


func monto() -> float:
	## Puntos de fiscal guardados en el fondo.
	if cfg().is_empty():
		return 0.0
	return float(_st()["monto"])


func amanecer() -> void:
	## Paso semanal en gobierno: excedente de la semana al fondo, rendimiento, rescate de la caja y efecto en aprobación y deuda.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var c := cfg()
	if c.is_empty() or _m.estado.etapa != "gobierno":
		return
	var e := _m.estado
	var st := _st()
	var exc := float(e.extra.get("fees_excedente", 0.0))
	st["ultimo_deposito"] = exc
	if exc > 0.0:
		st["monto"] = float(st["monto"]) + exc
		st["depositos"] = float(st["depositos"]) + exc
		e.extra["fees_excedente"] = 0.0
	var sem := float(_m.catalogo_leyes["empresas_estado"]["semanas_por_anio"])
	st["monto"] = float(st["monto"]) * (1.0 + float(c["rendimiento_anual"]) / sem)
	st["ultimo_rescate"] = 0.0
	var fis := e.ind("fiscal")
	if fis < float(c["rescate_bajo"]) and float(st["monto"]) > 0.0:
		var saca := minf(float(c["rescate_hasta"]) - fis, float(st["monto"]))
		st["monto"] = float(st["monto"]) - saca
		st["rescates"] = int(st["rescates"]) + 1
		st["ultimo_rescate"] = saca
		_m.fx.sumar_ind("fiscal", saca, String(c["texto_motivo"]))
	if float(st["monto"]) > float(c["tramo_aprobacion"]):
		var bono := minf(float(c["aprobacion_semana"]) * float(st["monto"]) / float(c["tramo_aprobacion"]), float(c["tope_aprobacion_semana"]))
		_m.fx.delta_aprobacion(bono, "")
		_m.fx.anotar("aprobacion", String(c["texto_motivo"]), bono)
	var dc: Dictionary = c["deuda"]
	if _m.economia.tiene("deuda"):
		_m.economia.ajustar({"deuda": (float(dc["ancla"]) - e.ind("fiscal")) * float(dc["peso"])})
		_riesgo_pais(_m, dc)


func _riesgo_pais(_m: MotorTurno, dc: Dictionary) -> void:
	## Revisión 22-dic (A10): sobre el umbral, la deuda cuesta. Intereses que salen de la caja y desconfianza que resta aprobación, ambos con tope.
	var rp: Dictionary = dc.get("riesgo_pais", {})
	if rp.is_empty():
		return
	var hol := LegadoGobierno.holgura_deuda(_m, float(rp["umbral"]))  # §R14b: la deuda heredada del gobierno anterior cuesta menos
	var sobre := _m.economia.valor("deuda") - float(rp["umbral"]) - hol
	if sobre <= 0.0:
		return
	var texto := String(rp["texto_motivo"])
	_m.fx.sumar_ind("fiscal", -minf(sobre * float(rp["intereses_por_punto"]), float(rp["tope_intereses"])), texto)
	var tr: Dictionary = rp.get("tramo_alto", {})  # §R12: desde tramo_alto.desde cada punto cuesta además su aprobacion_por_punto
	var alto := maxf(0.0, _m.economia.valor("deuda") - float(tr["desde"]) - hol) if tr.has("desde") else 0.0
	var apr := minf(sobre * float(rp["aprobacion_por_punto"]) + alto * float(tr.get("aprobacion_por_punto", 0.0)), float(rp["tope_aprobacion"]))
	_m.fx.delta_aprobacion(-apr, "")
	_m.fx.anotar("aprobacion", texto, -apr)


func resumen() -> Dictionary:
	## Para la UI: {activo, nombre, sigla, monto, rescates, ultimo_rescate, ultimo_deposito, rescate_bajo}.
	var c := cfg()
	if c.is_empty():
		return {"activo": false}
	var st := _st()
	return {"activo": true, "nombre": String(c["nombre"]), "sigla": String(c["sigla"]), "monto": float(st["monto"]), "rescates": int(st["rescates"]),
		"ultimo_rescate": float(st["ultimo_rescate"]), "ultimo_deposito": float(st["ultimo_deposito"]), "rescate_bajo": float(c["rescate_bajo"])}
