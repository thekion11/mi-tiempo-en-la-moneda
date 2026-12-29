extends SceneTree
## Sala de crisis por época (encargo del 26-dic-2026: «crisis de hoy en gobiernos históricos»). Cada tipo trae «desde» (fecha ISO con
## fuente): una crisis que nombra lo que aún no existía (el Coordinador Eléctrico, el INDH, la alerta a los celulares, los jefes de la
## Defensa Nacional de la Ley 18.415) no estalla en un gobierno de otra época, ni sorteada, ni garantizada desde la semana 70. Las personas
## con «antes» hablan con el cargo de entonces (ONEMI antes de SENAPRED; Instituto Hidrográfico antes del SHOA). Las épocas anteriores tienen
## crisis propias (1647, viruela, 1835, cólera, 1939) con personas de su tiempo. Una partida de hoy no cambia.

const HOY_TODOS := ["terremoto", "incendio", "pandemia", "estallido", "sequia", "apagon"]
const EN_1990 := ["terremoto", "pandemia", "sequia"]  # sin alerta a celulares (2012), INDH (2009) ni Coordinador Eléctrico (2017)

var fallos := 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		print("FALLO: ", msg)


func _partido(datos: Dictionary, esc: Variant) -> Dictionary:
	var respuestas: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		respuestas.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", respuestas, datos["ideologia"])
	if esc != null:
		partido["previa"] = true
		partido["semana_partido"] = true
		partido["escenario"] = esc
	return partido


func _epoca(datos: Dictionary, gob: String, semilla: int) -> MotorTurno:
	var m := Partida.crear(datos, semilla, _partido(datos, Epoca.a_escenario(datos, Epoca.epoca_de(gob), gob)))
	m.elegir_gabinete(m.estado.gabinete.duplicate())
	return m


func _iso(f: String) -> bool:
	return f.length() == 10 and f.substr(4, 1) == "-" and f.substr(7, 1) == "-" and f.left(4).is_valid_int()


func _datos(datos: Dictionary) -> void:
	var cfg: Dictionary = datos["leyes"]["sala_crisis"]
	var ids := {}
	for f in datos["fuentes"]:
		ids[String(f["id"])] = true
	for t in cfg["orden"]:
		var c: Dictionary = cfg["tipos"][t]
		_check(_iso(String(c.get("desde", ""))), "%s trae «desde» como fecha ISO" % t)
		_check(ids.has(String(c.get("fuente_desde", ""))), "%s: la fuente de su «desde» existe (%s)" % [t, c.get("fuente_desde", "")])
	for pid in cfg["personas"]:
		var antes: Array = cfg["personas"][pid].get("antes", [])
		var previo := ""
		for a in antes:
			_check(_iso(String(a["hasta"])) and String(a["hasta"]) > previo, "%s: «antes» con fechas ISO en orden" % pid)
			_check(String(a["cargo"]) != "" and ids.has(String(a.get("fuente", ""))), "%s: cargo de entonces con fuente" % pid)
			previo = String(a["hasta"])


func _vigentes(m: MotorTurno) -> Array:
	return (m.catalogo_leyes["sala_crisis"]["orden"] as Array).filter(func(t: String) -> bool: return m.mod.sala.vigente(t))


func _hoy(datos: Dictionary) -> void:
	var m := Partida.crear(datos, 7, _partido(datos, null))
	m.elegir_gabinete(m.estado.gabinete.duplicate())
	_check(_vigentes(m) == HOY_TODOS, "una partida de hoy tiene las seis crisis (%s)" % str(_vigentes(m)))
	_check(String(m.mod.sala.persona("senapred")["cargo"]).contains("SENAPRED"), "hoy habla la directora de SENAPRED")
	_check(String(m.mod.sala.persona("shoa")["cargo"]).contains("SHOA"), "hoy habla el jefe de turno del SHOA")
	_check(m.mod.sala.persona("bomberos") == m.catalogo_leyes["sala_crisis"]["personas"]["bomberos"], "sin «antes», la persona es la de los datos")
	_check(m.mod.sala.persona("nadie").is_empty(), "persona inexistente: vacía")
	_check(not m.mod.sala.vigente("volcan"), "un tipo inexistente nunca cabe")
	LiberarMotor.liberar(m)


func _jugar(m: MotorTurno, semanas: int, semilla: int, gob: String) -> Dictionary:
	## Bots juegan el gobierno; cada crisis que se abre cabe en la fecha de su semana. Devuelve {tipo: true} de las vistas.
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	var e := m.estado
	var tipos := {}
	var jugadas := 0
	for _s in range(semanas):
		if e.etapa != "gobierno":
			break
		jugadas += 1
		Bots.jugar_turno(m, "experto", rng)
		m.terminar_turno()
		var act: Dictionary = m.mod.sala.estado().get("act", {})
		if not act.is_empty() and not tipos.has(String(act["tipo"])):
			tipos[String(act["tipo"])] = true
			_check(m.mod.sala.vigente(String(act["tipo"])), "%s: %s estalla en una fecha en que cabe (%s)" % [gob, act["tipo"], m.mod.sala.fecha_semana()])
		for h in m.mod.sala.estado().get("hist", []):
			tipos[String(h["tipo"])] = true
	_check(jugadas > int(m.catalogo_leyes["sala_crisis"]["garantia"]["desde_semana"]), "%s: se jugó más allá de la semana garantizada (%d)" % [gob, jugadas])
	return tipos


func _aylwin(datos: Dictionary) -> void:
	## 1990: tres crisis caben; las personas hablan con los cargos de entonces; las que estallan son solo de esas tres.
	var m := _epoca(datos, "gob_aylwin_1990", 21)
	_check(_vigentes(m) == EN_1990, "1990: caben terremoto, pandemia y sequía (%s)" % str(_vigentes(m)))
	_check(String(m.mod.sala.persona("senapred")["cargo"]).contains("ONEMI"), "1990: habla la directora de la ONEMI (%s)" % m.mod.sala.persona("senapred")["cargo"])
	_check(String(m.mod.sala.persona("shoa")["cargo"]).contains("Instituto Hidrográfico"), "marzo de 1990: el SHOA aún es el Instituto Hidrográfico")
	_check(m.mod.sala.vigente("apagon", "2017-01-01") and not m.mod.sala.vigente("apagon", "2016-12-31"), "el apagón cabe desde el 1-ene-2017")
	var tipos := _jugar(m, 110, 21, "1990")
	_check(not tipos.is_empty(), "1990: la crisis garantizada de la semana 70 sigue llegando")
	_check(tipos.keys().all(func(t: String) -> bool: return EN_1990.has(t)), "1990: solo estallan crisis que caben en la época (%s)" % str(tipos.keys()))
	print("1990: crisis vistas %s" % str(tipos.keys()))
	LiberarMotor.liberar(m)


func _historicas(datos: Dictionary) -> void:
	## Cada época anterior tiene crisis propias: llegan (al menos la garantizada) y son de su tiempo; ninguna de hoy.
	var casos := {"gob_valdivia_1541": ["terremoto_colonial", "epidemia_colonial"], "gob_prieto_1831": ["terremoto_siglo_xix"],
		"gob_jorge_montt_1891": ["terremoto_siglo_xix"]}
	for gob in casos:
		var m := _epoca(datos, gob, 31)
		var tipos := _jugar(m, 90, 31, gob)
		_check(not tipos.is_empty(), "%s: hay crisis de la época" % gob)
		_check(tipos.keys().all(func(t: String) -> bool: return (casos[gob] as Array).has(t)), "%s: solo crisis de su época (%s)" % [gob, str(tipos.keys())])
		print("%s: crisis vistas %s" % [gob, str(tipos.keys())])
		LiberarMotor.liberar(m)
	var cfg: Dictionary = datos["leyes"]["sala_crisis"]
	for t in cfg["tipos"]:
		var c: Dictionary = cfg["tipos"][t]
		if c.has("hasta"):
			for etapa in c["etapas"]:  # sin ministerios, gobernadores ni voceros de hoy en las crisis de otra época
				_check(String(etapa["quien"]).begins_with("pj:"), "%s: habla una persona de su época" % t)
				for o in etapa["opciones"]:
					_check(not o.has("ministro") and String(o["reaccion"]["quien"]).begins_with("pj:"), "%s/%s: sin ministro ni rol de hoy" % [t, o["id"]])


func _sin_repetir(datos: Dictionary) -> void:
	## Una crisis no se repite en el mismo gobierno, y no estalla la que el gobierno ya trae como hecho real (Chillán en 1939).
	for gob in ["gob_prieto_1831", "gob_rios_1942", "gob_ibanez_1952", "gob_aguirre_cerda_1938", "gob_aylwin_1990", "gob_presidencia_1994"]:
		for semilla in [31, 47]:
			var m := _epoca(datos, gob, semilla)
			_jugar(m, 320, semilla, gob)
			var cuenta := {}
			for f in m.mod.sala.estado().get("hist", []):
				cuenta[String(f["tipo"])] = int(cuenta.get(String(f["tipo"]), 0)) + 1
			_check(cuenta.values().all(func(n: int) -> bool: return n <= 1), "%s (%d): ninguna crisis se repite en el gobierno (%s)" % [gob, semilla, str(cuenta)])
			if gob == "gob_aguirre_cerda_1938":
				_check(not cuenta.has("terremoto_siglo_xx"), "Aguirre Cerda: Chillán no se destruye otra vez además del hecho de 1939 (%s)" % str(cuenta))
			LiberarMotor.liberar(m)
	var cfg: Dictionary = datos["leyes"]["sala_crisis"]
	for t in ["terremoto_colonial", "epidemia_colonial"]:
		_check(not String(cfg["tipos"][t]["textos_balance"]["bueno"]).contains("prensa"), "%s: el balance no habla de la prensa" % t)
	for t in ["epidemia_colonial", "epidemia_historica"]:
		_check(not String(cfg["tipos"][t]["textos_balance"]["medio"]).contains("reconstrucción"), "%s: el balance no habla de reconstrucción" % t)


func _bordes(datos: Dictionary) -> void:
	## Fechas de borde, crisis equivalentes y la crisis programada del desafío en un gobierno de época.
	var cfg: Dictionary = datos["leyes"]["sala_crisis"]
	var m := _epoca(datos, "gob_aylwin_1990", 5)
	var sala := m.mod.sala
	_check(String(sala.persona("shoa", "1990-10-23")["cargo"]).contains("Instituto Hidrográfico") and String(sala.persona("shoa", "1990-10-24")["cargo"]).contains("SHOA"), "el SHOA toma su nombre el 24-oct-1990")
	_check(String(sala.persona("senapred", "2022-12-31")["cargo"]).contains("ONEMI") and String(sala.persona("senapred", "2023-01-01")["cargo"]).contains("SENAPRED"), "SENAPRED desde el 1-ene-2023")
	_check(sala.cargo_gob("2021-07-13") == "Intendente regional" and sala.cargo_gob("2021-07-14") == "", "intendente regional hasta que asumen los gobernadores electos (14-jul-2021)")
	_check(sala.vigente("epidemia_colonial", "1810-09-17") and not sala.vigente("epidemia_colonial", "1810-09-18"), "la viruela colonial hasta la Primera Junta")
	_check(sala.vigente("terremoto_colonial", "1810-09-17") and not sala.vigente("terremoto_colonial", "1810-09-18") and sala.vigente("terremoto_siglo_xix", "1810-09-18"), "de la Colonia a la República el 18-sep-1810")
	_check(sala.vigente("terremoto_siglo_xx", "1990-03-10") and not sala.vigente("terremoto_siglo_xx", "1990-03-11") and sala.vigente("terremoto", "1990-03-11") and not sala.vigente("terremoto", "1990-03-10"), "el terremoto de hoy (habla del Congreso) desde su instalación el 11-mar-1990")
	_check(sala.vigente("epidemia_historica", "1886-12-25") and not sala.vigente("epidemia_historica", "1886-12-24") and sala.vigente("epidemia_historica", "1888-12-31") and not sala.vigente("epidemia_historica", "1889-01-01"), "el cólera de la Navidad de 1886 a 1888")
	_check(SalaCrisis.equivalente(cfg, "pandemia", "1990-05-01") == "pandemia", "lo que cabe queda igual")
	_check(SalaCrisis.equivalente(cfg, "terremoto", "1700-01-01") == "terremoto_colonial" and SalaCrisis.equivalente(cfg, "pandemia", "1700-01-01") == "epidemia_colonial", "en 1700, uno de su familia")
	_check(SalaCrisis.equivalente(cfg, "apagon", "1990-05-01") == "terremoto", "sin familia que quepa, el primero que cabe")
	_check(SalaCrisis.equivalente(cfg, "apagon", "1541-01-01") == "", "antes de todo, ninguno")
	var esc := Epoca.a_escenario(datos, Epoca.epoca_de("gob_aylwin_1990"), "gob_aylwin_1990")
	var cr := DesafioSemanal.crisis_de_la_semana({"crisis": {"tipo": "apagon", "semana": 30}}, datos, esc)
	_check(String(cr["tipo"]) == "terremoto" and int(cr["semana"]) == 30, "desafío de 1990: el apagón se cambia por una crisis que existía (%s)" % str(cr))
	_check(DesafioSemanal.crisis_de_la_semana({"crisis": {"tipo": "apagon", "semana": 30}}, datos, {}) == {"tipo": "apagon", "semana": 30}, "desafío de hoy: la crisis sorteada queda igual")
	_check(DesafioSemanal.crisis_de_la_semana({}, datos, esc).is_empty(), "sin crisis en las condiciones, ninguna")
	LiberarMotor.liberar(m)


func _sin_crisis(datos: Dictionary) -> void:
	## Una fecha sin ninguna crisis válida: nada estalla (tampoco la garantizada) y la partida sigue sin atascarse.
	var m := _epoca(datos, "gob_aylwin_1990", 13)
	for t in m.catalogo_leyes["sala_crisis"]["tipos"]:  # la copia de las leyes de este motor (los datos no cambian)
		m.catalogo_leyes["sala_crisis"]["tipos"][t]["desde"] = "2999-01-01"
	_check(_vigentes(m).is_empty(), "ninguna crisis cabe")
	var tipos := _jugar(m, 90, 13, "sin crisis")
	_check(tipos.is_empty() and (m.mod.sala.estado().get("act", {}) as Dictionary).is_empty(), "sin crisis válidas no se abre la sala (%s)" % str(tipos.keys()))
	LiberarMotor.liberar(m)


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	var datos := Datos.cargar_todo()
	var huella := Datos.huella(datos)
	_datos(datos)
	_hoy(datos)
	_aylwin(datos)
	_historicas(datos)
	_sin_repetir(datos)
	_bordes(datos)
	_sin_crisis(datos)
	_check(Datos.huella(datos) == huella, "los datos y su huella no cambian")
	if fallos > 0:
		print("test_sala_crisis_epoca: %d fallos" % fallos)
		quit(1)
		return
	print("test_sala_crisis_epoca OK")
	quit(0)
