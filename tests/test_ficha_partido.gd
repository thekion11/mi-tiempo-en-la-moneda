extends SceneTree
## §R11: ficha de partidos en la afiliación. Al tocar un partido de la lista se ve qué ofrece (bancada, maquinaria, base regional) y qué
## pide (ministerios, temas, su parte en la campaña), con el rótulo de cifras ilustrativas; «Entrar» sigue a «Tu personaje» con ese
## partido y «Volver a la lista» regresa. En 360×640 con la letra máxima todo cabe sin desbordar el ancho.

var _fallos := 0
var _elegida: Array = []


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO FICHA PARTIDO: ", msg)


func _cuadros(n: int) -> void:
	for _i in range(n):
		await process_frame


func _init() -> void:
	var datos := Datos.cargar_todo()
	# 1) Las líneas de la ficha salen de los datos del partido.
	for p in datos["coalicion"]:
		var l := FichaPartido.lineas(p, datos)
		_check((l["ofrece"] as Array).size() >= 3 and (l["pide"] as Array).size() >= 2, "%s: la ficha dice qué ofrece y qué pide" % p["id"])
		var todo := " ".join(l["ofrece"]) + " ".join(l["pide"])
		_check(todo.contains(str(int(p["escanos_senado"]))) and todo.contains(String(Datos.por_id(datos["regiones"], String(p["region_fuerte"]))["nombre"])), "%s: bancada y base regional en la ficha" % p["id"])
		_check(not todo.contains("min_") and not todo.contains("{"), "%s: sin ids sueltos ni marcas" % p["id"])
		_check(String(l["rotulo"]).contains("ilustrativas"), "%s: rótulo de cifras ilustrativas" % p["id"])
	# 2) En pantalla: lista → ficha → entrar, y volver a la lista.
	root.content_scale_size = Vector2i(360, 640)
	Ajustes.tamano_letra = 3  # letra máxima
	var a := PantallaAfiliacion.new()
	a.datos = datos
	a.size = Vector2(360, 640)
	a.elegida.connect(func(k: String, b: Dictionary) -> void: _elegida = [k, b])
	root.add_child(a)
	await _cuadros(2)
	a._elegir("existente")
	await _cuadros(2)
	var primero: Dictionary = datos["coalicion"][0]
	var bs := a.find_children("Partido_%s" % primero["id"], "Button", true, false)
	_check(bs.size() == 1, "la lista tiene el botón del partido")
	if bs.size() == 1:
		(bs[0] as Button).pressed.emit()
	await _cuadros(3)
	var fichas := a.find_children("FichaPartido", "", true, false)
	_check(fichas.size() == 1, "tocar el partido abre su ficha")
	_check(_elegida.is_empty(), "abrir la ficha no elige todavía")
	var entrar := a.find_children("EntrarPartido", "Button", true, false)
	var volver := a.find_children("VolverLista", "Button", true, false)
	_check(entrar.size() == 1 and volver.size() == 1, "la ficha trae «Entrar» y «Volver a la lista»")
	for b in a.find_children("*", "Button", true, false):
		if (b as Control).is_visible_in_tree():
			_check((b as Button).custom_minimum_size.y >= 44.0, "botón de 44 px o más: %s" % (b as Button).text)
			_check((b as Control).get_global_rect().end.x <= 360.5, "el botón cabe en 360 px: %s" % (b as Button).text)
	if volver.size() == 1:
		(volver[0] as Button).pressed.emit()
		await _cuadros(2)
		_check(a.find_children("FichaPartido", "", true, false).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion()).is_empty() and not a.find_children("Partido_*", "Button", true, false).is_empty(), "«Volver a la lista» regresa a la lista")
	bs = a.find_children("Partido_%s" % primero["id"], "Button", true, false).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())
	if bs.size() == 1:
		(bs[0] as Button).pressed.emit()
		await _cuadros(2)
		entrar = a.find_children("EntrarPartido", "Button", true, false).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())
		if entrar.size() == 1:
			(entrar[0] as Button).pressed.emit()
			await _cuadros(2)
			for pp in a.find_children("*", "", true, false):
				if pp is PasoPersonaje and not pp.is_queued_for_deletion():
					(pp as PasoPersonaje).listo.emit({})
			await _cuadros(1)
			_check(_elegida.size() == 2 and _elegida[0] == "existente" and String((_elegida[1] as Dictionary).get("id", "")) == String(primero["id"]), "«Entrar» elige ese partido (tras «Tu personaje»)")
	a.queue_free()
	print("FICHA PARTIDO: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)
