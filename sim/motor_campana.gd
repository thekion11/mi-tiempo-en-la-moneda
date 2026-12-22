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


func verificar_spot(apertura: String, mensaje: String, cierre: String) -> Dictionary:
	## ¿Se puede grabar este spot ahora? {ok, costo, coherencia} o {ok:false, razon}.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if _m.estado.etapa != "campana" or _m.estado.eleccion_pendiente(int(_m.catalogo_leyes["hemiciclo"]["semanas_campana"])):
		return {"ok": false, "razon": "camp_fuera_de_etapa"}
	var s: Dictionary = _cfg()["spot"]
	var st := _st()
	var c := coherencia(apertura, mensaje, cierre)
	if c <= 0.0:
		return {"ok": false, "razon": "camp_opcion_invalida"}
	if int(st["spots"]) >= int(s["max_por_campana"]):
		return {"ok": false, "razon": "camp_tope_spots"}
	if int(st["usos"].get("spot", -1)) == _m.estado.turno_actual:
		return {"ok": false, "razon": "camp_ya_esta_semana"}
	if float(st["fondo"]) < float(s["costo_fondo"]):
		return {"ok": false, "razon": "camp_sin_fondo"}
	return {"ok": true, "costo": float(s["costo_fondo"]), "coherencia": c, "momento": factor_momento(mensaje)}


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


func grabar_spot(apertura: String, mensaje: String, cierre: String) -> Dictionary:
	## Graba y emite un spot de la franja: aplica el efecto del mensaje por la coherencia de tono; un cierre de ataque puede salir mal.
	## Se registra en el guardado. {ok, coherencia, salio_mal, efectos} o {ok:false, razon} sin cambiar nada.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var v := verificar_spot(apertura, mensaje, cierre)
	if not bool(v["ok"]):
		return v
	var e := _m.estado
	var s: Dictionary = _cfg()["spot"]
	var st := _st()
	e.registrar_entrada("camp", {"accion": "spot", "a": apertura, "b": mensaje, "c": cierre})
	st["fondo"] = float(st["fondo"]) - float(v["costo"])
	st["spots"] = int(st["spots"]) + 1
	st["usos"]["spot"] = e.turno_actual
	e.extra["campana"] = st
	var ci := Datos.por_id(s["cierres"], cierre)
	_azar.seed = Huella.fnv32("%d:%d:camp:spot:%s%s%s" % [e.semilla, _m.eventos.semana_abs(), apertura, mensaje, cierre])
	var mal := _azar.randf() < float(ci.get("riesgo", 0.0))
	var efectos := _aplicar(s["mal"] if mal else Datos.por_id(s["mensajes"], mensaje)["efectos"], 1.0 if mal else float(v["coherencia"]) * float(v["momento"]), "")  # C9: el momento de la campaña
	e.registrar_accion("spot_campana", {"apertura": apertura, "mensaje": mensaje, "cierre": cierre, "mal": mal})
	var aprob := 0.0
	for h in efectos:
		aprob += float(h["delta"]) if String(h["ind"]) == "aprobacion" else 0.0
	var huella := _m.mod.campana_dec.al_spot(aprob, mal)  # §R9: lo que deja hasta el día de la elección
	return {"ok": true, "coherencia": float(v["coherencia"]), "momento": float(v["momento"]), "salio_mal": mal, "efectos": efectos, "huella": huella}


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
	if String(ent["accion"]) == "spot":
		grabar_spot(String(ent["a"]), String(ent["b"]), String(ent["c"]))
	else:
		terreno(String(ent["accion"]), String(ent["a"]))


func vista() -> Dictionary:
	## Para la interfaz (solo lectura): {fondo, spots_restantes, spot_esta_semana, terreno_esta_semana}.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var st := _st()
	return {"fondo": float(st["fondo"]), "spots_restantes": maxi(0, int(_cfg()["spot"]["max_por_campana"]) - int(st["spots"])),
			"spot_esta_semana": int(st["usos"].get("spot", -1)) == _m.estado.turno_actual, "terreno_esta_semana": int(st["usos"].get("terreno", -1)) == _m.estado.turno_actual}
