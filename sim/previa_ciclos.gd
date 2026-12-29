class_name PreviaCiclos
extends RefCounted
## Preparación electoral antes de cada campaña (27-dic-2026; Mario: «revisa los pendientes, haces pruebas y lo subes»). La etapa previa (§DZ:
## directiva, cargos, candidaturas al Congreso y pactos) se abría solo antes de la primera campaña de la partida; en las siguientes las listas
## se llenaban solas. Ahora, al cerrar la oposición, una versión corta de la etapa (leyes.json › etapa_previa › ciclos: semanas y semana de
## cierre de la inscripción) ocupa las últimas semanas antes de la campaña siguiente, sin mover su fecha: se descuentan del salto de
## calendario de §R22 (SucesionCarrera.saltar). Parte con listas completas inscritas (la cuota pareja), que puedes cambiar hasta el cierre.
## Vale solo para la carrera seguida con este cambio (la entrada «continuar» lleva «previa»): un guardado anterior se reproduce igual.
## Si el salto deja menos semanas libres que las de la etapa (o no hay salto: épocas, escenarios, modo historia), la oposición termina
## antes por las que faltan; así toda campaña siguiente tiene su etapa previa completa y la fecha de la campaña no cambia.
## La etapa corta trae solo las candidaturas al Congreso y los pactos (la directiva y los cargos del partido son de la primera campaña).
## La campaña de reelección inmediata (§R19) sigue sin etapa previa: no hay semanas libres antes de ella sin mover la elección.

const CLAVE := "previa_ciclos"


static func cfg(m: MotorTurno) -> Dictionary:
	## Sección leyes.json › etapa_previa › ciclos ({} si no existe).
	return (m.catalogo_leyes.get("etapa_previa", {}) as Dictionary).get("ciclos", {})


static func al_continuar(m: MotorTurno, con_fecha: bool, con_previa: bool) -> void:
	## Lo llama MotorMandato.continuar_carrera: registra la entrada «continuar» (con «fecha» y, con la regla nueva, «previa») y, con la regla
	## nueva, deja dicho que la oposición que se abre cerrará con una etapa previa corta.
	var pv := con_fecha and con_previa and bool(cfg(m).get("activo", false))
	m.estado.registrar_entrada("continuar", ({"fecha": true, "previa": true} if pv else {"fecha": true}) if con_fecha else {})
	if pv:
		m.estado.extra[CLAVE] = true


static func activa(m: MotorTurno) -> bool:
	## ¿Esta carrera abre etapa previa antes de cada campaña? (la entrada «continuar» llevó «previa» y los datos la tienen activa).
	return bool(m.estado.extra.get(CLAVE, false)) and bool(cfg(m).get("activo", false)) and bool(m.catalogo_leyes.get("etapa_previa", {}).get("activo", false)) \
			and not m.legal.sin_congreso() and bool(m.catalogo_leyes.get("congreso_electo", {}).get("activo", false)) \
			and anio_ciclo(m) >= int(cfg(m).get("desde_anio", 0))  # sin Congreso elegido no hay listas que inscribir; en una época, no antes de 1990


static func anio_ciclo(m: MotorTurno) -> int:
	## Año en que empezó el periodo en curso (la oposición): el inicio del calendario más los días de los periodos ya cerrados. La etapa
	## corta (inscripción ante el Servel con la Ley 18.700) no se abre en una oposición que empieza antes de `desde_anio` (1990). Revisión
	## del 29-dic-2026: antes se miraba el año en que empezó la partida, y una carrera de época de 1910 nunca la abría, ni llegando a 1990.
	## dias_carrera no cambia durante la oposición ni al cerrarla (se suma al abrir el periodo siguiente): activa() no cambia a mitad de ella.
	return EscenarioCalendario.iso(EscenarioCalendario.dias(String(m.catalogo_leyes["calendario"]["fecha_inicio_mandato"])) + m.estado.dias_carrera).left(4).to_int()  # con días negativos antes de 1970


static func anio_eleccion(m: MotorTurno) -> int:
	## En la etapa previa (la primera o una corta): año de la elección que prepara, al terminar sus semanas y las de la campaña. No cambia
	## de una semana a otra de la etapa (el reloj avanza lo mismo que se acortan las semanas que faltan).
	var e := m.estado
	var dia := LineasReales.hoy(m) + (m.mod.previa.semanas() - e.turno_actual + int(m.catalogo_leyes["hemiciclo"]["semanas_campana"])) * e.dias_por_turno
	return EscenarioCalendario.iso(dia).left(4).to_int()


static func rige_cuota(m: MotorTurno) -> bool:
	## ¿Rige la cuota de género en la elección que prepara la etapa previa? Ley 20.840 (2015; su art. 2 transitorio la aplica desde la elección de 2017): en una
	## elección anterior a leyes.json › etapa_previa › cuota_desde_anio se inscribe sin cuota y el Servel no rechaza listas por ella.
	return anio_eleccion(m) >= int(m.catalogo_leyes["etapa_previa"].get("cuota_desde_anio", 0))


static func semanas_antes(m: MotorTurno, dias_libres: int) -> int:
	## Semanas de etapa previa que caben en los días que faltan para la campaña (0 = sin etapa previa).
	if not activa(m):
		return 0
	return clampi(dias_libres / m.estado.dias_por_turno, 0, int(cfg(m).get("semanas", 3)))


static func semanas_de_la_oposicion(m: MotorTurno, elegidas: int = -1) -> int:
	## Semanas que la etapa previa corta toma del final de la oposición porque el salto de calendario no las cubre (0 sin la regla nueva).
	## elegidas: la duración de la oposición a suponer (por omisión, la elegida; el panel la pide para cada opción).
	if not activa(m):
		return 0
	var n := int(cfg(m).get("semanas", 3))
	var completa := (m.oposicion.semanas() if elegidas < 0 else elegidas) * m.estado.dias_por_turno  # el salto que habría con la oposición entera
	return maxi(0, n - SucesionCarrera.salto(m, completa) / m.estado.dias_por_turno)


static func semanas_oposicion(m: MotorTurno, elegidas: int = -1) -> int:
	## Semanas que se juegan de oposición: las elegidas (o `elegidas`, para mostrar una opción), menos las que pasan a la etapa previa corta.
	var s := m.oposicion.semanas() if elegidas < 0 else elegidas
	return maxi(s - semanas_de_la_oposicion(m, s), int(m.catalogo_leyes.get("oposicion_activa", {}).get("semanas_para_elegir_duracion", 1)) + 1)


static func abrir_campana(m: MotorTurno, dias_oposicion: int, salto: int) -> void:
	## Lo llama MotorMandato.cerrar_oposicion: abre el periodo de la campaña siguiente y, si caben semanas antes de su fecha, lo deja en una
	## etapa previa corta (el periodo se abre como campaña, con su aprobación y sus regiones, y se juega primero la etapa previa). Las semanas
	## libres son el salto o, si la oposición terminó antes (sin salto que las cubra), las de oposición que no se jugaron.
	var no_jugadas := maxi(0, m.oposicion.semanas() * m.estado.dias_por_turno - dias_oposicion) if activa(m) else 0
	var libres := maxi(salto, no_jugadas)  # con salto, este ya incluye las no jugadas (se calcula desde el día en que terminó la oposición)
	var n := semanas_antes(m, libres)
	m.mandato._abrir_periodo("campana", dias_oposicion + libres - n * m.estado.dias_por_turno)
	if n > 0:
		abrir(m, n)


static func abrir(m: MotorTurno, semanas: int) -> void:
	## Pasa el periodo recién abierto a etapa «previa» y arma su estado con listas completas inscritas en cada región (sin entradas: se
	## recalcula igual al reproducir), para que no hacer nada nunca deje al partido sin candidaturas. No hereda la delegación de la primera
	## campaña: la secretaría general era de ese periodo.
	var e := m.estado
	e.etapa = "previa"
	e.extra["previa"] = {"ciclo": e.ciclo, "listas": {}, "calidad": {}, "cerrada": false, "rechazada": false, "pacto": [], "semanas": semanas, "corta": true}
	var listas: Dictionary = e.extra["previa"]["listas"]
	for r in m.mod.previa.regiones():
		listas[String(r)] = m.mod.previa.lista_completa(String(r))
	e.registrar_accion("previa_corta", {"semanas": semanas})


static func al_terminar(m: MotorTurno) -> void:
	## Lo llama EtapaPrevia.tras_cerrar al pasar a la campaña: las semanas de la etapa corta se suman al reloj de la carrera, así la campaña
	## parte en la misma fecha que sin etapa previa.
	m.estado.dias_carrera += m.mod.previa.semanas() * m.estado.dias_por_turno


static func semana_cierre(m: MotorTurno, semanas: int) -> int:
	## Última semana con la inscripción abierta en la etapa corta.
	return clampi(int(cfg(m).get("semana_cierre", 2)), 1, semanas)
