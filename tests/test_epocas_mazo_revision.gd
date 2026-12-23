extends SceneTree
## Revisión independiente del mazo por época (rama feat/fix-mazo, §FD, docs/EPOCAS.md › «Mazo por época»; la prueba base es
## tests/test_epocas_mazo.gd): (8) la lista blanca `conservar_cartas` (la más corta de las dos, la que escriben las épocas antiguas) juega
## igual que `quitar_cartas` con las mismas cartas, un campo a la vez, y sus casos malos se rechazan; (9) el piso no cuenta las cartas de
## gasto (sin caja el robo las salta) ni las de la oposición que no circulan el año 1, y `reservar` salta un pozo imposible y llena los
## demás; (10) la tabla del piso y el memo de la revisión se reutilizan, siguen a las leyes cambiadas en su lugar y no saltan la
## seguridad (una instantánea con la lista dañada no se aplica); la lista de escenarios cuenta partidos sin armar el escenario.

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

func _hash_partida(datos: Dictionary, esc: Dictionary, semanas: int) -> Array:
	## Huella y foto de una partida jugada por bots `semanas` semanas con el escenario `esc`, y la de su guardado reproducido.
	var m := Partida.crear(datos, 31, _partido(datos, esc))
	m.elegir_gabinete(m.estado.gabinete.duplicate())
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for _s in range(semanas):
		if not (m.estado.etapa in MotorTurno.ETAPAS_JUEGO):
			break
		Bots.jugar_turno(m, "experto", rng)
		m.terminar_turno()
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado("h")))
	var r := Partida.reproducir(datos, g)
	var foto: Dictionary = JSON.parse_string(_foto(m))
	foto.erase("partido")  # el partido lleva el escenario, con uno u otro campo
	return [m.estado.calcular_huella(), JSON.stringify(foto, "", true), r.estado.calcular_huella() if r != null else "", m.estado.entradas.size()]


func _lista_blanca(datos: Dictionary) -> void:
	## (8) conservar_cartas juega igual que quitar_cartas con las mismas cartas; un campo a la vez; casos malos de la lista blanca.
	var esc_c := Epoca.a_escenario(datos, Epoca.epoca_de("gob_jorge_montt_1891"), "gob_jorge_montt_1891")
	esc_c.erase(EscenarioMedidor.CAMPO)  # sus decisiones apuntan a eventos propios que se quitan abajo (ronda 2)
	esc_c.erase(EscenarioCartasPropias.CAMPO)  # solo el mazo del juego: con las cartas y eventos propios de la época, la lista de
	esc_c["eventos"] = (esc_c["eventos"] as Array).filter(func(ev: Dictionary) -> bool: return not String(ev["id"]).begins_with(EpocaPropias.PREFIJO_EVENTO))  # quitadas larga (que la época nunca escribe) pasa de max_bytes
	_check(esc_c.has(EscenarioCartas.CONSERVAR), "1891 usa la lista blanca")
	var esc_q := esc_c.duplicate(true)
	esc_q.erase(EscenarioCartas.CONSERVAR)
	esc_q[EscenarioCartas.CAMPO] = EscenarioCartas.quitadas(datos, esc_c)
	_check(Escenario.errores(esc_q, datos).is_empty() and (esc_q[EscenarioCartas.CAMPO] as Array).size() > (esc_c[EscenarioCartas.CONSERVAR] as Array).size(),
			"la misma época con quitar_cartas es válida y su lista es más larga")
	var a := _hash_partida(datos, esc_c, 30)
	var b := _hash_partida(datos, esc_q, 30)
	_check(a[1] == b[1] and int(a[3]) == int(b[3]) and int(a[3]) > 30, "conservar_cartas y quitar_cartas con las mismas cartas dan la misma partida (%d entradas)" % int(a[3]))
	_check(a[0] == a[2] and b[0] == b[2], "y sus guardados se reproducen igual")
	_check(JSON.stringify(esc_c).length() * 2 < JSON.stringify(esc_q).length(), "la lista blanca pesa menos (%d frente a %d bytes)" % [JSON.stringify(esc_c).length(), JSON.stringify(esc_q).length()])
	var base: Dictionary = Datos.leer_json("res://data/escenarios/chile_2025.json")
	var ids: Array = (datos["cartas"] as Array).map(func(c: Dictionary) -> String: return String(c["id"]))
	var dentro: Array = esc_c[EscenarioCartas.CONSERVAR]
	var muchos := ids.duplicate()
	muchos.append(ids[0])
	var repetida := dentro.duplicate()
	repetida.append(dentro[0])
	var casos := [
		[{"conservar_cartas": ["carta_que_no_existe"]}, "No se puede conservar la carta"],
		[{"conservar_cartas": repetida}, "No se puede conservar la carta"],
		[{"conservar_cartas": [7]}, "No se puede conservar la carta"],
		[{"conservar_cartas": muchos}, "«conservar_cartas» trae"],
		[{"conservar_cartas": []}, "«conservar_cartas» deja 0 cartas siempre disponibles para el año 1"],
		[{"conservar_cartas": dentro.slice(0, 3)}, "«conservar_cartas» deja"],
		[{"conservar_cartas": dentro, "quitar_cartas": []}, "no pueden ir juntos"],
	]
	for c in casos:
		var e := base.duplicate(true)
		e.merge(c[0], true)
		var errs := Escenario.errores(e, datos)
		_check(errs.any(func(t: String) -> bool: return t.contains(String(c[1]))), "error esperado «%s» (hay %s)" % [c[1], str(errs.slice(0, 2))])
		_check(not Escenario.errores(e, datos, false).is_empty(), "la seguridad también lo rechaza: «%s»" % c[1])
		var m := Partida.crear(datos, 5, _partido(datos, e))
		_check(not m.estado.partido.has("escenario") and m.catalogo_cartas.size() == ids.size(), "Partida.crear no aplica la lista blanca mala «%s»" % c[1])
	var juntos := base.duplicate(true)
	juntos.merge({"conservar_cartas": ids, "quitar_cartas": []}, true)
	_check(not Escenario.forma_valida(juntos), "los dos campos juntos no tienen forma válida (tampoco en un guardado)")
	var todas := base.duplicate(true)
	todas["conservar_cartas"] = ids
	_check(Escenario.errores(todas, datos).is_empty() and EscenarioCartas.hay(todas) and Partida.crear(datos, 5, _partido(datos, todas)).catalogo_cartas.size() == ids.size(),
			"una lista blanca con todas las cartas es válida y juega con todas")


func _datos_con(datos: Dictionary, cambio: Callable) -> Dictionary:
	## Copia de `datos` con una lista de cartas propia (copias profundas) que `cambio` puede modificar; los datos no se tocan.
	var d := datos.duplicate()
	var cs: Array = []
	for c in datos["cartas"]:
		var x: Dictionary = (c as Dictionary).duplicate(true)
		cambio.call(x)
		cs.append(x)
	d["cartas"] = cs
	return d


func _piso_estricto(datos: Dictionary) -> void:
	## (9) El piso no cuenta las cartas de gasto (sin caja se pueden saltar) ni las de la oposición fuera del año 1; reservar salta un pozo
	## imposible y llena los demás.
	var leyes: Dictionary = datos["leyes"]
	var tamano := int(leyes["mano"]["tamano"])
	var gasto: Array = []
	var buenas: Array = []
	var opo: Array = []
	for c in datos["cartas"]:
		if not EscenarioCartas.libre(c):
			continue
		if String(c["categoria"]) == "oposicion":
			opo.append(String(c["id"]))
		elif (leyes["gabinete"]["categorias_siempre"] as Array).has(String((leyes["gabinete"]["categorias_alias"] as Dictionary).get(String(c["categoria"]), String(c["categoria"])))) \
				and (c.get("disponibilidad") == null or (c["disponibilidad"] as Dictionary).get("anio_desde") == null):
			(gasto if EscenarioCartas._gasto(c, leyes) else buenas).append(String(c["id"]))
	_check(gasto.size() >= tamano and buenas.size() >= tamano, "hay cartas libres de gasto (%d) y sin gasto (%d)" % [gasto.size(), buenas.size()])
	var e := {"conservar_cartas": buenas.slice(0, tamano - 1) + gasto + opo}
	var out: Array[String] = []
	EscenarioCartas.errores(e, datos, out)
	_check(out.any(func(t: String) -> bool: return t.contains("año 1 del mandato")), "las cartas de gasto no cuentan para el piso (%s)" % str(out.slice(0, 1)))
	out.clear()
	EscenarioCartas.errores({"conservar_cartas": buenas.slice(0, tamano) + opo.slice(0, tamano)}, datos, out)
	_check(out.is_empty(), "%d cartas sin gasto y %d de la oposición bastan (%s)" % [tamano, tamano, str(out.slice(0, 1))])
	var sin_caja := datos.duplicate()
	sin_caja["leyes"] = leyes.duplicate(true)
	(sin_caja["leyes"]["mano"] as Dictionary).erase("sin_caja")
	out.clear()
	EscenarioCartas.errores(e, sin_caja, out)
	_check(out.is_empty(), "sin la regla sin_caja las de gasto vuelven a contar (%s)" % str(out.slice(0, 1)))
	var tarde := _datos_con(datos, func(c: Dictionary) -> void:
		if String(c["categoria"]) == "oposicion":
			c["disponibilidad"] = {"anio_desde": 2})
	_check(EscenarioCartas.faltan(tarde, []).any(func(f: Array) -> bool: return int(f[0]) == 0), "la oposición solo cuenta las cartas que circulan el año 1")
	var sin_anio1 := _datos_con(datos, func(c: Dictionary) -> void:
		if String(c["categoria"]) != "oposicion" and EscenarioCartas.libre(c):
			var d: Dictionary = c["disponibilidad"] if c.get("disponibilidad") is Dictionary else {}
			d["anio_desde"] = 2
			c["disponibilidad"] = d)
	var todas: Array = (sin_anio1["cartas"] as Array).map(func(c: Dictionary) -> String: return String(c["id"]))
	var r := EscenarioCartas.reservar(sin_anio1, todas, {})
	var fl := EscenarioCartas.faltan(sin_anio1, r)
	_check(fl.size() == 1 and int(fl[0][0]) == 1, "reservar salta el año 1, que no se puede llenar, y llena los demás pozos (%s)" % str(fl))


func _revision_seguridad(datos: Dictionary) -> void:
	## (10) La tabla del piso y el memo se reutilizan, siguen a las leyes cambiadas en su lugar y no saltan la seguridad: una instantánea
	## con el campo dañado no se aplica.
	var esc := Epoca.a_escenario(datos, Epoca.epoca_de("gob_valdivia_1541"), "gob_valdivia_1541")
	var t := EscenarioCartas._tabla_de(datos)
	_check(Escenario.errores(JSON.parse_string(JSON.stringify(esc)), datos, false).is_empty() and is_same(EscenarioCartas._tabla_de(datos), t), "la tabla del piso se reutiliza")
	var d := datos.duplicate()
	d["leyes"] = (datos["leyes"] as Dictionary).duplicate(true)
	var tamano := int(d["leyes"]["mano"]["tamano"])
	d["leyes"]["mano"]["tamano"] = tamano * 10
	var malo := Escenario.errores(esc, d, false)
	d["leyes"]["mano"]["tamano"] = tamano  # cambio en su lugar, en el mismo diccionario
	_check(not malo.is_empty() and Escenario.errores(esc, d, false).is_empty(), "la tabla y el memo siguen a las leyes cambiadas en su lugar")
	var m := Partida.crear(datos, 8, _partido(datos, esc))
	var inst := Instantanea.leer(Instantanea.tomar(m, "h", "s"))
	(inst["estado"]["partido"]["escenario"] as Dictionary)[EscenarioCartas.CONSERVAR] = ["carta_que_no_existe"]
	var rest := Instantanea.restaurar(datos, int(m.estado.semilla), inst)
	_check(rest.catalogo_cartas.size() == (datos["cartas"] as Array).size(), "una instantánea con la lista dañada no se aplica (la restauración revisa)")
	_check(Escenario.catalogo_partidos(datos, esc).size() == (Escenario.aplicar(datos, esc)["coalicion"] as Array).size(), "el catálogo de partidos cuenta lo mismo que aplicar")
	_check(not FileAccess.get_file_as_string("res://game/pantallas/pantalla_escenarios.gd").contains("Escenario.aplicar("), "la lista de escenarios no arma cada escenario para contar partidos")
	var tiempos := {}
	for nombre in ["normal", "1891"]:
		var ms: Array = []
		for _i in range(5):
			var e: Variant = null if nombre == "normal" else JSON.parse_string(JSON.stringify(Epoca.a_escenario(datos, Epoca.epoca_de("gob_jorge_montt_1891"), "gob_jorge_montt_1891")))
			var p := _partido(datos, e)
			var t0 := Time.get_ticks_usec()
			Partida.crear(datos, 4, p)
			ms.append(float(Time.get_ticks_usec() - t0) / 1000.0)
		ms.sort()
		tiempos[nombre] = ms[2]
	print("Partida.crear (mediana de 5): partida normal %.1f ms, época 1891 %.1f ms" % [tiempos["normal"], tiempos["1891"]])



func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	var datos := Datos.cargar_todo()
	var huella := Datos.huella(datos)
	_lista_blanca(datos)
	_piso_estricto(datos)
	_revision_seguridad(datos)
	_check(Datos.huella(datos) == huella, "los datos y su huella no cambian")
	if fallos > 0:
		print("test_epocas_mazo_revision: %d fallos" % fallos)
		quit(1)
		return
	print("test_epocas_mazo_revision OK")
	quit(0)
