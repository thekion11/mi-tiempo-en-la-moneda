extends SceneTree
## R2-editor (23-dic-2026): pestañas nuevas del editor de escenarios (Época, Eventos, Cartas, Gabinete con sugerido y buscador),
## vista previa y descripción con contador en General, fila de pestañas deslizable con «Revisar (N)» fijo, repartir escaños en
## proporción; código corto (ida y vuelta, con texto alrededor, roto, y uno hecho en Python con zlib), hoja «Compartir» de la lista,
## búsqueda en la lista y en las épocas, ficha con dificultad y duración, y bloques que votan unidos (EscenarioBloques).

var _fallos := 0
const CARPETA := "user://prueba_editor_r2"
## Código corto de un escenario mínimo hecho con Python (zlib.compress + base64), para probar que el juego lee lo que hace otra herramienta.
const CODIGO_PY := "MAM1:eJwlzDEKgDAMQNGrSOZmcO3sAbyBBBsx0CbSRkHEu6u4Pvj/gsVqITeIwG1mpSqGRRqSWkNWzITFlBNBgINrE1OIfQBJb5J42k5fXwrg4nv+PgN344/3AztFIJs="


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


func _limpiar() -> void:
	for origen in ["mios", "importados"]:
		var dir := CARPETA.path_join(origen) + "/"
		if DirAccess.dir_exists_absolute(dir):
			for f in DirAccess.get_files_at(dir):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(dir + f))


func _correr() -> void:
	Movimiento.forzado = 0
	Tutorial.ruta = "user://preferencias_editor_r2.json"
	Tutorial.marcar_visto()
	AlmacenEscenarios.ruta_base = CARPETA
	_limpiar()
	var datos := Datos.cargar_todo()
	_codigo(datos)
	_bloques(datos)
	_ficha(datos)
	_que_cambia()
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await _cuadros(2)
	await _editor(main, datos)
	await _lista(main, datos)
	main.queue_free()
	await _cuadros(2)
	_limpiar()
	AlmacenEscenarios.ruta_base = ""
	FlujoEscenarios.elegir(null)
	print("test_editor_r2: ", "OK" if _fallos == 0 else "%d fallos" % _fallos)
	quit(1 if _fallos > 0 else 0)


func _codigo(datos: Dictionary) -> void:
	for e in AlmacenEscenarios.del_juego():
		var cod := AlmacenEscenarios.codigo(e)
		_check(cod.begins_with(AlmacenEscenarios.PREFIJO_CODIGO), "el código empieza con MAM1:")
		var vuelta: Variant = AlmacenEscenarios.desde_texto(cod)
		_check(vuelta is Dictionary and JSON.stringify(vuelta) == JSON.stringify(e), "ida y vuelta del código: %s" % String(e["id"]))
		_check(cod.length() < FichaEscenario.bytes_texto(e), "el código es más corto que el texto completo: %s (%d frente a %d)" % [String(e["id"]), cod.length(), FichaEscenario.bytes_texto(e)])
	var e := _del_juego("coalicion_siete")
	var cod := AlmacenEscenarios.codigo(e)
	var partido := cod.substr(0, 40) + "\n" + cod.substr(40, 50) + " \n" + cod.substr(90)
	_check(AlmacenEscenarios.desde_texto("Miren mi escenario: " + partido + "\nSaludos.") is Dictionary, "el código se lee con texto antes y después y partido en líneas")
	_check(AlmacenEscenarios.desde_texto(cod.left(cod.length() - 8)) == null, "un código cortado no se lee")
	_check(AlmacenEscenarios.desde_texto("MAM1:@@@@") == null and AlmacenEscenarios.desde_texto("MAM1:") == null, "un código vacío o roto no se lee")
	var py: Variant = AlmacenEscenarios.desde_texto(CODIGO_PY)
	_check(py is Dictionary and String(py.get("id", "")) == "de_python", "el juego lee un código hecho con zlib en Python")
	AlmacenEscenarios.ruta_base = CARPETA
	var r := AlmacenEscenarios.importar(cod, datos)
	_check(bool(r["ok"]) and AlmacenEscenarios.propios("importados").size() == 1, "importar un código lo deja en «Importados»")
	_limpiar()
	# Ítem 69: en Android el selector filtra por MIME; un .json recibido suele llegar como octet-stream o text/plain (o como .txt).
	var fa := CompartirEscenario.filtros_abrir(true)
	_check(fa.size() == 1 and fa[0].begins_with("*.json") and Array(fa[0].get_slice(";", 2).split(",")) == ["application/json", "text/plain", "application/octet-stream"],
		"Android: al abrir se aceptan también text/plain y octet-stream (%s)" % str(fa))
	_check(CompartirEscenario.filtros_abrir(false) == PackedStringArray([CompartirEscenario.FILTRO]), "escritorio: el filtro de abrir no cambia")
	var txt := "user://escenario_recibido.txt"
	var f := FileAccess.open(txt, FileAccess.WRITE)
	f.store_string("Te mando mi escenario:\n" + cod + "\n")
	f.close()
	_check(AlmacenEscenarios.desde_texto(CompartirEscenario.leer(txt)) is Dictionary, "un .txt recibido con el código se lee como escenario")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(txt))


func _bloques(datos: Dictionary) -> void:
	var cat := Escenario.catalogo_partidos(datos, _del_juego("coalicion_siete"))
	var b := EscenarioBloques.bloques(cat)
	_check(b.has("Coalición de los Siete") and (b["Coalición de los Siete"] as Array).size() == 7, "la Coalición de siete es un bloque de 7: %s" % str(b))
	_check(not EscenarioBloques.hay(datos["coalicion"]), "el juego sin escenario no tiene bloques")
	_check(not EscenarioBloques.hay(Escenario.catalogo_partidos(datos, _del_juego("congreso_fragmentado"))), "el Congreso fragmentado no tiene bloques")
	var partidos := {}
	for p in cat:
		partidos[String(p["id"])] = p
	var coal := {"laborismo_austral": {"satisfaccion": 80.0}, "liga_laica": {"satisfaccion": 30.0}, "frente_obrero_popular": {"satisfaccion": 60.0}}
	var f := EscenarioBloques.factores(partidos, coal, [])
	_check(is_equal_approx(float(f["laborismo_austral"]), 0.3) and is_equal_approx(float(f["horizonte_comun"]), 0.3), "el bloque vota con el ánimo del socio más descontento, también los que no están en la coalición")
	_check(is_equal_approx(float(f["frente_obrero_popular"]), 0.6) and not f.has("gremio_solidario"), "un aliado fuera del bloque vota con su ánimo y los demás no votan")
	_check(EscenarioBloques.factores(partidos, {}, []).is_empty(), "sin aliados no vota nadie")
	var epoca := Epoca.cargar("transicion_1990_hoy")
	var gobs: Array = epoca.get("gobiernos", [])
	if not gobs.is_empty():
		var ep := Epoca.a_escenario(datos, epoca, String(gobs[0]["id"]))
		_check(not EscenarioBloques.hay(Escenario.catalogo_partidos(datos, ep)), "las épocas no usan bloques unidos")


func _que_cambia() -> void:
	_check(HojaInicio.que_cambia(_del_juego("chile_2025")) == "", "Chile 2025 no cambia nada de eso")
	_check(HojaInicio.que_cambia(_del_juego("presidente_sin_mayoria")).contains("18"), "la hoja dice la bancada de la muestra")
	var e := {"formato": "escenario-mis-anos-en-la-moneda", "version": 1, "id": "x_prueba", "titulo": "X", "sin_congreso": true,
		"economia": {"indicadores": {"inflacion": {"inicial": 20.0, "media": 20.0}}}, "calendario": {"inicio_mandato": "1973-09-11"}}
	var t := HojaInicio.que_cambia(e)
	_check(t.begins_with("Sin Congreso") and t.contains("20") and t.contains("11 de septiembre de 1973") and not t.contains("1973-09-11"), "qué cambia en una época: %s" % t)


func _ficha(datos: Dictionary) -> void:
	var t := FichaEscenario.texto(_del_juego("presidente_sin_mayoria"), datos)
	_check(t.contains("- Dificultad") and t.contains("- Duración: 208 semanas de gobierno"), "la ficha dice dificultad y duración")
	var c := AlmacenEscenarios.copia(_del_juego("presidente_sin_mayoria"))
	_check(FichaEscenario.texto(c, datos).contains("- Dificultad estimada: normal"), "una copia sin medir se estima con sus datos: %s" % FichaEscenario.texto(c, datos).split("\n")[5])
	c["bancada_propia"] = {"senadores": 5, "diputados": 14}  # bajo el 15 % del Congreso
	_check(FichaEscenario.texto(c, datos).contains("- Dificultad estimada: muy difícil") or FichaEscenario.texto(c, datos).contains("- Dificultad estimada: difícil"),
		"una copia con bancada muy chica se estima difícil: %s" % FichaEscenario.texto(c, datos).split("\n")[5])
	var vp := FichaEscenario.vista_previa(c, datos)
	_check(vp.contains("Dificultad estimada") and vp.contains("%d eventos propios" % (c["eventos"] as Array).size()), "la vista previa resume el escenario: %s" % vp)
	var mal := c.duplicate(true)
	mal["titulo"] = ""
	_check(FichaEscenario.vista_previa(mal, datos) != "", "la vista previa sale aunque el escenario tenga errores")


func _editor(main: Node, datos: Dictionary) -> void:
	var esc := AlmacenEscenarios.copia(_del_juego("chile_2025"))
	FlujoEscenarios.abrir_editor(main, esc, "nuevo")
	await _cuadros(2)
	var ed := main._pantalla as PantallaEditorEscenario
	_check(ed._fichas.get_child_count() == 8 and ed._fichas.get_parent() is ScrollContainer, "ocho pestañas en una fila deslizable")
	_check(_boton(ed, "RevisarFijo") != null and _boton(ed, "RevisarFijo").text.contains("(0)"), "«Revisar (0)» fijo abajo: %s" % (_boton(ed, "RevisarFijo").text if _boton(ed, "RevisarFijo") else ""))
	_check(not ed.find_children("VistaPrevia", "PanelContainer", true, false).is_empty(), "General muestra la vista previa de la ficha")
	var desc: TextEdit = ed.find_children("Campo_descripcion", "TextEdit", true, false)[0]
	desc.text = "Una línea\ncon salto " + "x".repeat(400)
	desc.text_changed.emit()
	_check(String(ed.escenario["descripcion"]).length() == 280 and not String(ed.escenario["descripcion"]).contains("\n"), "la descripción se topa en 280 y sin saltos de línea")
	_check((ed.find_children("Campo_descripcion_Cuenta", "Label", true, false)[0] as Label).text.contains("280"), "el contador muestra los caracteres")
	ed.escenario["titulo"] = ""
	ed.contar()
	_check(_boton(ed, "RevisarFijo").text.contains("(1)"), "«Revisar (N)» cuenta los errores")
	ed.escenario["titulo"] = "Prueba R2"
	# Época
	ed.ir("epoca")
	await _cuadros(1)
	(ed.find_children("CalendarioPropio", "CheckButton", true, false)[0] as CheckButton).toggled.emit(true)
	await _cuadros(1)
	_check(String(ed.escenario["calendario"]["inicio_mandato"]) == EditorEpoca.FECHA_EJEMPLO, "la casilla pone la fecha del mandato")
	EditorEpoca.poner_congreso(ed.escenario, "propio", 38, 120)
	_check(ed.escenario["congreso"] == {"senadores": 38, "diputados": 120}, "cámaras de otro tamaño")
	EditorEpoca.poner_congreso(ed.escenario, "sin", 0, 0)
	_check(ed.escenario.get("sin_congreso") == true and not ed.escenario.has("congreso"), "sin Congreso")
	EditorEpoca.poner_congreso(ed.escenario, "hoy", 0, 0)
	ed.ir("epoca")
	await _cuadros(1)
	(ed.find_children("InflacionPropia", "CheckButton", true, false)[0] as CheckButton).toggled.emit(true)
	await _cuadros(1)
	var mas: Button = ed.find_children("Inflacion_media", "HBoxContainer", true, false)[0].get_node("Mas")
	for i in 4:
		mas.pressed.emit()
	(ed.find_children("Informe", "CheckButton", true, false)[0] as CheckButton).toggled.emit(false)
	(ed.find_children("JugadorFijo", "CheckButton", true, false)[0] as CheckButton).toggled.emit(true)
	await _cuadros(1)
	(ed.find_children("Jugador_nombre", "LineEdit", true, false)[0] as LineEdit).text_changed.emit("Ana Prueba")
	(ed.find_children("RivalFijo", "CheckButton", true, false)[0] as CheckButton).toggled.emit(true)
	await _cuadros(1)
	var hist: TextEdit = ed.find_children("HistoriaSiguiente", "TextEdit", true, false)[0]
	hist.text = "Después vino otra historia."
	hist.text_changed.emit()
	var inf: Dictionary = ed.escenario["economia"]["indicadores"]["inflacion"]
	_check(ed.escenario["economia"]["informe"] == false and float(inf["media"]) > 3.0, "economía: inflación media y sin informe: %s" % str(ed.escenario["economia"]))
	_check(String(ed.escenario["jugador"]["nombre"]) == "Ana Prueba" and ed.escenario.has("rival") and ed.escenario.has("historia_siguiente"), "jugador, rival e historia en el escenario")
	_check(Escenario.errores(ed.escenario, datos).is_empty(), "la pestaña Época deja un escenario válido: %s" % str(Escenario.errores(ed.escenario, datos).slice(0, 3)))
	# Eventos
	ed.ir("eventos")
	await _cuadros(1)
	_boton(ed, "AgregarEvento").pressed.emit()
	await _cuadros(1)
	_check(ed.item_abierto == 0 and not ed.find_children("Evento_titulo", "LineEdit", true, false).is_empty(), "agregar abre el formulario del evento")
	_boton(ed, "AgregarOpcion").pressed.emit()
	await _cuadros(1)
	var ev: Dictionary = ed.escenario["eventos"][0]
	_check((ev["opciones"] as Array).size() == 3, "el evento tiene 3 opciones")
	var sem: Button = ed.find_children("Evento_semana", "HBoxContainer", true, false)[0].get_node("Mas")
	sem.pressed.emit()
	_check(int(ev["dia_objetivo"]) == 71, "la semana mueve el día del evento: %d" % int(ev["dia_objetivo"]))
	var md: Button = ed.find_children("Delta_0", "HBoxContainer", true, false)[0].get_node("Menos")
	for i in 20:
		md.pressed.emit()
	_check(float(ev["opciones"][0]["efectos"][0]["delta"]) == -float(Escenario.reglas(datos)["max_delta_evento"]), "el efecto se topa en el máximo de las reglas")
	_check(Escenario.errores(ed.escenario, datos).is_empty(), "el evento armado es válido: %s" % str(Escenario.errores(ed.escenario, datos).slice(0, 3)))
	ed.volver()
	await _cuadros(1)
	_check(ed.item_abierto == -1 and _boton(ed, "Evento_0") != null, "Atrás vuelve a la lista de eventos")
	# Cartas
	ed.ir("cartas")
	await _cuadros(1)
	_boton(ed, "AgregarCarta").pressed.emit()
	await _cuadros(1)
	var ca: Dictionary = ed.escenario["cartas"][0]
	var mc: Button = ed.find_children("Delta_0", "HBoxContainer", true, false)[0].get_node("Mas")
	for i in 40:
		mc.pressed.emit()
	var tope := EditorCartas.tope(ed, int(ca["costo_pa"]), EditorEfectos.valor_de(ca["efectos"][0]))
	_check(tope > 0.0 and is_equal_approx(float(ca["efectos"][0]["delta"]), tope), "el efecto de la carta se topa en la cota del juego (%s)" % str(tope))
	_check(Escenario.errores(ed.escenario, datos).is_empty(), "la carta armada es válida: %s" % str(Escenario.errores(ed.escenario, datos).slice(0, 3)))
	# Gabinete
	ed.ir("gabinete")
	await _cuadros(1)
	EditorGabinete.poner_sugerido(ed.escenario, "min_hacienda", "min_hacienda_b")
	_check(String(ed.escenario["gabinete_sugerido"]["min_hacienda"]) == "min_hacienda_b", "ministro sugerido")
	var busca: LineEdit = ed.find_children("BuscarMinisterio", "LineEdit", true, false)[0]
	busca.text_changed.emit("haciend")
	await _cuadros(1)
	_check(_boton(ed, "Cartera_min_hacienda") != null and _boton(ed, "Cartera_min_interior") == null, "el buscador filtra las carteras")
	busca.text_changed.emit("")
	EditorGabinete.poner_sugerido(ed.escenario, "min_hacienda", "")
	_check(not ed.escenario.has("gabinete_sugerido"), "sin sugeridos, el campo sale del escenario")
	# Partidos: repartir
	ed.escenario["inicio"] = "gobierno"
	ed.escenario["bancada_propia"] = {"senadores": 10, "diputados": 30}
	EditorPartidos.repartir(ed)
	var cu := EditorCongreso.cuentas(ed)
	_check(int(cu[0]["partidos"]) == 40 and int(cu[1]["partidos"]) == 125, "repartir llena lo que deja la bancada: %s" % str(cu))
	_check(Escenario.errores(ed.escenario, datos).is_empty(), "tras repartir el escenario es válido")
	for p in ["general", "epoca", "partidos", "congreso", "gabinete", "eventos", "cartas", "revisar"]:
		ed.ir(p)
		await _cuadros(1)
	var dr := ed.find_children("DificultadRevisar", "Label", true, false)
	_check(not dr.is_empty() and (dr[0] as Label).text.contains("Dificultad estimada") and (dr[0] as Label).text.contains("semanas"), "Revisar dice la dificultad estimada y la duración")
	ed.sucio = false
	main.mostrar_menu()
	await _cuadros(1)


func _lista(main: Node, datos: Dictionary) -> void:
	FlujoEscenarios.abrir(main)
	await _cuadros(2)
	var pe := main._pantalla as PantallaEscenarios
	pe._ir("juego")
	await _cuadros(1)
	var resumen := pe.find_children("Resumen", "Label", true, false)
	_check(not resumen.is_empty() and (resumen[0] as Label).text.contains("semanas"), "la tarjeta dice dificultad y semanas")
	PantallaEscenarios.busqueda = "region"
	pe._ir("juego")
	await _cuadros(1)
	var tarjetas := pe.find_children("Escenario_*", "PanelContainer", true, false).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())
	_check(tarjetas.size() == 1 and String(tarjetas[0].name) == "Escenario_regiones_primero", "la búsqueda sin tildes encuentra «Regiones primero»")
	PantallaEscenarios.busqueda = ""
	pe._ir("juego")
	await _cuadros(1)
	_boton(pe, "Compartir").pressed.emit()
	await _cuadros(1)
	var hoja := pe.find_child("HojaCompartir", false, false)
	_check(hoja != null and _boton(hoja, "CopiarCodigo") != null and _boton(hoja, "CopiarFicha") != null and _boton(hoja, "Borrar") == null, "la hoja Compartir trae código, ficha y no borra los del juego")
	if hoja != null:
		_boton(hoja, "CopiarCodigo").pressed.emit()
		_check(AlmacenEscenarios.desde_texto(DisplayServer.clipboard_get()) is Dictionary or DisplayServer.get_name() == "headless", "el código copiado se vuelve a leer")
		hoja.free()
	_check(ListaEpocas.coincide({"desde": "1970-11-03", "hasta": "1973-09-11", "gobernante": "Salvador Allende"}, "allende", ""), "buscar por nombre sin mayúsculas")
	_check(ListaEpocas.coincide({"desde": "1970-11-03", "hasta": "1973-09-11", "gobernante": "X"}, "1972", ""), "buscar por un año del periodo")
	_check(ListaEpocas.coincide({"desde": "1970-11-03", "hasta": "1973-09-11", "gobernante": "X"}, "", "1970") and not ListaEpocas.coincide({"desde": "1970-11-03", "hasta": "1973-09-11", "gobernante": "X"}, "", "1980"), "filtro por década")
	_check(ListaEpocas.coincide({"desde": "1598-01-01", "hasta": "1601-01-01", "gobernante": "X"}, "", "1500"), "filtro por siglo antes de 1810")
	_check(ListaEpocas.duracion_real("1924-09-11", "1924-09-19") == "duró 8 días" and ListaEpocas.duracion_real("1990-03-11", "1994-03-11") == "duró 4 años", "duración real del gobierno")
	ListaEpocas.abierta = ""
	ListaEpocas.decada = "1970"
	pe._ir("epocas")
	await _cuadros(1)
	var gobs := pe.find_children("Gobierno_*", "PanelContainer", true, false).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())
	_check(not gobs.is_empty() and gobs.size() < 10, "la década de 1970 muestra solo sus gobiernos (%d)" % gobs.size())
	if not gobs.is_empty():
		var modos := (gobs[0] as Node).find_children("Modos", "Label", true, false)
		_check(not modos.is_empty() and (modos[0] as Label).text.contains("ificultad medida"), "la tarjeta del gobierno dice su dificultad medida")
		_boton(gobs[0], "Compartir").pressed.emit()
		await _cuadros(1)
		var hg := pe.find_child("HojaCompartir", false, false)
		_check(hg != null and _boton(hg, "CopiarFicha") != null and not _boton(hg, "CopiarFicha").disabled, "un gobierno de las épocas se comparte con código y ficha")
		if hg != null:
			hg.free()
		var gid := String(gobs[0].name).trim_prefix("Gobierno_")
		var esc := Epoca.a_escenario(datos, Epoca.epoca_de(gid), gid)
		var cod := AlmacenEscenarios.codigo(esc)
		var vuelta: Variant = AlmacenEscenarios.desde_texto(cod)
		_check(vuelta is Dictionary and JSON.stringify(vuelta) == JSON.stringify(JSON.parse_string(JSON.stringify(esc))) and cod.length() * 3 < FichaEscenario.bytes_texto(esc),
			"el código de un gobierno de época vuelve igual y pesa menos de un tercio del texto (%d frente a %d)" % [cod.length(), FichaEscenario.bytes_texto(esc)])
	ListaEpocas.decada = ""
	main.mostrar_menu()
	await _cuadros(1)
