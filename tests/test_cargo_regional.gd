extends SceneTree
## Cargo de quien encabeza la región en la voz regional según la fecha (encargo del 27-dic-2026): hasta el 13-jul-2021 era el intendente
## nombrado por el Presidente; desde el 14-jul-2021, el gobernador regional electo (Ley 21.073). Una partida de hoy no cambia.
## Repaso del 28-dic-2026: entre 1786 y la Junta de 1810 los intendentes eran de la Corona, entre 1810 y la Constitución de 1833 el
## régimen estaba en transición; la ficha de la región de una partida de época no muestra a los personajes de hoy.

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


func _ficha_epoca(m: MotorTurno, epoca: bool, que: String) -> void:
	## Ficha de la región (sección de voces): en una partida de época, el cargo de la época sin el gobernador de hoy; antes de 1990,
	## tampoco delegado, alcaldes ni declaraciones. Una partida de hoy muestra todo como antes.
	var region := "araucania"
	var col := VozRegionUI.crear(m, region)
	var tx: Dictionary = m.mod.voz.datos["textos"]
	var hoy := CargoRegional.fecha(m)
	var gob_id := String(m.mod.voz.vista(region)["gobernador"]["id"])
	var gob_fila := col.find_child("Autoridad_" + gob_id, true, false)
	var autoridades := col.find_children("Autoridad_*", "", true, false).size()
	var delegado := col.find_children("Delegado_*", "", true, false).size()
	var cargo := col.find_child("CargoEpoca", true, false) as Label
	if not epoca:
		_check(gob_fila != null and cargo == null and delegado == 1 and autoridades > 1, "%s: la ficha muestra gobernador, delegado y alcaldes" % que)
	else:
		_check(gob_fila == null, "%s: la ficha no muestra al gobernador de hoy" % que)
		_check(cargo != null and not cargo.text.contains("Gobernador regional"), "%s: la ficha dice el cargo de la época (%s)" % [que, cargo.text if cargo != null else "—"])
		if not CargoRegional.personas_de_hoy(tx, hoy):
			_check(autoridades == 0 and delegado == 0, "%s: sin alcaldes ni delegado de hoy (%d, %d)" % [que, autoridades, delegado])
			for l in col.find_children("*", "Label", true, false):
				_check(not (l as Label).text.begins_with("«"), "%s: sin declaraciones de personajes de hoy" % que)
	col.free()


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
	_check(CargoRegional.nombra(tx, "1541-06-11") == "corona", "1541: corregidores de la Corona")
	_check(CargoRegional.nombra(tx, "1788-03-01") == "corona", "1788: intendentes de la Corona, no del Presidente")
	_check(CargoRegional.nombra(tx, "1810-09-17") == "corona", "el 17-sep-1810 todavía de la Corona")
	_check(CargoRegional.nombra(tx, "1810-09-18") == "transicion", "desde la Junta de 1810, un régimen en transición")
	_check(CargoRegional.nombra(tx, "1826-07-09") == "transicion", "1826: todavía antes de la Constitución de 1833")
	_check(CargoRegional.nombra(tx, "1833-05-25") == "presidente", "desde la Constitución de 1833, los nombra el Presidente")
	_check(CargoRegional.nombra(tx, "2026-03-11") == "", "hoy, gobernador electo")
	_check(CargoRegional.gobernador(tx, false, "1826-07-09") == "Intendente de {region}", "1826: intendente")
	_check(not CargoRegional.gobernador_electo(tx, "2021-07-13") and CargoRegional.gobernador_electo(tx, "2021-07-14"), "gobernador electo desde el 14-jul-2021")
	_check(not CargoRegional.personas_de_hoy(tx, "1541-06-11") and not CargoRegional.personas_de_hoy(tx, "1973-09-11"), "antes de 1990, sin personajes de hoy")
	_check(CargoRegional.personas_de_hoy(tx, "1990-03-11") and CargoRegional.personas_de_hoy(tx, "2026-03-11"), "desde 1990, con personajes de hoy")
	var base := {"gobernadores": 16, "delegados": 16, "delegados_provinciales": 40}
	var c_corona := JefesEstadoUI.cuenta_region(base.merged({"cargo_region": "Intendente de {region}", "cargo_nombra": "corona"}))
	_check(c_corona.contains("Corona") and not c_corona.contains("Presidente"), "1786-1810: intendentes de la Corona (%s)" % c_corona)
	var c_tr := JefesEstadoUI.cuenta_region(base.merged({"cargo_region": "Intendente de {region}", "cargo_nombra": "transicion"}))
	_check(not c_tr.contains("Presidente") and c_tr.contains("1833"), "1810-1833: sin «que nombra el Presidente» (%s)" % c_tr)
	_check(JefesEstadoUI.cuenta_region(base.merged({"cargo_region": "Intendente de {region}", "cargo_nombra": "presidente"})).contains("Presidente"), "desde 1833, el Presidente")
	_check(JefesEstadoUI.cuenta_region(base.merged({"cargo_region": "Gobernador regional de {region}", "cargo_nombra": ""})).contains("gobernadores regionales electos"), "hoy, gobernadores electos")
	_check(JefesEstadoUI.cuenta_region(base).contains("gobernadores regionales electos"), "sin cargo de época (datos viejos), como hoy")
	var mo := _motor(datos, "gob_ambrosio_ohiggins_1788")
	_check(JefesEstadoUI.lineas_cifras(mo.mod.autoridades.cifras())[1].contains("Corona"), "en 1788 la cuenta dice la Corona (%s)" % JefesEstadoUI.lineas_cifras(mo.mod.autoridades.cifras())[1])
	LiberarMotor.liberar(mo)
	var mv := _motor(datos, "gob_valdivia_1541")
	_ficha_epoca(mv, true, "1541")
	_check(_rol(mv).begins_with("Corregidor"), "en 1541, corregidores (%s)" % _rol(mv))
	_check(JefesEstadoUI.lineas_cifras(mv.mod.autoridades.cifras())[1].contains("corregidores"), "la cuenta de autoridades no habla de gobernadores electos en 1541")
	LiberarMotor.liberar(mv)
	for gob in ["gob_prieto_1831", "gob_aguirre_cerda_1938", "gob_aylwin_1990", "gob_presidencia_2018"]:
		var m := _motor(datos, gob)
		var r := _rol(m)
		_check(r.begins_with("Intendente de ") or r.begins_with("Intendenta de "), "%s: la región la encabeza un intendente (%s)" % [gob, r])
		_check(JefesEstadoUI.lineas_cifras(m.mod.autoridades.cifras())[1].contains("intendentes"), "%s: la cuenta dice intendentes" % gob)
		_ficha_epoca(m, true, gob)
		LiberarMotor.liberar(m)
	var hoy := _motor(datos, "")
	var rh := _rol(hoy)
	_ficha_epoca(hoy, false, "hoy")
	_check(JefesEstadoUI.lineas_cifras(hoy.mod.autoridades.cifras())[1].contains("gobernadores regionales electos"), "hoy: gobernadores electos")
	_check(rh.begins_with("Gobernador regional de ") or rh.begins_with("Gobernadora regional de "), "una partida de hoy sigue con gobernadores (%s)" % rh)
	LiberarMotor.liberar(hoy)
	print("CARGO REGIONAL: ", "OK" if fallos == 0 else "FALLO", " (%d fallos)" % fallos)
	quit(0 if fallos == 0 else 1)
