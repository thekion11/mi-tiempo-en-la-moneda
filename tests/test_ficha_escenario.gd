extends SceneTree
## Galería (§FD, docs/ESCENARIOS.md): la ficha de un escenario. La versión del juego (FichaEscenario, botón «Copiar ficha») debe dar el mismo
## texto que tools/ficha_escenario.py para los 7 escenarios de muestra (fichas guardadas en tests/datos/fichas/, que el CI revisa con
## `python3 tools/ficha_escenario.py --verificar`). Además: un borrador no tiene ficha, una época se presenta como tal, los campos de la
## Fase 4 aparecen y el botón (en la hoja «Compartir» de cada tarjeta desde R2-editor) mide 44 px y copia la ficha.

var _fallos := 0
const CARPETA := "user://prueba_ficha_escenarios"


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _cuadros(n: int) -> void:
	for i in range(n):
		await process_frame


func _correr() -> void:
	Movimiento.forzado = 0
	var datos := Datos.cargar_todo()
	_iguales_a_python(datos)
	_casos(datos)
	await _boton(datos)
	print("test_ficha_escenario: ", "OK" if _fallos == 0 else "%d fallos" % _fallos)
	quit(1 if _fallos > 0 else 0)


func _iguales_a_python(datos: Dictionary) -> void:
	var muestras := AlmacenEscenarios.del_juego()
	_check(muestras.size() == 7, "hay 7 escenarios de muestra (hay %d)" % muestras.size())
	for e in muestras:
		var ruta := "res://tests/datos/fichas/%s.md" % String(e["id"])
		_check(FileAccess.file_exists(ruta), "falta la ficha guardada %s (python3 tools/ficha_escenario.py --escribir)" % ruta)
		if not FileAccess.file_exists(ruta):
			continue
		var esperada := FileAccess.get_file_as_string(ruta)
		var hecha := FichaEscenario.texto(e, datos)
		_check(hecha == esperada, "la ficha de «%s» es la misma en el juego y en Python\n--- juego\n%s\n--- python\n%s" % [String(e["id"]), hecha, esperada])
		# el Congreso que dice la ficha es el que arma el juego con el escenario
		var sen := 0
		var cam := 0
		for p in Escenario.aplicar(datos, e)["coalicion"]:
			sen += int(p.get("escanos_senado", 0))
			cam += int(p.get("escanos_camara", 0))
		_check(hecha.contains("%d senadores y %d diputados entre los partidos" % [sen, cam]), "«%s»: la ficha suma los escaños del catálogo del escenario (%d y %d)" % [String(e["id"]), sen, cam])
		_check(hecha.contains("- Partidos: %d\n" % (Escenario.aplicar(datos, e)["coalicion"] as Array).size()), "«%s»: cuenta los partidos finales" % String(e["id"]))


func _casos(datos: Dictionary) -> void:
	var base: Dictionary = AlmacenEscenarios.del_juego()[0]
	var borrador := base.duplicate(true)
	borrador["partidos"] = {"cambiar": {"laborismo_austral": {"sigla": "x"}}}
	_check(FichaEscenario.texto(borrador, datos) == "", "un escenario con errores no tiene ficha")
	var fase4 := base.duplicate(true)
	fase4["inicio"] = "gobierno"
	fase4["bancada_propia"] = {"senadores": 6, "diputados": 6}
	var otro := ""
	for mi in datos["ministros"]:
		if String(mi["ministerio"]) == "min_hacienda":
			otro = String(mi["id"])
	fase4["gabinete_sugerido"] = {"min_hacienda": otro}
	fase4["ministros"] = {"min_interior": {"alias": "La Prefecta"}}
	var t := FichaEscenario.texto(fase4, datos)
	_check(t.contains("- Empieza: en el gobierno, semana 1") and t.contains("- Tu bancada: 6 senadores y 6 diputados") and t.contains("- Gabinete sugerido: 1 ministerios")
			and t.contains("- Ministros con cambios: 1"), "la ficha muestra inicio, bancada, gabinete y ministros (%s)" % t)
	fase4.erase("bancada_propia")
	_check(FichaEscenario.texto(fase4, datos).contains("- Tu bancada: sale de la elección parlamentaria"), "sin bancada fija, la elige la elección")
	var paquete := Epoca.cargar("plebiscito_1988")
	var gob := ""
	for g in paquete.get("gobiernos", []):
		gob = String(g.get("id", ""))
		break
	var ep := Epoca.a_escenario(datos, paquete, gob)
	var te := FichaEscenario.texto(ep, datos)
	_check(te.contains("- Tipo: época histórica de Chile") and te.contains("- Quitados: los 15 partidos del juego") and te.contains("- Sin los eventos reales de 2025-2026"),
			"una época se presenta como época, sin listar los 15 partidos quitados (%s)" % te.left(400))
	_check(te.contains("- Eventos propios: %d" % (ep.get("eventos", []) as Array).size()) or not ep.has("eventos"), "la ficha cuenta los eventos propios")
	_check(te.contains("KB\n\nCómo jugarlo: Nueva partida → Escenarios → Importar"), "la ficha termina con el tamaño y cómo jugarlo")


func _boton(datos: Dictionary) -> void:
	AlmacenEscenarios.ruta_base = CARPETA
	var esc := AlmacenEscenarios.copia(AlmacenEscenarios.del_juego()[2], "Ana")
	AlmacenEscenarios.guardar(esc, "mios")
	root.content_scale_size = Vector2i(390, 693)
	var pe := PantallaEscenarios.new()
	pe.datos = datos
	pe.set_anchors_preset(Control.PRESET_FULL_RECT)  # como Main._cambiar
	PantallaEscenarios.pestana = "juego"
	root.add_child(pe)
	await _cuadros(3)
	_check(pe.find_children("CopiarFicha", "Button", true, false).is_empty(), "la tarjeta no lleva «Copiar ficha»: va en la hoja «Compartir» (R2-editor)")
	pe._ir("mios")
	await _cuadros(3)
	var cms := pe.find_children("Compartir", "Button", true, false).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())
	_check(cms.size() == 1, "«Míos» lleva «Compartir»")
	if cms.size() == 1:
		(cms[0] as Button).pressed.emit()
		await _cuadros(2)
	var bs := pe.find_children("CopiarFicha", "Button", true, false).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())
	_check(bs.size() == 1, "«Míos» lleva «Copiar ficha»")
	if bs.size() == 1:
		var b := bs[0] as Button
		_check(b.size.y >= 44.0 and b.size.x >= 120.0 and b.get_global_rect().end.x <= 390.0, "«Copiar ficha» mide 44 px y cabe a 390 px (%s)" % str(b.get_global_rect()))
		var con_portapapeles := DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD)  # headless no tiene portapapeles
		if con_portapapeles:
			DisplayServer.clipboard_set("")
		b.pressed.emit()
		_check(not con_portapapeles or DisplayServer.clipboard_get() == FichaEscenario.texto(esc, datos), "copia la ficha del escenario")
		_check(pe._aviso.visible and pe._aviso.text.begins_with("Ficha copiada"), "avisa que copió la ficha")
	var hoja := pe.find_child("HojaCompartir", false, false)
	if hoja != null:
		hoja.free()
	pe._ir("importados")
	await _cuadros(1)
	_check(pe.find_children("CopiarFicha", "Button", true, false).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion()).is_empty(), "sin importados no hay botones")
	PantallaEscenarios.pestana = "juego"
	pe.queue_free()
	AlmacenEscenarios.borrar(String(esc["id"]), "mios")
	AlmacenEscenarios.ruta_base = ""
	root.content_scale_size = Vector2i(390, 844)
	await _cuadros(2)
