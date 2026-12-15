extends SceneTree
## Ronda 9 (Fondo Audiovisual, puntos 8 y 13): aviso de ficción siempre visible en el menú (español e inglés) y créditos con
## cada integrante y su rol, el aviso completo y los recursos de terceros, desde el menú y desde Ajustes; Atrás los cierra.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO: ", msg)


func _init() -> void:
	Movimiento.forzado = 0
	_correr.call_deferred()


func _textos(n: Node) -> String:
	var t: PackedStringArray = []
	for l in n.find_children("*", "Label", true, false):
		if (l as Label).is_visible_in_tree():
			t.append((l as Label).text)
	return "\n".join(t)


func _revisar_hoja(hoja: Control, donde: String) -> void:
	var t := _textos(hoja)
	_check(t.begins_with("Créditos y atribuciones"), "%s: la hoja empieza con su título" % donde)
	_check(t.contains(Creditos.AVISO), "%s: trae el aviso de ficción completo" % donde)
	for fila in Creditos.EQUIPO:
		_check(t.contains(String(fila[0])) and t.contains(String(fila[1])), "%s: falta «%s» con su rol «%s»" % [donde, fila[0], fila[1]])
	for r in Creditos.TERCEROS:
		_check(t.contains(r), "%s: falta el recurso de terceros «%s»" % [donde, r.left(40)])
	var cerrar := hoja.find_children("*", "Button", true, false).filter(func(b: Node) -> bool: return (b as Button).text == "Cerrar")
	_check(cerrar.size() == 1 and (cerrar[0] as Button).size.y >= Tema.TACTIL, "%s: botón «Cerrar» de 44 px o más" % donde)


func _correr() -> void:
	Tutorial.ruta = "user://preferencias_creditos.json"
	Tutorial.marcar_visto()
	# equipo: el responsable con nombre; «(por definir)» solo en cargos sin persona
	_check(String(Creditos.EQUIPO[0][0]) == "Mario Vargas Duranti", "el responsable va primero y con nombre")
	_check(Creditos.EQUIPO.all(func(f: Array) -> bool: return String(f[1]) != ""), "cada integrante tiene su rol")
	# aviso de ficción en el menú, en español y en inglés
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	for _k in 3:
		await process_frame
	var menu: Node = main._pantalla
	_check(menu is PantallaMenu, "se esperaba el menú")
	var aviso := menu.find_children("*", "Label", true, false).filter(func(l: Node) -> bool: return (l as Label).text == PantallaMenu.AVISO_FICCION)
	_check(aviso.size() == 1 and (aviso[0] as Label).is_visible_in_tree(), "el menú muestra el aviso de ficción")
	if aviso.size() == 1:
		_check((aviso[0] as Label).get_theme_font_size("font_size") <= 15, "el aviso es pequeño (letra 10, hasta x1,5)")
	for frase in ["parodiados", "dichos ni hechos reales", "ficticios", "ilustrativas"]:
		_check(PantallaMenu.AVISO_FICCION.contains(frase), "el aviso dice «%s»" % frase)
	TranslationServer.set_locale("en")
	var en := TranslationServer.translate(PantallaMenu.AVISO_FICCION)
	_check(en != PantallaMenu.AVISO_FICCION and en.contains("fiction"), "el aviso tiene versión en inglés")
	_check(TranslationServer.translate(Creditos.AVISO) != Creditos.AVISO, "el aviso de los créditos tiene versión en inglés")
	TranslationServer.set_locale("es")
	# créditos desde el menú
	menu._mostrar_creditos()
	for _k in 2:
		await process_frame
	_check(menu._creditos != null, "el menú abre los créditos")
	if menu._creditos != null:
		_revisar_hoja(menu._creditos, "menú")
		main.atras()
		await process_frame
		_check(menu._creditos == null, "Atrás cierra los créditos del menú")
	# créditos desde Ajustes
	var aj := PantallaAjustes.new()
	menu.add_child(aj)
	for _k in 3:
		await process_frame
	var b := aj.find_child("AjustesCreditos", true, false) as Button
	_check(b != null and b.size.y >= Tema.TACTIL, "Ajustes tiene el botón «Créditos» de 44 px o más")
	if b != null:
		b.pressed.emit()
		for _k in 2:
			await process_frame
		var hojas := aj.find_children("Creditos", "PanelContainer", true, false)
		_check(hojas.size() == 1, "Ajustes abre los créditos")
		if hojas.size() == 1:
			_revisar_hoja(hojas[0], "Ajustes")
			var r: Rect2 = (hojas[0] as Control).get_global_rect()
			_check(r.size.y > 500.0 and r.position.y >= 0.0, "en Ajustes la hoja ocupa la pantalla (%s)" % r)
			main.atras()
			await process_frame
			await process_frame
			_check(aj.find_children("Creditos", "PanelContainer", true, false).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion()).is_empty(), "Atrás cierra los créditos de Ajustes")
			_check(is_instance_valid(aj) and not aj.is_queued_for_deletion(), "Atrás cierra solo los créditos, no Ajustes")
	main.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.ruta))
	print("test_creditos: ", "OK" if _fallos == 0 else "%d fallos" % _fallos)
	quit(1 if _fallos > 0 else 0)
