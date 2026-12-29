extends SceneTree
## Cartas y eventos de la época (§FD, docs/EPOCAS.md › «Cartas y eventos de la época»): las épocas antiguas quedaban con mazos chicos (la
## Colonia, 13 cartas) y pocos eventos genéricos (3). (1) Campo `cartas` del escenario (EscenarioCartasPropias): una carta bien formada pasa,
## los campos malos se rechazan en GDScript (política y seguridad) y en Python (tools/validar_escenarios.py y tools/epocas_propias.py, con
## sus pruebas negativas); Partida.crear no aplica uno inseguro. (2) Las cartas propias de uso libre cuentan para el piso del mazo. (3) Los
## 79 escenarios de época son válidos, caben en max_bytes y traen sus cartas y eventos genéricos («esc_g_») según su rango de años; mazos
## más grandes en 1541, 1833, 1891, 1938 y 1970. (4) Bots juegan 120 semanas de 1541 y 208 de 1891 robando y jugando cartas propias, con
## la mano siempre llena y eventos genéricos de la época. (5) Guardado e instantánea se reproducen igual, también sin data/epocas.
## (6) Una partida normal no cambia (mismo catálogo e índices). (7) La ficha de la galería cuenta las cartas propias igual en Python y la
## ficha de una carta muestra su hecho real con su fuente. Los datos y su huella no cambian.

const GOBIERNOS := ["gob_valdivia_1541", "gob_prieto_1831", "gob_jorge_montt_1891", "gob_aguirre_cerda_1938", "gob_allende_1970"]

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
	partido["previa"] = true
	partido["semana_partido"] = true
	if esc != null:
		partido["escenario"] = esc
	return partido


func _foto(m: MotorTurno) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(Instantanea.leer(Instantanea.tomar(m, "h", "s"))["estado"])), "", true)


func _carta() -> Dictionary:
	return {"id": "esc_c_cabildo", "categoria": "politica", "costo_pa": 1, "titulo": "Cabildo abierto", "sabor": "Los vecinos deliberan.",
		"efectos": [{"ind": "capital", "delta": 1}, {"ind": "aprobacion", "delta": 1, "alcance": "nacional", "campana": 1}],
		"dato_real": "El cabildo abierto reunía a los vecinos principales.", "fuente": "Memoria Chilena: El cabildo colonial"}


func _con(c: Dictionary, cambios: Dictionary) -> Dictionary:
	var x := c.duplicate(true)
	for k in cambios:
		if cambios[k] == null and k != "requisitos":
			x.erase(k)
		else:
			x[k] = cambios[k]
	return x


func _cota(cc: Dictionary, costo: int, ind: String, alcance: String) -> float:
	return float(cc["delta"][EscenarioCartasPropias.clave(costo, ind, alcance)])


func _formato(datos: Dictionary) -> void:
	## (1) Formato: buena, malas (política y seguridad), Partida.crear y Python.
	var base: Dictionary = Datos.leer_json("res://data/escenarios/chile_2025.json")
	var bien := base.duplicate(true)
	bien["cartas"] = [_carta()]
	_check(Escenario.errores(bien, datos).is_empty(), "una carta propia bien formada pasa: %s" % str(Escenario.errores(bien, datos)))
	var un_id := String(datos["cartas"][0]["id"])
	var cc := EscenarioCartasPropias.cotas(datos)
	var c := _carta()
	var casos := [  # [cambios en la carta, texto del error, también la seguridad]
		[{"id": "carta_x"}, "el id debe empezar", true], [{"id": un_id}, "el id debe empezar", true], [{"id": "esc_c_Mayus"}, "el id debe empezar", false],
		[{"categoria": "magia"}, "categoría desconocida", true], [{"costo_pa": 0}, "«costo_pa» va de", true], [{"costo_pa": 1.5}, "«costo_pa» va de", true],
		[{"titulo": ""}, "«titulo» no puede quedar vacío", false], [{"titulo": 3}, "«titulo» debe ser texto", true], [{"fuente": "ver http://x"}, "no puede llevar", false],
		[{"efectos": []}, "«efectos» debe ser una lista", true], [{"efectos": [{"ind": "suerte", "delta": 1}]}, "cada efecto va como", true],
		[{"efectos": [{"ind": "capital", "delta": _cota(cc, 1, "capital", "") + 0.5}]}, "cada efecto va como", true],
		# revisión de PR #262: cota por costo y alcance (antes una aprobación nacional de costo 1 aceptaba el mayor valor regional de costo 3)
		[{"efectos": [{"ind": "aprobacion", "delta": _cota(cc, 3, "aprobacion", "regional"), "alcance": "nacional", "campana": 1}]}, "cada efecto va como", true],
		[{"efectos": [{"ind": "aprobacion", "delta": _cota(cc, 1, "aprobacion", "nacional") + 0.5, "alcance": "nacional", "campana": 1}]}, "cada efecto va como", true],
		[{"efectos": [{"ind": "aprobacion", "delta": _cota(cc, 1, "aprobacion", "regional") + 0.5, "alcance": "regional", "campana": 1}]}, "cada efecto va como", true],
		[{"efectos": [{"ind": "aprobacion", "delta": 1, "alcance": "regional", "campana": float(cc["campana"][EscenarioCartasPropias.clave(1, "", "regional")]) + 0.5}]}, "cada efecto va como", true],
		[{"efectos": [{"ind": "capital", "delta": _cota(cc, 3, "capital", "")}]}, "cada efecto va como", true],
		[{"diferido": {"semanas": 4, "efectos": [{"ind": "aprobacion", "delta": _cota(cc, 1, "aprobacion", "nacional") + 0.5, "alcance": "nacional"}]}}, "cada efecto va como", true],
		[{"efectos": [{"ind": "capital", "delta": NAN}]}, "cada efecto va como", true], [{"efectos": [{"ind": "capital", "delta": 1, "alcance": "nacional"}]}, "cada efecto va como", true],
		[{"efectos": [{"ind": "aprobacion", "delta": 1, "alcance": "comunal"}]}, "cada efecto va como", true],
		[{"efectos": [{"ind": "capital", "delta": 1, "region": "maule"}]}, "cada efecto va como", true],
		[{"requisitos": {"ley": "ley_magica", "quorum": "ley_magica"}}, "«requisitos» va como", true], [{"requisitos": {"ley": "ley_simple", "quorum": null}}, "«requisitos» va como", true],
		[{"diferido": {"semanas": int(cc["semanas"]) + 1, "efectos": [{"ind": "capital", "delta": 1}]}}, "«diferido» va como", true],
		[{"riesgo": {"prob": float(cc["prob"]) + 0.1, "efectos": [{"ind": "capital", "delta": -1}]}}, "«riesgo» va como", true],
		[{"obra": {"x": 1}}, "campo desconocido «obra»", true], [{"disponibilidad": {"anio_desde": 1}}, "campo desconocido «disponibilidad»", true],
		[{"vigencia": [0, 5]}, "«vigencia» va como", true], [{"vigencia": [9, 3]}, "«vigencia» va como", true], [{"vigencia": [1]}, "«vigencia» va como", true],
		[{"vigencia": "1-5"}, "«vigencia» va como", true], [{"vigencia": [1.5, 4]}, "«vigencia» va como", true],
	]
	for caso in casos:
		var e := base.duplicate(true)
		e["cartas"] = [_con(c, caso[0])]
		var errs := Escenario.errores(e, datos)
		_check(errs.any(func(t: String) -> bool: return t.contains(String(caso[1]))), "error esperado «%s» con %s (hay %s)" % [caso[1], str(caso[0]).left(60), str(errs.slice(0, 2))])
		if bool(caso[2]):
			_check(not Escenario.errores(e, datos, false).is_empty(), "la seguridad también rechaza %s" % str(caso[0]).left(60))
	var fuerte := base.duplicate(true)
	fuerte["cartas"] = [_con(c, {"costo_pa": 3, "efectos": [{"ind": "aprobacion", "delta": _cota(cc, 3, "aprobacion", "nacional"), "alcance": "nacional", "campana": 1}]})]
	_check(Escenario.errores(fuerte, datos).is_empty(), "la aprobación nacional más fuerte de costo 3 pasa en una carta de costo 3: %s" % str(Escenario.errores(fuerte, datos)))
	var raiz := [[{"cartas": "x"}, "«cartas» debe ser una lista"], [{"cartas": [c, c]}, "el id debe empezar"]]
	var muchas: Array = []
	for i in range(int(Escenario.reglas(datos)["max_cartas"]) + 1):
		muchas.append(_con(c, {"id": "esc_c_x%d" % i}))
	raiz.append([{"cartas": muchas}, "cartas propias y el máximo es"])
	for caso in raiz:
		var e := base.duplicate(true)
		e.merge(caso[0], true)
		_check(Escenario.errores(e, datos).any(func(t: String) -> bool: return t.contains(String(caso[1]))), "error de la raíz «%s»" % caso[1])
	var inseguro := base.duplicate(true)
	inseguro["cartas"] = [_con(c, {"costo_pa": 9})]
	var m := Partida.crear(datos, 5, _partido(datos, inseguro))
	_check(not m.estado.partido.has("escenario") and m.catalogo_cartas.size() == (datos["cartas"] as Array).size(), "un escenario con una carta insegura no se aplica")
	_check(not Escenario.forma_valida(_con(bien, {"cartas": "x"})) and Escenario.forma_valida(bien), "forma_valida (ValidarGuardado) mira el tipo de «cartas»")
	var m2 := Partida.crear(datos, 5, _partido(datos, bien))
	_check(m2.catalogo_cartas.size() == (datos["cartas"] as Array).size() + 1 and m2._cartas_por_id.has("esc_c_cabildo"), "una carta propia entra al final del catálogo de la partida")
	var nc: Dictionary = m2._cartas_por_id.get("esc_c_cabildo", {})
	_check(nc.get("requisitos") == {"ley": null, "quorum": null} and nc.get("corrector") == null and nc.has("abre_propuesta_comite") and typeof(nc["efectos"][0]["delta"]) == TYPE_FLOAT,
			"la carta propia queda en el formato completo del catálogo, con números decimales")
	for script in ["res://tools/validar_escenarios.py", "res://tools/epocas_propias.py"]:
		var salida: Array = []
		var rc := OS.execute("python3", [ProjectSettings.globalize_path(script)], salida, true)
		_check(rc == 0, "%s y sus pruebas negativas pasan: %s" % [script.get_file(), "".join(salida).left(400)])


func _piso(datos: Dictionary) -> void:
	## (2) Las cartas propias de uso libre cuentan para el piso del mazo; una ley no.
	var base: Dictionary = Datos.leer_json("res://data/escenarios/chile_2025.json")
	var tamano := int(datos["leyes"]["mano"]["tamano"])
	var pol: Array = []
	var opo: Array = []
	for c in datos["cartas"]:
		if EscenarioCartas.libre(c) and String(c["categoria"]) == "oposicion":
			opo.append(String(c["id"]))
		elif EscenarioCartas._pozos(c, datos["leyes"]).size() == int(datos["leyes"]["gabinete"]["anios_mandato"]):
			pol.append(String(c["id"]))
	var corto := base.duplicate(true)
	corto["conservar_cartas"] = opo + pol.slice(0, tamano - 1)
	_check(not Escenario.errores(corto, datos, false).is_empty(), "sin cartas propias, una carta menos que la mano no deja el piso")
	var lleno := corto.duplicate(true)
	lleno["cartas"] = [_carta()]
	_check(Escenario.errores(lleno, datos).is_empty() and Escenario.errores(lleno, datos, false).is_empty(), "una carta propia de uso libre completa el piso: %s" % str(Escenario.errores(lleno, datos)))
	var ley := corto.duplicate(true)
	ley["cartas"] = [_con(_carta(), {"requisitos": {"ley": "ley_simple", "quorum": "ley_simple"}})]
	_check(not Escenario.errores(ley, datos).is_empty(), "una carta propia que es ley no cuenta para el piso")
	var m := Partida.crear(datos, 9, _partido(datos, lleno))
	_check(m.estado.partido.has("escenario") and m.catalogo_cartas.size() == opo.size() + tamano, "la partida usa las conservadas más la propia (%d)" % m.catalogo_cartas.size())


func _escenarios(datos: Dictionary) -> void:
	## (3) Los 79 escenarios: válidos, bajo max_bytes, cartas y eventos según su rango, deterministas; mazos de la muestra.
	var r := Escenario.reglas(datos)
	var cfg: Dictionary = Epoca.indice()["escenario"]
	var propias: Dictionary = cfg.get("propias", {})
	_check((propias.get("cartas", []) as Array).size() >= 100 and (propias.get("eventos", []) as Array).size() >= 40, "indice.json trae las cartas y eventos propios (%d, %d)" % [(propias.get("cartas", []) as Array).size(), (propias.get("eventos", []) as Array).size()])
	var n := 0
	var mayor := 0
	var con_cartas := 0
	for ep in Epoca.indice()["epocas"]:
		var p := Epoca.cargar(String(ep["id"]))
		for g in p["gobiernos"]:
			n += 1
			var esc := Epoca.a_escenario(datos, p, String(g["id"]))
			var errs := Escenario.errores(esc, datos)
			_check(errs.is_empty(), "%s: escenario válido: %s" % [g["id"], str(errs.slice(0, 2))])
			mayor = maxi(mayor, JSON.stringify(esc).length())
			var cartas: Array = esc.get("cartas", [])
			var gen: Array = (esc.get("eventos", []) as Array).filter(func(ev: Dictionary) -> bool: return String(ev["id"]).begins_with(EpocaPropias.PREFIJO_EVENTO))
			var ramas := (esc.get("eventos", []) as Array).filter(func(ev: Dictionary) -> bool: return String(ev["id"]).begins_with(EpocaRamas.PREFIJO)).size()
			var hechos := (esc.get("eventos", []) as Array).size() - gen.size() - ramas  # las ramas (esc_r_, ronda 2) tampoco son hechos
			var a0 := int(String(esc.get("calendario", {}).get("inicio_mandato", "2026")).left(4))
			var esperadas := (propias.get("cartas", []) as Array).filter(func(x: Dictionary) -> bool: return not EpocaPropias.ventana(x, g, cfg["eventos"]).is_empty()).size()
			_check(cartas.size() == mini(esperadas, int(r["max_cartas"])), "%s: %d cartas propias de su rango (%d)" % [g["id"], cartas.size(), esperadas])
			_check(hechos == (g["eventos"] as Array).filter(func(ev: Dictionary) -> bool: return not EpocaEventos.fuera(ev, g, String(cfg["eventos"]["fecha_corte"]))).size(), "%s: los hechos del gobierno siguen todos" % g["id"])
			_check((esc.get("eventos", []) as Array).size() <= int(r["max_eventos"]), "%s: no pasa de max_eventos" % g["id"])
			var dias := {}
			for ev in gen:
				_check(int(ev["dia_objetivo"]) >= 1 and int(ev["dia_objetivo"]) <= EscenarioCalendario.dias_mandato(esc, datos["leyes"]) and String(ev["etapa"]) == "gobierno" and not ev.has("meta"), "%s: %s dentro del mandato, de gobierno y sin fecha real" % [g["id"], ev["id"]])
				dias[int(ev["dia_objetivo"])] = true
			_check(dias.size() == gen.size(), "%s: cada evento genérico en su propio día" % g["id"])
			if a0 >= 2022:
				_check(cartas.is_empty() and gen.is_empty(), "%s: sin cartas ni eventos propios (desde 2022 se juega con el mazo de hoy)" % g["id"])
			elif a0 >= 1973:
				_check(not cartas.is_empty() and not gen.is_empty(), "%s: con cartas y eventos propios (ronda 2: régimen militar, 1988 y transición)" % g["id"])
			if not cartas.is_empty():
				con_cartas += 1
	_check(n == 79 and con_cartas >= 60, "los 79 gobiernos, %d con cartas propias" % con_cartas)
	_check(mayor <= int(r["max_bytes"]), "el escenario más grande (%d bytes) cabe en max_bytes (%d)" % [mayor, int(r["max_bytes"])])
	print("el escenario de época más grande pesa %d bytes (de %d)" % [mayor, int(r["max_bytes"])])
	var una := Epoca.a_escenario(datos, Epoca.epoca_de("gob_valdivia_1541"), "gob_valdivia_1541")
	var otra := Epoca.a_escenario(datos, Epoca.epoca_de("gob_valdivia_1541"), "gob_valdivia_1541")
	_check(una == otra and not is_same(una, otra), "determinista")
	for gob in GOBIERNOS:
		var esc := Epoca.a_escenario(datos, Epoca.epoca_de(gob), gob)
		var con_m := Partida.crear(datos, 4, _partido(datos, esc))
		var gen := (esc.get("eventos", []) as Array).filter(func(ev: Dictionary) -> bool: return String(ev["id"]).begins_with(EpocaPropias.PREFIJO_EVENTO)).size()
		var n_propias: int = (esc.get("cartas", []) as Array).size()
		var en_mazo: int = con_m.catalogo_cartas.filter(func(c: Dictionary) -> bool: return String(c["id"]).begins_with("esc_c_")).size()
		# ronda 2: el piso del mazo cuenta las cartas propias, así que sin ellas el escenario ya no cabe en el piso; se compara el mazo con
		# las propias que trae: todas entran al catálogo del motor, junto a las del juego que la época conserva
		_check(n_propias > 0 and en_mazo == n_propias and con_m.catalogo_cartas.size() > n_propias, "%s: el mazo de la época suma sus %d cartas propias (%d)" % [gob, n_propias, en_mazo])
		print("%s: mazo de %d cartas del juego + %d propias = %d; %d eventos genéricos de la época" % [gob, con_m.catalogo_cartas.size() - en_mazo, en_mazo, con_m.catalogo_cartas.size(), gen])


func _largo(datos: Dictionary, gob: String, semanas: int, semilla: int) -> MotorTurno:
	## (4) Bots juegan la época con cartas y eventos propios.
	var esc := Epoca.a_escenario(datos, Epoca.epoca_de(gob), gob)
	var propias := {}
	for c in esc.get("cartas", []):
		propias[String(c["id"])] = true
	var m := Partida.crear(datos, semilla, _partido(datos, esc))
	var e := m.estado
	m.elegir_gabinete(e.gabinete.duplicate())
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	var tamano := int(datos["leyes"]["mano"]["tamano"])
	var vistas := {}
	var jugadas := 0
	var cortas := 0
	for _s in range(semanas):
		if not (e.etapa in MotorTurno.ETAPAS_JUEGO):
			break
		jugadas += 1
		if e.mano.size() < tamano:
			cortas += 1
		for c in e.mano:
			vistas[String(c["id"])] = true
		Bots.jugar_turno(m, "experto", rng)
		m.terminar_turno()
	var jugadas_propias := 0
	for a in e.registro_acciones:
		if String(a.get("tipo", "")) != "carta":
			continue
		var det: Dictionary = a.get("detalle", {}) if a.get("detalle") is Dictionary else {}
		for k in ["id", "carta", "carta_id"]:
			if det.get(k) is String and propias.has(String(det[k])):
				jugadas_propias += 1
				break
	var vistas_propias := vistas.keys().filter(func(id: String) -> bool: return propias.has(id)).size()
	var ocurridos := e.eventos_ocurridos.keys().filter(func(id: Variant) -> bool: return String(id).begins_with(EpocaPropias.PREFIJO_EVENTO)).size()
	_check(jugadas >= mini(semanas, 100) and cortas == 0, "%s: %d semanas con la mano llena (%d cortas, %s)" % [gob, jugadas, cortas, e.etapa])
	_check(vistas_propias > 0 and jugadas_propias > 0, "%s: los bots roban (%d) y juegan (%d) cartas propias" % [gob, vistas_propias, jugadas_propias])
	_check(ocurridos > 0, "%s: ocurren eventos genéricos de la época (%d)" % [gob, ocurridos])
	print("%s: %d semanas, %d cartas en el catálogo (%d propias), %d propias vistas en la mano, %d cartas propias jugadas, %d eventos genéricos ocurridos" % [gob, jugadas, m.catalogo_cartas.size(), propias.size(), vistas_propias, jugadas_propias, ocurridos])
	return m


func _guardado(datos: Dictionary, m: MotorTurno) -> void:
	## (5) Guardado e instantánea iguales, también sin el índice de las épocas.
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado("h")))
	_check(ValidarGuardado.guardado_valido(g), "el guardado de la época con cartas propias valida")
	var inst := Instantanea.leer(Instantanea.tomar(m, "h", "s"))
	var guardado_indice: Variant = Epoca._cache.get("indice")
	Epoca._cache["indice"] = {}
	var r := Partida.reproducir(datos, g)
	_check(r != null and _foto(r) == _foto(m) and r.catalogo_cartas.size() == m.catalogo_cartas.size(), "reproducir el guardado da la misma partida y el mismo mazo")
	var rest := Instantanea.restaurar(datos, int(m.estado.semilla), inst)
	_check(rest != null and _foto(rest) == _foto(m), "la instantánea restaura la misma partida")
	Epoca._cache["indice"] = guardado_indice


func _normal(datos: Dictionary) -> void:
	## (6) Una partida normal no cambia: mismo catálogo e índices compartidos.
	var m := Partida.crear(datos, 11, _partido(datos, null))
	_check(is_same(Escenario.aplicar(datos, {}), datos) and m.catalogo_cartas.size() == (datos["cartas"] as Array).size() and is_same(m.indices, datos["indices_cartas"]),
			"sin escenario la partida usa el catálogo y los índices de los datos")
	_check(not m._cartas_por_id.keys().any(func(id: String) -> bool: return id.begins_with(EscenarioCartasPropias.PREFIJO)), "sin cartas propias en una partida normal")


func _fichas(datos: Dictionary) -> void:
	## (7) Ficha de la galería igual en Python; ficha de la carta con su hecho y su fuente; mensajes traducibles.
	DirAccess.make_dir_recursive_absolute("user://epocas_propias")
	for gob in ["gob_valdivia_1541", "gob_jorge_montt_1891"]:
		var esc: Dictionary = JSON.parse_string(JSON.stringify(Epoca.a_escenario(datos, Epoca.epoca_de(gob), gob)))
		var t := FichaEscenario.texto(esc, datos)
		_check(t.contains("- Cartas propias: %d\n" % (esc["cartas"] as Array).size()), "%s: la ficha cuenta las cartas propias" % gob)
		var ruta := "user://epocas_propias/%s.json" % gob
		var f := FileAccess.open(ruta, FileAccess.WRITE)
		f.store_string(JSON.stringify(esc))
		f.close()
		var salida: Array = []
		var rc := OS.execute("python3", [ProjectSettings.globalize_path("res://tools/ficha_escenario.py"), ProjectSettings.globalize_path(ruta)], salida, true)
		_check(rc == 0 and "".join(salida) == t, "%s: la ficha es la misma en Python (código %d)\n%s" % [gob, rc, "".join(salida).left(300)])
		DirAccess.remove_absolute(ruta)
	var esc_c := Epoca.a_escenario(datos, Epoca.epoca_de("gob_valdivia_1541"), "gob_valdivia_1541")
	var carta: Dictionary = EscenarioCartasPropias.cartas(esc_c)[0]
	var dr := FichaCarta.dato_real(carta)
	_check(dr.contains(String(carta["dato_real"])) and dr.contains(String(carta["fuente"])), "la ficha de la carta muestra su hecho real y su fuente: %s" % dr)
	for p in ["«cartas» debe ser una lista de cartas.", "Carta «%s»: categoría desconocida.", "Carta «%s»: «%s» %s."]:
		_check(ErroresEscenario.PLANTILLAS.has(p), "plantilla traducible: %s" % p)


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	var datos := Datos.cargar_todo()
	var huella := Datos.huella(datos)
	_formato(datos)
	_piso(datos)
	_escenarios(datos)
	_normal(datos)
	_largo(datos, "gob_valdivia_1541", 120, 13)
	var m1891 := _largo(datos, "gob_jorge_montt_1891", 208, 77)
	_guardado(datos, m1891)
	_fichas(datos)
	_check(Datos.huella(datos) == huella, "los datos y su huella no cambian")
	if fallos > 0:
		print("test_epocas_cartas_propias: %d fallos" % fallos)
		quit(1)
		return
	print("test_epocas_cartas_propias OK")
	quit(0)
