extends SceneTree
## Repaso conjunto 2, J-G2: el modificador del desafío semanal «Asumes cuesta arriba» (antes «Campaña cuesta arriba») baja 7 puntos la
## aprobación. El desafío empieza en el gobierno y quien asume sube al menos a la aprobación que pide ganar, así que el −7 se borraba:
## 22 de 23 semanas quedaban idénticas a la misma semana sin modificador. Ahora el castigo se aplica al asumir: en la primera semana de
## gobierno la aprobación es 7 puntos más baja que sin modificador (menos lo que la reversión semanal de esa primera semana acerca
## cualquier brecha al ancla: dinamica.reversion_semanal, 10 %, o sea entre 6,3 y 7), y la partida sigue distinta.

const SEMANAS := 23
const TURNOS := 6

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _crear(datos: Dictionary, cond: Dictionary, mod_id: String) -> MotorTurno:
	var c: Dictionary = cond.duplicate()
	c["modificador"] = DesafioSemanal.modificador(datos["leyes"], mod_id) if mod_id != "nada" else {"id": "nada", "nombre": "", "descripcion": ""}
	return Partida.crear(datos, int(cond["semilla"]), Partida.partido_nuevo(DesafioSemanal.partido(c, datos), datos["leyes"]))


func _jugar(m: MotorTurno, semilla_bot: int) -> void:
	m.elegir_gabinete(m.estado.gabinete.duplicate())
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla_bot
	for _i in range(TURNOS):
		if not m.estado.etapa in MotorTurno.ETAPAS_JUEGO:
			break
		Bots.jugar_turno(m, "experto", rng)
		m.terminar_turno()


func _init() -> void:
	var datos := Datos.cargar_todo()
	var mod := DesafioSemanal.modificador(datos["leyes"], "cuesta_arriba")
	var castigo := float(mod["indicadores"]["aprobacion"])
	_check(is_equal_approx(castigo, -7.0), "el modificador baja 7 puntos (%s)" % castigo)
	_check(not String(mod["nombre"]).to_lower().contains("campaña") and not String(mod["descripcion"]).to_lower().contains("campaña"), "el texto no promete una campaña que el desafío no juega («%s»)" % mod["descripcion"])
	_check(not String(DesafioSemanal.modificador(datos["leyes"], "partido_dividido")["descripcion"]).to_lower().contains("campaña"), "«Partido dividido» tampoco habla de una campaña")
	var rev := float(datos["leyes"]["dinamica"]["reversion_semanal"])
	var lejos := castigo - 0.05  # nunca más que el castigo
	var cerca := castigo * (1.0 - rev) + 0.05  # y como mucho lo que la primera semana acerca al ancla
	var clave := "2027-W01"
	var bajas := 0
	var distintas := 0
	for i in range(SEMANAS):
		var cond := DesafioSemanal.condiciones(clave, datos["leyes"], datos["regiones"], datos["ideologia"])
		var con := _crear(datos, cond, "cuesta_arriba")
		var sin := _crear(datos, cond, "nada")
		_check(con.estado.etapa == "gobierno" and con.estado.turno_actual == 1, "%s: el desafío empieza en la semana 1 de gobierno" % clave)
		var dif := con.estado.ind("aprobacion") - sin.estado.ind("aprobacion")
		var ok := dif >= lejos and dif <= cerca
		_check(ok, "%s: en la primera semana de gobierno la aprobación es 7 puntos más baja (%.2f contra %.2f, diferencia %.2f)" % [clave, con.estado.ind("aprobacion"), sin.estado.ind("aprobacion"), dif])
		bajas += 1 if ok else 0
		if i < 8:  # la partida sigue distinta: misma semilla y mismo bot, otra aprobación y otro puntaje
			_jugar(con, 900 + i)
			_jugar(sin, 900 + i)
			var ya := con.estado.ind("aprobacion") < sin.estado.ind("aprobacion")  # sigue más abajo (la brecha se cierra con la reversión al ancla)
			_check(ya, "%s: tras %d semanas la partida con «cuesta arriba» sigue más abajo que la normal (%.2f contra %.2f)" % [clave, TURNOS, con.estado.ind("aprobacion"), sin.estado.ind("aprobacion")])
			distintas += 1 if ya else 0
		for m in [con, sin]:
			LiberarMotor.liberar(m)
		clave = DesafioSemanal.semana_vecina(clave, 1)
	print("semanas con −7 al asumir: %d de %d; partidas distintas tras %d semanas: %d de 8" % [bajas, SEMANAS, TURNOS, distintas])
	print("test_desafio_cuesta_arriba: %s (%d fallos)" % ["OK" if _fallos == 0 else "FALLÓ", _fallos])
	quit(1 if _fallos > 0 else 0)
