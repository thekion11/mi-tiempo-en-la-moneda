extends SceneTree
## §FD, Fase 2: pantalla de escenarios y editor mínimo. Almacén (copiar, guardar, borrar, importar), escenario elegido que
## llega a la afiliación y a la partida (y se borra al volver al menú), editor (partidos, ministros, revisar, guardar, jugar,
## Atrás con cambios sin guardar) y el menú cabe en un 360×640 con la letra máxima.

var _fallos := 0
const CARPETA := "user://prueba_escenarios"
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


func _limpiar() -> void:
	for origen in ["mios", "importados"]:
		var dir := CARPETA.path_join(origen) + "/"
		if DirAccess.dir_exists_absolute(dir):
			for f in DirAccess.get_files_at(dir):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(dir + f))


func _del_juego(id: String) -> Dictionary:
	for e in AlmacenEscenarios.del_juego():
		if String(e["id"]) == id:
			return e
	return {}


func _boton(raiz: Node, nombre: String) -> Button:
	var hs := raiz.find_children(nombre, "Button", true, false).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())
	return hs[0] if not hs.is_empty() else null


func _correr() -> void:
	Movimiento.forzado = 0
	Tutorial.ruta = "user://preferencias_editor_escenarios.json"
	Tutorial.marcar_visto()
	AlmacenEscenarios.ruta_base = CARPETA
	_limpiar()
	_escena = load("res://game/main.tscn")
	var datos := Datos.cargar_todo()
	_almacen(datos)
	_flujo(datos)
	await _menu_y_partida()
	await _editor(datos)
	await _menu_cabe()
	_limpiar()
	AlmacenEscenarios.ruta_base = ""
	FlujoEscenarios.elegir(null)
	print("test_editor_escenarios: ", "OK" if _fallos == 0 else "%d fallos" % _fallos)
	quit(1 if _fallos > 0 else 0)


func _almacen(datos: Dictionary) -> void:
	var del_juego := AlmacenEscenarios.del_juego()
	_check(del_juego.size() == 7, "el juego trae 7 escenarios (hay %d)" % del_juego.size())
	_check(not del_juego.is_empty() and String(del_juego[0]["id"]) == "chile_2025", "Chile 2025 va primero")
	_check(del_juego.all(func(e: Dictionary) -> bool: return Escenario.errores(e, datos).is_empty()), "los escenarios del juego no tienen errores")
	var base := _del_juego("dos_bloques")
	var c := AlmacenEscenarios.copia(base, "Ana")
	_check(String(c["id"]) != "dos_bloques" and String(c["titulo"]).ends_with("(copia)") and String(c.get("autor", "")) == "Ana" and not c.has("ficcion"), "la copia tiene id, título y autor propios")
	_check(Escenario.errores(c, datos).is_empty(), "la copia de un escenario del juego es válida")
	_check(String(base["id"]) == "dos_bloques", "copiar no toca el original")
	var sin_autor := AlmacenEscenarios.copia(base)
	_check(not sin_autor.has("autor"), "la copia no conserva la firma del juego")
	_check(AlmacenEscenarios.guardar(c, "mios"), "se guarda en «Míos»")
	var mios := AlmacenEscenarios.propios("mios")
	_check(mios.size() == 1 and String(mios[0]["id"]) == String(c["id"]), "«Míos» lista el escenario guardado")
	_check(AlmacenEscenarios.existe(String(c["id"])) and AlmacenEscenarios.existe("chile_2025") and not AlmacenEscenarios.existe("no_existe_xyz"), "existe() ve los del juego y los propios")
	_check(AlmacenEscenarios.id_libre(String(c["id"])) != String(c["id"]), "id_libre no choca con uno guardado")
	# un archivo dañado en la carpeta no rompe la lista
	var f := FileAccess.open(CARPETA.path_join("mios") + "/danado.json", FileAccess.WRITE)
	f.store_string("{no es json")
	f.close()
	_check(AlmacenEscenarios.propios("mios").size() == 1, "un archivo dañado se salta")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CARPETA.path_join("mios") + "/danado.json"))
	# importar: texto válido, repetido (otro id), JSON roto y escenario inseguro
	var txt := AlmacenEscenarios.texto(_del_juego("sin_el_centro"))
	var r := AlmacenEscenarios.importar(txt, datos)
	_check(bool(r["ok"]) and AlmacenEscenarios.propios("importados").size() == 1, "importa un escenario válido")
	_check(String(r["escenario"]["id"]) != "sin_el_centro", "un id que ya existe se cambia al importar")
	var r2 := AlmacenEscenarios.importar("  " + txt + "\n", datos)
	_check(bool(r2["ok"]) and AlmacenEscenarios.propios("importados").size() == 2 and String(r2["escenario"]["id"]) != String(r["escenario"]["id"]), "importar dos veces deja dos escenarios con ids distintos")
	var malo := AlmacenEscenarios.importar("hola", datos)
	_check(not bool(malo["ok"]) and not (malo["errores"] as Array).is_empty(), "un texto que no es JSON se rechaza con un motivo")
	var inseguro := _del_juego("dos_bloques").duplicate(true)
	inseguro["partidos"] = {"cambiar": {"no_existe": {"nombre": "X"}}}
	var ri := AlmacenEscenarios.importar(AlmacenEscenarios.texto(inseguro), datos)
	_check(not bool(ri["ok"]) and AlmacenEscenarios.propios("importados").size() == 2, "un escenario con errores no se importa")
	AlmacenEscenarios.borrar(String(c["id"]), "mios")
	_check(AlmacenEscenarios.propios("mios").is_empty(), "borrar quita el escenario")
	_check(AlmacenEscenarios.desde_texto(AlmacenEscenarios.texto(c)) == JSON.parse_string(JSON.stringify(c)), "el texto exportado se vuelve a leer igual")


func _flujo(datos: Dictionary) -> void:
	FlujoEscenarios.elegir(null)
	_check(is_same(FlujoEscenarios.datos(datos), datos), "sin escenario los datos son los mismos")
	var p := {"nombre": "X"}
	_check(not FlujoEscenarios.al_iniciar(p).has("escenario"), "sin escenario el partido no cambia")
	FlujoEscenarios.elegir({})
	_check(FlujoEscenarios.elegido == null, "un escenario vacío equivale a ninguno")
	FlujoEscenarios.elegir(_del_juego("congreso_fragmentado"))
	var d := FlujoEscenarios.datos(datos)
	_check((d["coalicion"] as Array).size() == 19, "con escenario la afiliación ve sus 19 partidos")
	_check(is_same(FlujoEscenarios.datos(datos), d), "los datos del escenario se calculan una vez")
	_check((datos["coalicion"] as Array).size() == 15, "los datos del juego no cambian")
	var con := FlujoEscenarios.al_iniciar(p)
	_check(String(con.get("escenario", {}).get("id", "")) == "congreso_fragmentado" and not p.has("escenario"), "el partido lleva el escenario (copia)")
	FlujoEscenarios.elegir(null)


func _menu_y_partida() -> void:
	var main: Node = _escena.instantiate()
	root.add_child(main)
	await _cuadros(2)
	var b := _boton(main._pantalla, "Escenarios")
	_check(b != null, "el menú tiene el botón Escenarios")
	if b == null:
		main.queue_free()
		return
	b.pressed.emit()
	await _cuadros(2)
	_check(main._pantalla is PantallaEscenarios, "Escenarios abre la lista")
	var lista := main._pantalla as PantallaEscenarios
	_check(lista.find_children("Escenario_*", "PanelContainer", true, false).size() == 7, "la pestaña Del juego muestra los 7")
	main.atras()
	await _cuadros(2)
	_check(main._pantalla is PantallaMenu, "Atrás desde la lista vuelve al menú")
	FlujoEscenarios.abrir(main)
	await _cuadros(2)
	var tarjeta: Node = main._pantalla.find_children("Escenario_congreso_fragmentado", "PanelContainer", true, false)[0]
	_boton(tarjeta, "Jugar").pressed.emit()
	await _cuadros(2)
	_check(main._pantalla is PantallaAfiliacion and ((main._pantalla as PantallaAfiliacion).datos["coalicion"] as Array).size() == 19, "Jugar lleva a la afiliación con los partidos del escenario")
	var resp: Array[Dictionary] = []
	for q in main.datos["ideologia"]["preguntas"]:
		resp.append(q["opciones"][1])
	var part := GeneradorPartido.construir_partido_afiliado("propio", {}, "Partido de Prueba", "PDP", "metropolitana", resp, main.datos["ideologia"], main.datos["leyes"]["afiliacion"])
	GeneradorPartido.aplicar_habilidad(part, String(main.datos["leyes"]["habilidades"]["defecto"]), String(main.datos["leyes"]["habilidades"]["colores"][0]), main.datos["leyes"]["habilidades"])
	main._iniciar_campana(part, true)
	await _cuadros(2)
	_check(main.motor != null and main.motor.coalicion.partidos.size() == 19, "la partida se juega con los partidos del escenario")
	var g: Variant = Datos.leer_json(main.RUTA_GUARDADO)
	_check(g is Dictionary and String(g["partido"].get("escenario", {}).get("id", "")) == "congreso_fragmentado", "el guardado lleva el escenario")
	var ultima: Variant = Datos.leer_json(main.RUTA_ULTIMA)
	_check(ultima is Dictionary and (ultima as Dictionary).has("escenario"), "«como la última vez» repite el escenario")
	main.mostrar_menu()
	await _cuadros(2)
	_check(FlujoEscenarios.elegido == null, "volver al menú quita el escenario elegido")
	main.continuar_guardado()
	await _cuadros(2)
	_check(main.motor != null and main.motor.coalicion.partidos.size() == 19, "continuar la partida conserva el escenario")
	main.mostrar_menu()
	await _cuadros(1)
	for r in [main.RUTA_GUARDADO, main.RUTA_RESPALDO, main.RUTA_CACHE, main.RUTA_ULTIMA]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(r))
	main.queue_free()
	await _cuadros(2)


func _editor(datos: Dictionary) -> void:
	var main: Node = _escena.instantiate()
	root.add_child(main)
	await _cuadros(2)
	var esc := AlmacenEscenarios.copia(_del_juego("chile_2025"))
	FlujoEscenarios.abrir_editor(main, esc, "nuevo")
	await _cuadros(2)
	var ed := main._pantalla as PantallaEditorEscenario
	_check(ed != null, "abre el editor")
	if ed == null:
		main.queue_free()
		return
	ed.poner_partido("laborismo_austral", "nombre", "Partido del Puerto")
	_check(String(ed.escenario["partidos"]["cambiar"]["laborismo_austral"]["nombre"]) == "Partido del Puerto", "cambiar el nombre queda en partidos.cambiar")
	ed.poner_partido("laborismo_austral", "nombre", String(datos["coalicion"][0]["nombre"]))
	_check(not (ed.escenario["partidos"].get("cambiar", {}).get("laborismo_austral", {}) as Dictionary).has("nombre"), "volver al valor original no deja nada en el archivo")
	var limpio := AlmacenEscenarios.copia(_del_juego("chile_2025"))
	limpio["partidos"] = {}
	FlujoEscenarios.abrir_editor(main, limpio, "nuevo")
	await _cuadros(1)
	var ed2 := main._pantalla as PantallaEditorEscenario
	ed2.poner_partido("liga_laica", "escanos_senado", int(ed2.valor("liga_laica", "escanos_senado")) + 1)
	ed2.poner_partido("liga_laica", "escanos_senado", int(ed2.valor("liga_laica", "escanos_senado")) - 1)
	_check(not (ed2.escenario["partidos"] as Dictionary).has("cambiar"), "sin cambios reales la sección «cambiar» desaparece")
	FlujoEscenarios.abrir_editor(main, esc, "nuevo")
	await _cuadros(1)
	ed = main._pantalla as PantallaEditorEscenario
	ed.partido_abierto = "laborismo_austral"
	ed.ir("partidos")
	await _cuadros(1)
	var antes := int(ed.valor("laborismo_austral", "escanos_camara"))
	_boton(ed.find_children("Contador_escanos_camara", "HBoxContainer", true, false)[0], "Mas").pressed.emit()
	_check(int(ed.valor("laborismo_austral", "escanos_camara")) == antes + 1, "el botón + suma un diputado")
	_boton(ed, "Color_27AE60").pressed.emit()
	await _cuadros(1)
	_check(String(ed.valor("laborismo_austral", "color")) == "#27AE60", "elegir un color lo guarda")
	_check(ed.sucio, "hay cambios sin guardar")
	ed.volver()
	_check(ed.partido_abierto == "" and main._pantalla == ed, "Atrás en el formulario vuelve a la lista de partidos")
	ed.poner_ministro("min_interior", "alias", "La Ministra Nueva")
	_check(String(ed.escenario["ministros"]["min_interior"]["alias"]) == "La Ministra Nueva", "el alias del ministro queda en el escenario")
	ed.poner_ministro("min_interior", "alias", "")
	_check(not ed.escenario.has("ministros"), "un alias vacío vuelve al del juego")
	ed.poner_ministro("min_interior", "partido", "laborismo_austral")
	ed.ir("gabinete")
	await _cuadros(1)
	_check(not ed.find_children("Ministro_min_interior", "PanelContainer", true, false).is_empty(), "el gabinete muestra los ministros del ministerio elegido")
	ed.poner_partido("laborismo_austral", "sigla", "X")
	ed.ir("revisar")
	await _cuadros(1)
	_check(not ed.errores().is_empty() and _boton(ed, "GuardarJugar").disabled, "con una sigla inválida no se puede jugar")
	ed.poner_partido("laborismo_austral", "sigla", "MPU")
	ed.ir("revisar")
	await _cuadros(1)
	_check(ed.errores().is_empty() and not _boton(ed, "GuardarJugar").disabled, "corregido, se puede jugar")
	ed.volver()
	_check(main._pantalla == ed and ed._aviso.visible, "con cambios sin guardar el primer Atrás avisa")
	_boton(ed, "Guardar").pressed.emit()
	_check(not ed.sucio and AlmacenEscenarios.propios("mios").size() == 1, "Guardar lo deja en «Míos»")
	var guardado: Dictionary = AlmacenEscenarios.propios("mios")[0]
	_check(String(guardado["partidos"]["cambiar"]["laborismo_austral"]["sigla"]) == "MPU" and String(guardado["ministros"]["min_interior"]["partido"]) == "laborismo_austral", "el archivo guardado trae los cambios")
	_check(Escenario.errores(guardado, datos).is_empty(), "el escenario guardado es válido")
	_boton(ed, "GuardarJugar").pressed.emit()
	await _cuadros(2)
	_check(main._pantalla is PantallaAfiliacion and String(FlujoEscenarios.elegido.get("id", "")) == String(guardado["id"]), "Guardar y jugar sigue a la afiliación con el escenario")
	# un escenario propio se edita en su lugar; volver sin cambios regresa a la lista
	FlujoEscenarios.abrir(main)
	await _cuadros(2)
	(main._pantalla as PantallaEscenarios)._ir("mios")
	await _cuadros(1)
	_boton(main._pantalla, "Editar").pressed.emit()
	await _cuadros(2)
	_check(main._pantalla is PantallaEditorEscenario and (main._pantalla as PantallaEditorEscenario).origen == "mios", "Editar abre el escenario propio")
	main.atras()
	await _cuadros(2)
	_check(main._pantalla is PantallaEscenarios, "Atrás sin cambios vuelve a la lista")
	# importar desde la pantalla
	var pe := main._pantalla as PantallaEscenarios
	var r := pe.importar(AlmacenEscenarios.texto(_del_juego("regiones_primero")))
	await _cuadros(1)
	_check(bool(r["ok"]) and PantallaEscenarios.pestana == "importados", "importar muestra la pestaña Importados")
	PantallaEscenarios.pestana = "juego"
	main.mostrar_menu()
	await _cuadros(1)
	main.queue_free()
	await _cuadros(2)


func _menu_cabe() -> void:
	## 360×640 (390×693 lógico) con la letra máxima: el último botón del menú queda dentro del lienzo.
	Ajustes.escala_prueba = 1.5
	root.content_scale_size = Vector2i(390, 693)
	var main: Node = _escena.instantiate()
	root.add_child(main)
	await _cuadros(4)
	var abajo := 0.0
	for n in main._pantalla.find_children("*", "Button", true, false):
		if (n as Control).is_visible_in_tree():
			abajo = maxf(abajo, (n as Control).get_global_rect().end.y)
	_check(abajo <= 693.0, "el menú cabe en 390×693 con letra máxima (último botón en %.0f)" % abajo)
	var b := _boton(main._pantalla, "Escenarios")
	_check(b != null and b.get_global_rect().end.y <= 693.0, "el botón Escenarios queda en pantalla")
	FlujoEscenarios.abrir(main)
	await _cuadros(3)
	var volver := _boton(main._pantalla, "Volver")
	_check(volver != null and volver.get_global_rect().end.y <= 693.0, "la lista de escenarios deja Volver en pantalla")
	Ajustes.escala_prueba = 0.0
	root.content_scale_size = Vector2i(390, 844)
	main.queue_free()
	await _cuadros(2)
