class_name PreviaCiclos
extends RefCounted
## Preparación electoral antes de cada campaña (27-dic-2026; Mario: «revisa los pendientes, haces pruebas y lo subes»). La etapa previa (§DZ:
## directiva, cargos, candidaturas al Congreso y pactos) se abría solo antes de la primera campaña de la partida; en las siguientes las listas
## se llenaban solas. Ahora, al cerrar la oposición, una versión corta de la etapa (leyes.json › etapa_previa › ciclos: semanas y semana de
## cierre de la inscripción) ocupa las últimas semanas antes de la campaña siguiente, sin mover su fecha: se descuentan del salto de
## calendario de §R22 (SucesionCarrera.saltar). Parte con listas completas inscritas (la cuota pareja), que puedes cambiar hasta el cierre.
## Vale solo para la carrera seguida con este cambio (la entrada «continuar» lleva «previa»): un guardado anterior se reproduce igual.
## La campaña de reelección inmediata (§R19) sigue sin etapa previa: no hay semanas libres antes de ella sin mover la elección.

const CLAVE := "previa_ciclos"


static func cfg(m: MotorTurno) -> Dictionary:
	## Sección leyes.json › etapa_previa › ciclos ({} si no existe).
	return (m.catalogo_leyes.get("etapa_previa", {}) as Dictionary).get("ciclos", {})


static func al_continuar(m: MotorTurno, con_previa: bool) -> void:
	## Lo llama MotorMandato.continuar_carrera: con la regla nueva, la oposición que se abre cerrará con una etapa previa corta.
	if con_previa:
		m.estado.extra[CLAVE] = true


static func activa(m: MotorTurno) -> bool:
	## ¿Esta carrera abre etapa previa antes de cada campaña? (la entrada «continuar» llevó «previa» y los datos la tienen activa).
	return bool(m.estado.extra.get(CLAVE, false)) and bool(cfg(m).get("activo", false)) and bool(m.catalogo_leyes.get("etapa_previa", {}).get("activo", false))


static func semanas_antes(m: MotorTurno, dias_libres: int) -> int:
	## Semanas de etapa previa que caben en los días que faltan para la campaña (0 = sin etapa previa).
	if not activa(m):
		return 0
	return clampi(dias_libres / m.estado.dias_por_turno, 0, int(cfg(m).get("semanas", 3)))


static func abrir_campana(m: MotorTurno, dias_oposicion: int, salto: int) -> void:
	## Lo llama MotorMandato.cerrar_oposicion: abre el periodo de la campaña siguiente y, si caben semanas antes de su fecha, lo deja en una
	## etapa previa corta (el periodo se abre como campaña, con su aprobación y sus regiones, y se juega primero la etapa previa).
	var n := semanas_antes(m, salto)
	m.mandato._abrir_periodo("campana", dias_oposicion + salto - n * m.estado.dias_por_turno)
	if n > 0:
		abrir(m, n)


static func abrir(m: MotorTurno, semanas: int) -> void:
	## Pasa el periodo recién abierto a etapa «previa» y arma su estado con listas completas inscritas en cada región (sin entradas: se
	## recalcula igual al reproducir), para que no hacer nada nunca deje al partido sin candidaturas.
	var e := m.estado
	e.etapa = "previa"
	var delegada := bool((e.extra.get("previa", {}) as Dictionary).get("delegada", false))  # si delegaste las listas, la secretaría sigue a cargo
	e.extra["previa"] = {"ciclo": e.ciclo, "listas": {}, "calidad": {}, "cerrada": false, "rechazada": false, "pacto": [], "semanas": semanas, "corta": true}
	var listas: Dictionary = e.extra["previa"]["listas"]
	for r in m.mod.previa.regiones():
		listas[String(r)] = m.mod.previa.lista_completa(String(r))
	if delegada:
		e.extra["previa"]["delegada"] = true
		m.mod.previa._plan_sin_entradas()
	e.registrar_accion("previa_corta", {"semanas": semanas})


static func al_terminar(m: MotorTurno) -> void:
	## Lo llama EtapaPrevia.tras_cerrar al pasar a la campaña: las semanas de la etapa corta se suman al reloj de la carrera, así la campaña
	## parte en la misma fecha que sin etapa previa.
	m.estado.dias_carrera += m.mod.previa.semanas() * m.estado.dias_por_turno


static func semana_cierre(m: MotorTurno, semanas: int) -> int:
	## Última semana con la inscripción abierta en la etapa corta.
	return clampi(int(cfg(m).get("semana_cierre", 2)), 1, semanas)
