class_name MotorLeyPresupuestos
extends RefCounted
## Ley de Presupuestos anual, versión mínima (docs/DISENO_SISTEMAS_V3.md §G, paso V3-02; autorizado por el usuario el 4-dic-2026: «3) autorizo» y
## «por ahora 3»). Art. 67 CPR: el proyecto ingresa a más tardar el 30 de septiembre y el Congreso tiene 60 días para despacharlo; si no lo
## despacha, rige el del Ejecutivo. En el juego: desde la semana que contiene la fecha de ingreso y durante el plazo, el gobierno elige una de
## 3 orientaciones (expansivo, neutro, austero); se vota como ley con la votación del Congreso de siempre (MotorLegal.votar) y, si se rechaza,
## rige igual el proyecto del Ejecutivo pero cuesta capital. Al abrirse el plazo del año siguiente se revisa la meta de balance: si la caja fiscal
## quedó por debajo de la del momento de la ley más allá de la tolerancia, sube el riesgo de ejecución. Si el jugador no presenta nada, rige la
## inercia (sin efectos ni estado nuevo). Cifras en data/leyes.json › ley_presupuestos.
## Estado: estado.extra["lp"] = {anios: {"AAAA": {orientacion, aprobada, semana, meta, evaluada}}}.

var _base := -1  # inicio del mandato en segundos (caché: se consulta cada semana)
var _ingresos := {}  # año -> fecha de ingreso en segundos (caché)
var _anio0 := 0  # año del inicio del mandato y su 1 de enero en segundos (caché)
var _enero0 := 0
var _ref: WeakRef  # referencia débil: evita el ciclo RefCounted motor <-> módulo
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


var _cfg_c: Dictionary = {}  # caché de la sección de leyes (los datos no se reemplazan durante la partida; solo se ajustan en su lugar)


func _cfg() -> Dictionary:
	if _cfg_c.is_empty():
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes["ley_presupuestos"]
	return _cfg_c


func _st() -> Dictionary:
	return (_ref.get_ref() as MotorTurno).estado.extra.get("lp", {"anios": {}})


func _dia_unix() -> int:
	## Primer día de la semana en curso del gobierno (mismo reloj que la cabecera: inicio del mandato + días jugados).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var e := _m.estado
	if _base < 0:
		_base = int(Time.get_unix_time_from_datetime_string(String(_m.catalogo_leyes["calendario"]["fecha_inicio_mandato"]) + "T00:00:00"))
	return _base + (e.dia_actual - 1 + (e.dias_carrera if e.ciclo > 1 else 0)) * 86400


func _ingreso_unix(anio: int) -> int:
	if not _ingresos.has(anio):
		_ingresos[anio] = int(Time.get_unix_time_from_datetime_string("%04d-%s" % [anio, String(_cfg()["fecha_ingreso"])] + "T00:00:00"))
	return int(_ingresos[anio])


func ventana() -> Dictionary:
	## Plazo de la ley en la semana actual (solo lectura): {abierta, anio, primera_semana, semanas_restantes, presentada}. `anio` es el año de
	## ingreso (la ley rige el año siguiente). Fuera del gobierno o del plazo, abierta = false.
	if not _plazo(_ref.get_ref() as MotorTurno):
		return {"abierta": false, "anio": 0, "primera_semana": false, "semanas_restantes": 0, "presentada": false}
	return {"abierta": true, "anio": _v_anio, "primera_semana": _v_prim, "semanas_restantes": _v_rest, "presentada": (_st()["anios"] as Dictionary).has(str(_v_anio))}


func _plazo(_m: MotorTurno) -> bool:
	## ¿Está abierto el plazo esta semana? Deja en _v_* el año, si es la primera semana y las que quedan (sin armar el diccionario de ventana()).
	if _m.estado.etapa != "gobierno":
		return false
	var s := _dia_unix()
	var plazo := int(_cfg()["plazo_dias"])
	var dia_seg := 86400
	var sem := _m.estado.dias_por_turno * dia_seg
	if s != _v_s or sem != _v_sem or plazo != _v_pl:  # el plazo de una semana se calcula una vez (lo consultan varios módulos por semana)
		if _anio0 == 0:
			_anio0 = int(String(_m.catalogo_leyes["calendario"]["fecha_inicio_mandato"]).left(4))
			_enero0 = int(Time.get_unix_time_from_datetime_string("%04d-01-01T00:00:00" % _anio0))
		var a := _anio0 + floori(float(s - _enero0) / (365.25 * 86400.0))  # el año exacto solo importa entre septiembre y diciembre: el redondeo de bisiestos no llega ahí
		var o := _ingreso_unix(a)
		var fin := o + plazo * 86400
		_v_s = s
		_v_sem = sem
		_v_pl = plazo
		_v_ab = not (s + sem - dia_seg < o or s > fin)
		_v_anio = a
		_v_prim = s <= o
		_v_rest = int((fin - s) / sem)
	return _v_ab


var _v_s := -1  # caché de ventana(): día, semana y plazo con que se calculó, y su resultado
var _v_sem := 0
var _v_pl := 0
var _v_ab := false
var _v_anio := 0
var _v_prim := false
var _v_rest := 0


func dia_semana() -> int:
	## Primer día de la semana de gobierno en curso, en segundos Unix (el reloj de la cabecera).
	return _dia_unix()


func semanas_hasta_vigencia(anio: int) -> int:
	## Semanas desde la semana en curso hasta el 1 de enero en que empieza a regir la ley ingresada en `anio` (0 si ya rige).
	var _m: MotorTurno = _ref.get_ref()
	var enero := int(Time.get_unix_time_from_datetime_string("%04d-01-01T00:00:00" % (anio + 1)))
	return maxi(0, ceili(float(enero - _dia_unix()) / float(_m.estado.dias_por_turno * 86400)))


func pendiente() -> bool:
	## true si el plazo está abierto y la ley de este año aún no se presenta.
	var v := ventana()
	return bool(v["abierta"]) and not bool(v["presentada"])


func registro(anio: int) -> Dictionary:
	## Ley presentada ese año ({orientacion, aprobada, semana, meta, evaluada}) o {} si no hubo.
	return (_st()["anios"] as Dictionary).get(str(anio), {})


func opciones() -> Array[Dictionary]:
	## Las orientaciones en su orden, con sus efectos y la probabilidad de aprobación en cada cámara (para la interfaz).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var cfg := _cfg()
	var p := _m.legal.prob_aprobacion(_m.estado, String(cfg["tipo_ley"]))
	var lista: Array[Dictionary] = []
	for id in cfg["orden"]:
		var o: Dictionary = cfg["orientaciones"][id].duplicate(true)
		o["id"] = String(id)
		o["prob_senado"] = float(p["senado"])
		o["prob_camara"] = float(p["camara"])
		lista.append(o)
	return lista


func verificar(orientacion: String, retiros: Variant = {}, ajustes: Variant = {}) -> Dictionary:
	## ¿Se puede presentar ahora? {ok} o {ok:false, razon}. Retiros {id: porcentaje} de empresas (V3-10) se validan con EmpresasPropiedad; ajustes (subsidios) aún deben ir vacíos.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if _m.estado.etapa != "gobierno":
		return {"ok": false, "razon": "lp_fuera_de_etapa"}
	if not (_cfg()["orientaciones"] as Dictionary).has(orientacion):
		return {"ok": false, "razon": "lp_orientacion_invalida"}
	if not (retiros is Dictionary) or not (ajustes is Dictionary) or not (ajustes as Dictionary).is_empty():
		return {"ok": false, "razon": "lp_subdecision_no_disponible"}
	if not (retiros as Dictionary).is_empty():
		var vr: Dictionary = _m.mod.empresas.prop.verificar_retiros(retiros)
		if not bool(vr["ok"]):
			return vr
	var v := ventana()
	if not bool(v["abierta"]):
		return {"ok": false, "razon": "lp_fuera_de_plazo"}
	if bool(v["presentada"]):
		return {"ok": false, "razon": "lp_ya_presentada"}
	if _m.mod.debate_lp.abierto(int(v["anio"])):
		return {"ok": false, "razon": "lp_en_debate"}
	return {"ok": true, "anio": int(v["anio"])}


func presentar(orientacion: String, retiros: Variant = {}, ajustes: Variant = {}) -> Dictionary:
	## Presenta la ley con esa orientación: aplica sus efectos, la vota el Congreso y, si la rechaza, rige igual con costo de capital. Se registra
	## en el guardado (entrada «ley_presupuestos»). {ok, anio, aprobada, voto, efectos, costo_capital} o {ok:false, razon} sin cambiar nada.
	var v := verificar(orientacion, retiros, ajustes)
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ley_presupuestos", {"anio": int(v["anio"]), "orientacion": orientacion, "retiros": retiros, "ajustes": {}})
	return aplicar(int(v["anio"]), orientacion, 0.0, retiros)


func aplicar(anio: int, orientacion: String, apoyo: float = 0.0, retiros: Dictionary = {}) -> Dictionary:
	## Aplica la ley de ese año sin registrar entrada ni verificar el plazo (lo usan presentar() y el cierre del debate, sim/debate_presupuestos.gd):
	## efectos de la orientación, votación con `apoyo` (fracción de cada cámara ganada en el debate) y costo si no se despacha. Gancho V3-10: los
	## `retiros` {id: porcentaje} fijan el retiro anual de las empresas (MotorEmpresas.fijar_retiros_ley).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var e := _m.estado
	var cfg := _cfg()
	if not retiros.is_empty():
		_m.mod.empresas.fijar_retiros_ley(anio, retiros)
	var meta := e.ind("fiscal")
	var o: Dictionary = cfg["orientaciones"][orientacion]
	var voto := _m.legal.votar(e, String(cfg["tipo_ley"]), -1, -apoyo)  # §R7: se vota antes de aplicar: un rechazo cambia lo que rige
	var aprobada := bool(voto["aprobada"])
	var rech: Dictionary = cfg.get("rechazo", {})
	var hechos: Array = []
	for ef in o["efectos"]:
		if not aprobada and not rech.is_empty() and float(ef["delta"]) > 0.0 and String(ef["ind"]) != "fiscal":
			continue  # §R7: sin despacho rige el gasto, pero no lo que el Congreso no votó (el alza de aprobación del gasto expansivo)
		var e2 := {"ind": ef["ind"], "delta": float(ef["delta"])}
		if String(ef["ind"]) == "aprobacion":
			e2["alcance"] = "nacional"
		_m.fx.aplicar_efecto(e2, 1.0, "")
		hechos.append({"ind": ef["ind"], "delta": float(ef["delta"])})
	_m.economia.ajustar(o["economia"] if aprobada or rech.is_empty() else {})
	var costo := 0.0
	if not aprobada:  # sin despacho rige el proyecto del Ejecutivo (Art. 67 CPR), con costo político
		costo = float(cfg["costo_capital_sin_despacho"])
		_m.fx.sumar_ind("capital", -costo)
		hechos.append({"ind": "capital", "delta": -costo})
		for ef in rech.get("efectos", []):  # §R7: un rechazo del presupuesto también cuesta en la calle y en la coalición
			_m.fx.sumar_ind(String(ef["ind"]), float(ef["delta"]), String(rech["texto_motivo"]))
			hechos.append({"ind": ef["ind"], "delta": float(ef["delta"])})
	var st: Dictionary = _st().duplicate(true)
	st["anios"][str(anio)] = {"orientacion": orientacion, "aprobada": aprobada, "semana": _m.eventos.semana_abs(), "meta": meta, "evaluada": false}
	e.extra["lp"] = st
	e.registrar_accion("ley_presupuestos", {"anio": anio, "orientacion": orientacion, "aprobada": aprobada})
	return {"ok": true, "anio": anio, "aprobada": aprobada, "voto": voto, "efectos": hechos, "costo_capital": costo}


func amanecer() -> void:
	## Paso semanal (gobierno): al abrirse el plazo del año siguiente se revisa la meta de balance de cada ley aún no evaluada.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	_omision(_m)
	if not _m.estado.extra.has("lp") or _m.estado.etapa != "gobierno":
		return
	var s := _dia_unix()
	var mb: Dictionary = _cfg()["meta_balance"]
	var st := _st()  # se copia solo si toca evaluar algún año (casi ninguna semana)
	var cambio := false
	for k in st["anios"].keys():
		var r: Dictionary = st["anios"][k]
		if bool(r["evaluada"]) or s + (_m.estado.dias_por_turno - 1) * 86400 < _ingreso_unix(int(k) + 1):
			continue
		if not cambio:
			st = st.duplicate(true)
			r = st["anios"][k]
			cambio = true
		r["evaluada"] = true
		var falta := float(r["meta"]) - _m.estado.ind("fiscal") - float(mb["tolerancia"])
		r["falta"] = maxf(0.0, falta)
		if falta > 0.0:
			_m.fx.sumar_ind("riesgo_ejecucion", falta * float(mb["riesgo_por_punto"]), String(mb["texto_motivo"]))
	if cambio:
		_m.estado.extra["lp"] = st


func _omision(_m: MotorTurno) -> void:
	## Revisión 22-dic (A13): si el plazo cierra sin que el gobierno haya ingresado la ley, rige la inercia pero con costo (antes no presentarla
	## dominaba a la orientación neutra, que sí arriesga la meta de balance). Una vez por año; estado en estado.extra["lp_pend"] = año pendiente.
	var c: Dictionary = _cfg().get("sin_presentar", {})
	var e := _m.estado
	if c.is_empty() or e.etapa != "gobierno":
		return
	if _plazo(_m):
		if (_st()["anios"] as Dictionary).has(str(_v_anio)):
			e.extra.erase("lp_pend")
		else:
			e.extra["lp_pend"] = _v_anio
		return
	if not e.extra.has("lp_pend"):
		return
	var anio := int(e.extra["lp_pend"])
	e.extra.erase("lp_pend")
	if not registro(anio).is_empty() or not _m.mod.debate_lp.registro(anio).is_empty():
		return
	var texto := String(c["texto_motivo"])
	for ef in c["efectos"]:
		if String(ef["ind"]) == "aprobacion":
			_m.fx.delta_aprobacion(float(ef["delta"]), "")
			_m.fx.anotar("aprobacion", texto, float(ef["delta"]))
		else:
			_m.fx.sumar_ind(String(ef["ind"]), float(ef["delta"]), texto)
	e.registrar_accion("ley_presupuestos_omitida", {"anio": anio})


func evento() -> Dictionary:
	## Aviso de la semana de ingreso (una vez por año, si aún no se presenta), con el formato de los avisos sin decisión; si no toca, {}.
	var v := ventana()
	if not bool(v["abierta"]) or not bool(v["primera_semana"]) or bool(v["presentada"]):
		return {}
	var cfg := _cfg()
	return {"id": "ley_presupuestos_%d" % int(v["anio"]), "titulo": "%s %d" % [String(cfg["titulo_evento"]), int(v["anio"]) + 1], "descripcion": String(cfg["texto_evento"]),
			"hora": String(cfg["hora_evento"]), "votacion": null, "efectos": [], "menor": false, "ley_presupuestos": int(v["anio"])}
