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
	var falso := Control.new()
	var sin_dep: Array = MenuExtras.opciones(falso, d, true, false).map(func(a: Array) -> String: return String(a[3]))
	var con_dep: Array = MenuExtras.opciones(falso, d, true, true).map(func(a: Array) -> String: return String(a[3]))
	_check(sin_dep == ["PartidaMuestra", "Cartera"] and con_dep.has("InformePrueba"), "Extras: el informe de prueba solo en depuración (%s / %s)" % [sin_dep, con_dep])
	falso.free()
	var portada: Array = main._pantalla.find_children("*", "Button", true, false).map(func(b: Button) -> String: return b.text)
	_check(not portada.has("Informe de prueba") and not portada.has(tr("Cartera de proyectos")) and portada.has(tr("Extras")), "la portada del menú no muestra herramientas de prueba (%s)" % [portada])
	Ajustes.escala_prueba = 1.5  # letra máxima: los botones crecen (a la mitad) y nunca quedan más angostos que su palabra
	var bg := Tema.boton("Colección", Tema.PANEL, Tema.TEXTO, 14, 48)
	var palabra := Tema.fuente_titulo().get_string_size("Colección", HORIZONTAL_ALIGNMENT_LEFT, -1, bg.get_theme_font_size("font_size")).x
	_check(bg.get_theme_font_size("font_size") == roundi(14.0 * 1.25) and bg.autowrap_mode == TextServer.AUTOWRAP_WORD and bg.custom_minimum_size.x >= palabra, "letra grande en botones (%d px, ancho %.0f ≥ %.0f)" % [bg.get_theme_font_size("font_size"), bg.custom_minimum_size.x, palabra])
	bg.free()
	Ajustes.escala_prueba = 1.0
	var bn := Tema.boton("Colección", Tema.PANEL, Tema.TEXTO, 14, 48)
	_check(bn.get_theme_font_size("font_size") == 14 and bn.autowrap_mode == TextServer.AUTOWRAP_OFF, "letra normal: botones como antes")
	bn.free()
	Ajustes.escala_prueba = 0.0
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
