extends SceneTree
## §R21: la pantalla de fin ofrece «Seguir en la vida pública»; la pantalla de la etapa se juega entera con sus botones (focos, sucesor,
## cierres y qué ser al dejar La Moneda) sin salirse del ancho, y al retirarte el fin vuelve al inicio sin ofrecer seguir la carrera.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO EXPRESIDENTE UI: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _botones(raiz: Node) -> Array:
	return raiz.find_children("*", "Button", true, false)


func _frames(n: int = 3) -> void:
	for _i in range(n):
		await process_frame


func _correr() -> void:
	root.size = Vector2i(390, 844)
	var datos := Datos.cargar_todo()
	var m := AyudaV2.gobierno(datos, 21)
	m.mandato.finalizar("fin_mandato")
	var f := PantallaFin.new()
	f.motor = m
	f.datos = datos
	root.add_child(f)
	f.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await _frames()
	_check(f.find_child("VidaPublica", true, false) != null, "el fin ofrece «Seguir en la vida pública»")
	var emitidas: Array[String] = []
	f.continuar.connect(func() -> void: emitidas.append("continuar"))
	f.vida_publica.connect(func() -> void: emitidas.append("mirar"))
	(f.find_child("SeguirCarrera", true, false) as Button).pressed.emit()
	await _frames()
	var hoja := f.find_child("HojaQueSer", true, false)
	_check(hoja != null, "al dejar La Moneda el botón principal pregunta «¿Qué quieres ser ahora?»")
	if hoja != null:
		for id in ["oposicion", "mirar", "inicio"]:
			var b := hoja.find_child("Camino_" + id, true, false) as Button
			_check(b != null and b.get_global_rect().end.x <= 390.5, "la hoja ofrece el camino %s y cabe en 390 px" % id)
		(hoja.find_child("Camino_mirar", true, false) as Button).pressed.emit()
		await _frames()
		_check(emitidas == ["mirar"] and f.find_child("HojaQueSer", true, false) == null, "«Mirar desde fuera» abre la etapa y cierra la hoja")
	f.queue_free()
	m.mod.expres.iniciar()
	var p := PantallaExpresidente.new()
	p.motor = m
	root.add_child(p)
	await _frames()
	_check(p.find_child("Titulo", true, false) != null, "la pantalla muestra «Después de La Moneda»")
	var pasos := 0
	while not m.mod.expres.terminada() and pasos < 30:
		var siguiente: Button = null
		for pref in ["Cierre_prudencia", "Cierre_colaborar", "Cierre_silencio", "Destino_retiro", "Sucesor_", "Foco_memorias", "Foco_investigacion", "Foco_sucesor"]:
			for b in _botones(p):
				if String((b as Button).name).begins_with(pref):
					siguiente = b
					break
			if siguiente != null:
				break
		_check(siguiente != null, "siempre hay un botón para seguir (paso %d)" % pasos)
		if siguiente == null:
			break
		for b in _botones(p):
			if (b as Control).is_visible_in_tree():
				_check((b as Control).get_global_rect().end.x <= 390.5, "«%s» cabe en 390 px" % (b as Button).text)
		siguiente.pressed.emit()
		await _frames(2)
		pasos += 1
	_check(m.mod.expres.terminada() and String(m.mod.expres.estado()["destino"]) == "retiro", "la etapa se juega entera con la pantalla y termina en el retiro")
	_check(p.find_child("Competir", true, false) == null, "retirado, no se ofrece volver a competir")
	p.queue_free()
	var f2 := PantallaFin.new()
	f2.motor = m
	f2.datos = datos
	root.add_child(f2)
	f2.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await _frames()
	var pie := f2.find_child("SeguirCarrera", true, false) as Button
	_check(pie != null and pie.text == "Volver al inicio", "retirado, el botón principal del fin vuelve al inicio")
	_check(f2.find_child("SegundoMandato", true, false) == null, "tras la etapa no se ofrece un segundo mandato")
	print("test_expresidente_ui: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)
