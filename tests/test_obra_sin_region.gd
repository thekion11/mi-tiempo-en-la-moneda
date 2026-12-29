extends SceneTree
## Obra sin región y botones secundarios de la pantalla final (27-dic-2026, repaso conjunto). Una carta de obra jugada sin tocar una
## región deja la obra con región vacía: los textos decían « · 26 semanas de obra», «Fase 5 de 5: Inauguración ·  · faltan…» y «Buses
## nuevos en .»; ahora dicen «todo el país» (y la ficha y la lista no nombran un lugar: repaso 29-dic). Y «Guardar imagen para compartir» quedaba oscuro sobre oscuro al pasar el puntero o con foco.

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


var _hueco := RegEx.create_from_string("·\\s*·|^\\s*·|·\\s*$|\\s(en|de|in|of)\\s*$|\\s(en|de|in|of)\\s+[.,;:]")


func _malo(t: String) -> bool:
	## Un hueco donde iba el nombre de la región: separador doble, texto que parte o termina con el separador, o «en .», «de .», «en » al final.
	return _hueco.search(t) != null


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
		var tl := _textos(lista)
		for t in tl:
			_check(not _malo(t), "%s: lista de obras con la región vacía: «%s»" % [idioma, t])
		# repaso 29-dic: sin región la fila no nombra un lugar (un efecto regional cae en una sola región que elige la simulación)
		_check(not tl.any(func(t: String) -> bool: return t.contains(Idioma.t(NombreRegion.TODO_EL_PAIS))), "%s: la fila de una obra sin región no dice «%s»" % [idioma, Idioma.t(NombreRegion.TODO_EL_PAIS)])
		_check(tl.any(func(t: String) -> bool: return t.contains(Idioma.t("Fase %d de 5: %s · faltan ~%s").get_slice("%", 0).strip_edges())), "%s: la fila de la obra sin región muestra su fase" % idioma)
		lista.queue_free()
		for o in sin:
			for t in Inauguracion.detalles(m, o):
				_check(not _malo(t), "%s: detalle de la inauguración con la región vacía: «%s»" % [idioma, t])
				_check(not t.contains(Idioma.t(NombreRegion.TODO_EL_PAIS)) or not JSON.stringify(o["efectos_final"]).contains("regional"), "%s: un efecto regional no se anuncia como de todo el país: «%s»" % [idioma, t])
			for fid in FamiliaObra.ids():  # todas las familias, con sus tomas: «Buses nuevos en {region}.», «El tren ya corre en {region}.»
				var vals := FamiliaObra.valores(o, m)
				var c := FamiliaObra.corto(fid, vals)
				_check(not _malo(c), "%s: texto corto de la familia %s con la región vacía: «%s»" % [idioma, fid, c])
				for toma in FamiliaObra.familia(fid).get("tomas", []):
					var tt := FamiliaObra.texto_toma(toma, vals)
					_check(not _malo(tt), "%s: toma de la familia %s con la región vacía: «%s»" % [idioma, fid, tt])
			var ina := Inauguracion.crear(m, o)  # como la arma el juego (familia de para_mostrar)
			root.add_child(ina)
			await process_frame
			var textos := _textos(ina)
			for t in textos:
				_check(not _malo(t), "%s: pantalla de inauguración con la región vacía: «%s»" % [idioma, t])
			var pais := Idioma.t(NombreRegion.TODO_EL_PAIS)
			_check(not textos.any(func(t: String) -> bool: return t.to_lower().begins_with(pais.to_lower() + " ·")), "%s: la ficha de la inauguración no pone «%s» como lugar" % [idioma, pais])
			if not bool(o.get("sin_duracion", false)):
				var dur := Idioma.t("%s de obra").get_slice("%s", 1).strip_edges()
				_check(textos.any(func(t: String) -> bool: return t.ends_with(dur) or t.contains(dur + " (")), "%s: la ficha de la inauguración muestra la duración («%s»)" % [idioma, dur])
			ina.queue_free()
		_check(NombreRegion.de_id(m.regiones.catalogo, "") == Idioma.t(NombreRegion.TODO_EL_PAIS), "%s: sin región, «todo el país»" % idioma)
		await process_frame
		m.cerrar()
	var b := PantallaFin._secundario(Tema.boton("x", Tema.ORO, Tema.TINTA, 14, 48))  # parte como el botón real (dorado con tinta oscura)
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		_check(b.get_theme_color(c) == Tema.TEXTO, "el botón secundario de la pantalla final mantiene el texto claro en %s" % c)
	for e in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		var sb := b.get_theme_stylebox(e) as StyleBoxFlat
		_check(sb != null and sb.bg_color.a < 0.01, "el botón secundario no se pinta dorado en el estado %s" % e)
	b.free()
	await process_frame
	print("test_obra_sin_region: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)
