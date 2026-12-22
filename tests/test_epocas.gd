extends SceneTree
## Motor de épocas, primer bloque (§FD Fase 6, docs/EPOCAS.md): los 79 gobiernos de data/epocas/ dan escenarios válidos del formato de
## docs/ESCENARIOS.md (con nombres históricos y con nombres genéricos), los escaños suman el Congreso del juego (o el de la época), el resultado es
## determinista, ningún texto generado nombra a una persona no utilizable (viva o fallecida hace menos de 5 años) y una partida con el
## gobierno de 1990 se juega varias semanas y su guardado se reproduce igual. data/epocas/ no entra en la huella de los datos.

const SEMANAS := 6
const GOB_1990 := "gob_aylwin_1990"
const EPOCA_1990 := "transicion_1990_hoy"

var fallos := 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		print("FALLO: ", msg)


func _vetados() -> Array:
	## Expresiones de los nombres no utilizables: formas completas (tools/epocas_no_utilizables.json, generado por el importador) y
	## apellidos sueltos curados (tools/epocas_neutros.json).
	var out: Array = []
	var lista: Variant = Datos.leer_json("res://tools/epocas_no_utilizables.json")
	var neutros: Variant = Datos.leer_json("res://tools/epocas_neutros.json")
	_check(lista is Dictionary and not (lista["formas"] as Dictionary).is_empty(), "existe la lista de nombres no utilizables")
	_check(neutros is Dictionary, "existe tools/epocas_neutros.json")
	if not (lista is Dictionary) or not (neutros is Dictionary):
		return out
	var letra := "[\\wÁÉÍÓÚÑáéíóúñü]"
	for forma in lista["formas"]:
		var re := RegEx.new()
		re.compile("(?<!%s)%s(?!%s)" % [letra, _escapar(String(forma)), letra])
		out.append([re, String(forma)])
	for ap in neutros["apellidos_sueltos"]:
		var antes := ""
		for x in neutros["apellidos_sueltos"][ap].get("no_tras", []):
			antes += "(?<!%s)" % _escapar(String(x))
		var re := RegEx.new()
		re.compile("%s(?<!%s)%s(?!%s)" % [antes, letra, _escapar(String(ap)), letra])
		out.append([re, String(ap)])
	return out


func _escapar(t: String) -> String:
	var out := ""
	for c in t:
		out += ("\\" + c) if ".^$*+?()[]{}|\\-".contains(c) else c
	return out


func _textos(x: Variant, out: Array) -> void:
	if x is Dictionary:
		for k in x:
			if String(k) != "id" and String(k) != "basado_en":
				_textos(x[k], out)
	elif x is Array:
		for v in x:
			_textos(v, out)
	elif x is String:
		out.append(x)


func _partido(datos: Dictionary, esc: Dictionary) -> Dictionary:
	var respuestas: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		respuestas.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", respuestas, datos["ideologia"])
	partido["escenario"] = esc
	return partido


func _jugar(datos: Dictionary, semilla: int, partido: Dictionary) -> MotorTurno:
	var m := Partida.crear(datos, semilla, partido)
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	Bots.jugar_previa(m)
	for _s in range(SEMANAS):
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	return m


func _foto(m: MotorTurno) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(Instantanea.leer(Instantanea.tomar(m, "h", "s"))["estado"])), "", true)


func _todos(datos: Dictionary, vetados: Array) -> void:
	var ind := Epoca.indice()
	var epocas: Array = ind.get("epocas", [])
	_check(epocas.size() == 13, "el índice trae 13 épocas (trae %d)" % epocas.size())
	var total_sen := 0
	var total_cam := 0
	for p in datos["coalicion"]:
		total_sen += int(p["escanos_senado"])
		total_cam += int(p["escanos_camara"])
	var n := 0
	var ids_esc := {}
	for e in epocas:
		var ep := Epoca.cargar(String(e["id"]))
		_check(not ep.is_empty(), "se carga la época «%s»" % e["id"])
		_check((ep.get("gobiernos", []) as Array).size() == (e["gobiernos"] as Array).size(), "la época «%s» tiene los gobiernos del índice" % e["id"])
		for gi in e["gobiernos"]:
			var gid := String(gi["id"])
			n += 1
			for reales in [true, false]:
				var esc := Epoca.a_escenario(datos, ep, gid, reales)
				var errs := Escenario.errores(esc, datos)
				_check(errs.is_empty(), "%s (nombres reales: %s) da un escenario válido: %s" % [gid, str(reales), str(errs)])
				_check(Escenario.forma_valida(esc), "%s: forma válida" % gid)
				var sen := 0
				var cam := 0
				for a in esc["partidos"]["agregar"]:
					sen += int(a["escanos_senado"])
					cam += int(a["escanos_camara"])
				var tp := EscenarioCamaras.totales_partidos(datos, esc)  # el Congreso de la época (tests/test_epocas_congreso.gd); sin él, 44/149
				_check(sen == int(tp["senado"]) and cam == int(tp["camara"]), "%s: los escaños suman %d/%d (dan %d/%d)" % [gid, int(tp["senado"]), int(tp["camara"]), sen, cam])
				_check(esc.has("congreso") or (sen == total_sen and cam == total_cam), "%s: sin cámaras propias suman las del juego" % gid)
				_check((esc["partidos"]["quitar"] as Array).size() == (datos["coalicion"] as Array).size(), "%s: quita los partidos del juego" % gid)
				var textos: Array = []
				_textos(esc, textos)
				for t in textos:
					for v in vetados:
						_check((v[0] as RegEx).search(String(t)) == null, "%s: el texto «%s» nombra a «%s»" % [gid, t, v[1]])
				if reales:
					_check(not ids_esc.has(esc["id"]), "id de escenario repetido: %s" % esc["id"])
					ids_esc[esc["id"]] = true
					var aplicado := Escenario.aplicar(datos, esc)
					_check(aplicado != datos and (aplicado["coalicion"] as Array).size() == (esc["partidos"]["agregar"] as Array).size(), "%s: el escenario se aplica" % gid)
	_check(n == 79, "hay 79 gobiernos (hay %d)" % n)
	for e in epocas:  # los paquetes completos tampoco nombran a una persona no utilizable
		var textos: Array = []
		_textos(Epoca.cargar(String(e["id"])), textos)
		for t in textos:
			for v in vetados:
				_check((v[0] as RegEx).search(String(t)) == null, "época %s: el texto «%s» nombra a «%s»" % [e["id"], t, v[1]])


func _detalles(datos: Dictionary) -> void:
	var ep := Epoca.cargar(EPOCA_1990)
	var esc := Epoca.a_escenario(datos, ep, GOB_1990)
	_check(JSON.stringify(esc) == JSON.stringify(Epoca.a_escenario(datos, Epoca.epoca_de(GOB_1990), GOB_1990)), "misma entrada, mismo escenario (determinista)")
	var por_sigla := {}
	for a in esc["partidos"]["agregar"]:
		por_sigla[String(a["sigla"])] = a
	_check(por_sigla.has("PDC") and String(por_sigla["PDC"]["alias_bloque"]) == "Gobierno", "el PDC de 1990 va en el bloque de gobierno")
	_check(por_sigla.has("RN") and String(por_sigla["RN"]["lider_nombre"]) == "Sergio Onofre Jarpa Reyes", "un líder fallecido hace más de 5 años conserva su nombre")
	_check(por_sigla.has("FFAA") and int(por_sigla["FFAA"]["escanos_camara"]) == 0, "las Fuerzas Armadas de 1990 no tienen diputados (no traen escaños)")
	_check(int(por_sigla.get("PDC", {}).get("escanos_camara", 0)) > int(por_sigla.get("RN", {}).get("escanos_camara", 0)), "el PDC tiene más diputados que RN, como en 1990")
	_check(String(por_sigla.get("UDI", {}).get("basado_en", "")) in ["gremio_solidario", "frente_tradicion", "vanguardia_civica", "compromiso_civico"], "la UDI se basa en un partido de derecha del juego")
	_check(String(esc["titulo"]).begins_with("Patricio Aylwin"), "el título nombra al presidente (fallecido en 2016)")
	var generico := Epoca.a_escenario(datos, ep, GOB_1990, false)
	_check(not JSON.stringify(generico).contains("Demócrata Cristiano"), "sin nombres reales, los partidos llevan nombres genéricos")
	var vivo := Epoca.a_escenario(datos, ep, "gob_presidencia_2022")
	_check(String(vivo.get("titulo", "")).begins_with("Presidente de la República (2022"), "un presidente vivo aparece como descripción neutra")
	_check(Epoca.a_escenario(datos, ep, "no_existe").is_empty() and Epoca.cargar("no_existe").is_empty(), "un gobierno o época desconocidos dan {}")
	var uno := Epoca.a_escenario(datos, Epoca.epoca_de("gob_fernandez_albano_1910"), "gob_fernandez_albano_1910")
	_check((uno["partidos"]["agregar"] as Array).size() == 2, "un gobierno con un solo bando suma el bando genérico (mínimo 2 partidos)")
	var grande := {"titulo": "Prueba", "gobiernos": [{"id": "gob_grande", "desde": "2000", "hasta": "2004", "gobernante": {"nombre": "X"}, "bandos": []}]}
	for i in range(25):
		grande["gobiernos"][0]["bandos"].append({"id": "b%d" % i, "nombre": "Bando %d" % i, "sigla": "BAN", "posicion": "oposicion",
			"ideologia": {"eco": 0.04 * i - 0.5, "inst": 0.0}, "escanos_camara": i, "escanos_senado": null, "region_fuerte": "maule"})
	var e25 := Epoca.a_escenario(datos, grande, "gob_grande")
	_check(Escenario.errores(e25, datos).is_empty(), "25 bandos se recortan a 20 con «Otros bandos»: %s" % str(Escenario.errores(e25, datos)))
	_check((e25["partidos"]["agregar"] as Array).size() == 20, "quedan 20 partidos")
	_check(String(e25["partidos"]["agregar"][19]["nombre"]) == "Otros bandos", "el último es «Otros bandos»")


func _partida(datos: Dictionary) -> void:
	var esc := Epoca.a_escenario(datos, Epoca.cargar(EPOCA_1990), GOB_1990)
	var m := _jugar(datos, 11, _partido(datos, esc))
	_check(m.estado.partido.has("escenario"), "la partida guarda el escenario de 1990")
	_check(m.coalicion.partidos.has("ep_pdc_aylwin") and not m.coalicion.partidos.has("laborismo_austral"), "el motor juega con los bandos de 1990")
	var m2 := _jugar(datos, 11, _partido(datos, esc))
	_check(_foto(m) == _foto(m2), "misma semilla y mismo gobierno histórico: misma partida")
	var g: Dictionary = m.estado.exportar_guardado("h")
	_check(ValidarGuardado.guardado_valido(JSON.parse_string(JSON.stringify(g))), "el guardado de la partida de 1990 pasa la validación")
	var r := Partida.reproducir(datos, JSON.parse_string(JSON.stringify(g)))
	_check(r != null and _foto(r) == _foto(m), "reproducir el guardado da la misma partida")


func _init() -> void:
	var datos := Datos.cargar_todo()
	var huella := Datos.huella(datos)
	_check(not datos.has("epocas"), "data/epocas/ no entra en Datos.cargar_todo")
	var vetados := _vetados()
	_todos(datos, vetados)
	_detalles(datos)
	_partida(datos)
	_check(Datos.huella(datos) == huella, "las épocas no cambian la huella de los datos")
	if fallos > 0:
		print("test_epocas: %d fallos" % fallos)
		quit(1)
		return
	print("test_epocas OK")
	quit(0)
