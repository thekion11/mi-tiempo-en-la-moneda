class_name LegadoGobierno
extends RefCounted
## §R14b (integración de las rondas 12 a 14, 23-dic-2026): el legado del gobierno anterior sostiene al siguiente. Con el tope de los logros
## (§R14) los logros ya ganados dejaron de sostener el segundo gobierno de la carrera; ahora el tramo del último gobierno cerrado (recordado,
## correcto, sin huella; caído no ayuda) sube el ancla de aprobación de todo el gobierno siguiente, y la deuda heredada del gobierno anterior
## cuesta menos riesgo país (los mercados cobran sobre todo la deuda que agrega el gobierno nuevo: la que heredó se perdona en la fracción de
## su tramo). El primer gobierno no cambia. Datos en data/leyes.json › legado_gobierno; la deuda al asumir queda en estado.extra["deuda_heredada"].


static func tramo_anterior(estado: EstadoSimulacion, leyes: Dictionary) -> String:
	## Id del tramo del último gobierno cerrado de la carrera ("" si no hubo ninguno: primer gobierno o solo derrotas electorales).
	var lc: Dictionary = leyes.get("legado_carrera", {})
	if lc.is_empty():
		return ""
	for i in range(estado.carrera.size() - 1, -1, -1):
		var t := LegadoCarrera.tramo(estado.carrera[i], lc)
		if not t.is_empty():
			return String(t["id"])
	return ""


static func bono_ancla(estado: EstadoSimulacion, leyes: Dictionary) -> float:
	## Puntos que se suman al ancla de aprobación en cada semana de gobierno por el tramo del gobierno anterior (0 en el primero).
	var cfg: Dictionary = leyes.get("legado_gobierno", {})
	if cfg.is_empty() or estado.carrera.is_empty():
		return 0.0
	return float(cfg["ancla_por_tramo"].get(tramo_anterior(estado, leyes), 0.0))


static func al_asumir(m: MotorTurno) -> void:
	## Anota la foto de los indicadores (siempre) y la deuda con que parte el gobierno (solo si hay un gobierno anterior en la carrera; el primero no la necesita).
	m.mod.indices.al_asumir()  # foto de los indicadores al empezar el gobierno (docs/INDICES_SOCIALES.md)
	var e := m.estado
	e.extra.erase("deuda_heredada")
	if not m.catalogo_leyes.has("legado_gobierno") or tramo_anterior(e, m.catalogo_leyes) == "" or not m.economia.tiene("deuda"):
		return
	e.extra["deuda_heredada"] = m.economia.valor("deuda")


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
