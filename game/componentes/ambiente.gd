class_name Ambiente
extends RefCounted
## Ambiente de la semana en el día (§FB, dueño 12-dic-2026: «debemos agregar mas musica»): la fiesta del mapa vivo y las capas de música que
## dependen de la semana (cueca en Fiestas Patrias, tema tenso con la caja fiscal en zona crítica). Solo presentación.
## Fondo Audiovisual, punto 5 (15-dic-2026): también la capa de crisis activa y la de campaña de plebiscito, el aviso sonoro al empezar una
## crisis y la campanilla al desbloquear un logro. Solo lee el motor (nunca escribe en el estado ni llama acciones): la simulación no cambia.

static var _motor_visto: WeakRef  # partida de la última lectura: al cambiar de partida (o al cargar) la primera lectura solo anota
static var _crisis_antes := false
static var _logros_antes := -1


static func fiesta(mapa: MapaChile, motor: MotorTurno, f: String) -> void:
	## La llama PantallaDia en cada refresco con la fiesta de la semana («patrias», «navidad», …).
	mapa.poner_fiesta(f)
	var e := motor.estado
	Musica.fiestas(f == "patrias")
	Musica.crisis_fiscal(e.etapa == "gobierno" and e.ind("fiscal") < float(motor.catalogo_leyes["dinamica"]["fiscal_critico"]))
	var s := senales(motor)
	Musica.crisis(bool(s["crisis"]))
	Musica.plebiscito(bool(s["plebiscito"]))
	avisos(motor, s)


static func senales(motor: MotorTurno) -> Dictionary:
	## Lo que la música necesita saber del motor (solo lectura): {crisis, plebiscito, logros}. crisis: sala de crisis con decisiones
	## pendientes, crisis de gabinete abierta, crisis con cuenta regresiva sin resolver o aprobación bajo el umbral de caída. plebiscito:
	## campaña de un plebiscito o consulta en curso. logros: cuántos logros del gobierno lleva desbloqueados.
	var e := motor.estado
	var m := motor.mod
	var crisis := false
	var pleb := false
	if e.etapa == "gobierno":
		crisis = e.semanas_en_crisis > 0 or not m.sala.pendiente().is_empty() or not m.crisis_gab.crisis().is_empty() \
				or not motor.eventos.cuentas_regresivas().is_empty()
		pleb = m.plebiscito.en_campana()
	return {"crisis": crisis, "plebiscito": pleb, "logros": m.logros.desbloqueados().size()}


static func avisos(motor: MotorTurno, s: Dictionary) -> String:
	## Aviso de «última hora» cuando una crisis empieza y campanilla cuando sube la cuenta de logros. La primera lectura de cada partida
	## solo anota (al cargar un guardado en plena crisis no suena nada). Devuelve el sonido que pidió («crisis», «logro» o «»).
	var nueva: bool = _motor_visto == null or _motor_visto.get_ref() != motor
	var crisis := bool(s["crisis"])
	var logros := int(s["logros"])
	var son := ""
	if not nueva:
		if crisis and not _crisis_antes:
			son = "crisis"
		elif logros > _logros_antes:
			son = "logro"
	_motor_visto = weakref(motor)
	_crisis_antes = crisis
	_logros_antes = logros
	if son != "":
		Feedback.sonar(son)
	return son
