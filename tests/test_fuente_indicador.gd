extends SceneTree
## Fuente en cada indicador (data/indicadores_reales.json, game/componentes/fuente_indicador.gd; dueño, 23-dic-2026: «Las cinco, en orden»).
## Todo indicador del informe económico y de la cabecera trae cifra real, fuente y fecha, en español y en inglés; la ficha se abre al tocar
## la fila y se cierra; el glosario subrayado cita su fuente; y mirar todo eso no cambia la partida.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO FUENTE INDICADOR: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _textos(n: Node) -> String:
	var t := ""
	for l: Label in n.find_children("*", "Label", true, false):
		t += l.text + "\n"
	return t


func _correr() -> void:
	var datos := Datos.cargar_todo()
	var m := AyudaV2.gobierno(datos, 7, [])
	m.terminar_turno()
	var antes := m.estado.calcular_huella()
	var ids: Array[String] = ["aprobacion", "capital", "cohesion", "fiscal"]
	for x in datos["leyes"]["economia"]["indicadores"]:
		ids.append(String(x["id"]))
	for idioma in ["es", "en"]:
		Idioma.aplicar(idioma)
		for id in ids:
			var x := FuenteIndicador.de(id)
			_check(not x.is_empty(), "%s: sin cifra real" % id)
			var l := FuenteIndicador.linea(String(x.get("fuente", "")))
			_check(l.contains("-20"), "%s: la línea de fuente lleva fecha (%s)" % [id, l])
			_check(idioma == "es" or (Idioma.t(String(x["dato"])) != String(x["dato"]) and l.begins_with("Source")), "%s: en inglés" % id)
		for t: Array in GlosarioContextual.TERMINOS:
			if String(t[0]) in ["quórum", "FEES", "TC", "IPC", "royalty"]:
				_check(FuenteIndicador.de_termino(String(t[0])) != "", "glosario %s: con fuente" % t[0])
	Idioma.aplicar("es")
	_check(FuenteIndicador.de_termino("VAN") == "", "un término de uso general no inventa fuente")
	var inf := InformeEconomico.crear(m.economia.informe())
	root.add_child(inf)
	await process_frame
	for id in ids.slice(4):
		_check(inf.find_child("Fila_" + id, true, false) != null, "%s: la fila del informe se puede tocar" % id)
	_check(_textos(inf).contains("262.390"), "el informe cierra con las otras cifras")
	(inf.find_child("Fila_desempleo", true, false).get_node("VerFuente") as Button).pressed.emit()
	await process_frame
	var ficha := root.get_node_or_null("FichaIndicador")
	_check(ficha != null and _textos(ficha).contains("10,0%") and _textos(ficha).contains("En tu partida"), "la ficha muestra tu partida y lo real")
	if ficha != null:
		_check((ficha.find_child("AbrirFuente", true, false) as Button).custom_minimum_size.y >= 44.0, "botón de la fuente táctil")
		(ficha.find_child("Cerrar", true, false) as Button).pressed.emit()
		await process_frame
		await process_frame
		_check(root.get_node_or_null("FichaIndicador") == null, "la ficha se cierra")
	var p := PanelPorQue.crear(m, "aprobacion")
	root.add_child(p)
	await process_frame
	_check(p.find_child("EnLaRealidad", true, false) != null and _textos(p).contains("1.495"), "«¿Por qué pasó esto?» trae el dato real")
	p.free()
	inf.free()
	_check(m.estado.calcular_huella() == antes, "mirar las fuentes no cambia la partida")
	print("TEST FUENTE INDICADOR ", "OK" if _fallos == 0 else "CON %d FALLOS" % _fallos)
	quit(1 if _fallos > 0 else 0)
