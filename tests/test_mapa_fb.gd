extends SceneTree
## Mejoras del mapa de la lista del 12-dic-2026 (§FB; docs/MEJORAS_PRUEBA_03DIC.md #59, #33, #115, #122, #124, #128,
## #130 y #132): evento regional con «Ir a la región» y pulso, tope de zoom por región, capitales del continente, recuadros
## de las islas oceánicas, íconos de obra por tipo, nieve de invierno e incendios de verano. Sale con 1 si algo falla.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO MAPA FB: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _cuadros(n: int) -> void:
	for i in range(n):
		await process_frame


func _region_evento() -> void:
	_check(CapasMapa.region_de_evento({"titulo": "Retiro de un proyecto", "descripcion": "Golpe para Magallanes.", "votacion": null}) == "magallanes", "un evento que nombra Magallanes es de Magallanes")
	_check(CapasMapa.region_de_evento({"titulo": "Temporal en Puerto Montt", "descripcion": "x"}) == "loslagos", "una ciudad ubica la región (Puerto Montt -> Los Lagos)")
	_check(CapasMapa.region_de_evento({"titulo": "Glorias Navales", "descripcion": "Desfile en Valparaíso e Iquique"}) == "valparaiso", "manda el primer lugar nombrado")
	_check(CapasMapa.region_de_evento({"titulo": "Paro nacional", "descripcion": "Todo el país"}) == "", "un evento nacional no tiene región")
	_check(CapasMapa.region_de_evento({"titulo": "x", "descripcion": "y", "region": "aysen"}) == "aysen", "el campo «region» del evento manda")
	_check(CapasMapa.region_de_evento({"titulo": "Ley de Valparaíso", "descripcion": "y", "votacion": {"voto": {}}}) == "", "una votación del Congreso es nacional")
	_check(CapasMapa.region_de_evento({"titulo": "Santiaguino", "descripcion": "Talcahuano"}) == "", "solo palabras completas (Santiaguino no es Santiago)")
	var d := Datos.cargar_todo()
	var regionales := 0
	var ids := {}
	for r in d["regiones"]:
		ids[String(r["id"])] = true
	for e in d["eventos"]:
		var reg := CapasMapa.region_de_evento(e)
		_check(reg == "" or ids.has(reg), "%s: región %s existe" % [e["id"], reg])
		regionales += 1 if reg != "" else 0
	_check(regionales >= 5, "hay eventos regionales en el catálogo (%d)" % regionales)


func _estaciones(d: Dictionary) -> void:
	var m := AyudaV2.gobierno(d, 11)
	var mapa := MapaChile.new()
	mapa.size = Vector2(390, 600)
	root.add_child(mapa)
	mapa.cargar_geo(Datos.leer_json("res://data/geo/regiones_mapa.json"))
	await _cuadros(2)
	CapasMapa.aplicar(mapa, m, "2026-07-06")
	_check(mapa.invierno, "julio es invierno: nieve en la cordillera")
	CapasMapa.aplicar(mapa, m, "2026-10-06")
	_check(not mapa.invierno, "octubre no es invierno")
	for iso in ["2026-06-01", "2026-08-31"]:
		_check(CapasMapa.MESES_INVIERNO.has(CapasMapa.mes(iso)), "%s está en el invierno (junio a agosto)" % iso)
	# la nieve entra en la clave de la caché: con y sin nieve, la capa base se pinta sin errores
	mapa.invierno = true
	mapa.queue_redraw()
	await _cuadros(3)
	_check(mapa._textura_base != null and mapa._textura_base._clave.contains("|true|"), "la caché de la capa base distingue el invierno (%s)" % (mapa._textura_base._clave if mapa._textura_base != null else "sin caché"))
	# incendios: verano y evento reciente
	m.estado.eventos_ocurridos["evt_nat_incendios_verano"] = m.eventos.semana_abs()
	var inc := CapasMapa.incendios(m, "2027-01-15")
	_check(inc == CapasMapa.CENTRO_SUR, "un incendio sin región en verano marca la zona centro-sur (%s)" % [inc])
	_check(CapasMapa.incendios(m, "2026-07-15").is_empty(), "en invierno no hay indicador de incendio")
	m.estado.eventos_ocurridos["evt_nat_incendios_verano"] = m.eventos.semana_abs() - CapasMapa.SEMANAS_INCENDIO - 1
	_check(CapasMapa.incendios(m, "2027-01-15").is_empty(), "un incendio de hace más de %d semanas ya no se marca" % CapasMapa.SEMANAS_INCENDIO)
	m.estado.eventos_ocurridos["evt_nat_incendios_verano"] = m.eventos.semana_abs()
	CapasMapa.aplicar(mapa, m, "2027-02-10")
	_check(mapa._decor != null and (mapa._decor as MapaDecor).incendios.size() == CapasMapa.CENTRO_SUR.size(), "la capa decorada recibe las regiones con incendio")
	# pulso de evento regional
	CapasMapa.pulsar(mapa, "aysen")
	_check((mapa._decor as MapaDecor).pulso == "aysen", "el evento regional hace latir su región")
	await _cuadros(3)
	# obras por tipo
	_check(CapasMapa.tipo_obra({"nombre": "Hospital Regional de Talca"}, m) == "salud", "un hospital lleva la cruz")
	_check(CapasMapa.tipo_obra({"nombre": "Liceo Bicentenario"}, m) == "escuela", "un liceo lleva el libro")
	_check(CapasMapa.tipo_obra({"nombre": "Línea de Metro · Variante A", "propuesta": "prop_metro_norte"}, m) == "train", "una propuesta del Comité lleva el tren")
	_check(CapasMapa.tipo_obra({"nombre": "Algo sin pista"}, m) == "building", "sin pista, el edificio")
	var por_cat := ""
	for c in m._cartas_por_id.values():
		if String(c.get("categoria", "")) == "educacion" and String(c.get("titulo", "")).to_lower().find("liceo") < 0:
			por_cat = String(c["id"])
			break
	_check(por_cat == "" or CapasMapa.tipo_obra({"nombre": "Obra", "carta_id": por_cat}, m) == "escuela", "la categoría de la carta da el tipo")
	for t in ["salud", "escuela", "train", "home", "bolt", "building"]:
		_check(Icono.TIPOS.has(t), "el ícono «%s» existe" % t)
	var r := String(m.estado.aprobacion_regional.keys()[0])
	m.estado.obras_en_curso.append({"id": "o1", "nombre": "Hospital del Norte", "region": r, "dias_totales": 70, "dias_avanzados": 0, "carta_id": ""})
	m.estado.obras_en_curso.append({"id": "o2", "nombre": "Liceo", "region": r, "dias_totales": 70, "dias_avanzados": 0, "carta_id": ""})
	CapasMapa.aplicar(mapa, m, "2026-10-06")
	_check(int(mapa.obras.get(r, 0)) >= 2 and String(mapa.obra_tipo.get(r, "")) != "", "el mapa sabe cuántas obras y de qué tipo hay en %s" % r)
	await _cuadros(3)
	mapa.queue_free()


func _zoom() -> void:
	var tam := Vector2(390, 600)
	var nada := func() -> void: pass
	var rueda := InputEventMouseButton.new()
	rueda.button_index = MOUSE_BUTTON_WHEEL_UP
	rueda.pressed = true
	rueda.position = Vector2(150, 300)
	var sin_reg := MapaZoom.new()
	for k in range(40):
		sin_reg.gestionar(rueda, tam, null, nada)
	_check(is_equal_approx(sin_reg.zoom, MapaZoom.MAX), "sin regiones el tope sigue siendo %.0fx" % MapaZoom.MAX)
	var sur := MapaZoom.new()
	sur.region_en = func(_p: Vector2) -> String: return "magallanes"
	for k in range(40):
		sur.gestionar(rueda, tam, null, nada)
	_check(is_equal_approx(sur.zoom, float(MapaZoom.MAX_REGION["magallanes"])), "sobre Magallanes se acerca hasta %.0fx (%.2f)" % [float(MapaZoom.MAX_REGION["magallanes"]), sur.zoom])
	_check(sur.pan.x <= 0.001 and sur.pan.x >= tam.x * (1.0 - sur.zoom) - 0.001, "a %.0fx la vista sigue dentro de sus límites" % sur.zoom)
	var antes := sur.zoom
	sur.region_en = func(_p: Vector2) -> String: return "metropolitana"
	sur.gestionar(rueda, tam, null, nada)
	_check(is_equal_approx(sur.zoom, antes), "sobre otra región no acerca más, pero tampoco salta hacia atrás (%.2f)" % sur.zoom)
	var centro := MapaZoom.new()
	centro.region_en = func(_p: Vector2) -> String: return "metropolitana"
	for k in range(40):
		centro.gestionar(rueda, tam, null, nada)
	_check(is_equal_approx(centro.zoom, MapaZoom.MAX), "sobre la RM el tope es %.0fx" % MapaZoom.MAX)
	var ida := MapaZoom.new()
	ida.region_en = func(_p: Vector2) -> String: return "aysen"
	Movimiento.forzado = 0  # sin animación: el zoom llega al instante
	ida.ir_a(100.0, Vector2(100, 400), tam, root, nada)
	Movimiento.forzado = 1
	_check(is_equal_approx(ida.zoom, float(MapaZoom.MAX_REGION["aysen"])), "ir_a respeta el tope de la región (%.2f)" % ida.zoom)
	# con el mapa real: la región bajo el dedo decide el tope
	var mapa := MapaChile.new()
	mapa.size = tam
	root.add_child(mapa)
	mapa.cargar_geo(Datos.leer_json("res://data/geo/regiones_mapa.json"))
	_check(mapa._zoom.region_en.is_valid(), "MapaChile le da al zoom su región bajo el dedo")
	_check(mapa._zoom.tope_en(mapa.centro("magallanes")) > MapaZoom.MAX and is_equal_approx(mapa._zoom.tope_en(mapa.centro("metropolitana")), MapaZoom.MAX), "el tope es mayor en Magallanes que en la RM")
	mapa.queue_free()


func _islas_y_capitales() -> void:
	var geo: Dictionary = Datos.leer_json("res://data/geo/regiones_mapa.json")
	var islas: Dictionary = geo.get("islas", {})
	_check(islas.has("rapanui") and islas.has("juanfernandez"), "los datos traen Rapa Nui y Juan Fernández")
	var rangos := {"rapanui": [-109.5, -109.1, -27.25, -27.0], "juanfernandez": [-79.1, -78.7, -33.7, -33.5]}
	for iid in rangos.keys():
		for p: Array in islas.get(iid, {}).get("lonlat", []):
			var g: Array = rangos[iid]
			_check(float(p[0]) >= g[0] and float(p[0]) <= g[1] and float(p[1]) >= g[2] and float(p[1]) <= g[3], "%s: punto %s en su lugar real" % [iid, p])
		_check(islas.get(iid, {}).get("lonlat", []).size() >= 5, "%s tiene un contorno" % iid)
	var mapa := MapaChile.new()
	mapa.size = Vector2(700, 720)  # alto de escritorio: hay sitio para los recuadros
	root.add_child(mapa)
	mapa.cargar_geo(geo)
	_check(mapa.islas.size() == 2, "el mapa guarda las dos islas")
	await _cuadros(3)
	var sitio := MapaDecor.sitio_recuadros(mapa)
	_check(sitio.size() == 2, "en un mapa alto los dos recuadros tienen sitio (%s)" % [sitio])
	if sitio.size() == 2:
		_check(not (sitio["rapanui"] as Rect2).intersects(sitio["juanfernandez"]) and (sitio["rapanui"] as Rect2).position.y < (sitio["juanfernandez"] as Rect2).position.y, "Rapa Nui arriba de Juan Fernández, sin encimarse")
		for r: Rect2 in sitio.values():
			_check(Rect2(Vector2.ZERO, mapa.size).encloses(r), "el recuadro queda dentro del mapa")
			for id in mapa._banda_y.keys():
				for pts: PackedVector2Array in mapa._contornos(id):
					for q in pts:
						if r.has_point(q):
							_check(false, "el recuadro %s tapa tierra de %s" % [r, id])
							break
	mapa._zoom.zoom = 2.0
	_check(mapa._zoom.acercado(), "con zoom los recuadros se esconden (no son geográficos)")
	mapa._zoom.zoom = 1.0
	mapa.size = Vector2(390, 297)  # el mapa del día en el teléfono: no hay sitio
	_check(MapaDecor.sitio_recuadros(mapa).is_empty(), "en el mapa bajo del día no se dibujan recuadros")
	mapa.queue_free()
	var sa: Dictionary = Datos.leer_json("res://data/geo/sudamerica.json")
	_check(sa.has("proy"), "sudamerica.json trae su proyección")
	var nombres: Array = MapaContinente.CAPITALES.map(func(c: Array) -> String: return String(c[0]))
	for n in ["Lima", "La Paz", "Buenos Aires", "Santiago", "Brasilia", "Asunción", "Montevideo", "Quito", "Bogotá", "Caracas"]:
		_check(nombres.has(n), "el continente rotula %s" % n)
	var cont := MapaContinente.new()
	cont.size = Vector2(390, 520)
	root.add_child(cont)
	cont.cargar(sa, Datos.leer_json("res://data/vecinos.json"))
	var dentro := {"Santiago": "CHL", "Lima": "PER", "La Paz": "BOL", "Buenos Aires": "ARG", "Brasilia": "BRA", "Asunción": "PRY", "Quito": "ECU", "Bogotá": "COL", "Caracas": "VEN", "Montevideo": "URY", "Georgetown": "GUY", "Paramaribo": "SUR"}
	var r := cont._area()
	for c: Array in MapaContinente.CAPITALES:
		var p := cont.punto_geo(float(c[1]), float(c[2]), r)
		var iso: String = dentro[String(c[0])]
		var cerca := INF  # las capitales de la costa pueden quedar justo fuera del contorno simplificado
		for pieza in cont._tri[iso]:
			var pts := PackedVector2Array()
			for q in pieza:
				pts.append(cont._a_pantalla(q, r))
			if Geometry2D.is_point_in_polygon(p, pts):
				cerca = 0.0
			for i in range(pts.size()):
				cerca = minf(cerca, p.distance_to(Geometry2D.get_closest_point_to_segment(p, pts[i], pts[(i + 1) % pts.size()])))
		_check(cerca <= 4.0, "%s cae en %s (a %.1f px)" % [c[0], iso, cerca])
	await _cuadros(2)
	cont.queue_free()


func _hoja_evento(d: Dictionary) -> void:
	var orden: Array[String] = []
	var ev := {"id": "ev_fb", "titulo": "Temporal en Aysén", "descripcion": "Caminos cortados.", "hora": "09:00", "votacion": null, "efectos": []}
	var ov := OverlaysDia.evento(ev, func() -> void: orden.append("seguir"), d["leyes"]["congreso"]["nombres"], 0, Callable(), func() -> void: orden.append("ir"), "Aysén")
	root.add_child(ov)
	await _cuadros(2)
	var ir := ov.find_children("IrRegion", "Button", true, false)
	_check(ir.size() == 1, "el evento regional tiene «Ir a la región»")
	if ir.size() == 1:
		var b := ir[0] as Button
		_check(b.text == "Ir a la región" and b.size.y >= 44.0, "botón secundario de 44 px o más con el texto pedido")
		b.button_pressed = true
		_check(orden.is_empty(), "«Ir a la región» no cierra el evento ni salta la cola")
		_check(b.text == "Al seguir: Aysén", "el botón confirma adónde irá el mapa (%s)" % b.text)
		b.button_pressed = false
		_check(b.text == "Ir a la región", "un segundo toque lo deshace")
		b.button_pressed = true
	var cont := ov.find_children("*", "Button", true, false).filter(func(x: Node) -> bool: return (x as Button).text == "Continuar")
	if cont.size() == 1:
		(cont[0] as Button).pressed.emit()
	_check(orden == ["ir", "seguir"], "al continuar: primero el mapa va a la región y después sigue la cola (%s)" % [orden])
	await _cuadros(2)
	var nac := OverlaysDia.evento({"id": "ev_n", "titulo": "Paro", "descripcion": "x", "hora": "09:00", "votacion": null, "efectos": []}, func() -> void: pass, d["leyes"]["congreso"]["nombres"])
	root.add_child(nac)
	await _cuadros(2)
	_check(nac.find_children("IrRegion", "Button", true, false).is_empty(), "un evento nacional no ofrece ir a una región")
	nac.queue_free()
	# con decisión: el botón también está; elegir una carta decide, va a la región y sigue
	orden.clear()
	var evd := {"id": "ev_fb2", "titulo": "Sequía en Coquimbo", "descripcion": "x", "hora": "09:00", "votacion": null, "efectos": [], "opciones": [{"texto": "Una", "efectos": []}, {"texto": "Otra", "efectos": []}]}
	var ovd := OverlaysDia.evento(evd, func() -> void: orden.append("seguir"), d["leyes"]["congreso"]["nombres"], 0, func(_i: int) -> void: orden.append("decide"), func() -> void: orden.append("ir"), "Coquimbo")
	root.add_child(ovd)
	await _cuadros(2)
	var ir2 := ovd.find_children("IrRegion", "Button", true, false)
	_check(ir2.size() == 1, "un evento regional con decisión también ofrece ir a la región")
	if ir2.size() == 1:
		(ir2[0] as Button).button_pressed = true
	var carta := ovd.find_children("CartaOpcion0", "", true, false)
	if carta.size() == 1:
		(carta[0] as CartaOpcion).pressed.emit()
	_check(orden == ["decide", "ir", "seguir"], "decidir y después ir a la región (%s)" % [orden])
	await _cuadros(2)


func _pantalla_dia() -> void:
	Tutorial.ruta = "user://preferencias_mapa_fb.json"
	Tutorial.marcar_visto()
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await _cuadros(2)
	var m := AyudaV2.gobierno(main.datos, 7)
	m.ultimos_eventos = [{"id": "ev_regional", "titulo": "Temporal en Magallanes", "descripcion": "Vientos de 120 km/h.", "hora": "09:00", "votacion": null, "efectos": []},
		{"id": "ev_nacional", "titulo": "Paro portuario", "descripcion": "x", "hora": "10:00", "votacion": null, "efectos": []}]
	main.motor = m
	main.mostrar_dia()
	await _cuadros(3)
	var dia: PantallaDia = main._pantalla
	for h in dia._capa.get_children():
		if h is DialogoPersonaje:
			h.queue_free()
	await _cuadros(1)
	var hojas := dia._capa.find_children("IrRegion", "Button", true, false)
	_check(hojas.size() == 1, "la pantalla del día muestra el evento regional con «Ir a la región»")
	_check(dia._cola_eventos.size() == 1, "el segundo evento sigue en la cola")
	if hojas.size() == 1:
		(hojas[0] as Button).button_pressed = true
		var cont := dia._capa.find_children("*", "Button", true, false).filter(func(x: Node) -> bool: return (x as Button).text == "Continuar" and x.is_visible_in_tree())
		if not cont.is_empty():
			(cont[0] as Button).pressed.emit()
		await _cuadros(3)
		_check(dia._region == "magallanes", "al continuar se elige la región del evento (%s)" % dia._region)
		_check(dia._mapa._zoom.zoom > 1.01, "y el mapa se acerca a ella (%.2f)" % dia._mapa._zoom.zoom)
		_check(dia._cola_eventos.is_empty() and not dia._capa.find_children("*", "Button", true, false).filter(func(x: Node) -> bool: return (x as Button).text == "Continuar").is_empty(), "la cola sigue: sale el evento nacional")
		_check(dia._capa.find_children("IrRegion", "Button", true, false).filter(func(x: Node) -> bool: return not x.is_queued_for_deletion()).is_empty(), "el evento nacional no trae «Ir a la región»")
		var cont2 := dia._capa.find_children("*", "Button", true, false).filter(func(x: Node) -> bool: return (x as Button).text == "Continuar" and not x.is_queued_for_deletion())
		if not cont2.is_empty():
			(cont2[0] as Button).pressed.emit()
		await _cuadros(2)
		_check((dia._mapa._decor as MapaDecor).pulso == "magallanes", "con la cola vacía, la región del evento late en el mapa")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.ruta))
	main.queue_free()
	await _cuadros(2)


func _correr() -> void:
	Movimiento.forzado = 1
	var d := Datos.cargar_todo()
	_region_evento()
	await _estaciones(d)
	_zoom()
	await _islas_y_capitales()
	await _hoja_evento(d)
	await _pantalla_dia()
	Movimiento.forzado = 0
	if _fallos == 0:
		print("MAPA FB OK")
	quit(1 if _fallos > 0 else 0)
