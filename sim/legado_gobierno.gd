class_name LegadoGobierno
extends RefCounted
## §R14b (integración de las rondas 12 a 14, 23-dic-2026): el legado del gobierno anterior sostiene al siguiente. Con el tope de los logros
## (§R14) los logros ya ganados dejaron de sostener el segundo gobierno de la carrera; ahora el tramo del último gobierno cerrado (recordado,
## correcto, sin huella; caído no ayuda) sube el ancla de aprobación de todo el gobierno siguiente, y la deuda heredada del gobierno anterior
## cuesta menos riesgo país (los mercados cobran sobre todo la deuda que agrega el gobierno nuevo: la que heredó se perdona en la fracción de
## su tramo). El primer gobierno no cambia. Datos en data/leyes.json › legado_gobierno; la deuda al asumir queda en estado.extra["deuda_heredada"].
## §R15 (dueño, 23-dic-2026: «legado debe ser mas importante»): el legado pesa más y se elige. Al cerrar un gobierno (que no cayó) eliges un
## sello para tu próximo gobierno (legado_gobierno › sellos: una calle que te recuerda, un partido que te sigue o cuentas en orden), que vale
## más cuanto mejor fue el tramo; y tu próximo gobierno hereda «El Chile que dejaste» (ActaLegado): las regiones donde terminaste obras te
## recuerdan (obras_recordadas) y los actores que dejaste como aliados o enemigos te ayudan o te estorban sus primeras semanas
## (memoria_actores). Un gobierno caído resta ancla. Lo heredado se calcula al asumir y queda en estado.extra["legado_activo"]
## ({tramo, sello, reglas, memoria: [{id, tipo}], hasta}); el sello elegido, en estado.extra["legado"]["sellos"] ({ciclo: id}), con su entrada
## «ext» (módulo «legado») para el replay.

const MODULO := "legado"


static func tramo_anterior(estado: EstadoSimulacion, leyes: Dictionary) -> String:
	## Id del tramo del último gobierno cerrado de la carrera ("" si no hubo ninguno: primer gobierno o solo derrotas electorales).
	var c := _anterior(estado, leyes)
	return String(c.get("tramo", ""))


static func _anterior(estado: EstadoSimulacion, leyes: Dictionary) -> Dictionary:
	## {tramo, ciclo} del último gobierno cerrado de la carrera ({} si no hubo ninguno).
	var lc: Dictionary = leyes.get("legado_carrera", {})
	if lc.is_empty():
		return {}
	for i in range(estado.carrera.size() - 1, -1, -1):
		var t := LegadoCarrera.tramo(estado.carrera[i], lc)
		if not t.is_empty():
			return {"tramo": String(t["id"]), "ciclo": int(estado.carrera[i]["ciclo"])}
	return {}


static func bono_ancla(estado: EstadoSimulacion, leyes: Dictionary) -> float:
	## Puntos que se suman al ancla de aprobación en cada semana de gobierno por el tramo del gobierno anterior (0 en el primero).
	var cfg: Dictionary = leyes.get("legado_gobierno", {})
	if cfg.is_empty() or estado.carrera.is_empty():
		return 0.0
	return float(cfg["ancla_por_tramo"].get(tramo_anterior(estado, leyes), 0.0))


static func sello_de(estado: EstadoSimulacion, ciclo: int, leyes: Dictionary) -> String:
	## Sello elegido para el gobierno que viene después del gobierno del ciclo `ciclo` (el de defecto si no se eligió).
	var cfg: Dictionary = leyes.get("legado_gobierno", {}).get("sellos", {})
	if cfg.is_empty():
		return ""
	return String((estado.extra.get("legado", {}) as Dictionary).get("sellos", {}).get(str(ciclo), cfg["defecto"]))


static func ciclo_para_sello(m: MotorTurno) -> int:
	## Ciclo del gobierno cuyo sello se puede elegir ahora (-1 si ninguno): el que acaba de cerrar sin caer, o el último cerrado mientras no
	## empiece tu próximo gobierno.
	var e := m.estado
	if not m.catalogo_leyes.get("legado_gobierno", {}).has("sellos") or e.etapa == "gobierno":
		return -1
	if e.etapa in ["fin_mandato", "crisis"]:
		var t := LegadoCarrera.tramo({"resultado": e.etapa, "puntaje": int(e.resultado_final.get("puntaje", 0))}, m.catalogo_leyes["legado_carrera"])
		return e.ciclo if String(t.get("id", "caido")) != "caido" else -1
	var ant := _anterior(e, m.catalogo_leyes)
	return int(ant["ciclo"]) if not ant.is_empty() and String(ant["tramo"]) != "caido" else -1


static func elegir_sello(m: MotorTurno, id: String) -> Dictionary:
	## Elige el sello para tu próximo gobierno. {ok} o {ok: false, razon}.
	var ciclo := ciclo_para_sello(m)
	if ciclo < 0:
		return {"ok": false, "razon": "legado_sin_sello"}
	if not (m.catalogo_leyes["legado_gobierno"]["sellos"]["lista"] as Dictionary).has(id):
		return {"ok": false, "razon": "legado_sello_invalido"}
	m.estado.registrar_entrada("ext", {"modulo": MODULO, "accion": "sello", "a": id, "b": str(ciclo)})
	_fijar(m.estado, ciclo, id)
	return {"ok": true}


static func _fijar(estado: EstadoSimulacion, ciclo: int, id: String) -> void:
	(estado.extra.get_or_add("legado", {}).get_or_add("sellos", {}) as Dictionary)[str(ciclo)] = id


static func reproducir(m: MotorTurno, ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo legado.
	if String(ent["accion"]) == "sello" and (m.catalogo_leyes["legado_gobierno"]["sellos"]["lista"] as Dictionary).has(String(ent["a"])):
		_fijar(m.estado, int(ent["b"]), String(ent["a"]))


static func al_asumir(m: MotorTurno) -> void:
	## Al asumir un gobierno: anota la deuda con que parte y, si hay un gobierno anterior en la carrera, lo que hereda de él (deuda que se
	## perdona, sello, obras recordadas y memoria de aliados y enemigos).
	## También anota la foto de los indicadores sociales (siempre).
	m.mod.indices.al_asumir()  # foto de los indicadores al empezar el gobierno (docs/INDICES_SOCIALES.md)
	var e := m.estado
	e.extra.erase("deuda_heredada")
	e.extra.erase("legado_activo")
	if m.economia.tiene("deuda"):
		e.extra["deuda_al_asumir"] = m.economia.valor("deuda")  # §R15: para el acta del gobierno («la deuda con que lo tomaste»)
	_fees_heredado(m)
	if not m.catalogo_leyes.has("legado_gobierno"):
		return
	var ant := _anterior(e, m.catalogo_leyes)
	if ant.is_empty():
		return
	if m.economia.tiene("deuda"):
		e.extra["deuda_heredada"] = m.economia.valor("deuda")
	var cfg: Dictionary = m.catalogo_leyes["legado_gobierno"]
	if not cfg.has("sellos"):
		return
	var tramo := String(ant["tramo"])
	var activo := {"tramo": tramo, "sello": "", "reglas": {}, "memoria": [], "hasta": int(cfg["memoria_actores"]["semanas"])}
	var mult := float(cfg["sellos"]["mult_por_tramo"].get(tramo, 0.0))
	if mult > 0.0:
		var sello := sello_de(e, int(ant["ciclo"]), m.catalogo_leyes)
		activo["sello"] = sello
		var reglas: Dictionary = cfg["sellos"]["lista"][sello]["reglas"]
		for k in reglas:
			activo["reglas"][k] = float(reglas[k]) * mult
	var acta := ActaLegado.ultima(e)
	if not acta.is_empty() and int(acta["ciclo"]) == int(ant["ciclo"]):
		var ob: Dictionary = cfg["obras_recordadas"]
		var por_region := ActaLegado.obras_por_region(acta)
		for r in por_region:
			if e.aprobacion_regional.has(r):
				m.regiones.aplicar_delta(e, minf(float(ob["por_obra"]) * int(por_region[r]), float(ob["tope_region"])), r, 0.0)
		for a in acta["aliados"]:
			activo["memoria"].append({"id": String(a["id"]), "tipo": "aliado"})
		for a in acta["enemigos"]:
			activo["memoria"].append({"id": String(a["id"]), "tipo": "hostil"})
	e.extra["legado_activo"] = activo


static func reglas_activas(m: MotorTurno) -> Dictionary:
	## Reglas del sello heredado, solo durante el gobierno (ReglasVigentes las suma a las demás fuentes).
	if m.estado.etapa != "gobierno":
		return {}
	return (m.estado.extra.get("legado_activo", {}) as Dictionary).get("reglas", {})


static func amanecer(m: MotorTurno) -> void:
	## Cada semana de las primeras memoria_actores.semanas del gobierno: los aliados y enemigos que dejaste en tu gobierno anterior te
	## ayudan o te estorban con su consecuencia (actores › consecuencias › por_actor; los demás, memoria_actores.defecto) × factor.
	var e := m.estado
	if e.etapa != "gobierno" or not e.extra.has("legado_activo"):
		return
	var act: Dictionary = e.extra["legado_activo"]
	if (act["memoria"] as Array).is_empty() or e.turno_actual > int(act["hasta"]):
		return
	var cfg: Dictionary = m.catalogo_leyes["legado_gobierno"]["memoria_actores"]
	var por: Dictionary = m.catalogo_leyes["actores"]["consecuencias"]["por_actor"]
	var motivo := String(cfg["texto_motivo"])
	for x in act["memoria"]:
		var c: Dictionary = cfg["defecto"]
		for k in por:
			if String(x["id"]) == String(k) or (String(k).ends_with("_") and String(x["id"]).begins_with(String(k))):
				c = por[k]
				break
		var v := float(c[String(x["tipo"])]) * float(cfg["factor"])
		if String(c["ind"]) == "aprobacion":
			m.fx.delta_aprobacion(v, "")
		else:
			m.fx.sumar_ind(String(c["ind"]), v, motivo)


static func holgura_deuda(m: MotorTurno, umbral: float) -> float:
	## Puntos de deuda (% del PIB) que el riesgo país no cobra en este gobierno: la fracción del tramo anterior de la deuda heredada sobre el umbral.
	var e := m.estado
	if not e.extra.has("deuda_heredada"):
		return 0.0
	var fr := float(m.catalogo_leyes["legado_gobierno"]["deuda_heredada_por_tramo"].get(tramo_anterior(e, m.catalogo_leyes), 0.0))
	return fr * maxf(0.0, float(e.extra["deuda_heredada"]) - umbral)


static func ancla_semana(m: MotorTurno) -> float:
	## Bono del ancla de esta semana de gobierno, anotado en los motivos (ancla × reversión: lo que sube la aprobación por él).
	var lg := bono_ancla(m.estado, m.catalogo_leyes)
	if lg != 0.0 and m.fx.motivos_activos:
		m.fx.anotar("aprobacion", String(m.catalogo_leyes["legado_gobierno"]["texto_motivo"]), lg * float(m.catalogo_leyes["dinamica"]["reversion_semanal"]))  # solo salida
	return lg


static func _fees_heredado(m: MotorTurno) -> void:
	## Anota cuánto FEES sobre el saldo inicial dejó un gobierno anterior (el fondo pasa de un gobierno al siguiente): los logros de ahorro lo descuentan.
	var e := m.estado
	var ini := float(m.catalogo_leyes.get("fondo_estabilizacion", {}).get("inicial", 0.0))
	var extra := maxf(0.0, float((e.extra.get("fees", {}) as Dictionary).get("monto", ini)) - ini)
	if extra > 0.0:
		e.extra["fees_heredado"] = extra
	else:
		e.extra.erase("fees_heredado")
