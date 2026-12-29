extends SceneTree
## Cifras del epílogo según el idioma (repaso 28-dic-2026): en inglés el relato decía «With 1.551 points» mientras la insignia de la
## pantalla de fin, con Tema.miles, mostraba «1,551». RelatoDesenlace.miles y cifra siguen ahora el idioma de la interfaz: punto de miles
## y coma decimal en español, coma de miles y punto decimal en inglés. Play-review 29-dic: en inglés las leyes más recordadas salían en
## español, entre «» y unidas con « y », y las obras decían «and 23 public works more».

const MD5_ES_JUGADO := "e16e20fceb8223f084027c774b8c37ca"  # epílogo en español de _jugado() en 638f64e3, antes del arreglo,
# con el tramo de legado de #331: con 1.675 puntos el cierre pasa de «un gobierno correcto» a «entre los recordados»
# (tramos 1.300 y 1.550, b3d183d6); el resto del texto es el mismo byte a byte (antes a1deecd45b9e0d1711552e65e4f20f12)

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO CIFRAS: ", msg)


func _init() -> void:
	_correr.call_deferred()  # con Idioma.aplicar("en") dentro de _init, Godot aborta al salir (código 134)


func _correr() -> void:
	var datos := Datos.cargar_todo()
	Idioma.aplicar("es")
	_check(RelatoDesenlace.miles(1551) == "1.551" and RelatoDesenlace.miles(-15400) == "-15.400", "en español, punto de miles (%s)" % RelatoDesenlace.miles(1551))
	_check(RelatoDesenlace.cifra(2.5) == "2,5" and RelatoDesenlace.cifra(1551.0) == "1.551" and RelatoDesenlace.cifra(1234.5) == "1.234,5", "en español, coma decimal (%s, %s)" % [RelatoDesenlace.cifra(2.5), RelatoDesenlace.cifra(1234.5)])
	var m := AyudaV2.gobierno(datos, 41)
	m.mandato.finalizar("fin_mandato")
	m.estado.resultado_final["puntaje"] = 1551
	var es := "\n".join(m.mandato.epilogo()["parrafos"])
	_check(es.contains("1.551"), "el epílogo en español escribe 1.551")
	var esc_es := JSON.stringify(Epoca.a_escenario(datos, Epoca.epoca_de("gob_aylwin_1990"), "gob_aylwin_1990"))
	_check(esc_es.contains("26,0"), "el escenario de Aylwin trae la inflación de 1990 con coma")
	_check(Idioma.cifras_ingles("26,0") == "26,0", "en español la pantalla deja las cifras tal cual")
	Idioma.aplicar("en")
	_check(RelatoDesenlace.miles(1551) == "1,551" and RelatoDesenlace.miles(-15400) == "-15,400", "en inglés, coma de miles (%s)" % RelatoDesenlace.miles(1551))
	_check(RelatoDesenlace.cifra(2.5) == "2.5" and RelatoDesenlace.cifra(1551.0) == "1,551" and RelatoDesenlace.cifra(-1234.5) == "-1,234.5", "en inglés, punto decimal (%s, %s)" % [RelatoDesenlace.cifra(2.5), RelatoDesenlace.cifra(-1234.5)])
	_check(not RelatoDesenlace.cifra(INF).contains(","), "infinito no sale como «0,inf» (%s)" % RelatoDesenlace.cifra(INF))
	_check(TextosPrensa.cifra(2.5) == "2.5" and TextosPrensa.cifra(26.0) == "26", "prensa en inglés con punto decimal (%s)" % TextosPrensa.cifra(2.5))
	# la economía de la época va en el escenario guardado y en la huella: su texto no cambia con el idioma; la pantalla convierte las cifras
	_check(EpocaEconomia._cifra(352.8) == "352,8", "la cifra de época guardada no depende del idioma (%s)" % EpocaEconomia._cifra(352.8))
	_check(JSON.stringify(Epoca.a_escenario(datos, Epoca.epoca_de("gob_aylwin_1990"), "gob_aylwin_1990")) == esc_es, "el escenario de época sale igual en inglés que en español (huella y Desafío)")
	_check(Idioma.cifras_ingles("Inflación de 1990: 26,0 % y 1.234,5; año 1990, lista a, b") == "Inflación de 1990: 26.0 % y 1,234.5; año 1990, lista a, b", "en inglés la pantalla pasa las cifras a punto decimal (%s)" % Idioma.cifras_ingles("26,0 y 1.234,5"))
	_check(RelatoDesenlace.miles(1551) == Tema.miles(1551), "el relato y la insignia de la pantalla escriben igual la cifra")
	var en := "\n".join(m.mandato.epilogo()["parrafos"])
	_check(en.contains("1,551") and not en.contains("1.551"), "el epílogo en inglés escribe 1,551")
	_relato_jugado(datos)
	Idioma.aplicar("es")
	print("test_cifras_ingles: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)


func _jugado(datos: Dictionary) -> MotorTurno:
	## Periodo jugado con semilla fija: 3 leyes aprobadas (las 2 más recordadas tienen traducción) y 24 obras terminadas.
	var m := AyudaV2.gobierno(datos, 41)
	var ids: Array = m._cartas_por_id.keys()
	for i in range(3):
		m.estado.registro_acciones.append({"turno": 5, "dia": 30, "etapa": "gobierno", "tipo": "votacion", "detalle": {"carta": ids[i], "aprobada": true}})
	for i in range(24):
		m.estado.obras_terminadas.append({"id": "o%d" % i, "nombre": "Hospital %d" % i})
	m.mandato.finalizar("fin_mandato")
	return m


func _relato_jugado(datos: Dictionary) -> void:
	## Se llama en inglés; deja el idioma en inglés.
	Idioma.aplicar("es")
	var m := _jugado(datos)
	var es := "\n".join(m.mandato.epilogo()["parrafos"])
	# texto en español de antes del arreglo (638f64e3), byte a byte
	_check(es.md5_text() == MD5_ES_JUGADO, "el epílogo en español de un periodo jugado no cambia (%s):\n%s" % [es.md5_text(), es])
	_check(es.contains("«Acelerar vivienda» y «Nueva línea de Metro suroriente-centro»") and es.contains("y de 23 obras más"), "en español, «A» y «B» y «de 23 obras más»")
	_check(RelatoDesenlace._citar(["A", "B", "C"]) == "«A», «B» y «C»", "en español, tres títulos: «A», «B» y «C» (%s)" % RelatoDesenlace._citar(["A", "B", "C"]))
	var titulos := RelatoDesenlace.destacadas(m, m.mandato.epilogo()["resumen"])
	Idioma.aplicar("en")
	var en := "\n".join(m.mandato.epilogo()["parrafos"])
	_check(not en.contains(" y "), "el epílogo en inglés no une con « y »:\n%s" % en)
	_check(not en.contains("«") and not en.contains("»"), "el epílogo en inglés no usa comillas «»:\n%s" % en)
	var traducidas := 0
	for t: String in titulos:
		var tt := String(TranslationServer.translate(t))
		if tt != t:
			traducidas += 1
			_check(not en.contains(t) and en.contains("“%s”" % tt), "la ley «%s» sale traducida en inglés («%s»):\n%s" % [t, tt, en])
	_check(traducidas == titulos.size() and titulos.size() == 2, "las 2 leyes más recordadas de la prueba tienen traducción (%d de %d)" % [traducidas, titulos.size()])
	_check(en.contains("” and “"), "en inglés los títulos se unen con « and »:\n%s" % en)
	_check(en.contains("and 23 more public works") and not en.contains("public works more"), "en inglés, «and 23 more public works»:\n%s" % en)
	_check(RelatoDesenlace._citar(["A", "B", "C"]) == "“A”, “B” and “C”", "en inglés, tres títulos: “A”, “B” and “C” (%s)" % RelatoDesenlace._citar(["A", "B", "C"]))
	_check(RelatoDesenlace.conteo("obras", 1) == "one more public work", "en inglés, «one more public work» (%s)" % RelatoDesenlace.conteo("obras", 1))
	_nombres_ingles(m)


func _nombres_ingles(m: MotorTurno) -> void:
	## Repaso 29-dic: la línea sin nombre propio, las obras «título · variante» y los títulos con comillas, en inglés (se llama en inglés).
	var prop: Dictionary = m.catalogo_propuestas["prop_metro_suroriente"]
	var titulo := String(prop["titulo"])
	var t_en := String(TranslationServer.translate(titulo))
	_check(t_en != titulo, "la propuesta del Metro suroriente tiene traducción («%s»)" % t_en)
	var r: Dictionary = m.mandato.epilogo()["resumen"]
	m.estado.lineas_jugador.append({"id": "lj_prueba", "nombre": titulo, "nombre_propio": false})
	var v := RelatoDesenlace.valores(m, r)
	_check(String(v["linea"]) == t_en, "en inglés, la línea sin nombre propio sale traducida («%s»)" % v["linea"])
	m.estado.lineas_jugador.append({"id": "lj_propia", "nombre": titulo, "nombre_propio": true})
	_check(String(RelatoDesenlace.valores(m, r)["linea"]) == titulo, "el nombre que escribió el jugador queda tal cual (aunque coincida con un título)")
	var variante := String(prop["variantes"][0]["nombre"])
	var v_en := String(TranslationServer.translate(variante))
	var compuesto := "%s · %s" % [titulo, variante]
	_check(v_en != variante and NombreCompuesto.traducir(compuesto) == "%s · %s" % [t_en, v_en], "la obra «título · variante» se traduce por partes (%s)" % NombreCompuesto.traducir(compuesto))
	_check(NombreCompuesto.traducir("Calle Los Aromos · %s" % variante) == "Calle Los Aromos · %s" % v_en, "la parte que escribió el jugador queda igual")
	m.estado.obras_terminadas.append({"id": "o_metro", "nombre": compuesto})
	_check(String(RelatoDesenlace.valores(m, r)["obra"]) == "%s · %s" % [t_en, v_en], "el epílogo en inglés nombra la obra traducida (%s)" % RelatoDesenlace.valores(m, r)["obra"])
	# Repaso 29-dic (media): el nombre que escribió el jugador no se traduce aunque coincida con una palabra del catálogo («Esperanza»)
	_check(String(TranslationServer.translate("Esperanza")) != "Esperanza", "«Esperanza» tiene traducción (la prueba tiene sentido)")
	m.estado.lineas_jugador.append({"id": "lj_esperanza", "nombre": "Esperanza", "nombre_propio": true})
	var o_esp := {"id": "o_esp", "nombre": "Esperanza · %s" % variante, "linea": "lj_esperanza"}
	_check(NombreCompuesto.de_obra(o_esp, m.estado.lineas_jugador) == "Esperanza · %s" % v_en, "con nombre propio, «Esperanza · variante» deja el nombre y traduce la variante (%s)" % NombreCompuesto.de_obra(o_esp, m.estado.lineas_jugador))
	m.estado.lineas_jugador.append({"id": "lj_sin", "nombre": titulo, "nombre_propio": false})
	_check(NombreCompuesto.de_obra({"nombre": compuesto, "linea": "lj_sin"}, m.estado.lineas_jugador) == "%s · %s" % [t_en, v_en], "sin nombre propio, la obra se traduce entera por partes")
	m.estado.lineas_jugador.append({"id": "lj_titulo", "nombre": titulo, "nombre_propio": true})  # el jugador escribió el mismo título de la propuesta
	m.estado.obras_terminadas.append({"id": "o_titulo", "nombre": compuesto, "linea": "lj_titulo"})
	var vt := RelatoDesenlace.valores(m, r)
	_check(String(vt["linea"]) == titulo and String(vt["obra"]) == "%s · %s" % [titulo, v_en], "nombre propio igual a un título: {linea} y {obra} lo dejan en español (%s / %s)" % [vt["linea"], vt["obra"]])
	var zonas := String(m._cartas_por_id["cur_medioambiente_descontaminacion_zonas_sacrificio"]["titulo"])
	var cita := RelatoDesenlace._citar([zonas])
	_check(cita.begins_with("“") and cita.ends_with("”") and cita.substr(1, cita.length() - 2).find("“") == -1 and cita.substr(1, cita.length() - 2).find("”") == -1, "en inglés no hay “ ” anidadas en un título citado (%s)" % cita)
	_check(cita.contains("‘") and cita.contains("’"), "las comillas de adentro pasan a simples (%s)" % cita)
	Idioma.aplicar("es")
	_check(NombreCompuesto.traducir(compuesto) == compuesto, "en español el nombre compuesto queda igual")
	_check(NombreCompuesto.de_obra(o_esp, m.estado.lineas_jugador) == String(o_esp["nombre"]), "en español la obra con nombre propio queda igual")
	Idioma.aplicar("en")
