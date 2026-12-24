extends SceneTree
## §FD, Fase 3: pestañas Partidos y Congreso del editor (agregar, quitar y devolver partidos, color, escaños fijos o por región con
## hemiciclo en vivo) y lo que se ve en la partida (color del partido en el panel de coalición y jefe de bancada del escenario).

var _fallos := 0
var _escena: PackedScene


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _cuadros(n: int) -> void:
	for i in range(n):
		await process_frame


func _boton(raiz: Node, nombre: String) -> Button:
	var hs := raiz.find_children(nombre, "Button", true, false).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())
	return hs[0] if not hs.is_empty() else null


func _del_juego(id: String) -> Dictionary:
	for e in AlmacenEscenarios.del_juego():
		if String(e["id"]) == id:
			return e
	return {}


func _avisos(raiz: Node) -> Array:
	## Textos de los avisos de escaños visibles (EditorCongreso.poner_avisos).
	var out: Array = []
	for caja in raiz.find_children("AvisoEscanos", "VBoxContainer", true, false):
		if (caja as Control).is_visible_in_tree() and not caja.is_queued_for_deletion():
			for l in caja.get_children():
				out.append((l as Label).text)
	return out


func _devolver_y_desbordes(main: Node, datos: Dictionary) -> void:
	## Devolver repone el color y no pasa del máximo; los escaños que no caben se avisan en Partidos, el formulario, Congreso,
	## General (con bancada propia) y Revisar.
	FlujoEscenarios.abrir_editor(main, AlmacenEscenarios.copia(_del_juego("chile_2025")), "nuevo")
	await _cuadros(1)
	var ed := main._pantalla as PantallaEditorEscenario
	ed.partido_abierto = "liga_laica"
	ed.ir("partidos")
	await _cuadros(1)
	_boton(ed, "Color_8E44AD").pressed.emit()
	await _cuadros(1)
	ed.poner_partido("liga_laica", "nombre", "Liga Renovada")
	_boton(ed, "QuitarPartido").pressed.emit()
	await _cuadros(1)
	_boton(ed, "Devolver_liga_laica").pressed.emit()
	await _cuadros(1)
	_check(String(ed.valor("liga_laica", "color")) == "#8E44AD" and String(ed.valor("liga_laica", "nombre")) == "Liga Renovada", "devolver repone el color y el nombre que tenía el partido")
	var hc: Dictionary = datos["leyes"]["hemiciclo"]
	var color_antes := EditorPartidos.color_en(ed, ed.partido("vanguardia_civica"), 3)
	EditorPartidos.quitar(ed, "liga_laica")
	_check(EditorPartidos.color_en(ed, ed.partido("vanguardia_civica"), 2) == color_antes, "quitar un partido no cambia el color de los demás")
	var maximo := int(Escenario.reglas(datos).get("max_partidos", 20))
	while ed.catalogo().size() < maximo:
		EditorPartidos.agregar(ed, "sociedad_abierta")
	ed.partido_abierto = ""
	ed.ir("partidos")
	await _cuadros(1)
	_check(_boton(ed, "Devolver_liga_laica").disabled and not EditorPartidos.devolver(ed, "liga_laica") and ed.catalogo().size() == maximo, "con el máximo de partidos no se puede devolver otro")
	# escaños que no caben
	FlujoEscenarios.abrir_editor(main, AlmacenEscenarios.copia(_del_juego("chile_2025")), "nuevo")
	await _cuadros(1)
	ed = main._pantalla as PantallaEditorEscenario
	ed.poner_partido("liga_laica", "escanos_senado", int(hc["total_senadores"]))
	ed.ir("partidos")
	await _cuadros(1)
	var cab: Label = ed.find_child("SumaPartidos", true, false)
	_check(cab != null and cab.get_theme_color("font_color") == Tema.mal() and _avisos(ed).size() == 1, "la lista de partidos avisa en rojo que sobran senadores: %s" % str(_avisos(ed)))
	ed.partido_abierto = "liga_laica"
	ed.ir("partidos")
	await _cuadros(1)
	_check(_avisos(ed).size() == 1, "el formulario del partido muestra el aviso")
	var menos := _boton(ed.find_children("Contador_escanos_senado", "HBoxContainer", true, false)[0], "Menos")
	for _i in range(int(hc["total_senadores"])):
		menos.pressed.emit()
	await _cuadros(1)
	_check(_avisos(ed).is_empty(), "bajar los escaños borra el aviso al instante")
	ed.poner_partido("liga_laica", "escanos_senado", int(hc["total_senadores"]))
	ed.partido_abierto = ""
	ed.ir("congreso")
	await _cuadros(1)
	var suma: Label = ed.find_child("Suma_escanos_senado", true, false)
	_check(suma != null and suma.get_theme_color("font_color") == Tema.mal() and _avisos(ed).size() == 1, "la pestaña Congreso marca en rojo el Senado que no cabe")
	ed.ir("revisar")
	await _cuadros(1)
	var res: Label = ed.find_child("Resumen_Senado", true, false)
	_check(res != null and res.get_theme_color("font_color") == Tema.mal() and _avisos(ed).size() == 1, "Revisar muestra el Senado que no cabe")
	var res_c: Label = ed.find_child("Resumen_Cámara", true, false)
	_check(res_c != null and res_c.get_theme_color("font_color") != Tema.mal(), "la Cámara que cabe no sale en rojo")
	ed.poner_partido("liga_laica", "escanos_senado", int(ed._original("liga_laica", "escanos_senado")))
	ed.escenario["inicio"] = "gobierno"
	ed.escenario["bancada_propia"] = {"senadores": 6, "diputados": 6}
	ed.poner_partido("liga_laica", "escanos_camara", int(ed._original("liga_laica", "escanos_camara")) + 3)
	ed.ir("general")
	await _cuadros(1)
	var av := _avisos(ed)
	_check(av.size() == 1 and String(av[0]).contains("6"), "General avisa que tu bancada y los partidos no caben en la Cámara: %s" % str(av))
	ed.ir("revisar")
	await _cuadros(1)
	_check(not ed.errores().is_empty() and ed.find_child("GuardarJugar", true, false).disabled, "con escaños que no caben no se puede jugar")
	ed.sucio = false
	main.mostrar_menu()
	await _cuadros(1)


func _correr() -> void:
	Movimiento.forzado = 0
	Tutorial.ruta = "user://preferencias_editor_partidos.json"
	Tutorial.marcar_visto()
	AlmacenEscenarios.ruta_base = "user://prueba_editor_partidos"
	_escena = load("res://game/main.tscn")
	var main: Node = _escena.instantiate()
	root.add_child(main)
	await _cuadros(2)
	var datos: Dictionary = main.datos
	var esc := AlmacenEscenarios.copia(_del_juego("chile_2025"))
	FlujoEscenarios.abrir_editor(main, esc, "nuevo")
	await _cuadros(2)
	var ed := main._pantalla as PantallaEditorEscenario
	# agregar un partido
	ed.ir("partidos")
	await _cuadros(2)
	var ancho := 0.0
	for n in ed.find_children("*", "Control", true, false):
		if (n as Control).is_visible_in_tree() and not ed.find_child("BarraPestanas", true, false).is_ancestor_of(n):  # la fila de pestañas se desliza
			ancho = maxf(ancho, (n as Control).get_global_rect().end.x)
	_check(ancho <= 390.0, "la pestaña Partidos cabe en 390 de ancho (llega a %.0f)" % ancho)
	_boton(ed, "AgregarPartido").pressed.emit()
	await _cuadros(1)
	var nuevo := ed.partido_abierto
	_check(nuevo.begins_with("partido_nuevo_") and ed.catalogo().size() == 16, "Agregar suma un partido y abre su formulario (%s)" % nuevo)
	_check(Escenario.errores(ed.escenario, datos).is_empty(), "el partido agregado deja el escenario válido: %s" % str(Escenario.errores(ed.escenario, datos)))
	_boton(ed, "Color_27AE60").pressed.emit()
	await _cuadros(1)
	_check(String(ed.valor(nuevo, "color")) == "#27AE60", "el color del partido nuevo se guarda en su entrada")
	_boton(ed.find_children("Contador_escanos_camara", "HBoxContainer", true, false)[0], "Mas").pressed.emit()
	_check(int(ed.valor(nuevo, "escanos_camara")) == 1, "el partido nuevo parte sin escaños y suma con +")
	ed.poner_ministro("min_interior", "partido", nuevo)
	# quitar el nuevo y uno del juego
	_boton(ed, "QuitarPartido").pressed.emit()
	await _cuadros(1)
	_check(ed.catalogo().size() == 15 and not (ed.escenario["partidos"] as Dictionary).has("agregar"), "quitar un partido nuevo lo borra del escenario")
	_check(not ed.escenario.has("ministros"), "el ministro que militaba en el partido quitado vuelve al del juego")
	ed.partido_abierto = "liga_laica"
	ed.ir("partidos")
	await _cuadros(1)
	_boton(ed, "QuitarPartido").pressed.emit()
	await _cuadros(1)
	_check(ed.catalogo().size() == 14 and (ed.escenario["partidos"]["quitar"] as Array).has("liga_laica") and not (ed.escenario["partidos"].get("cambiar", {}) as Dictionary).has("liga_laica"), "quitar un partido del juego lo pone en «quitar» y borra sus cambios")
	_check(_boton(ed, "Devolver_liga_laica") != null, "la lista ofrece devolver el partido quitado")
	_boton(ed, "Devolver_liga_laica").pressed.emit()
	await _cuadros(1)
	_check(ed.catalogo().size() == 15 and not (ed.escenario["partidos"] as Dictionary).has("quitar"), "devolver lo trae de vuelta")
	await _devolver_y_desbordes(main, datos)
	# no deja menos del mínimo
	var dos := AlmacenEscenarios.copia(_del_juego("chile_2025"))
	var quitar: Array = []
	for p in datos["coalicion"]:
		quitar.append(String(p["id"]))
	quitar = quitar.slice(0, quitar.size() - 2)
	dos["partidos"] = {"quitar": quitar}
	FlujoEscenarios.abrir_editor(main, dos, "nuevo")
	await _cuadros(1)
	var ed2 := main._pantalla as PantallaEditorEscenario
	var quedan: Array = ed2.catalogo()
	_check(quedan.size() == 2 and not EditorPartidos.quitar(ed2, String(quedan[0]["id"])) and ed2.catalogo().size() == 2, "no se puede dejar el escenario con menos de 2 partidos")
	# Congreso: fijo y por región
	FlujoEscenarios.abrir_editor(main, AlmacenEscenarios.copia(_del_juego("chile_2025")), "nuevo")
	await _cuadros(1)
	ed = main._pantalla as PantallaEditorEscenario
	ed.ir("congreso")
	await _cuadros(1)
	_check(not ed.find_children("Hemiciclo_*", "Hemiciclo", true, false).is_empty(), "la pestaña Congreso dibuja los hemiciclos")
	_boton(ed, "Modo_region").pressed.emit()
	await _cuadros(1)
	_check(EscenarioCongreso.hay(ed.escenario) and Escenario.errores(ed.escenario, datos).is_empty(), "pasar a fuerza por región deja un escenario válido")
	var antes := int(ed.partido("liga_laica")["escanos_camara"])
	var s: HSlider = ed.find_children("Fuerza_liga_laica", "HSlider", true, false)[0]
	s.value = 100
	await _cuadros(1)
	_check(int(ed.partido("liga_laica")["escanos_camara"]) > antes, "subir la fuerza en una región suma escaños (%d → %d)" % [antes, int(ed.partido("liga_laica")["escanos_camara"])])
	var tot := 0
	for p in ed.catalogo():
		tot += int(p["escanos_camara"])
	var base_tot := 0
	for p in datos["coalicion"]:
		base_tot += int(p["escanos_camara"])
	_check(tot == base_tot, "con fuerza por región la Cámara de los partidos suma lo mismo que en el juego")
	ed.partido_abierto = "liga_laica"
	ed.ir("partidos")
	await _cuadros(1)
	_check(ed.find_children("Contador_escanos_camara", "HBoxContainer", true, false).is_empty(), "con fuerza por región los escaños no se editan a mano")
	ed.partido_abierto = ""
	ed.ir("congreso")
	await _cuadros(1)
	_boton(ed, "Modo_fijo").pressed.emit()
	await _cuadros(1)
	_check(not ed.escenario.has("fuerza_regional"), "volver a escaños fijos quita la fuerza por región")
	# pestaña Épocas: abrir la transición y jugar el gobierno de 1990
	FlujoEscenarios.abrir(main)
	await _cuadros(2)
	var pe := main._pantalla as PantallaEscenarios
	pe._ir("epocas")
	await _cuadros(1)
	_check(pe.find_children("Epoca_*", "Button", true, false).size() == 13, "la pestaña Épocas lista las 13 épocas")
	_boton(pe, "Epoca_transicion_1990_hoy").pressed.emit()
	await _cuadros(1)
	var gob: Array = pe.find_children("Gobierno_gob_aylwin_1990", "PanelContainer", true, false)
	_check(not gob.is_empty(), "la época abre sus gobiernos")
	if not gob.is_empty():
		_boton(gob[0], "Jugar").pressed.emit()
		await _cuadros(2)
		var hoja: Node = pe.find_child("HojaInicio", false, false)  # el jugador elige dónde empieza; la época sugiere el gobierno
		_check(hoja != null, "jugar un gobierno pregunta desde dónde se juega")
		if hoja != null:
			_boton(hoja, "JugarDesde_gobierno").pressed.emit()
			await _cuadros(2)
	_check(main._pantalla is PantallaAfiliacion and InicioEscenario.es_gobierno(FlujoEscenarios.elegido) and String(FlujoEscenarios.elegido.get("id", "")).begins_with("ep_") and not ((main._pantalla as PantallaAfiliacion).datos["coalicion"] as Array).any(func(q: Dictionary) -> bool: return String(q["id"]) == "liga_laica"), "jugar un gobierno lleva a la afiliación con los bandos de la época")
	FlujoEscenarios.abrir(main)
	await _cuadros(2)
	pe = main._pantalla as PantallaEscenarios
	main.atras()
	await _cuadros(1)
	_check(main._pantalla == pe and ListaEpocas.abierta == "" and pe.find_children("Epoca_*", "Button", true, false).size() == 13, "Atrás dentro de una época vuelve a la lista de épocas")
	PantallaEscenarios.pestana = "juego"
		# en la partida: color y jefe de bancada
	var e := _del_juego("dos_bloques").duplicate(true)
	e["partidos"]["cambiar"]["laborismo_austral"]["lider_nombre"] = "Rosa Pradenas"
	FlujoEscenarios.elegir(e, datos)
	main.mostrar_afiliacion()
	await _cuadros(1)
	var resp: Array[Dictionary] = []
	for q in datos["ideologia"]["preguntas"]:
		resp.append(q["opciones"][1])
	var part := GeneradorPartido.construir_partido_afiliado("propio", {}, "Partido de Prueba", "PDP", "metropolitana", resp, datos["ideologia"], datos["leyes"]["afiliacion"])
	GeneradorPartido.aplicar_habilidad(part, String(datos["leyes"]["habilidades"]["defecto"]), String(datos["leyes"]["habilidades"]["colores"][0]), datos["leyes"]["habilidades"])
	main._iniciar_campana(part, true)
	await _cuadros(2)
	var panel := PanelCoalicion.crear(main.motor, func(_t: String) -> void: pass, func() -> void: pass)
	root.add_child(panel)
	await _cuadros(1)
	var con_color: int = main.motor.coalicion.partidos.values().filter(func(q: Dictionary) -> bool: return q.has("color")).size()
	_check(con_color > 0 and panel.find_children("ColorPartido", "ColorRect", true, false).size() == con_color, "el panel de coalición muestra el color de cada partido del escenario")
	var textos := panel.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	_check(textos.has(TranslationServer.translate("Jefe de bancada: %s") % "Rosa Pradenas"), "el panel muestra el jefe de bancada que puso el escenario")
	panel.queue_free()
	var normal := Partida.crear(datos, 5, part)
	var pn := PanelCoalicion.crear(normal, func(_t: String) -> void: pass, func() -> void: pass)
	root.add_child(pn)
	await _cuadros(1)
	_check(pn.find_children("ColorPartido", "ColorRect", true, false).is_empty(), "una partida normal se ve igual que antes (sin colores)")
	pn.queue_free()
	normal.cerrar()
	main.mostrar_menu()
	await _cuadros(1)
	for r in [main.RUTA_GUARDADO, main.RUTA_RESPALDO, main.RUTA_CACHE, main.RUTA_ULTIMA]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(r))
	main.queue_free()
	await _cuadros(2)
	AlmacenEscenarios.ruta_base = ""
	print("test_editor_partidos_congreso: ", "OK" if _fallos == 0 else "%d fallos" % _fallos)
	quit(1 if _fallos > 0 else 0)
