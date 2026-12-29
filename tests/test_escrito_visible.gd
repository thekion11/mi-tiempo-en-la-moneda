extends SceneTree
## Cosas escritas que no se veían (registro n.º 54 a 57): premios visuales por logros, el hecho real detrás de cada crisis, la versión de la
## reforma de reelección en su carta y «Control del gasto» sin promesas que nadie cumple.

var _fallos := 0


func _init() -> void:
	_c.call_deferred()


func _check(ok: bool, que: String) -> void:
	if not ok:
		_fallos += 1
		print("FALLO ESCRITO: ", que)


func _c() -> void:
	var datos := Datos.cargar_todo()
	Coleccion.prefijo = "user://escrito_"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Coleccion.ruta()))
	PremiosVisuales.olvidar()
	await _premios(datos)
	await _crisis(datos)
	await _version(datos)
	_check(PremiosVisuales.recien(2, 3) == ["Marco dorado"] and PremiosVisuales.recien(3, 7).is_empty() and PremiosVisuales.recien(0, 15).size() == 3, "se sabe qué premios se acaban de ganar")
	_check(Coleccion.texto_nuevos({"finales": [], "logros": ["x"], "premios": ["Marco dorado"]}, "").contains("Marco dorado"), "y la pantalla final lo dice")
	for n in datos["leyes"]["puntos_habilidad"]["nodos"].values():
		_check(not (n.get("mods", {}) as Dictionary).has("costo_subsidios"), "nadie promete abaratar subsidios")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Coleccion.ruta()))
	Idioma.aplicar("es")
	print("ESCRITO %s" % ("OK" if _fallos == 0 else ": %d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)


func _cuadros(n: int = 4) -> void:
	for i in n:
		await process_frame


func _premios(datos: Dictionary) -> void:
	var l := PremiosVisuales.lista()
	var viejos: Array = datos["leyes"]["recompensa_video"]["cosmeticos"].map(func(c: Dictionary) -> String: return String(c["id"]))
	_check(l.map(func(p: Dictionary) -> String: return String(p["id"])) == viejos, "son los tres que ya estaban escritos")
	_check(PremiosVisuales.puestos().is_empty() and not l.any(func(p: Dictionary) -> bool: return p["ganado"]), "sin logros no hay premios")
	for n in [1, 2, 3, 8, 15]:
		var ids: Array = range(n).map(func(i: int) -> String: return "logro_%d" % i)
		Coleccion.registrar("", ids)
		var ganados := PremiosVisuales.lista().filter(func(p: Dictionary) -> bool: return p["ganado"]).size()
		_check(ganados == {1: 0, 2: 0, 3: 1, 8: 2, 15: 3}[n] and PremiosVisuales.puestos().size() == ganados, "con %d logros hay %d premios" % [n, ganados])
	PremiosVisuales.poner("marco_dorado", false)
	_check(not PremiosVisuales.puestos().has("marco_dorado") and PremiosVisuales.lista()[0]["ganado"], "se puede quitar uno sin perderlo")
	Coleccion.registrar("estadista", [])
	_check(not PremiosVisuales.puestos().has("marco_dorado"), "y sigue quitado tras otra partida")
	for idioma in ["es", "en"]:
		Idioma.aplicar(idioma)
		for ancho in [360, 390]:
			root.size = Vector2i(ancho, 780)
			root.content_scale_size = root.size
			var g := GaleriaFinales.new()
			g.leyes = datos["leyes"]
			root.add_child(g)
			await _cuadros()
			var b := g.find_child("Premio_marco_dorado", true, false) as Button
			_check(b != null and b.size.y >= 44.0 and b.get_global_rect().end.x <= ancho, "%s %d: se toca y cabe" % [idioma, ancho])
			var antes := PremiosVisuales.puestos().has("marco_dorado")
			b.pressed.emit()
			await _cuadros()
			_check(PremiosVisuales.puestos().has("marco_dorado") != antes, "%s: el botón lo usa o lo quita" % idioma)
			_check(g.find_children("Premio_*", "Button", true, false).size() == 3, "la fila se rehace en su lugar")
			g.queue_free()
			await _cuadros()
	Idioma.aplicar("es")
	var cara := PersonajePixel.new()
	cara.id = "jugador"
	cara.rol = "presidente"
	cara.animado = false
	root.add_child(cara)
	await _cuadros()
	var r := cara.cuadricula()
	_check(range(PremiosVisuales.BANDA_DESDE, r.size()).any(func(f: int) -> bool: return r[f][PremiosVisuales.BANDA_COLUMNA + (f - PremiosVisuales.BANDA_DESDE) * 2 + 1] != 0), "el ribete cae sobre la ropa")
	cara.queue_free()


func _crisis(datos: Dictionary) -> void:
	for t: String in datos["leyes"]["sala_crisis"]["tipos"]:
		_check(String(datos["leyes"]["sala_crisis"]["tipos"][t].get("inspirado", "")).begins_with("Inspirado en"), "%s dice en qué se inspira" % t)
	var op := {"texto": "Volver al gobierno", "detalle": "Los ecos.", "nota": "Inspirado en algo real.", "accion": func() -> void: pass}
	var capa := Control.new()
	root.add_child(capa)
	var d := DialogoPersonaje.abrir(capa, [Elenco.linea("jefe_gabinete", "Listo.")], [op])
	d._mostrar_opciones()
	await _cuadros()
	_check(d.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == "Inspirado en algo real."), "la última tarjeta lleva el hecho real al pie")
	capa.queue_free()
	_check(FileAccess.get_file_as_string("res://game/componentes/sala_crisis_ui.gd").contains("\"inspirado\""), "la sala de crisis lo usa")


func _version(datos: Dictionary) -> void:
	var m := AyudaV2.gobierno(datos, 5)
	var id := ReformaReeleccion.CARTA
	_check(ReeleccionTextos.linea_version(m, "otra") == "", "las demás cartas no dicen nada")
	_check(ReeleccionTextos.linea_version(m, id).contains("eliges"), "antes de elegir, dice que se elige")
	m.estado.extra["reeleccion_version"] = "indefinida"
	var txt := ReeleccionTextos.linea_version(m, id)
	_check(txt.contains(String(datos["leyes"]["reforma_reeleccion"]["versiones"]["indefinida"]["nombre"])), "después, cuál (%s)" % txt)
	var c := Control.new()
	root.add_child(c)
	var p := PulsacionLarga.enganchar(c, m._cartas_por_id[id], m)
	await _cuadros()
	p.abrir()
	await _cuadros()
	var lv := root.find_child("Version", true, false) as Label
	_check(lv != null and lv.text == txt, "la ficha de la carta la muestra")
	p.cerrar()
	c.queue_free()
	await _cuadros()
