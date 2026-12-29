extends SceneTree
## Pintar el mapa por obras, alcaldes o gobernadores (entrada 36): cada capa dice lo del motor, el selector la pone y la quita, la leyenda y el
## orden la siguen, en campaña vuelve la aprobación, se lee en inglés, cabe en teléfono y escritorio y no cambia la partida.

var _fallos := 0


func _init() -> void:
	_c.call_deferred()


func _check(ok: bool, que: String) -> void:
	if not ok:
		_fallos += 1
		print("FALLO CAPAS MAPA: ", que)


func _c() -> void:
	var antes_capa := CapasPintura.capa
	var antes_orden := RielRegiones.orden
	RielRegiones.orden = "norte_sur"
	var datos := Datos.cargar_todo()
	_datos(datos)
	for caso: Array in [[Vector2i(390, 844), "es", 1.0], [Vector2i(360, 640), "en", 1.0], [Vector2i(360, 640), "es", 1.5], [Vector2i(1280, 720), "en", 1.0]]:
		await _pantalla(datos, caso)
	Idioma.aplicar("es")
	Ajustes.escala_prueba = 0.0
	CapasPintura.capa = antes_capa
	RielRegiones.orden = antes_orden
	print("CAPAS MAPA %s" % ("OK" if _fallos == 0 else ": %d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)


func _gob(datos: Dictionary) -> MotorTurno:
	var m := AyudaV2.gobierno(datos, 7)
	m.mod.voz.cargar(datos.get("regiones_voz", {}))
	for i in range(9):  # pasa el primer balance de las voces regionales
		for k in ["aprobacion", "cohesion", "capital", "fiscal"]:
			m.estado.indicadores[k] = maxf(m.estado.ind(k), 50.0)
		m.terminar_turno()
	m.estado.obras_en_curso.clear()
	m.obras.iniciar(m.estado, "Hospital", 300, "biobio", "", [])
	m.obras.iniciar(m.estado, "Liceo", 300, "biobio", "", [])
	m.obras.iniciar(m.estado, "Puente", 300, "maule", "", [])
	m.estado.obras_terminadas.append(m.estado.obras_en_curso.pop_back())
	return m


func _datos(datos: Dictionary) -> void:
	var m := _gob(datos)
	_check(CapasPintura.disponibles(m) == ["aprobacion", "obras", "alcaldes", "gobernadores"], "gobernando hay cuatro capas (%s)" % str(CapasPintura.disponibles(m)))
	var ob := CapasPintura.datos(m, "obras")
	_check(ob["textos"]["biobio"] == "2" and ob["colores"]["biobio"] == Tema.ORO, "Biobío: dos obras en construcción")
	_check(ob["textos"]["maule"] == "1" and ob["colores"]["maule"] == Tema.bien(), "Maule: una terminada")
	_check(ob["textos"]["aysen"] == "0" and ob["colores"]["aysen"] == CapasPintura.SIN_DATO, "Aysén: ninguna, apagada")
	_check(ob["resumen"] == "2 en curso", "la carta cuenta solo lo que está en construcción (%s)" % ob["resumen"])
	_check(ob["leyenda"][0][0] == ob["colores"]["biobio"] and ob["leyenda"][1][0] == ob["colores"]["maule"] and ob["leyenda"][2][0] == ob["colores"]["aysen"] and String(ob["leyenda"][1][1]) == "Listas", "la leyenda usa los colores del mapa")
	m.obras.iniciar(m.estado, "Posta", 300, "", "", [])
	_check(CapasPintura.resumen(m, "obras") == "2 en curso · 1 sin región", "una obra sin región se dice (%s)" % CapasPintura.resumen(m, "obras"))
	m.estado.obras_terminadas.append(m.estado.obras_en_curso.pop_back())
	_check(CapasPintura.resumen(m, "obras") == "2 en curso · 1 sin región", "terminada también (%s)" % CapasPintura.resumen(m, "obras"))
	m.estado.obras_terminadas.pop_back()
	var s: Dictionary = m.mod.voz.st()
	var i: int = m.mod.voz.ids.find("nuble")
	s["g"][i] = 90.0
	s["g"][m.mod.voz.ids.find("arica")] = 10.0
	for k in m.mod.voz.na:
		s["a"][m.mod.voz.na * i + k] = 80.0 - 10.0 * float(k)
	var g := CapasPintura.datos(m, "gobernadores")
	_check(g["textos"]["nuble"] == "90" and g["colores"]["nuble"] == Tema.color_aprobacion(100.0), "quien gobierna Ñuble está contigo: verde y 90")
	_check(g["textos"]["arica"] == "10" and g["colores"]["arica"] == Tema.color_aprobacion(0.0), "Arica en contra: rojo y 10")
	s["g"][m.mod.voz.ids.find("aysen")] = 64.0
	_check(CapasPintura.datos(m, "gobernadores")["colores"]["aysen"] != Tema.color_aprobacion(60.0), "a un punto de estar contigo todavía no es verde")
	s["g"][m.mod.voz.ids.find("aysen")] = 65.0
	_check(CapasPintura.datos(m, "gobernadores")["colores"]["aysen"] == Tema.color_aprobacion(60.0), "con 65 ya es verde, igual que la cifra de la carta")
	g = CapasPintura.datos(m, "gobernadores")
	var contigo := 0
	for r in m.mod.voz.ids:
		contigo += 1 if m.mod.voz.relacion(String(m.mod.voz.gobernador(m.mod.voz.ids.find(r))["id"])) >= float(m.mod.voz.cfg()["animo"]["contento"]) else 0
	_check(String(g["resumen"]) == "%d de 16 contigo" % contigo, "la cifra de la carta cuenta a quienes están contigo (%s)" % g["resumen"])
	_check(g["leyenda"][0][0] == g["colores"]["nuble"] and g["leyenda"][2][0] == g["colores"]["arica"] and String(g["leyenda"][0][1]) == "Contigo", "la leyenda de gobernadores usa los colores del mapa")
	s["g"][m.mod.voz.ids.find("maule")] = 64.7
	_check(CapasPintura.datos(m, "gobernadores")["textos"]["maule"] == "64", "64,7 no se muestra como 65, que ya sería verde")
	var a := CapasPintura.datos(m, "alcaldes")
	_check(is_equal_approx(float(a["valores"]["nuble"]), 80.0 - 5.0 * float(m.mod.voz.na - 1)), "alcaldes antes de votar: el trato promedio (%s)" % str(a["valores"]["nuble"]))
	for k in m.mod.voz.na:
		s["a"][m.mod.voz.na * m.mod.voz.ids.find("maule") + k] = 64.7
	_check(CapasPintura.datos(m, "alcaldes")["textos"]["maule"] == "64", "en alcaldes tampoco se redondea hacia arriba")
	m.intermedias._primera(m.intermedias._entrada())
	var fila: Dictionary = (m.estado.intermedias["regiones"] as Array).filter(func(f: Dictionary) -> bool: return f["id"] == "nuble")[0]
	a = CapasPintura.datos(m, "alcaldes")
	_check(a["textos"]["nuble"] == "%d/%d" % [int(fila["alcaldias_oficialismo"]), int(fila["alcaldias_total"])], "después de las municipales: cuántas ganó tu sector (%s)" % a["textos"]["nuble"])
	_check(String(a["resumen"]).begins_with(str(int(m.estado.intermedias["alcaldias_oficialismo"]))) and String(a["leyenda"][0][1]) == "Mayoría", "y la cifra y la leyenda lo dicen (%s)" % a["resumen"])
	CapasPintura.capa = "gobernadores"
	m.estado.etapa = "campana"
	_check(CapasPintura.actual(m) == "aprobacion" and CapasPintura.disponibles(m).size() == 1, "en campaña el mapa vuelve a la aprobación")
	m.estado.etapa = "gobierno"
	m.estado.partido["escenario"] = {"calendario": {"inicio_mandato": "1938-12-24"}, "cascara": {"regiones_fuera": ["arica", "magallanes"]}}
	_check(CapasPintura.disponibles(m) == ["aprobacion", "obras"], "en otra época no hay autoridades regionales votadas (%s)" % str(CapasPintura.disponibles(m)))
	_check(not (CapasPintura.datos(m, "obras")["colores"] as Dictionary).has("arica") and (CapasPintura.datos(m, "obras")["colores"] as Dictionary).size() == 14, "lo que no era parte del país no se cuenta")
	m.estado.partido.erase("escenario")
	CapasPintura.capa = "aprobacion"


func _pantalla(datos: Dictionary, caso: Array) -> void:
	var tam: Vector2i = caso[0]
	var donde := "%dx%d %s ×%s" % [tam.x, tam.y, caso[1], caso[2]]
	Idioma.aplicar(caso[1])
	Ajustes.escala_prueba = caso[2]
	Disposicion.escritorio = tam.x > tam.y
	root.size = tam
	root.content_scale_size = Disposicion.base(tam) if tam.x > tam.y else tam
	CapasPintura.capa = "aprobacion"
	var m := _gob(datos)
	var antes := str(m.estado.indicadores, m.estado.extra, m.estado.aprobacion_regional)
	var dia := PantallaDia.new()
	dia.reabrir = true
	dia.motor = m
	dia.datos = datos
	dia.geo = JSON.parse_string(FileAccess.get_file_as_string("res://data/geo/regiones_mapa.json"))
	root.add_child(dia)
	dia.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for k in 6:
		await process_frame
	var riel: RielRegiones = dia._riel
	_check(riel.boton_capa.is_visible_in_tree() and riel.boton_capa.size.x >= 44.0 and riel.boton_capa.size.y >= 44.0, "%s: el botón está y mide lo táctil (%s)" % [donde, riel.boton_capa.size])
	_check(dia._mapa.colores.is_empty() and not riel._leyenda.visible, "%s: parte con la aprobación, sin leyenda" % donde)
	var fila: float = riel.boton("biobio").size.x
	if caso[2] == 1.0:
		for o in RielRegiones.TEXTO_ORDEN.values() + ["Orden: cantidad"]:
			var an := riel.cabecera.get_theme_font("font").get_string_size(riel.tr(o), HORIZONTAL_ALIGNMENT_LEFT, -1, riel.cabecera.get_theme_font_size("font_size")).x
			_check(an <= riel.cabecera.size.x - 8.0, "%s: «%s» se lee entero (%.0f en %.0f)" % [donde, riel.tr(o), an, riel.cabecera.size.x])
	_check((riel.cabecera.get_parent() as Control).size.x <= fila + 1.0, "%s: el orden y el botón caben en el ancho del riel" % donde)
	dia._mapa._tendencia = {"maule": 1}
	(riel._flechas["maule"] as Icono).visible = true
	riel.boton_capa.grab_focus()
	riel.boton_capa.pressed.emit()
	riel.boton_capa.pressed.emit()  # Enter dos veces
	for k in 8:
		await process_frame
	var sel := dia._capa.get_node_or_null("SelectorCapas") as SelectorCapas
	_check(sel != null, "%s: el botón abre el selector" % donde)
	if sel == null:
		dia.queue_free()
		return
	_check(dia._capa.get_children().filter(func(h: Node) -> bool: return h is SelectorCapas).size() == 1, "%s: un segundo toque no abre otro encima" % donde)
	_check(root.gui_get_focus_owner() == sel.find_child("Capa_aprobacion", true, false), "%s: el teclado entra a la carta puesta" % donde)
	var hoja := sel.get_node("Tarjeta") as Control
	dia._mapa.atenuadas["arica"] = true
	_check(sel.color_mini({"arica": Tema.ORO}, "arica") == Color("#16405F") and sel.color_mini({"maule": Tema.ORO}, "maule") == Tema.ORO, "%s: en la carta, lo que no era parte del país va apagado" % donde)
	dia._mapa.atenuadas.erase("arica")
	var vista := sel.size
	_check(hoja.position.x >= 0.0 and hoja.position.x + hoja.size.x <= vista.x + 1.0 and hoja.position.y >= 0.0 and hoja.position.y + hoja.size.y <= vista.y + 1.0, "%s: la hoja cabe (%s en %s)" % [donde, hoja.get_rect(), vista])
	var sc := sel.find_child("Volver", true, false).get_parent().get_parent() as ScrollContainer
	if tam == Vector2i(390, 844):
		_check(sc.get_v_scroll_bar().max_value <= sc.size.y + 1.0, "%s: las cuatro cartas se ven sin desplazar (%s de %s)" % [donde, sc.size.y, sc.get_v_scroll_bar().max_value])
	for c in CapasPintura.LISTA:
		var b := sel.find_child("Capa_" + c, true, false) as Button
		_check(b != null and b.button_pressed == (c == "aprobacion"), "%s: hay carta de %s y está marcada la puesta" % [donde, c])
		if b == null:
			continue
		var cont := b.get_child(0) as Control
		_check(cont.position.y + cont.size.y <= b.size.y + 1.0 and cont.position.x + cont.size.x <= b.size.x + 1.0, "%s: el texto de %s cabe en su carta (%s en %s)" % [donde, c, cont.size, b.size])
		if caso[1] == "en":
			for l: Label in cont.find_children("*", "Label", true, false):
				var visto := l.tr(l.text)
				_check(not visto.to_lower().contains("región") and not visto.contains("curso") and not visto.contains("contigo") and not visto.contains("Alcald"), "%s: en inglés (%s)" % [donde, visto])
	(sel.find_child("Capa_obras", true, false) as Button).pressed.emit()
	for k in 4:
		await process_frame
	_check(dia._capa.get_node_or_null("SelectorCapas") == null and CapasPintura.capa == "obras", "%s: elegir cierra y la deja puesta" % donde)
	_check(MapaDecor.color_region(dia._mapa, "maule") == Tema.bien() and dia._mapa.colores.get("biobio") == Tema.ORO, "%s: el mapa se pinta con las obras" % donde)
	_check((riel._valores["biobio"] as Label).text == "2" and riel._leyenda.visible and riel._leyenda.get_child_count() == 3, "%s: el riel muestra la cifra y la leyenda" % donde)
	_check(root.gui_get_focus_owner() == riel.boton_capa, "%s: al cerrar, el teclado vuelve al botón" % donde)
	if caso[2] == 1.0:
		for c in ["alcaldes", "gobernadores", "obras"]:
			CapasPintura.capa = c
			dia._refrescar()
			await process_frame
			await process_frame
			_check(riel._leyenda.size.y <= 20.0, "%s: la leyenda de %s es una línea (%s)" % [donde, c, riel._leyenda.size])
	_check(riel._leyenda.size.x <= fila + 1.0, "%s: la leyenda cabe en el riel" % donde)
	_check(not dia._mapa.accessibility_name.to_lower().contains("aprob") and not dia._mapa.accessibility_name.to_lower().contains("approv") and dia._mapa.accessibility_description.contains(" 2,") , "%s: el lector de pantalla dice la capa puesta (%s · %s)" % [donde, dia._mapa.accessibility_name, dia._mapa.accessibility_description])
	_check(dia._mapa._segs_pendientes.is_empty() and dia._mapa._trazos.values().all(func(t: Node) -> bool: return not t.visible), "%s: el latido de la aprobación se apaga" % donde)
	_check(not (riel._flechas["maule"] as Icono).visible, "%s: y su flecha también" % donde)
	RielRegiones.orden = "aprobacion"
	riel._ordenar()
	_check(riel.orden_visible()[0] == "biobio" and riel._col.get_child(0) == riel.cabecera.get_parent(), "%s: el orden sigue a la capa y la cabecera queda arriba" % donde)
	RielRegiones.orden = "norte_sur"
	dia._refrescar()
	_check((riel._valores["biobio"] as Label).text == "2", "%s: al refrescar la pantalla la capa sigue" % donde)
	CapasPintura.capa = "aprobacion"
	dia._refrescar()
	_check(dia._mapa.colores.is_empty() and (riel._valores["biobio"] as Label).text.contains("%") and not riel._leyenda.visible and (riel._flechas["maule"] as Icono).visible, "%s: y se puede volver a la aprobación" % donde)
	_check(str(m.estado.indicadores, m.estado.extra, m.estado.aprobacion_regional) == antes, "%s: mirar no cambia la partida" % donde)
	dia.queue_free()
	await process_frame
