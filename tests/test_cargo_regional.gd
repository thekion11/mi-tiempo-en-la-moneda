extends SceneTree
## Cargo de quien encabeza la región en la voz regional según la fecha (encargo del 27-dic-2026): hasta el 13-jul-2021 era el intendente
## nombrado por el Presidente; desde el 14-jul-2021, el gobernador regional electo (Ley 21.073). Una partida de hoy no cambia.

var fallos := 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		print("FALLO: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _motor(datos: Dictionary, gob: String) -> MotorTurno:
	var respuestas: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		respuestas.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", respuestas, datos["ideologia"])
	if gob != "":
		partido["previa"] = true
		partido["semana_partido"] = true
		partido["escenario"] = Epoca.a_escenario(datos, Epoca.epoca_de(gob), gob)
	var m := Partida.crear(datos, 3, partido)
	if gob != "":
		m.elegir_gabinete(m.estado.gabinete.duplicate())
	return m


func _rol(m: MotorTurno) -> String:
	for id in m.mod.voz._por_aut:
		var f: Dictionary = m.mod.voz.eventos.ficha(String(id))
		if String(f.get("grupo", "")) == "gobernadores":
			return String(f["rol"])
	return ""


func _correr() -> void:
	var datos := Datos.cargar_todo()
	var tx: Dictionary = datos["regiones_voz"]["textos"] if datos.has("regiones_voz") else Datos.leer_json("res://data/regiones_voz.json")["textos"]
	_check(CargoRegional.gobernador(tx, false, "1541-06-11") == "Corregidor de {region}", "en la Colonia, antes de las intendencias, un corregidor")
	_check(CargoRegional.gobernador(tx, false, "1786-01-01") == "Intendente de {region}", "desde 1786, el intendente")
	_check(CargoRegional.gobernador(tx, false, "2021-07-13") == "Intendente de {region}", "el 13-jul-2021 todavía era el intendente")
	_check(CargoRegional.gobernador(tx, true, "2021-07-13") == "Intendenta de {region}", "también en femenino")
	_check(CargoRegional.gobernador(tx, false, "2021-07-14") == "Gobernador regional de {region}", "el 14-jul-2021 asumen los gobernadores")
	var fuentes := {}
	for f in datos["fuentes"]:
		fuentes[String(f["id"])] = true
	for a in tx["cargo_antes"]:
		_check(fuentes.has(String(a["fuente_hasta"])), "el cambio de cargo tiene su fuente (%s)" % a["fuente_hasta"])
	var mv := _motor(datos, "gob_valdivia_1541")
	_check(_rol(mv).begins_with("Corregidor"), "en 1541, corregidores (%s)" % _rol(mv))
	_check(JefesEstadoUI.lineas_cifras(mv.mod.autoridades.cifras())[1].contains("corregidores"), "la cuenta de autoridades no habla de gobernadores electos en 1541")
	LiberarMotor.liberar(mv)
	for gob in ["gob_prieto_1831", "gob_aguirre_cerda_1938", "gob_aylwin_1990", "gob_presidencia_2018"]:
		var m := _motor(datos, gob)
		var r := _rol(m)
		_check(r.begins_with("Intendente de ") or r.begins_with("Intendenta de "), "%s: la región la encabeza un intendente (%s)" % [gob, r])
		_check(JefesEstadoUI.lineas_cifras(m.mod.autoridades.cifras())[1].contains("intendentes"), "%s: la cuenta dice intendentes" % gob)
		LiberarMotor.liberar(m)
	var hoy := _motor(datos, "")
	var rh := _rol(hoy)
	_check(JefesEstadoUI.lineas_cifras(hoy.mod.autoridades.cifras())[1].contains("gobernadores regionales electos"), "hoy: gobernadores electos")
	_check(rh.begins_with("Gobernador regional de ") or rh.begins_with("Gobernadora regional de "), "una partida de hoy sigue con gobernadores (%s)" % rh)
	LiberarMotor.liberar(hoy)
	print("CARGO REGIONAL: ", "OK" if fallos == 0 else "FALLO", " (%d fallos)" % fallos)
	quit(0 if fallos == 0 else 1)
