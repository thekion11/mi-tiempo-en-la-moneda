class_name MotorIntermedias
extends RefCounted
## Elecciones regionales y municipales de mitad de mandato (PR-19, docs/ELECCIONES_INTERMEDIAS.md). Sin decisión del jugador: salen de la semilla y del estado.
## Las fechas son ISO (leyes.json › intermedias) y el turno se calcula desde calendario.fecha_inicio_mandato y dias_por_turno. El resultado queda en estado.intermedias.
## Primera vuelta: voto del oficialismo por región, alcaldías (premio a la mayoría) y gobernadores (art. 111 CPR: 40 %); segunda votación de gobernador 4 semanas después.

var _ref: WeakRef  # referencia débil: con una fuerte, el ciclo RefCounted motor <-> módulo dejaba vivo cada motor (prueba de aguante)
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(motor: MotorTurno) -> void:
	_ref = weakref(motor)


var _cfg_c: Dictionary = {}  # caché de la sección de leyes (los datos no se reemplazan durante la partida; solo se ajustan en su lugar)


func _cfg() -> Dictionary:
	if _cfg_c.is_empty():
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes["intermedias"]
	return _cfg_c


func _entrada() -> Dictionary:
	## Fila de fechas del ciclo en curso ({} si no hay elección de mitad de mandato en este periodo).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if _m.estado.etapa != "gobierno":
		return {}
	var c := _cfg()
	var ciclo := _m.estado.ciclo
	var filas: Array = c["elecciones"]
	for f in filas:
		if int(f["ciclo"]) == ciclo:
			return f
	if bool(c["repetir_cada_gobierno"]) and not filas.is_empty():  # carrera larga: cada gobierno tiene su elección, en la misma semana del mandato
		return filas[0]
	return {}


func _iso(f: Dictionary, clave: String) -> String:
	## Fecha de la votación en el calendario del periodo: la de los datos en su ciclo; en los gobiernos siguientes, la misma semana del mandato en curso.
	var e := (_ref.get_ref() as MotorTurno).estado
	if int(f["ciclo"]) == e.ciclo:
		return String(f[clave])
	return Time.get_date_string_from_unix_time(Time.get_unix_time_from_datetime_string(String(f[clave]) + "T00:00:00") + e.dias_carrera * 86400)


var _turnos: Dictionary = {}  # fecha ISO -> semana de gobierno, válido para `_turnos_dpt` días por turno (se consulta cada semana; el calendario no cambia)
var _turnos_dpt: int = -1


func turno_de(iso: String) -> int:
	## Semana de gobierno (1 = primera) que contiene esa fecha ISO.
	var _m: MotorTurno = _ref.get_ref()
	var dpt := _m.estado.dias_por_turno
	if dpt != _turnos_dpt:
		_turnos.clear()
		_turnos_dpt = dpt
	if _turnos.has(iso):
		return _turnos[iso]
	var base := Time.get_unix_time_from_datetime_string(String(_m.catalogo_leyes["calendario"]["fecha_inicio_mandato"]) + "T00:00:00")
	var dias := int((Time.get_unix_time_from_datetime_string(iso + "T00:00:00") - base) / 86400)
	var t := floori(float(dias) / float(dpt)) + 1
	_turnos[iso] = t
	return t


func proxima() -> Dictionary:
	## Para la UI (solo lectura): {fecha_iso, turno, semanas_restantes, segunda_iso, turno_segunda}; {} si ya no queda ninguna votación en este mandato.
	var e := (_ref.get_ref() as MotorTurno).estado
	var vuelta := int(e.intermedias.get("vuelta", 0))
	if vuelta != 0 and not (vuelta == 1 and bool(e.intermedias.get("segunda_pendiente", false))):
		return {}  # ya se resolvieron todas las votaciones de este mandato
	var f := _entrada()
	if f.is_empty():
		return {}
	var t1 := turno_de(String(f["fecha"]))
	var t2 := turno_de(String(f["fecha_segunda"]))
	if vuelta == 0 and e.turno_actual <= t1:
		return {"fecha_iso": _iso(f, "fecha"), "turno": t1, "semanas_restantes": t1 - e.turno_actual, "segunda_iso": _iso(f, "fecha_segunda"), "turno_segunda": t2}
	if vuelta == 1 and bool(e.intermedias.get("segunda_pendiente", false)) and e.turno_actual <= t2:
		return {"fecha_iso": _iso(f, "fecha_segunda"), "turno": t2, "semanas_restantes": t2 - e.turno_actual, "segunda_iso": _iso(f, "fecha_segunda"), "turno_segunda": t2}
	return {}


func resultado() -> Dictionary:
	## Para la UI (solo lectura): {} hasta la semana de la elección; después el resultado completo (ver docs/ELECCIONES_INTERMEDIAS.md §3).
	return (_ref.get_ref() as MotorTurno).estado.intermedias.duplicate(true)


func avanzar() -> void:
	## Se llama al cerrar cada semana de gobierno: resuelve la primera vuelta o la segunda votación cuando cae en la semana que se cierra.
	var e := (_ref.get_ref() as MotorTurno).estado
	var vuelta := int(e.intermedias.get("vuelta", 0))
	if vuelta != 0 and not (vuelta == 1 and bool(e.intermedias.get("segunda_pendiente", false))):
		return  # ya se resolvieron todas las votaciones de este mandato
	var f := _entrada()
	if f.is_empty():
		return
	if vuelta == 0 and e.turno_actual >= turno_de(String(f["fecha"])):
		_primera(f)
	elif vuelta == 1 and bool(e.intermedias.get("segunda_pendiente", false)) and e.turno_actual >= turno_de(String(f["fecha_segunda"])):
		_segunda(f)


func _ofi(id: String, ronda: int, ruido: float) -> float:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var e := _m.estado
	var c := _cfg()
	var eps := VotoRegional.ruido(e.semilla, e.ciclo, ronda, id, ruido)
	var nac := e.ind("aprobacion") - float(c["voto_neutro"])  # la aprobación nacional (positiva o negativa) arrastra el voto de todas las regiones
	var ayuda := float(c["peso_aprobacion_nacional"]) * nac + (float(c["bono_aprobacion_positiva"]) if nac > 0.0 else 0.0)
	# §R13: la aprobación de la región pesa con pendiente_regional (antes 1: con 70 % de aprobación salían 16 de 16 gobernadores y con
	# 45 % uno solo); el resto del voto lo ponen el candidato local y la región. Sin la clave, la pendiente es 1 (como antes).
	var neutro := float(c["voto_neutro"])
	var reg := neutro + float(c.get("pendiente_regional", 1.0)) * (float(e.aprobacion_regional[id]) - neutro)
	return clampf(maxf(reg + ayuda + float(c["sesgo"]) + eps + _local(id), _m.regiones.piso_de(id)), 0.0, float(c["tope_voto"]))


func _local(id: String) -> float:
	## §R9: lo propio de cada región, para que el resultado no sea todo o nada (antes, 0-1 o 16 de 16 gobernadores en el 69 % de las
	## elecciones): la calidad del candidato local (fija por semilla, ciclo y región), el castigo de mitad de mandato y la estrategia que
	## elegiste para estas elecciones (CampanaDecisiones, evento «intermedias»). Cifras en intermedias.local.
	var _m: MotorTurno = _ref.get_ref()
	var e := _m.estado
	var lc: Dictionary = _cfg().get("local", {})
	if lc.is_empty():
		return 0.0
	var q := VotoRegional.ruido(e.semilla, e.ciclo, int(lc["ronda_calidad"]), id, float(lc["calidad_candidato"])) - float(lc["castigo_mitad_mandato"])
	var elegida := String(e.extra.get("intermedias_estrategia", "")).trim_prefix("%d:" % e.ciclo)  # la de otro gobierno no cuenta
	var est: Dictionary = lc["estrategias"].get(elegida, {})
	q += float(est.get("todas", 0.0))
	if est.has("fuertes") and float(e.aprobacion_regional.get(id, 0.0)) >= float(est["fuerte_desde"]):
		q += float(est["fuertes"])
	return q


func _primera(f: Dictionary) -> void:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var c := _cfg()
	var e := _m.estado
	_m.regiones.refrescar_pisos()
	var aprobacion := e.ind("aprobacion")  # la que ven los votantes al cerrar la semana, antes de los efectos de la elección
	var k := float(c["exponente_alcaldias"])
	var filas: Array[Dictionary] = []
	var alc_ofi := 0
	var alc_tot := 0
	for r in _m.regiones.catalogo:
		var id := String(r["id"])
		var ofi := _ofi(id, int(c["ronda_primera"]), float(c["ruido"]))
		var tope := float(c["tope_voto"])
		var opo := (tope - ofi) * float(c["parte_oposicion"])
		var otros := tope - ofi - opo
		var s := ofi / tope
		var total := int(c["alcaldias"][id])
		var alc := roundi(float(total) * pow(s, k) / (pow(s, k) + pow(1.0 - s, k)))
		var gob := "segunda_vuelta"  # la elección de gobernador es fragmentada (muchos candidatos por bloque): cada bloque saca solo una fracción de su voto
		var g_ofi := ofi * float(c["fragmentacion_gobernador"])
		var g_opo := opo * float(c["fragmentacion_gobernador"])
		if maxf(g_ofi, g_opo) >= float(c["umbral_gobernador"]):
			gob = "oficialismo" if g_ofi >= g_opo else "oposicion"
		filas.append({"id": id, "voto_oficialismo": ofi, "voto_oposicion": opo, "voto_otros": otros, "voto_duro": minf(_m.regiones.piso_de(id), ofi), "gobernador": gob, "segunda": {}, "alcaldias_oficialismo": alc, "alcaldias_total": total})
		alc_ofi += alc
		alc_tot += total
	var frac := float(alc_ofi) / float(alc_tot)
	var veredicto := "ganada" if frac >= float(c["umbral_ganada"]) else ("castigo" if frac <= float(c["umbral_castigo"]) else "empate")
	var res := {"fecha_iso": _iso(f, "fecha"), "vuelta": 1, "turno": e.turno_actual, "aprobacion_nacional": aprobacion, "regiones": filas, "alcaldias_oficialismo": alc_ofi, "alcaldias_total": alc_tot, "veredicto": veredicto, "efectos": []}
	_contar(res)
	res["segunda_pendiente"] = int(res["gobernadores_en_segunda"]) > 0
	e.intermedias = res
	_efectos_primera(res, filas)
	if not bool(res["segunda_pendiente"]):
		_efecto_gobernadores(res)


func _contar(res: Dictionary) -> void:
	var g_ofi := 0
	var g_seg := 0
	for fila in res["regiones"]:
		g_ofi += 1 if fila["gobernador"] == "oficialismo" else 0
		g_seg += 1 if fila["gobernador"] == "segunda_vuelta" else 0
	res["gobernadores_oficialismo"] = g_ofi
	res["gobernadores_en_segunda"] = g_seg
	res["gobernadores_total"] = (res["regiones"] as Array).size()


func _efectos_primera(res: Dictionary, filas: Array[Dictionary]) -> void:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var c := _cfg()
	var e := _m.estado
	var ef: Dictionary = c["efectos"][String(res["veredicto"])]
	var lista: Array = res["efectos"]
	for ind in ["capital", "cohesion"]:
		if float(ef[ind]) != 0.0:
			_m.fx.sumar_ind(ind, float(ef[ind]), String(c["texto_motivo"]))
			lista.append({"ind": ind, "delta": float(ef[ind]), "por": String(res["veredicto"])})
	for id in e.coalicion:
		e.coalicion[id]["satisfaccion"] = clampf(float(e.coalicion[id]["satisfaccion"]) + float(ef["satisfaccion"]), 0.0, float(_cfg()["tope_voto"]))
	var antes := e.ind("aprobacion")
	var neutro := float(c["voto_neutro"])
	var deltas := {}
	var nacional := 0.0
	for fila in filas:  # cada región mueve su aprobación según cuánto superó (o no) el voto neutro; la nacional es su promedio ponderado
		var id := String(fila["id"])
		deltas[id] = float(c["aprobacion_region_max"]) * clampf((float(fila["voto_oficialismo"]) - neutro) / neutro, -1.0, 1.0)
		nacional += float(deltas[id]) * float(_m.regiones.pesos[id])
	var tope_nac := float(c["aprobacion_nacional_max"])
	var escala := tope_nac / absf(nacional) if absf(nacional) > tope_nac else 1.0  # tope del efecto nacional: reduce todas las regiones por igual
	for id in deltas:
		_m.regiones.aplicar_delta(e, float(deltas[id]) * escala, String(id), 0.0)
	_m.fx.anotar("aprobacion", String(c["texto_motivo"]), e.ind("aprobacion") - antes)
	lista.append({"ind": "aprobacion", "delta": e.ind("aprobacion") - antes, "por": "regiones"})


func _efecto_gobernadores(res: Dictionary) -> void:
	## La ejecución de obras sube o baja con la diferencia entre gobernadores del oficialismo y los demás (se aplica al resolverse la última votación).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var c := _cfg()
	var ofi := 0
	for fila in res["regiones"]:
		ofi += 1 if fila["gobernador"] == "oficialismo" else 0
	var d := -float(c["riesgo_por_gobernador"]) * float(2 * ofi - (res["regiones"] as Array).size())
	_m.fx.sumar_ind("riesgo_ejecucion", d, String(c["texto_riesgo"]))
	(res["efectos"] as Array).append({"ind": "riesgo_ejecucion", "delta": d, "por": "gobernadores"})


func _segunda(f: Dictionary) -> void:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var c := _cfg()
	var res: Dictionary = _m.estado.intermedias
	_m.regiones.refrescar_pisos()
	var tope := float(c["tope_voto"])
	for fila in res["regiones"]:
		if fila["gobernador"] != "segunda_vuelta":
			continue
		var ofi := _ofi(String(fila["id"]), int(c["ronda_segunda"]), float(c["ruido"]) * float(c["ruido_segunda"]))  # los dos primeros bloques: oficialismo contra oposición
		var ganador := "oficialismo" if ofi >= float(c["voto_neutro"]) else "oposicion"
		fila["segunda"] = {"oficialismo": ofi, "oposicion": tope - ofi, "ganador": ganador}
		fila["gobernador"] = ganador
	res["vuelta"] = 2
	res["turno"] = _m.estado.turno_actual
	res["aprobacion_nacional"] = _m.estado.ind("aprobacion")
	res["fecha_iso"] = _iso(f, "fecha_segunda")
	res["segunda_pendiente"] = false
	_contar(res)
	_efecto_gobernadores(res)
