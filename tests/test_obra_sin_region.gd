extends SceneTree
## Obra sin región y botones secundarios de la pantalla final (27-dic-2026, repaso conjunto). Una carta de obra jugada sin tocar una
## región deja la obra con región vacía: los textos decían « · 26 semanas de obra», «Fase 5 de 5: Inauguración ·  · faltan…» y «Buses
## nuevos en .»; ahora dicen «todo el país». Y «Guardar imagen para compartir» quedaba oscuro sobre oscuro al pasar el puntero o con foco.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO OBRA SIN REGION: ", msg)
		_fallos += 1


func _textos(n: Node) -> Array[String]:
	var out: Array[String] = []
	for x in n.find_children("*", "", true, false):
		if x is Label:
			out.append((x as Label).text)
		elif x is Button:
			out.append((x as Button).text)
	return out


func _malo(t: String) -> bool:
	## Un hueco donde iba el nombre de la región: separador doble, texto que parte con el separador o «en .».
	return t.contains("·  ·") or t.contains("· ·") or t.begins_with(" · ") or t.begins_with("· ") or t.contains(" en .") or t.contains(" in .")


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	var d := Datos.cargar_todo()
	for idioma in ["es", "en"]:
		Idioma.aplicar(idioma)
		var m := AyudaV2.gobierno(d, 77)
		var vistas := 0
		for x in d["cartas"]:  # cada carta de obra (con «obra»), jugada sin tocar región
			if x.get("obra") == null:
				continue
			m.estado.mano[0] = x
			m.estado.pa_actual = 20
			if not bool(m.jugar_carta(0).get("ok", false)):
				continue
			vistas += 1
		_check(vistas >= 3, "%s: se jugaron cartas de obra sin región (%d)" % [idioma, vistas])
		var sin := m.estado.obras_en_curso.filter(func(o: Dictionary) -> bool: return String(o["region"]) == "")
		_check(not sin.is_empty(), "%s: hay obras sin región (la prueba no las estaría mirando)" % idioma)
		var lista := ObrasLista.crear(m)
		root.add_child(lista)
		for t in _textos(lista):
			_check(not _malo(t), "%s: lista de obras con la región vacía: «%s»" % [idioma, t])
		lista.queue_free()
		for o in sin:
			for t in Inauguracion.detalles(m, o):
				_check(not _malo(t), "%s: detalle de la inauguración con la región vacía: «%s»" % [idioma, t])
			var fid := FamiliaObra.de(o, m)
			if fid != "":
				var c := FamiliaObra.corto(fid, FamiliaObra.valores(o, m))
				_check(not _malo(c), "%s: texto corto de la ceremonia con la región vacía: «%s»" % [idioma, c])
			var ina := Inauguracion.new()
			ina.motor = m
			ina.obra = o
			root.add_child(ina)
			await process_frame
			for t in _textos(ina):
				_check(not _malo(t), "%s: pantalla de inauguración con la región vacía: «%s»" % [idioma, t])
			ina.queue_free()
		_check(NombreRegion.de_id(m.regiones.catalogo, "") == Idioma.t(NombreRegion.TODO_EL_PAIS), "%s: sin región, «todo el país»" % idioma)
	var b := PantallaFin._secundario(Button.new())
	for c in ["font_hover_color", "font_focus_color", "font_pressed_color"]:
		_check(b.get_theme_color(c) == Tema.TEXTO, "el botón secundario de la pantalla final mantiene el texto claro en %s" % c)
	b.free()
	print("test_obra_sin_region: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)
