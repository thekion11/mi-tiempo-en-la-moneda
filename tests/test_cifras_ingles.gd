extends SceneTree
## Cifras del epílogo según el idioma (repaso 28-dic-2026): en inglés el relato decía «With 1.551 points» mientras la insignia de la
## pantalla de fin, con Tema.miles, mostraba «1,551». RelatoDesenlace.miles y cifra siguen ahora el idioma de la interfaz: punto de miles
## y coma decimal en español, coma de miles y punto decimal en inglés.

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
	Idioma.aplicar("es")
	print("test_cifras_ingles: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)
