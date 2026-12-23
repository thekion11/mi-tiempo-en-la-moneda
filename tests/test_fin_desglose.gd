extends SceneTree
## R1-pantallas (22-dic-2026): pantalla final con un solo botón rojo (el del pie; «Seguir tu carrera» es secundario), el texto
## entero se desplaza (con letra ×1,5 el resumen ya no queda sin alto) y el desglose del puntaje suma el puntaje del motor.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO FIN: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _rojos(raiz: Node) -> Array[String]:
	var r: Array[String] = []
	for b in raiz.find_children("*", "Button", true, false):
		var sb := (b as Button).get_theme_stylebox("normal")
		if sb is StyleBoxFlat and (sb as StyleBoxFlat).bg_color.is_equal_approx(Tema.ROJO):
			r.append((b as Button).text)
	return r


func _correr() -> void:
	var datos := Datos.cargar_todo()
	for escala in [1.0, 1.5]:
		Ajustes.escala_prueba = escala
		var m := AyudaV2.gobierno(datos, 11)
		m.mandato.finalizar("fin_mandato")
		var partes := DesglosePuntaje.partes(m)
		var suma := 0.0
		for p in partes:
			suma += float(p[1])
		_check(partes.size() == 5 and absi(roundi(suma) - int(m.estado.resultado_final["puntaje"])) <= 1, "el desglose suma el puntaje (%.1f frente a %d)" % [suma, int(m.estado.resultado_final["puntaje"])])
		var f := PantallaFin.new()
		f.motor = m
		f.datos = datos
		root.add_child(f)
		f.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)  # como la deja Main al cambiar de pantalla
		for i in range(3):
			await process_frame
		var rojos := _rojos(f)
		_check(rojos.size() <= 1, "un solo botón rojo (×%.1f): %s" % [escala, rojos])
		_check(f.find_child("DesglosePuntaje", true, false) != null, "el desglose del puntaje está en la pantalla")
		var seguir: Array = f.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Seguir tu carrera: pasar a la oposición")
		var pie: Array = f.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Volver al inicio")
		if seguir.size() == 1 and pie.size() == 1:
			var sc := (seguir[0] as Control).get_parent()
			while sc != null and not (sc is ScrollContainer):
				sc = sc.get_parent()
			_check(sc != null, "«Seguir tu carrera» va dentro del texto que se desplaza (×%.1f)" % escala)
			_check((seguir[0] as Control).size.y >= 44.0, "«Seguir tu carrera» mide al menos 44 px (×%.1f)" % escala)
			if sc != null:  # el área que se desplaza termina sobre el botón del pie: nunca se pisan
				_check((sc as Control).get_global_rect().end.y <= (pie[0] as Control).get_global_rect().position.y + 0.5, "el texto termina sobre el botón del pie (×%.1f)" % escala)
		else:
			_check(false, "faltan los botones del final (%d, %d)" % [seguir.size(), pie.size()])
		f.queue_free()
		await process_frame
	var d := AyudaV2.gobierno(datos, 12)
	d.estado.etapa = "derrota_electoral"
	_check(DesglosePuntaje.partes(d).is_empty(), "sin desglose tras una derrota electoral")
	Ajustes.escala_prueba = 1.0
	if _fallos == 0:
		print("FIN DESGLOSE OK")
	quit(0 if _fallos == 0 else 1)
