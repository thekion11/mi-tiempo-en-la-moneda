extends SceneTree
## §R22: (1) quién gobierna después de ti queda decidido (la zona reñida la resuelve la semilla) y, si tu sector sigue en La Moneda, seguir
## la carrera es romper con él (cuesta cohesión); (2) tras un mandato completo y la oposición, la campaña parte 8 semanas antes de la
## primera vuelta que toca (noviembre de 2033), no en 2030. Un guardado anterior (entrada «continuar» sin «fecha») sigue como antes.

var _fallos := 0
var _datos: Dictionary


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO SUCESION: ", msg)
		_fallos += 1


func _iso(m: MotorTurno) -> String:
	var e := m.estado
	return Barras.fecha_iso(_datos["leyes"], e.etapa, e.turno_actual, e.dia_actual, e.ciclo, e.dias_carrera, bool(e.partido.get("semana_partido", false)))


func _gobierno(semilla: int) -> MotorTurno:
	## Una partida real que llega al gobierno (campaña jugada por un bot), para que la oposición y la campaña siguiente tengan su partido.
	var resp: Array[Dictionary] = []
	for pr in _datos["ideologia"]["preguntas"]:
		resp.append(pr["opciones"][1])
	var rng := RandomNumberGenerator.new()
	for sd in range(semilla, semilla + 30):
		rng.seed = sd
		var m := Partida.crear(_datos, sd, GeneradorPartido.construir_partido("Suc", "SUC", "metropolitana", resp, _datos["ideologia"]))
		for _s in range(int(_datos["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(m, "codicioso", rng)
			m.terminar_turno()
		if Bots.elegir(m, _datos, "codicioso", rng) and m.estado.etapa == "gobierno":
			return m
	return null


func _fin(semilla: int, aprobacion: float) -> MotorTurno:
	## Un gobierno de 4 años cerrado con esa aprobación (sin jugar las semanas: el reloj y la sucesión solo miran el turno y la aprobación).
	var m := _gobierno(semilla)
	m.estado.turno_actual = m.mandato.turnos_mandato() + 1
	m.estado.indicadores["aprobacion"] = aprobacion
	m.mandato.finalizar("fin_mandato")
	m.estado.indicadores["aprobacion"] = aprobacion
	return m


func _init() -> void:
	_datos = Datos.cargar_todo()
	var s: Dictionary = _datos["leyes"]["sucesion"]
	var alto := float(s["umbral_gana"])
	var bajo := float(s["umbral_renida"])
	_check(SucesionCarrera.sector_propio(_fin(301, alto)), "sobre el umbral alto gobierna tu sector")
	_check(not SucesionCarrera.sector_propio(_fin(302, bajo - 0.1)), "bajo el umbral reñido gobierna el otro sector")
	var propios := 0
	for sd in range(400, 420):
		var m := _fin(sd, (alto + bajo) / 2.0)
		var a := SucesionCarrera.sector_propio(m)
		_check(a == SucesionCarrera.sector_propio(m), "en la zona reñida el resultado no cambia al volver a mirarlo")
		propios += 1 if a else 0
		_check(m.mandato.sucesion() == String(s["textos"]["renida_gana" if a else "renida_pierde"]), "el texto de la sucesión dice quién ganó")
	_check(propios > 2 and propios < 18, "en la mitad de la zona reñida gana cada sector parte de las veces (%d de 20)" % propios)
	var crisis := _gobierno(303)
	crisis.mandato.finalizar("crisis")
	_check(not SucesionCarrera.sector_propio(crisis), "tras una caída gobierna el otro sector")
	# (1) Romper con tu sector cuesta cohesión; sin la regla nueva (guardado anterior), no.
	var m1 := _fin(310, alto + 5.0)
	var coh := m1.estado.ind("cohesion")
	_check(bool(m1.continuar_carrera()["ok"]) and m1.estado.etapa == "oposicion", "con tu sector en La Moneda igual puedes pasar a la oposición")
	_check(is_equal_approx(m1.estado.ind("cohesion"), clampf(coh - float(s["romper_cohesion"]), 0.0, 100.0)), "pasar a la oposición contra tu sector cuesta cohesión")
	var m2 := _fin(310, alto + 5.0)
	m2.continuar_carrera(false, false)  # guardado anterior: sin la regla de fecha ni la etapa previa corta (27-dic)
	_check(is_equal_approx(m2.estado.ind("cohesion"), coh), "un guardado anterior no cobra la ruptura")
	var m3 := _fin(311, bajo - 5.0)
	var coh3 := m3.estado.ind("cohesion")
	m3.continuar_carrera()
	_check(is_equal_approx(m3.estado.ind("cohesion"), coh3), "si gobierna el otro sector, liderar la oposición no cuesta cohesión")
	# (2) La fecha: oposición completa y la campaña parte en septiembre de 2033.
	for par in [[m1, true], [m2, false]]:
		var m: MotorTurno = par[0]
		m.iniciar_turno()
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var t := 0
		while m.estado.etapa == "oposicion" and t < 80:
			Bots.jugar_turno(m, "codicioso", rng)
			m.terminar_turno()
			t += 1
		if bool(par[1]):  # 27-dic-2026: con la regla nueva, antes de la campaña hay una etapa previa corta; el aviso de los años sale en su primera semana
			_check(m.estado.etapa == "previa" and m.estado.turno_actual == 1, "la oposición termina en la etapa previa corta (%s)" % m.estado.etapa)
			var avp := SucesionCarrera.aviso(m)
			_check(int(avp.get("anio", 0)) == 2033 and int(avp.get("n", 0)) == 3, "la primera semana de la etapa previa cuenta los años que pasaron (%s)" % str(avp))
			Bots.jugar_previa(m)
		_check(m.estado.etapa == "campana", "la oposición termina en campaña")
		var iso := _iso(m)
		if bool(par[1]):
			_check(iso.begins_with("2033-09"), "con la regla nueva la campaña parte en septiembre de 2033 (%s)" % iso)
			var fin := Time.get_unix_time_from_datetime_string(iso + "T00:00:00") + float(int(_datos["leyes"]["hemiciclo"]["semanas_campana"]) * 7) * 86400.0
			var dif := (SucesionCarrera.primera_vuelta(2033) - fin) / 86400.0
			_check(dif >= 0.0 and dif < 7.0, "la campaña termina la semana de la primera vuelta del 20-nov-2033 (%.0f días antes)" % dif)
			_check(m.estado.dias_carrera % 7 == 0, "el salto es de semanas enteras")
			_check(SucesionCarrera.aviso(m).is_empty(), "el aviso de los años no se repite en la primera semana de la campaña")
			m.terminar_turno()
			_check(SucesionCarrera.aviso(m).is_empty(), "el aviso de los años sale solo una vez")
			m.estado.etapa = "derrota_electoral"  # pierdes la elección de 2033: la oposición siguiente lleva a la de 2037
			m.estado.resultado_final = {"motivo": "derrota_electoral", "voto_final": 40.0, "puntaje": 0}
			_check(bool(m.continuar_carrera()["ok"]) and m.estado.etapa == "oposicion", "tras perder la elección la carrera sigue en la oposición")
			m.iniciar_turno()
			for _vuelta in range(3):  # si pierde las primarias del partido, la carrera sigue en otra oposición (§R13)
				var t2 := 0
				while m.estado.etapa == "oposicion" and t2 < 80:
					Bots.jugar_turno(m, "codicioso", rng)
					m.terminar_turno()
					t2 += 1
				Bots.jugar_previa(m)  # etapa previa corta antes de la campaña (27-dic)
				if m.estado.etapa != "derrota_electoral":
					break
				m.continuar_carrera()
				m.iniciar_turno()
			var iso2 := _iso(m)
			_check(m.estado.etapa == "campana" and iso2.substr(5, 2) == "09" and int(iso2.substr(0, 4)) % 4 == 1 and int(iso2.substr(0, 4)) >= 2037, "tras una derrota la campaña siguiente también salta a la elección que toca, en septiembre de 2037 o 2041 (%s)" % iso2)
		else:
			_check(iso.begins_with("2030-"), "un guardado anterior sigue con la fecha de antes (%s)" % iso)
	# Guardado: la entrada «continuar» nueva lleva «fecha» (el replay la sigue: test_determinismo y fuzz_carrera); la de un guardado anterior no.
	var cont := func(m: MotorTurno) -> Dictionary:
		for en in m.estado.entradas:
			if String(en["tipo"]) == "continuar":
				return en
		return {}
	_check(bool(cont.call(m1).get("fecha", false)) and not cont.call(m2).has("fecha"), "la entrada «continuar» dice qué regla de fecha se usó")
	_check(is_equal_approx(SucesionCarrera.primera_vuelta(2025), Time.get_unix_time_from_datetime_string(String(_datos["leyes"]["calendario"]["fecha_primera_vuelta"]) + "T00:00:00")), "la regla del tercer domingo de noviembre da la primera vuelta de 2025 del calendario")
	print("test_sucesion_fecha: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)
