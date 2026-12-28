extends SceneTree
## Pantalla de construcción libre de líneas con toques reales en 390×844 y 1280×720, en español e inglés: poner, intercalar, mover, quitar,
## deshacer, ver el análisis, aprobar la sexta línea y ampliar una abierta. Nada se sale de la pantalla y los nombres no se corren.

const Cap := preload("res://tests/captura_lineas_libres.gd")
var _fallos := 0
var _donde := ""


func _check(c: bool, m: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO PANTALLA LINEA (%s): %s" % [_donde, m])


func _init() -> void:
	Movimiento.forzado = 0
	_correr.call_deferred()


func _raton(mapa: EditorLinea, desde: Vector2, hasta: Vector2) -> void:
	for x in [[true, desde], [false, hasta]]:
		if not bool(x[0]) and desde != hasta:
			var mv := InputEventMouseMotion.new()
			mv.position = hasta
			mv.relative = hasta - desde
			mapa._gui_input(mv)
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = x[0]
		e.position = x[1]
		mapa._gui_input(e)


func _tocar(mapa: EditorLinea, p: Vector2) -> void:
	_raton(mapa, mapa._px(p), mapa._px(p))


func _correr() -> void:
	var datos := Datos.cargar_todo()
	IdiomaDatos.al_cargar_datos(datos)
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("P", "P", "metropolitana", resp, datos["ideologia"])
	for caso in [[Vector2i(390, 844), "es"], [Vector2i(390, 844), "en"], [Vector2i(360, 640), "es"], [Vector2i(1280, 720), "es"], [Vector2i(1280, 720), "en"]]:
		_donde = "%s %s" % [caso[0], caso[1]]
		Idioma.aplicar(caso[1])
		Disposicion.escritorio = caso[0].x > caso[0].y
		root.size = caso[0]
		root.content_scale_size = caso[0]
		var m := Partida.crear(datos, 11, partido)
		m.estado.etapa = "gobierno"
		Cap.con_cinco(m)
		_check(m.estado.lineas_jugador.size() == 5, "hay cinco líneas antes de empezar")
		await _sexta(m)
		await _ampliar(m)
	Idioma.aplicar("es")
	Disposicion.escritorio = false
	if _fallos == 0:
		print("PANTALLA LINEA OK")
	quit(0 if _fallos == 0 else 1)


func _abrir(m: MotorTurno) -> PantallaLinea:
	var p := PantallaLinea.crear(m)
	root.add_child(p)
	for _i in range(4):
		await process_frame
	return p


func _cabe(p: PantallaLinea) -> void:
	var marco := Rect2(Vector2.ZERO, Vector2(root.content_scale_size)).grow(1.0)
	for b in p.find_children("*", "Button", true, false):
		if not (b as Button).is_visible_in_tree():
			continue
		var r := (b as Button).get_global_rect()
		var en_rollo := false
		var n: Node = b.get_parent()
		while n != p:
			en_rollo = en_rollo or n is ScrollContainer
			n = n.get_parent()
		_check(en_rollo or marco.encloses(r), "el botón «%s» se sale (%s)" % [(b as Button).text, r])
		_check(r.size.y >= 43.9 and r.size.x >= 43.9, "el botón «%s» es muy chico (%s)" % [(b as Button).text, r.size])


func _sexta(m: MotorTurno) -> void:
	var p := await _abrir(m)
	_cabe(p)
	_check(p.mapa.size.y >= 200.0, "el mapa conserva alto (%.0f)" % p.mapa.size.y)
	_check(p.mapa._bajo_lineas() == 5, "las cinco líneas anteriores se ven en el mapa (%d)" % p.mapa._bajo_lineas())
	for q in Cap.SEXTA:
		_tocar(p.mapa, Vector2(q[0], q[1]))
	_check(p.mapa.est.size() == Cap.SEXTA.size(), "un toque, una estación (%d de %d)" % [p.mapa.est.size(), Cap.SEXTA.size()])
	_check(bool(p.veredicto["ok"]), "la sexta se puede aprobar: %s" % p.veredicto.get("razon"))
	var antes := p.mapa.est.duplicate()
	p.nombrar(3, "Plaza Ñuble")
	p.nombre = "Línea Norte"
	p.mapa.seleccion = 1  # quitar la segunda no corre los nombres
	p.mapa.quitar()
	_check(p.mapa.est.size() == antes.size() - 1 and String(p.nombres_finales()["estaciones"][2]) == "Plaza Ñuble", "al quitar una, el nombre sigue en su estación")
	p.mapa.deshacer()
	_check(p.mapa.est == antes, "deshacer la devuelve")
	_raton(p.mapa, p.mapa._px(antes[0]), p.mapa._px(antes[0]) + Vector2(-34, -12))
	_check(p.mapa.est.size() == antes.size() and p.mapa.est[0] != antes[0] and p.mapa.est[1] == antes[1], "arrastrar mueve solo esa estación")
	p.mapa.deshacer()
	p.nombrar(0, "Mi Barrio")  # se arrastra la que tiene nombre y otra ocupa su lugar: el nombre queda en una sola
	_raton(p.mapa, p.mapa._px(antes[0]), p.mapa._px(antes[0]) + Vector2(-34, -12))
	_raton(p.mapa, p.mapa._px(antes[1]), p.mapa._px(antes[0]))  # otra, sin nombre, se arrastra a su lugar anterior
	_check(p.mapa.est[1] != antes[1], "la segunda se movió")
	var con_barrio: Array = p.nombres_finales()["estaciones"]
	_check(con_barrio.count("Mi Barrio") == 1 and String(con_barrio[0]) == "Mi Barrio", "un nombre escrito queda en dos estaciones: %s" % [con_barrio])
	p.mapa.deshacer()
	p.mapa.deshacer()
	_check(p.mapa.est == antes and String(p.nombres_finales()["estaciones"][0]) == "Mi Barrio", "al deshacer, el nombre vuelve con su estación")
	p.nombrar(0, "  " + NombrarLinea.sugeridos(p)[2].to_upper())
	var fin: Array = p.nombres_finales()["estaciones"]
	_check(fin.map(func(n: String) -> String: return n.to_lower()).count(String(fin[0]).to_lower()) == 1, "lo escrito no se le sugiere a otra estación: %s" % [fin])
	p.nombrar(0, "")
	_en_fila(p)
	p._elegir_linea("")
	var largo := UrbanoTrazo.redondear(p.mapa._pantalla(p.mapa.recorrido), 0.0)
	var aqui := largo[0].lerp(largo[1], 0.5) if largo.size() > 1 else largo[0]
	p.mapa._toque(aqui)
	_check(p.mapa.est.size() == antes.size() + 1 or p.mapa.est.size() == antes.size(), "tocar el recorrido intercala o no hace nada")
	if p.mapa.est.size() == antes.size() + 1:
		_check(p.mapa.est[2] == antes[1] or p.mapa.est[1] == antes[1], "la intercalada queda entre sus vecinas")
		p.mapa.deshacer()
	for modo in ["viaducto", "tranvia", "tren", "buses", "metro"]:
		(p._chips["m:" + modo] as Button).pressed.emit()
		_check(p.modo == modo and String(p.estudio["modo"]) == modo, "cambiar a %s rehace el análisis" % modo)
	if not Disposicion.activa():
		p._abrir_hoja()
	for _i in range(3):
		await process_frame
	_cabe(p)
	var rollo := p.find_child("ScrollAnalisis", true, false) as ScrollContainer
	_check(rollo != null and rollo.size.y > 200.0, "el análisis tiene alto para leer")
	_check(rollo.get_child(0).get_combined_minimum_size().x <= rollo.size.x + 1.0, "el análisis no se sale a lo ancho (%.0f de %.0f)" % [rollo.get_child(0).get_combined_minimum_size().x, rollo.size.x])
	(p.find_child("AprobarLinea", true, false) as Button).pressed.emit()
	_check(m.estado.lineas_jugador.size() == 6 and String(m.estado.lineas_jugador[5]["nombre"]) == "Línea Norte", "la sexta queda aprobada con su nombre")
	_check((m.estado.lineas_jugador[5]["nombres_estaciones"] as Array).has("Plaza Ñuble"), "y sus estaciones con los suyos")
	await process_frame


func _en_fila(p: PantallaLinea) -> void:
	## Toques seguidos a 500, 650 y 800 m, derechos y en curva, con el mapa como se abre: quedan en el orden en que se tocaron.
	var tenia := p.mapa.est.duplicate()
	var con_nombre := p.nombres.duplicate()
	var con_ids := p.mapa.ids.duplicate()
	var m := p.l.mapa()
	for paso in [500.0, 650.0, 800.0]:
		for giro in [0.0, 0.35, -0.5]:
			p.mapa.vaciar()
			var q := Vector2(.30, .45)
			var puestas: Array[Vector2] = []
			var ang := 0.1
			for k in range(6):
				var antes := p.mapa.est.size()
				_tocar(p.mapa, q)
				if p.mapa.est.size() > antes:
					puestas.append(q)
				q += Vector2.from_angle(ang) * paso / m.esc
				ang += giro
			var bien := puestas.size() >= 5
			for k in range(p.mapa.est.size() - 1):
				bien = bien and m.metros(p.mapa.est[k], puestas[k]) < 420.0
			_check(bien, "toques en fila a %d m (giro %.2f) quedan en orden: %d puestas" % [paso, giro, puestas.size()])
	p.mapa.vaciar()
	for k in range(41):
		p.mapa.poner(Vector2(.12 + .035 * (k % 20), .2 + .1 * (k / 20)))
	_check(p.mapa.est.size() == 40 and p.mapa._aviso.visible and not p.estudio.is_empty(), "la estación 41 no entra, se avisa y el análisis sigue (%d)" % p.mapa.est.size())
	p.mapa.vaciar()
	p.mapa.restaurar(tenia, Vector2.INF)
	p.nombre = "A medias"
	p._elegir_linea("P2")
	_check(p.mapa.est.is_empty() and p.nombre == "", "cambiar a ampliar parte de cero")
	p.mapa.poner(p.mapa.puntas[0] + Vector2(-0.004, 0.05))
	var elegida := p.mapa.punta
	p.mapa.borrar()
	p.mapa.deshacer()
	_check(p.mapa.punta == elegida and elegida != Vector2.INF, "deshacer un borrado conserva la punta elegida")
	p.mapa.borrar()
	p._elegir_linea("")
	_check(p.mapa.est == tenia and p.nombre == "A medias", "y al volver sigue el trazado a medias")
	p.mapa.borrar()
	p._elegir_linea("P2")
	p._elegir_linea("")
	_check(p.mapa.est.is_empty(), "un trazado borrado no revive")
	p.mapa.restaurar(tenia, Vector2.INF)  # se nombra la última, se quita, se sale y se vuelve: la que se ponga después no hereda su nombre
	p.nombrar(tenia.size() - 1, "Mi Barrio")
	p.mapa.quitar()
	p._guardar_borrador()
	var otra := PantallaLinea.crear(p.motor)
	root.add_child(otra)
	otra.mapa.poner(Vector2(.30, .75))
	_check(otra.mapa.est.size() == tenia.size() and not (otra.nombres_finales()["estaciones"] as Array).has("Mi Barrio"), "el nombre de una estación quitada pasa a otra al salir y volver")
	otra.free()
	p.mapa.restaurar(PackedVector2Array([m.red(p.l.propias())["est"][0]["p"], Vector2(.2, .7), Vector2(.23, .7)]), Vector2.INF)
	for x in [["Hernando de Magallanes", "Hernando de Magallanes"], ["Universidad de Santiago", "Universidad de Santiago"], ["Presidente Pedro Aguirre Cerda", "Pedro Aguirre Cerda"], ["Departamental Poniente", "Departamental Poniente"], ["San José de la Estrella Oriente", "Estrella Oriente"]]:
		_check(NombrarLinea._en_letrero(x[0]) == x[1], "el nombre «%s» no se corta mal (%s)" % [x[0], NombrarLinea._en_letrero(x[0])])
	var reales := {}
	for e in m.red([])["est"]:
		reales[String(e["n"])] = true
	for x in [Vector2(.44, .60), Vector2(.62, .52), Vector2(.75, .30), Vector2(.25, .42)]:
		p.mapa.restaurar(PackedVector2Array([x, x + Vector2(.02, .012), x + Vector2(.04, -.01), x + Vector2(.06, .01), x + Vector2(.08, 0)]), Vector2.INF)
		var vistos := {}
		var sug := NombrarLinea.sugeridos(p)
		for k in range(sug.size()):
			_check(not vistos.has(sug[k]) and sug[k].length() <= 26 and (p.mapa.combina.has(k) or not reales.has(sug[k])), "nombre propio y entero (%s)" % str(sug))
			vistos[sug[k]] = true
	p.mapa.restaurar(tenia, Vector2.INF, con_ids)
	p.nombre = "Línea Norte"
	p.nombres = con_nombre
	p._guardar_borrador()


func _ampliar(m: MotorTurno) -> void:
	m.estado.pa_actual = 10
	m.estado.indicadores["fiscal"] = 90.0
	var p := await _abrir(m)
	(p._chips["l:P2"] as Button).pressed.emit()
	_check(p.linea == "P2" and p.modo == "viaducto", "ampliar toma el tipo de su línea")
	var punta := p.mapa.puntas[1]
	_tocar(p.mapa, punta + Vector2(0.005, -0.05))
	_check(p.mapa.punta == punta and p.mapa.est.size() == 1, "la ampliación sale de la punta más cercana al toque")
	_check(bool(p.veredicto["ok"]), "se puede aprobar: %s" % p.veredicto.get("razon"))
	p._aprobar()
	_check((m.estado.lineas_jugador[1].get("ampliaciones", []) as Array).size() == 1, "la ampliación queda en obras")
	await process_frame
