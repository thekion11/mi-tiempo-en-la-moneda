extends SceneTree
## Senadores designados y vitalicios de 1990-2006 (sim/epoca_designados.gd, sim/escenario_camaras.gd › institucionales; docs/EPOCAS.md ›
## «Senadores designados»; item 32 de la semana del 29-dic-2026). (1) Cuántos había cada día: 9 designados el 11-mar-1990, 9 y un
## vitalicio en 1998 y en 2005, ninguno desde el 11-mar-2006 (Ley 20.050). (2) Los gobiernos de esos años (Aylwin 1990, el de 1994, que
## cubre 1998, y el de 2000, que cubre 2005) traen sus senadores no electos en bandos propios con escaños fijos y sin diputados; desde 2006,
## ninguno. (3) En una partida de 1990 cuentan en el Senado de 47 pero no se eligen (la elección reparte 38) ni entran a la coalición.
## (4) Campos malos rechazados y una partida normal sin cambios.
## (5) Revisión del 29-dic: el reparto de 2000 (8 de la oposición y 3 del gobierno) es aproximado y el juego lo dice: el bloque de esos
## partidos es «Oposición (inclinación aproximada)» / «Gobierno (inclinación aproximada)», en inglés «(approximate lean)», y se ve en
## la Coalición; los de 1990 y 1994 llevan el bloque de siempre.

const AYLWIN := "gob_aylwin_1990"
const G1994 := "gob_presidencia_1994"
const G2000 := "gob_presidencia_2000"
const DESPUES := ["gob_presidencia_2006", "gob_presidencia_2010", "gob_presidencia_2014", "gob_presidencia_2018"]

var fallos := 0


func _init() -> void:
	_correr.call_deferred()


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		print("FALLO: ", msg)


func _esc(datos: Dictionary, gob: String) -> Dictionary:
	return Epoca.a_escenario(datos, Epoca.epoca_de(gob), gob)


func _inst(esc: Dictionary) -> Dictionary:
	return ((esc.get("congreso", {}) as Dictionary).get(EscenarioCamaras.INST, {}) as Dictionary)


func _fecha(cfg: Dictionary) -> void:
	var casos := {"1989-12-31": [0, 0], "1990-03-11": [9, 0], "1998-06-01": [9, 1], "2001-06-01": [9, 2], "2005-06-01": [9, 1],
		"2006-03-10": [9, 1], "2006-03-11": [0, 0], "2010-03-11": [0, 0]}
	for f in casos:
		var n := EpocaDesignados.en_fecha(cfg, f)
		_check(int(n["designados"]) == int(casos[f][0]) and int(n["vitalicios"]) == int(casos[f][1]) and int(n["total"]) == int(casos[f][0]) + int(casos[f][1]),
			"%s: %d designados y %d vitalicios (hay %s)" % [f, casos[f][0], casos[f][1], n])


func _gobierno(datos: Dictionary, gob: String, total: int, senado: int) -> void:
	var esc := _esc(datos, gob)
	var inst := _inst(esc)
	_check(int(inst.get("senadores", 0)) == total, "%s: %d senadores no electos (hay %s)" % [gob, total, inst])
	_check(int((esc.get("congreso", {}) as Dictionary).get("senadores", 0)) == senado, "%s: Senado de %d" % [gob, senado])
	var suma := 0
	var sen := 0
	for a in esc["partidos"]["agregar"]:
		sen += int(a["escanos_senado"])
		if String(a["id"]) in inst.get("partidos", []):
			suma += int(a["escanos_senado"])
			_check(int(a["escanos_camara"]) == 0, "%s: «%s» sin diputados" % [gob, a["nombre"]])
	_check(suma == total, "%s: los bandos no electos suman %d (suman %d)" % [gob, total, suma])
	_check(sen <= senado, "%s: los partidos no pasan del Senado (%d de %d)" % [gob, sen, senado])
	_check(Escenario.errores(esc, datos).is_empty(), "%s: el escenario valida: %s" % [gob, Escenario.errores(esc, datos)])


func _partida(datos: Dictionary) -> void:
	var respuestas: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		respuestas.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", respuestas, datos["ideologia"])
	partido["escenario"] = _esc(datos, AYLWIN)
	var m := Partida.crear(datos, 3, partido)
	var h: Dictionary = m.catalogo_leyes["hemiciclo"]
	_check(int(h["total_senadores"]) == 47 and EscenarioCamaras.institucionales(h) == 9, "1990: Senado de 47 con 9 designados en la partida")
	var cupos := 0
	for reg in (m.catalogo_leyes["congreso_electo"]["senadores_por_region"] as Dictionary).values():
		cupos += int(reg)
	_check(cupos == 38, "1990: la elección reparte los 38 senadores electos (reparte %d)" % cupos)
	var electo: Dictionary = m.estado.extra.get("congreso", {})
	_check(not electo.is_empty() and int(electo["senadores"]) <= 38, "1990: tu lista no gana designados (%s)" % str(electo.get("senadores")))
	var r := m.unirse_coalicion("ep_inst_designados")
	_check(not bool(r["ok"]) and String(r["razon"]) == "institucional", "1990: los designados no entran a la coalición (%s)" % r)
	_check(not m.estado.coalicion.has("ep_inst_designados"), "1990: los designados quedan fuera de la coalición")
	_check(int(m.legal.tipo("reforma_constitucional")["votos_minimos"]) == m.legal.umbral(m.legal.tipo("reforma_constitucional"), 47),
		"1990: el quórum de una reforma se mide sobre los 47")
	_check(not (datos["leyes"]["hemiciclo"] as Dictionary).has(EscenarioCamaras.HC_INST), "las leyes de los datos no cambian")


func _bloques(esc: Dictionary) -> Dictionary:
	## {id del partido no electo: alias_bloque}.
	var out := {}
	var inst: Array = _inst(esc).get("partidos", [])
	for a in esc["partidos"]["agregar"]:
		if String(a["id"]) in inst:
			out[String(a["id"])] = String(a.get("alias_bloque", ""))
	return out


func _aproximado(datos: Dictionary) -> void:
	var cfg: Dictionary = Epoca.indice().get("escenario", {})
	var marcas := 0
	for x in ((cfg["cascara"]["institucionales"]["gobiernos"] as Dictionary).get(G2000, []) as Array):
		marcas += 1 if bool(x.get("aproximado", false)) else 0
	_check(marcas == 2, "2000: indice.json trae la marca «aproximado» en los dos bloques (importador; %d)" % marcas)
	var b2000 := _bloques(_esc(datos, G2000))
	_check(b2000.get("ep_inst_regimen", "") == "Oposición (inclinación aproximada)", "2000: designados del CSN y la Suprema, «Oposición (inclinación aproximada)» (%s)" % b2000)
	_check(b2000.get("ep_inst_presidente", "") == "Gobierno (inclinación aproximada)", "2000: designados del Presidente, «Gobierno (inclinación aproximada)»")
	for gob in [AYLWIN, G1994]:
		var b := _bloques(_esc(datos, gob))
		_check(not b.is_empty() and b.values().all(func(v: String) -> bool: return not v.contains("aproximada")), "%s: bloque sin marca (%s)" % [gob, b])
	for a in _esc(datos, G2000)["partidos"]["agregar"]:
		if not String(a["id"]).begins_with("ep_inst_"):
			_check(not String(a.get("alias_bloque", "")).contains("aproximada"), "2000: «%s» (electo) sin marca" % a["nombre"])
	Idioma.aplicar("en")
	_check(Idioma.t("Oposición (inclinación aproximada)") == "Opposition (approximate lean)" and Idioma.t("Gobierno (inclinación aproximada)") == "Government (approximate lean)",
		"en inglés: «(approximate lean)» (%s)" % Idioma.t("Oposición (inclinación aproximada)"))
	Idioma.aplicar("es")
	# En la partida: la Coalición muestra el bloque de los no electos.
	var respuestas: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		respuestas.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", respuestas, datos["ideologia"])
	partido["escenario"] = _esc(datos, G2000)
	var m := Partida.crear(datos, 5, partido)
	_check(String(m.coalicion.partidos.get("ep_inst_regimen", {}).get("alias_bloque", "")) == "Oposición (inclinación aproximada)", "2000: el catálogo de la partida guarda el bloque aproximado")
	var panel := PanelCoalicion.crear(m, func(_t: String) -> void: pass, func() -> void: pass)
	var textos := PackedStringArray()
	for n in panel.find_children("BloqueInstitucional", "", true, false):
		textos.append((n as Label).text)
	_check(textos.size() == 2 and "\n".join(textos).contains("Bloque: Oposición (inclinación aproximada)") and "\n".join(textos).contains("Bloque: Gobierno (inclinación aproximada)"),
		"2000: la Coalición dice el bloque aproximado de los no electos: %s" % [textos])
	panel.free()
	Idioma.aplicar("en")
	panel = PanelCoalicion.crear(m, func(_t: String) -> void: pass, func() -> void: pass)
	textos = PackedStringArray()
	for n in panel.find_children("BloqueInstitucional", "", true, false):
		textos.append((n as Label).text)
	_check("\n".join(textos).contains("Bloc: Opposition (approximate lean)"), "2000, en inglés: «Bloc: Opposition (approximate lean)»: %s" % [textos])
	panel.free()
	Idioma.aplicar("es")
	LiberarMotor.liberar(m)


func _malos(datos: Dictionary) -> void:
	var base := _esc(datos, AYLWIN)
	for i in [{"senadores": 47, "partidos": ["ep_inst_designados"]}, {"senadores": 9, "partidos": []}, {"senadores": 9, "partidos": ["a", "a"]},
			{"senadores": 9}, {"senadores": 2.5, "partidos": ["a"]}, "9", {"senadores": 9, "partidos": [3]}]:
		var e := base.duplicate(true)
		e["congreso"][EscenarioCamaras.INST] = i
		_check(not Escenario.errores(e, datos).is_empty(), "institucionales malo rechazado: %s" % str(i))


func _correr() -> void:
	var datos := Datos.cargar_todo()
	var cfg: Dictionary = Epoca.indice().get("escenario", {})
	_fecha(cfg)
	_gobierno(datos, AYLWIN, 9, 47)
	_gobierno(datos, G1994, 9, 47)
	_gobierno(datos, G2000, 11, 49)
	for g in DESPUES:
		var esc := _esc(datos, g)
		_check(_inst(esc).is_empty(), "%s: sin senadores no electos" % g)
		_check(not (esc["partidos"]["agregar"] as Array).any(func(a: Dictionary) -> bool: return String(a["id"]).begins_with("ep_inst_")), "%s: sin bandos de designados" % g)
	_partida(datos)
	_aproximado(datos)
	_malos(datos)
	var hoy := EscenarioCamaras.leyes(datos["leyes"], {})
	_check(is_same(hoy, datos["leyes"]) and EscenarioCamaras.institucionales(hoy["hemiciclo"]) == 0, "partida normal: sin senadores no electos")
	print("test_senado_designados: ", "OK" if fallos == 0 else "%d fallos" % fallos)
	quit(1 if fallos > 0 else 0)
