extends SceneTree
## Repaso conjunto 2, J-G2: el modificador del desafío semanal «Asumes cuesta arriba» (antes «Campaña cuesta arriba») baja 7 puntos la
## aprobación. El desafío empieza en el gobierno y quien asume sube al menos a la aprobación que pide ganar, así que el −7 se borraba:
## 22 de 23 semanas quedaban idénticas a la misma semana sin modificador. Ahora el castigo se aplica al asumir: en la primera semana de
## gobierno la aprobación es 7 puntos más baja que sin modificador (menos lo que la reversión semanal de esa primera semana acerca
## cualquier brecha al ancla: dinamica.reversion_semanal, 10 %, o sea entre 6,3 y 7), y la partida sigue distinta.
## Revisión del 29-dic: el −7 queda escrito en el partido del desafío («aprobacion_al_asumir»), porque leyes.json › desafio_semanal no
## entra en la huella de los datos: cambiar la cifra no cambia cómo se reproduce un guardado, uno hecho antes (sin el dato) se
## reproduce como se jugó y un código de resultado de esta semana hecho antes dice «otra_version» y no «alterado».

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
		Bots.jugar_turno(m, "pasivo", rng)  # sin jugadas: solo se compara la aprobación con que partieron
		m.terminar_turno()


func _guardado(datos: Dictionary, cond: Dictionary) -> void:
	## El castigo viaja en el partido: con otra cifra en leyes.json la partida guardada es la misma; sin el dato, la de antes (sin −7).
	var c: Dictionary = cond.duplicate()
	c["modificador"] = DesafioSemanal.modificador(datos["leyes"], "cuesta_arriba")
	var partido := Partida.partido_nuevo(DesafioSemanal.partido(c, datos), datos["leyes"])
	_check(is_equal_approx(float(partido["desafio"].get("aprobacion_al_asumir", 0.0)), -7.0), "el partido del desafío lleva el castigo al asumir (%s)" % str(partido["desafio"]))
	_check(ValidarGuardado.guardado_valido({"version": ValidarGuardado.VERSION, "huella_datos": "x", "semilla": int(cond["semilla"]), "partido": partido, "entradas": []}), "el guardado con el castigo es válido")
	var base := Partida.crear(datos, int(cond["semilla"]), partido)
	var otros := datos.duplicate()
	otros["leyes"] = (datos["leyes"] as Dictionary).duplicate(true)
	for m in otros["leyes"]["desafio_semanal"]["modificadores"]:
		if String(m["id"]) == "cuesta_arriba":
			m["indicadores"]["aprobacion"] = -2.0
	var otra := Partida.crear(otros, int(cond["semilla"]), partido)
	_check(is_equal_approx(otra.estado.ind("aprobacion"), base.estado.ind("aprobacion")), "otra cifra en leyes.json no cambia la partida guardada (%.2f contra %.2f)" % [otra.estado.ind("aprobacion"), base.estado.ind("aprobacion")])
	var viejo := partido.duplicate(true)
	(viejo["desafio"] as Dictionary).erase("aprobacion_al_asumir")
	var antes := Partida.crear(datos, int(cond["semilla"]), viejo)
	var nada: Dictionary = cond.duplicate()
	nada["modificador"] = {"id": "nada", "nombre": "", "descripcion": ""}
	var sin := Partida.crear(datos, int(cond["semilla"]), Partida.partido_nuevo(DesafioSemanal.partido(nada, datos), datos["leyes"]))
	_check(is_equal_approx(antes.estado.ind("aprobacion"), sin.estado.ind("aprobacion")), "un guardado hecho antes (sin el dato) se reproduce como se jugó (%.2f contra %.2f)" % [antes.estado.ind("aprobacion"), sin.estado.ind("aprobacion")])
	_check(not ValidarGuardado.guardado_valido({"version": ValidarGuardado.VERSION, "huella_datos": "x", "semilla": 1, "partido": _con_castigo(partido, 5.0), "entradas": []}), "un castigo positivo no es válido")
	for m in [base, otra, antes, sin]:
		LiberarMotor.liberar(m)


func _con_castigo(partido: Dictionary, v: Variant) -> Dictionary:
	var p := partido.duplicate(true)
	p["desafio"]["aprobacion_al_asumir"] = v
	return p


func _codigo_antiguo(datos: Dictionary) -> void:
	## Un código de resultado de una semana «cuesta arriba» hecho antes (partido sin el dato): «otra_version», no «alterado».
	## Una semana con otro modificador no cambia: su código sigue siendo de esta versión (aquí, sin entradas, «sin_terminar»).
	var huella := "0123456789abcdef"
	var vistos := {}
	var clave := "2027-W01"
	for _i in range(120):
		var cond := DesafioSemanal.condiciones(clave, datos["leyes"], datos["regiones"], datos["ideologia"])
		var id := String(cond["modificador"]["id"])
		if not vistos.has(id == "cuesta_arriba"):
			vistos[id == "cuesta_arriba"] = true
			var p := DesafioVerificar.partido_de_semana(clave, datos)
			var viejo := p.duplicate(true)
			(viejo["desafio"] as Dictionary).erase("aprobacion_al_asumir")
			var cod := {"formato": DesafioVerificar.FORMATO, "v": DesafioVerificar.VERSION, "semana": clave, "datos": huella.left(DesafioVerificar.LARGO_DATOS),
				"partido": DesafioVerificar.huella_partido(viejo), "semilla": DesafioSemanal.semilla(clave), "entradas": [], "puntaje": 0, "final": "fin_mandato", "huella": "0"}
			var r := DesafioVerificar.validar(datos, cod, huella)
			var esperado := "otra_version" if id == "cuesta_arriba" else "sin_terminar"
			_check(String(r["motivo"]) == esperado, "%s (%s): un código hecho antes da «%s» (dio «%s»)" % [clave, id, esperado, r["motivo"]])
		if vistos.size() == 2:
			break
		clave = DesafioSemanal.semana_vecina(clave, 1)
	_check(vistos.size() == 2, "se probaron una semana «cuesta arriba» y una de otro modificador")


func _init() -> void:
	var datos := Datos.cargar_todo()
	_guardado(datos, DesafioSemanal.condiciones("2027-W01", datos["leyes"], datos["regiones"], datos["ideologia"]))
	_codigo_antiguo(datos)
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
