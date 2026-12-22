extends SceneTree
## R1-pantallas (22-dic-2026): textos sueltos de la evaluación de interfaz. «1 senador» y no «1 senadores» en el editor de
## partidos; la transición de gabinete no dice «Ganaste» si el escenario empieza en el gobierno; sin paréntesis anidados;
## «1 move» y «%s impact» en inglés.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO TEXTOS: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	Idioma.aplicar("es")
	_check(Tema.cuantos(1, "senador", "senadores") == "1 senador" and Tema.cuantos(3, "senador", "senadores") == "3 senadores", "senador en singular y plural")
	_check(AvisoTextos.movs(1) == "1 mov." and AvisoTextos.movs(3) == "3 mov.", "movimientos en español")
	_check(AvisoTextos.sin_parentesis("Ejército (Comandancia en Jefe)") == "Ejército, Comandancia en Jefe", "paréntesis internos a comas")
	_check(not ("(%s)" % AvisoTextos.sin_parentesis("Fuerzas Armadas (Ejército, Armada y Fuerza Aérea)")).substr(1).contains("("), "sin paréntesis anidados")
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var d: Dictionary = main.datos
	var resp: Array[Dictionary] = []
	for p in d["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Movimiento Cívico Austral", "MCA", "metropolitana", resp, d["ideologia"])
	var m := Partida.crear(d, 7, partido)
	_check(PantallaGabinete.texto_intro(m).begins_with("Ganaste."), "tras la elección: «Ganaste»")
	m.estado.partido["escenario"] = {"id": "x", "nombre": "x", "inicio": "gobierno"}
	_check(PantallaGabinete.texto_intro(m).begins_with("Empiezas en el gobierno"), "escenario desde el gobierno: sin «Ganaste»")
	Idioma.aplicar("en")
	_check(AvisoTextos.movs(1) == "1 move" and AvisoTextos.movs(2) == "2 moves", "«1 move» en inglés")
	_check(Tema.cuantos(1, "senador", "senadores") == "1 senator", "«1 senator» en inglés")
	_check(Idioma.t("impacto %s") % "small" == "small impact", "«small impact» en inglés")
	_check(AvisoTextos.promesa("", 1.0).begins_with("National promise"), "promesa nacional en inglés")
	_check(PantallaGabinete.texto_intro(m).begins_with("You start in government"), "texto del gabinete en inglés")
	Idioma.aplicar("es")
	if _fallos == 0:
		print("TEXTOS SUELTOS OK")
	quit(0 if _fallos == 0 else 1)
