class_name MotorVeto
extends RefCounted
## Veto presidencial (dueño, 7-dic-2026: «si haz el veto»; art. 73 y 75 CPR). Cada `cada_semanas` semanas de gobierno el Congreso
## despacha una moción parlamentaria a tu escritorio. Puedes promulgarla (aplica sus efectos) o vetarla (cuesta capital): las Cámaras
## pueden insistir con dos tercios y entonces se promulga igual y pierdes más capital y algo de aprobación; si no insisten, cae. Si no
## decides en `plazo_semanas`, se promulga sola. Cifras y mociones ilustrativas en data/leyes.json › veto.
## Estado: estado.extra["veto"] = {res: {semana_inicio: "promulgada"|"vetada"|"insistida"|"tacita"}}. Cada decisión es una entrada
## «ext» (módulo «veto»); la moción y la insistencia salen de un azar propio sembrado con la semilla y la semana.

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
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes.get("veto", {})
	return _cfg_c


func _res() -> Dictionary:
	return (_ref.get_ref() as MotorTurno).estado.extra.get("veto", {"res": {}})["res"]


func _semana_gob() -> int:
	return (_ref.get_ref() as MotorTurno).estado.turno_actual


func _inicio(sem: int) -> int:
	var c := _cfg()
	var desde := sem - int(c["primera_semana"])
	return -1 if desde < 0 else sem - posmod(desde, int(c["cada_semanas"]))


func mocion_de(inicio: int) -> Dictionary:
	## Moción que despacha el Congreso en el periodo que empieza en la semana de gobierno `inicio`.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var lista: Array = _cfg()["mociones"]
	return lista[Huella.fnv32("%d:%d:%d:mocion" % [_m.estado.semilla, _m.estado.ciclo, inicio]) % lista.size()]


func pendiente() -> Dictionary:
	## Moción en tu escritorio: {inicio, mocion, vence, prob_insistencia} o {} si no hay.
	if _cfg().is_empty() or (_ref.get_ref() as MotorTurno).estado.etapa != "gobierno":
		return {}
	var sem := _semana_gob()
	var ini := _inicio(sem)
	if ini < 0 or sem - ini >= int(_cfg()["plazo_semanas"]) or _res().has(str(ini)):
		return {}
	return {"inicio": ini, "mocion": mocion_de(ini), "vence": ini + int(_cfg()["plazo_semanas"]), "prob_insistencia": prob_insistencia()}


func prob_insistencia() -> float:
	## Probabilidad de que las Cámaras insistan con dos tercios: más alta cuanto más baja tu aprobación.
	var c := _cfg()
	var p := float(c["prob_insistencia_base"]) + float(c["prob_insistencia_por_aprobacion"]) * (50.0 - (_ref.get_ref() as MotorTurno).estado.ind("aprobacion"))
	if tercio_oficialista():
		p *= float(c["tercio_bloqueo"]["factor"])  # B5: la oposición sola no junta dos tercios
	return clampf(p, float(c["prob_insistencia_min"]), float(c["prob_insistencia_max"]))


func tercio_oficialista() -> bool:
	## B5: ¿tu bancada más la coalición tienen al menos un tercio en las dos Cámaras? (data › veto.tercio_bloqueo.fraccion)
	var _m: MotorTurno = _ref.get_ref()
	var fr := float(_cfg()["tercio_bloqueo"]["fraccion"])
	for camara in [true, false]:
		var comp := _m.legal.composicion(_m.estado, camara)
		var bloque := int(comp["propios"]) + int(_m.estado.apoyo_coalicion["camara" if camara else "senado"])
		if float(bloque) < fr * float(comp["total"]):
			return false
	return true


func verificar_veto() -> Dictionary:
	## ¿Se puede vetar ahora? {ok} o {ok:false, razon}.
	if pendiente().is_empty():
		return {"ok": false, "razon": "veto_sin_mocion"}
	if (_ref.get_ref() as MotorTurno).estado.ind("capital") < float(_cfg()["costo_capital_veto"]):
		return {"ok": false, "razon": "veto_sin_capital"}
	return {"ok": true}


func decidir(accion: String) -> Dictionary:
	## «promulgar» o «vetar» la moción pendiente. {ok, resultado} o {ok:false, razon} sin cambiar nada.
	if accion != "promulgar" and accion != "vetar":
		return {"ok": false, "razon": "veto_invalido"}
	var p := pendiente()
	if p.is_empty():
		return {"ok": false, "razon": "veto_sin_mocion"}
	if accion == "vetar":
		var v := verificar_veto()
		if not bool(v["ok"]):
			return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": "veto", "accion": accion, "a": "", "b": ""})
	return {"ok": true, "resultado": _aplicar(p, accion)}


func _efectos(mo: Dictionary) -> void:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	for ef in mo["efectos"]:
		var e2 := {"ind": ef["ind"], "delta": float(ef["delta"])}
		if String(ef["ind"]) == "aprobacion":
			e2["alcance"] = "nacional"
		_m.fx.aplicar_efecto(e2, 1.0, "")


func _aplicar(p: Dictionary, accion: String) -> String:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var c := _cfg()
	var mo: Dictionary = p["mocion"]
	var resultado := "promulgada" if accion == "promulgar" else ("tacita" if accion == "tacita" else "vetada")
	if accion == "vetar":
		_m.fx.sumar_ind("capital", -float(c["costo_capital_veto"]), String(c["texto_motivo"]))
		_azar.seed = Huella.fnv32("%d:%d:%d:insiste" % [_m.estado.semilla, _m.estado.ciclo, int(p["inicio"])])
		if _azar.randf() < float(p["prob_insistencia"]):
			resultado = "insistida"
			_m.fx.sumar_ind("capital", float(c["capital_si_insisten"]), String(c["texto_motivo"]))
			_m.fx.delta_aprobacion(float(c["aprobacion_si_insisten"]), "")
		else:
			_m.fx.sumar_ind("capital", float(c["capital_si_cae"]), String(c["texto_motivo"]))  # B5: el veto se sostiene
	if resultado != "vetada":
		_efectos(mo)
	if not _m.estado.extra.has("veto"):
		_m.estado.extra["veto"] = {"res": {}}
	_m.estado.extra["veto"]["res"][str(int(p["inicio"]))] = resultado
	_m.estado.registrar_accion("veto", {"mocion": mo["id"], "resultado": resultado})
	return resultado


func amanecer() -> void:
	## Si la moción venció sin decisión, se promulga sola (art. 75 CPR).
	if _cfg().is_empty() or (_ref.get_ref() as MotorTurno).estado.etapa != "gobierno":
		return
	var sem := _semana_gob()
	var ini := _inicio(sem)
	if ini < 0 or sem - ini != int(_cfg()["plazo_semanas"]) or _res().has(str(ini)):
		return
	_aplicar({"inicio": ini, "mocion": mocion_de(ini), "prob_insistencia": 0.0}, "tacita")


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo veto.
	decidir_sin_registro(String(ent["accion"]))


func decidir_sin_registro(accion: String) -> void:
	## Aplica la decisión sin registrar la entrada (solo para el replay).
	var p := pendiente()
	if not p.is_empty() and (accion == "promulgar" or bool(verificar_veto()["ok"])):
		_aplicar(p, accion)
