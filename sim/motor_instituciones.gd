class_name MotorInstituciones
extends RefCounted
## Instituciones del Estado (docs/DECISIONES.md §CZ; pedido del usuario: «crear todas las intituciones del estado con sus funciones y poder
## modificarlas»). El catálogo (data/instituciones.json) trae las instituciones principales con sus funciones reales y su fuente. Desde el
## gobierno puedes proponer reformas a cada una: se votan en el Congreso con el quórum de su tipo de norma (reforma constitucional, ley
## orgánica o ley simple) y, si se aprueban, quedan vigentes y aplican sus efectos. Las reformas y sus efectos son ilustrativos
## (data/leyes.json › instituciones). Estado: estado.extra["inst"] = {vigentes: {id: semana}, ultima, rechazadas: {id: semana}}.

var catalogo: Array = []  # data/instituciones.json (lo entrega Partida.armar)
var _ref: WeakRef  # referencia débil: evita el ciclo RefCounted motor <-> módulo
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


var _cfg_c: Dictionary = {}  # caché de la sección de leyes (los datos no se reemplazan durante la partida; solo se ajustan en su lugar)


func _cfg() -> Dictionary:
	if _cfg_c.is_empty():
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes["instituciones"]
	return _cfg_c


func _st() -> Dictionary:
	## Estado (solo lectura; se escribe al actuar).
	return (_ref.get_ref() as MotorTurno).estado.extra.get("inst", {"vigentes": {}, "rechazadas": {}, "ultima": -1000})


func institucion(id: String) -> Dictionary:
	## Ficha del catálogo o {} si no existe.
	for i in catalogo:
		if String(i["id"]) == id:
			return i
	return {}


func reforma(id: String) -> Dictionary:
	## Definición de una reforma ({id, institucion, nombre, descripcion, tipo_ley, efectos}) o {} si no existe.
	for r in _cfg()["reformas"]:
		if String(r["id"]) == id:
			return r
	return {}


func reformas_de(institucion_id: String) -> Array[Dictionary]:
	## Reformas posibles de una institución, con su situación: [{…definición, vigente, prob_senado, prob_camara}].
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var st := _st()
	var lista: Array[Dictionary] = []
	for r in _cfg()["reformas"]:
		if String(r["institucion"]) == institucion_id:
			var f: Dictionary = r.duplicate()
			var p := _m.legal.prob_aprobacion(_m.estado, String(r["tipo_ley"]))
			f["vigente"] = (st["vigentes"] as Dictionary).has(String(r["id"]))
			f["prob_senado"] = float(p["senado"])
			f["prob_camara"] = float(p["camara"])
			lista.append(f)
	return lista


func vigentes() -> Array[String]:
	## Ids de las reformas aprobadas en esta partida, en orden alfabético.
	var ids: Array[String] = []
	for k in _st()["vigentes"].keys():
		ids.append(String(k))
	ids.sort()
	return ids


func modernizacion() -> Dictionary:
	## Avance de la modernización del Estado (P07-10): {hechas, total, siguiente} con la siguiente etapa por aprobar ("" si terminó).
	var hechas := 0
	var total := 0
	var siguiente := ""
	var etapa_sig := -1
	for r in _cfg()["reformas"]:
		if not r.has("modernizacion"):
			continue
		total += 1
		if (_st()["vigentes"] as Dictionary).has(String(r["id"])):
			hechas += 1
		elif etapa_sig < 0 or int(r["modernizacion"]) < etapa_sig:
			etapa_sig = int(r["modernizacion"])
			siguiente = String(r["id"])
	return {"hechas": hechas, "total": total, "siguiente": siguiente}


func semanas_para_reforma() -> int:
	## Semanas que faltan para poder proponer otra reforma institucional (0 = ya se puede).
	var pasadas := (_ref.get_ref() as MotorTurno).eventos.semana_abs() - int(_st()["ultima"])
	return 0 if pasadas < 0 else maxi(0, int(_cfg()["semanas_entre_reformas"]) - pasadas)  # si el contador de semanas retrocediera, la espera se da por cumplida


func verificar(id: String) -> Dictionary:
	## ¿Se puede proponer esta reforma ahora? {ok, costo, costo_capital, tipo_ley} o {ok:false, razon}.
	var e := (_ref.get_ref() as MotorTurno).estado
	var cfg := _cfg()
	var r := reforma(id)
	if e.etapa != "gobierno":
		return {"ok": false, "razon": "inst_fuera_de_etapa"}
	if r.is_empty() or institucion(String(r["institucion"])).is_empty():
		return {"ok": false, "razon": "inst_opcion_invalida"}
	if (_st()["vigentes"] as Dictionary).has(id):
		return {"ok": false, "razon": "inst_ya_vigente"}
	if r.has("requiere") and not (_st()["vigentes"] as Dictionary).has(String(r["requiere"])):
		return {"ok": false, "razon": "inst_requiere_etapa", "requiere": String(r["requiere"])}
	if semanas_para_reforma() > 0:
		return {"ok": false, "razon": "inst_muy_pronto"}
	if e.pa_actual < int(cfg["costo_movimientos"]):
		return {"ok": false, "razon": "pa_insuficiente", "costo": int(cfg["costo_movimientos"])}
	if e.ind("capital") < float(cfg["costo_capital"]):
		return {"ok": false, "razon": "inst_sin_capital"}
	return {"ok": true, "costo": int(cfg["costo_movimientos"]), "costo_capital": float(cfg["costo_capital"]), "tipo_ley": String(r["tipo_ley"])}


func proponer(id: String) -> Dictionary:
	## Propone la reforma: gasta movimientos y capital y se vota en el Senado y la Cámara con el quórum de su tipo de norma. Si se aprueba queda
	## vigente y aplica sus efectos; si se rechaza cuesta capital. Se registra en el guardado.
	## {ok, aprobada, voto, efectos} o {ok:false, razon} sin cambiar nada.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var v := verificar(id)
	if not bool(v["ok"]):
		return v
	var e := _m.estado
	var cfg := _cfg()
	var r := reforma(id)
	e.registrar_entrada("ext", {"modulo": "inst", "accion": "reforma", "a": id, "b": ""})
	e.pa_actual -= int(v["costo"])
	_m.fx.sumar_ind("capital", -float(v["costo_capital"]))
	var voto := _m.legal.votar(e, String(r["tipo_ley"]))
	var st: Dictionary = _st().duplicate(true)
	st["ultima"] = _m.eventos.semana_abs()
	var aprobada := bool(voto["aprobada"])
	var hechos: Array = []
	if aprobada:
		st["vigentes"][id] = _m.eventos.semana_abs()
	else:
		st["rechazadas"][id] = _m.eventos.semana_abs()
	e.extra["inst"] = st
	for ef in (r["efectos"] if aprobada else cfg["efectos_rechazo"]):
		var e2 := {"ind": ef["ind"], "delta": float(ef["delta"])}
		if String(ef["ind"]) == "aprobacion":
			e2["alcance"] = "nacional"
		_m.fx.aplicar_efecto(e2, 1.0, "")
		hechos.append({"ind": ef["ind"], "delta": float(ef["delta"])})
	e.registrar_accion("reforma_institucional", {"id": id, "aprobada": aprobada})
	return {"ok": true, "aprobada": aprobada, "voto": voto, "efectos": hechos}


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo de instituciones.
	if String(ent["accion"]) == "reforma":
		proponer(String(ent["a"]))
	elif String(ent["accion"]) == "jefe":  # §EF punto 4: nombramiento de jefes de instituciones (Jefaturas)
		Jefaturas.proponer((_ref.get_ref() as MotorTurno), String(ent["a"]), String(ent["b"]))
	elif String(ent["accion"]).begins_with("quina_"):  # §IN: la quina de la Corte Suprema (Nombramientos)
		(_ref.get_ref() as MotorTurno).mod.nom.reproducir(ent)
