extends SceneTree
## §DV: entrada gradual de pestañas (tutorial progresivo). Solo presentación: semanas de data/leyes.json › tutorial_progresivo,
## aviso «Nuevo: …» una sola vez, «Mostrar todo» y partidas viejas (otra semilla) con todo a la vista, huella sin cambios.

const RUTA_PRUEBA := "user://preferencias_test_progresivo.json"

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _tabs(m: MotorTurno) -> Array[String]:
	var g := PanelGestion.crear(m, func(_t: String) -> void: pass, func() -> void: pass)
	var fuera: Array[String] = []
	for b in g.find_children("*", "Button", true, false):
		fuera.append((b as Button).text)
	g.free()
	return fuera


func _correr() -> void:
	var original := Tutorial.ruta
	Tutorial.ruta = RUTA_PRUEBA
	if FileAccess.file_exists(RUTA_PRUEBA):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(RUTA_PRUEBA))
	var datos := Datos.cargar_todo()
	var sin := datos.duplicate()
	sin["leyes"] = (datos["leyes"] as Dictionary).duplicate()
	(sin["leyes"] as Dictionary).erase("tutorial_progresivo")
	_check(Datos.huella(sin) == Datos.huella(datos), "la clave tutorial_progresivo no cambia la huella")
	var resp: Array[Dictionary] = []
	for q in datos["ideologia"]["preguntas"]:
		resp.append(q["opciones"][1])
	var m := Partida.crear(datos, 4242, GeneradorPartido.construir_partido("Pro", "PRO", "metropolitana", resp, datos["ideologia"]))
	# partida sin registrar (cargada vieja o creada fuera del menú): todo a la vista
	_check(not Desbloqueos.activo(m) and Desbloqueos.visible(m, "mundo"), "partida vieja: se ve todo")
	Desbloqueos.nueva_partida(4242)
	_check(Desbloqueos.activo(m), "partida nueva: entrada gradual activa")
	var camp: Dictionary = datos["leyes"]["tutorial_progresivo"]["semanas"]["campana"]
	_check(not Desbloqueos.visible(m, "mundo") and not Desbloqueos.visible(m, "equipo"), "semana 1: Mundo y Equipo ocultos")
	_check(not _tabs(m).has("Equipo") and _tabs(m).has("Gabinete"), "semana 1: pestaña Equipo oculta, Gabinete visible")
	var al_inicio := Desbloqueos.pendientes(m).filter(func(k: String) -> bool: return int(camp.get(k, 1)) > 1)  # §FB: Redes se ve y se avisa desde la semana 1
	_check(al_inicio.is_empty(), "semana 1: sin avisos de lo que aún no llega (%s)" % str(al_inicio))
	m.estado.turno_actual = int(camp["equipo"])
	var avisos: Array[String] = []
	var avisar := func(t: String) -> void: avisos.append(t)
	Desbloqueos.anunciar(m, avisar)
	_check(avisos.size() == 1 and avisos[0].begins_with("Nuevo: ") and avisos[0].contains("Equipo"), "aviso «Nuevo: Equipo …»: %s" % str(avisos))
	_check(_tabs(m).has("Equipo"), "pestaña Equipo visible en su semana")
	Desbloqueos.anunciar(m, avisar)
	_check(avisos.size() == 1, "el aviso no se repite")
	m.estado.turno_actual = 1  # lo ya anunciado sigue a la vista (campaña siguiente de la carrera)
	_check(Desbloqueos.visible(m, "equipo"), "lo anunciado queda visible")
	m.estado.etapa = "gobierno"
	var gob: Dictionary = datos["leyes"]["tutorial_progresivo"]["semanas"]["gobierno"]
	_check(Desbloqueos.visible(m, "mundo"), "al gobernar, lo de campaña se ve")
	_check(not Desbloqueos.visible(m, "ciencia") and int(gob["ciencia"]) > 1, "gobierno semana 1: Ciencia espera su semana")
	Ajustes.poner("mostrar_todo", true)
	_check(not Desbloqueos.activo(m) and Desbloqueos.visible(m, "ciencia"), "«Mostrar todo» apaga la entrada gradual")
	Ajustes.poner("mostrar_todo", false)
	# §DW: botón «Mostrar todo» en la barra de Gabinete mientras algo sigue oculto; lo apaga al instante
	_check(Desbloqueos.quedan_ocultas(m) and _tabs(m).has("Mostrar todo"), "con pestañas ocultas, Gabinete muestra «Mostrar todo»")
	_check(Desbloqueos.texto_aviso(["redes"] as Array[String]).contains("Mostrar todo"), "el aviso «Nuevo» nombra el botón")
	var huella_antes := m.estado.calcular_huella()
	var g := PanelGestion.crear(m, func(_t: String) -> void: pass, func() -> void: pass)
	for b in g.find_children("*", "Button", true, false):
		if (b as Button).text == "Mostrar todo":
			(b as Button).pressed.emit()
	g.free()
	_check(Ajustes.leer("mostrar_todo") and not Desbloqueos.activo(m), "tocar «Mostrar todo» apaga la entrada gradual")
	_check(not _tabs(m).has("Mostrar todo"), "sin nada oculto, el botón desaparece")
	_check(huella_antes == (m.estado.calcular_huella()), "el botón no toca la partida")
	# §EG: «Modo simple» oculta para siempre los paneles avanzados, aun con «Mostrar todo», y no toca la partida
	Ajustes.poner("modo_simple", true)
	for k in Desbloqueos.SIMPLES:
		_check(not Desbloqueos.visible(m, k), "modo simple oculta %s" % k)
	_check(Desbloqueos.visible(m, "equipo") and not _tabs(m).has("Ciencia"), "modo simple deja Equipo y saca Ciencia")
	_check(not Desbloqueos.quedan_ocultas(m), "modo simple no muestra «Mostrar todo»")
	_check(huella_antes == (m.estado.calcular_huella()), "modo simple no toca la partida")
	Ajustes.poner("modo_simple", false)
	_check(Desbloqueos.visible(m, "ciencia"), "sin modo simple, Ciencia vuelve")
	Ajustes.poner("mostrar_todo", false)
	Ajustes.guardar()
	for k in Desbloqueos.TEXTOS.keys():
		var txt := String(Desbloqueos.TEXTOS[k][1])
		_check(txt.length() <= 120 and txt.ends_with("."), "texto breve de %s" % k)
	m.cerrar()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(RUTA_PRUEBA))
	Tutorial.ruta = original
	print("test_tutorial_progresivo: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)
