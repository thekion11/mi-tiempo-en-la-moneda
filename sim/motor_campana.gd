class_name MotorCampana
extends RefCounted
## Campaña activa (docs/DECISIONES.md §CV; pedido del usuario del 2-dic-2026: «que las campañas sean mas reales, igual que lo de las campañas
## de tv poder crear el spont uniendo partes predeterminadas»). Durante la campaña tienes un presupuesto de campaña (cifra ilustrativa) que
## gastas en: grabar spots de la franja de TV, armados con tres partes —apertura, mensaje y cierre—, donde la coherencia de tono entre las
## partes cambia cuánto rinde el mensaje; y trabajo en terreno en una región (puerta a puerta, acto, radio local). Cifras en
## data/leyes.json › campana_activa. El azar es propio (semilla, semana y acción). Estado: estado.extra["campana"] = {ciclo, fondo, spots, usos}.

var _ref: WeakRef  # referencia débil: evita el ciclo RefCounted motor <-> módulo
var _azar := RandomNumberGenerator.new()
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


var _cfg_c: Dictionary = {}  # caché de la sección de leyes (los datos no se reemplazan durante la partida; solo se ajustan en su lugar)


func _cfg() -> Dictionary:
	if _cfg_c.is_empty():
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes["campana_activa"]
	return _cfg_c


func _st() -> Dictionary:
	## Estado de la campaña en curso (solo lectura: se escribe al actuar; cada campaña parte con su presupuesto completo).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var st: Dictionary = _m.estado.extra.get("campana", {})
	if int(st.get("ciclo", -1)) == _m.estado.ciclo:
		return st
	return {"ciclo": _m.estado.ciclo, "fondo": float(_cfg()["fondo_inicial"]) * _m.mod.campana_dec.fondo_factor(), "spots": 0, "usos": {}}  # §R9: el independiente tiene menos presupuesto


func coherencia(apertura: String, mensaje: String, cierre: String) -> float:
	## Multiplicador del mensaje según cuántas de las tres partes comparten tono (3, 2 o ninguna). 0 si alguna parte no existe.
	var s: Dictionary = _cfg()["spot"]
	var tonos: Array[String] = []
	for par in [[s["aperturas"], apertura], [s["mensajes"], mensaje], [s["cierres"], cierre]]:
		var it := Datos.por_id(par[0], String(par[1]))
		if it.is_empty():
			return 0.0
		tonos.append(String(it["tono"]))
	var iguales := 3 if tonos[0] == tonos[1] and tonos[1] == tonos[2] else (2 if tonos[0] == tonos[1] or tonos[1] == tonos[2] or tonos[0] == tonos[2] else 1)
	return float(s["coherencia"][str(iguales)])


func momento() -> Dictionary:
	## C9: qué rinde más ahora. {situacion: "detras"|"adelante", cohesion_baja: bool, mult: {tono: factor}} desde la última encuesta de
	## esta etapa (o la aprobación si aún no hay) contra el umbral de victoria, y la cohesión contra su umbral (data › spot.momento).
	var _m: MotorTurno = _ref.get_ref()
	var e := _m.estado
	var cfg: Dictionary = _cfg()["spot"]["momento"]
	var intencion := e.ind("aprobacion")
	if not e.encuestas.is_empty() and String(e.encuestas.back()["etapa"]) == e.etapa:
		intencion = float(e.encuestas.back()["intencion"])
	var umbral := float(_m.catalogo_leyes["hemiciclo"]["umbral_victoria_presidencial"]) + float(_m.mandato.nivel()["umbral_delta"])
	var sit := "detras" if intencion < umbral else "adelante"
	var mult: Dictionary = (cfg[sit] as Dictionary).duplicate()
	var cb: Dictionary = cfg["cohesion_baja"]
	var baja := e.ind("cohesion") < float(cb["umbral"])
	if baja:
		for k in cb.keys():
			if String(k) != "umbral":
				mult[k] = float(cb[k]) * float(mult.get(k, 1.0))
	return {"situacion": sit, "cohesion_baja": baja, "mult": mult}


func factor_momento(mensaje: String) -> float:
	## Multiplicador del momento para el tono del mensaje (1 si no aplica).
	var it := Datos.por_id(_cfg()["spot"]["mensajes"], mensaje)
	return float((momento()["mult"] as Dictionary).get(String(it.get("tono", "")), 1.0)) if not it.is_empty() else 1.0


func fase_semana() -> String:
	## §R11: «temprano» (primeras semanas), «final» (las últimas antes de la elección) o «medio».
	var _m: MotorTurno = _ref.get_ref()
	var sw: Dictionary = _cfg()["spot"].get("semana", {})
	if sw.is_empty():
		return "medio"
	var restantes := int(_m.catalogo_leyes["hemiciclo"]["semanas_campana"]) - _m.estado.turno_actual
	if _m.estado.ronda_electoral == 1 and _m.estado.turno_actual <= int(sw["temprano_hasta"]):
		return "temprano"
	return "final" if restantes < int(sw["final_ultimas"]) or _m.estado.ronda_electoral == 2 else "medio"


func factor_publico(apertura: String, mensaje: String, cierre: String, publico: String) -> float:
	## §R11: cuánto rinde el mensaje con ese público (tono del mensaje, afinidad de las piezas y semana de la campaña). 0 si el público no existe.
	var s: Dictionary = _cfg()["spot"]
	if publico == "" or not s.has("publicos"):
		return 1.0
	var pu := Datos.por_id(s["publicos"], publico)
	if pu.is_empty():
		return 0.0
	var tono := String(Datos.por_id(s["mensajes"], mensaje).get("tono", ""))
	var f := float((pu["tonos"] as Dictionary).get(tono, 1.0))
	for par in [[s["aperturas"], apertura], [s["mensajes"], mensaje], [s["cierres"], cierre]]:
		f *= float((Datos.por_id(par[0], String(par[1])).get("publico", {}) as Dictionary).get(publico, 1.0))
	var fase := fase_semana()
	f *= float(pu.get(fase, 1.0))
	if s.has("semana") and fase != "medio":
		f *= float((s["semana"][fase] as Dictionary).get(tono, 1.0))
	return f


func multiplicador_spot(apertura: String, mensaje: String, cierre: String, publico := "") -> float:
	## Cuánto rinde el mensaje: coherencia × momento × público y semana (§R11), acotado a spot.mult_max. 0 si una parte no existe.
	var f := coherencia(apertura, mensaje, cierre) * factor_momento(mensaje) * factor_publico(apertura, mensaje, cierre, publico)
	return minf(f, float(_cfg()["spot"].get("mult_max", f)))


func verificar_spot(apertura: String, mensaje: String, cierre: String, publico := "") -> Dictionary:
	## ¿Se puede grabar este spot ahora? {ok, costo, coherencia} o {ok:false, razon}.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if _m.estado.etapa != "campana" or _m.estado.eleccion_pendiente(int(_m.catalogo_leyes["hemiciclo"]["semanas_campana"])):
		return {"ok": false, "razon": "camp_fuera_de_etapa"}
	var s: Dictionary = _cfg()["spot"]
	var st := _st()
	var c := coherencia(apertura, mensaje, cierre)
	if c <= 0.0 or factor_publico(apertura, mensaje, cierre, publico) <= 0.0:
		return {"ok": false, "razon": "camp_opcion_invalida"}
	if int(st["spots"]) >= int(s["max_por_campana"]):
		return {"ok": false, "razon": "camp_tope_spots"}
	if int(st["usos"].get("spot", -1)) == _m.estado.turno_actual:
		return {"ok": false, "razon": "camp_ya_esta_semana"}
	if float(st["fondo"]) < float(s["costo_fondo"]):
		return {"ok": false, "razon": "camp_sin_fondo"}
	return {"ok": true, "costo": float(s["costo_fondo"]), "coherencia": c, "momento": factor_momento(mensaje), "mult": multiplicador_spot(apertura, mensaje, cierre, publico)}


func verificar_terreno(accion: String, region: String) -> Dictionary:
	## ¿Se puede hacer este trabajo en terreno ahora? {ok, costo} o {ok:false, razon}.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if _m.estado.etapa != "campana" or _m.estado.eleccion_pendiente(int(_m.catalogo_leyes["hemiciclo"]["semanas_campana"])):
		return {"ok": false, "razon": "camp_fuera_de_etapa"}
	var a := Datos.por_id(_cfg()["terreno"], accion)
	if a.is_empty() or (bool(a["regional"]) and not _m.estado.aprobacion_regional.has(region)):
		return {"ok": false, "razon": "camp_opcion_invalida"}
	var st := _st()
	if int(st["usos"].get("terreno", -1)) == _m.estado.turno_actual:
		return {"ok": false, "razon": "camp_ya_esta_semana"}
	if float(st["fondo"]) < float(a["costo_fondo"]):
		return {"ok": false, "razon": "camp_sin_fondo"}
	return {"ok": true, "costo": float(a["costo_fondo"])}


func _aplicar(efectos: Array, escala: float, region: String) -> Array:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var hechos: Array = []
	for ef in efectos:
		var e2 := {"ind": ef["ind"], "delta": float(ef["delta"]) * escala}
		if String(ef["ind"]) == "aprobacion":
			e2["alcance"] = "regional" if region != "" else "nacional"
		_m.fx.aplicar_efecto(e2, 1.0, region)
		hechos.append({"ind": ef["ind"], "delta": float(e2["delta"])})
	return hechos


func grabar_spot(apertura: String, mensaje: String, cierre: String, publico := "") -> Dictionary:
	## Graba y emite un spot de la franja: aplica el efecto del mensaje por la coherencia de tono, el momento y (§R11) el público y la
	## semana; un cierre de ataque puede salir mal. Se registra en el guardado (con público, la acción es «spot:<público>»).
	## {ok, coherencia, salio_mal, efectos} o {ok:false, razon} sin cambiar nada.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var v := verificar_spot(apertura, mensaje, cierre, publico)
	if not bool(v["ok"]):
		return v
	var e := _m.estado
	var s: Dictionary = _cfg()["spot"]
	var st := _st()
	e.registrar_entrada("camp", {"accion": "spot" if publico == "" else "spot:" + publico, "a": apertura, "b": mensaje, "c": cierre})
	st["fondo"] = float(st["fondo"]) - float(v["costo"])
	st["spots"] = int(st["spots"]) + 1
	st["usos"]["spot"] = e.turno_actual
	e.extra["campana"] = st
	var ci := Datos.por_id(s["cierres"], cierre)
	_azar.seed = Huella.fnv32("%d:%d:camp:spot:%s%s%s" % [e.semilla, _m.eventos.semana_abs(), apertura, mensaje, cierre])
	var mal := _azar.randf() < float(ci.get("riesgo", 0.0))
	var efectos := _aplicar(s["mal"] if mal else Datos.por_id(s["mensajes"], mensaje)["efectos"], 1.0 if mal else float(v["mult"]), "")  # C9 y §R11: momento, público y semana
	var pu := Datos.por_id(s.get("publicos", []), publico)
	if not mal and pu.has("efectos_extra"):
		efectos.append_array(_aplicar(pu["efectos_extra"], 1.0, ""))
	e.registrar_accion("spot_campana", {"apertura": apertura, "mensaje": mensaje, "cierre": cierre, "mal": mal, "publico": publico})
	var aprob := 0.0
	for h in efectos:
		aprob += float(h["delta"]) if String(h["ind"]) == "aprobacion" else 0.0
	var huella := _m.mod.campana_dec.al_spot(aprob, mal)  # §R9: lo que deja hasta el día de la elección
	if not mal and float(pu.get("huella_regional", 0.0)) > 0.0:
		for r in _regiones_bajas(int(pu["regiones"]), pu.get("excluir", [])):  # §R11: el spot para regiones deja votos donde vas peor
			_m.mod.campana_dec.sumar("spot_regiones", 0.0, r, float(pu["huella_regional"]))
	return {"ok": true, "coherencia": float(v["coherencia"]), "momento": float(v["momento"]), "mult": float(v["mult"]), "salio_mal": mal, "efectos": efectos, "huella": huella, "publico": publico, "publico_nombre": String(pu.get("nombre", ""))}


func estimar_spot(apertura: String, mensaje: String, cierre: String, publico := "") -> Dictionary:
	## §R13: vista previa del spot antes de grabarlo (solo lectura): {votos (puntos de voto que dejaría hasta la elección si sale bien),
	## riesgo (probabilidad de que salga mal), votos_mal}. {} si no se puede grabar. Estimación: no cuenta topes ni regiones.
	var v := verificar_spot(apertura, mensaje, cierre, publico)
	if not bool(v["ok"]):
		return {}
	var s: Dictionary = _cfg()["spot"]
	var suma := func(efectos: Array, escala: float) -> float:
		var t := 0.0
		for ef in efectos:
			t += float(ef["delta"]) * escala if String(ef["ind"]) == "aprobacion" else 0.0
		return t
	var cd := (_ref.get_ref() as MotorTurno).mod.campana_dec
	var k := float(cd.cfg()["huella"]["spot"]) if cd.activo() else 1.0
	return {"votos": float(suma.call(Datos.por_id(s["mensajes"], mensaje)["efectos"], float(v["mult"]))) * k,
		"riesgo": float(Datos.por_id(s["cierres"], cierre).get("riesgo", 0.0)), "votos_mal": float(suma.call(s["mal"], 1.0)) * k}


func _regiones_bajas(n: int, excluir: Array) -> Array[String]:
	## Las n regiones (sin las de `excluir`) con menos aprobación, en orden estable (empate: por id).
	var e := (_ref.get_ref() as MotorTurno).estado
	var ids: Array[String] = []
	for r in e.aprobacion_regional.keys():
		if not excluir.has(String(r)):
			ids.append(String(r))
	ids.sort_custom(func(x: String, y: String) -> bool:
		var ax := float(e.aprobacion_regional[x])
		var ay := float(e.aprobacion_regional[y])
		return ax < ay or (ax == ay and x < y))
	return ids.slice(0, n)


func terreno(accion: String, region: String) -> Dictionary:
	## Trabajo en terreno (una vez por semana): gasta presupuesto y sube la aprobación de la región elegida (o la nacional si la acción no es regional).
	var v := verificar_terreno(accion, region)
	if not bool(v["ok"]):
		return v
	var e := (_ref.get_ref() as MotorTurno).estado
	var a := Datos.por_id(_cfg()["terreno"], accion)
	var st := _st()
	e.registrar_entrada("camp", {"accion": accion, "a": region, "b": "", "c": ""})
	st["fondo"] = float(st["fondo"]) - float(v["costo"])
	st["usos"]["terreno"] = e.turno_actual
	e.extra["campana"] = st
	var efectos := _aplicar(a["efectos"], 1.0, region if bool(a["regional"]) else "")
	var r9 := (_ref.get_ref() as MotorTurno).mod.campana_dec.al_terreno(a, region)  # §R9: huella, riesgo y decisión de la semana siguiente
	e.registrar_accion("terreno_campana", {"accion": accion, "region": region, "mal": bool(r9.get("mal", false))})
	return {"ok": true, "efectos": efectos, "salio_mal_terreno": bool(r9.get("mal", false)), "huella": r9.get("huella", {})}


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «camp» del guardado.
	var acc := String(ent["accion"])
	if acc == "spot" or acc.begins_with("spot:"):
		grabar_spot(String(ent["a"]), String(ent["b"]), String(ent["c"]), acc.trim_prefix("spot").trim_prefix(":"))
	else:
		terreno(String(ent["accion"]), String(ent["a"]))


func vista() -> Dictionary:
	## Para la interfaz (solo lectura): {fondo, spots_restantes, spot_esta_semana, terreno_esta_semana}.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var st := _st()
	return {"fondo": float(st["fondo"]), "spots_restantes": maxi(0, int(_cfg()["spot"]["max_por_campana"]) - int(st["spots"])),
			"spot_esta_semana": int(st["usos"].get("spot", -1)) == _m.estado.turno_actual, "terreno_esta_semana": int(st["usos"].get("terreno", -1)) == _m.estado.turno_actual}
