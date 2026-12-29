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
	await _cartas(datos, partido)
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
	_tocar(p.mapa, Vector2(.4, .5))
	_check(p.mapa.est.is_empty() and p.mapa._aviso.visible, "sin carta elegida, el mapa pide elegir una")
	_tipo(p, "metro")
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
	await _al_borde(p)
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
		_tipo(p, modo)
		_check(p.fase == "traza" and p.modo == modo and String(p.estudio["modo"]) == modo, "cambiar a %s rehace el análisis" % modo)
	p.mapa.deshacer()
	_check(p.modo == "buses" and p.mapa.est == antes, "deshacer devuelve el tipo anterior y no toca las estaciones")
	p.mapa.rehacer()
	_check(p.modo == "metro", "rehacer lo repone")
	for _i in range(3):
		await process_frame
	_cabe(p)
	await _presentar(p)
	_cabe(p)
	var h := p._hoja
	(h.find_child("DarVuelta", true, false) as Button).pressed.emit()
	for _i in range(3):
		await process_frame
	_cabe(p)
	_check(h.cara == "reverso" and h.find_child("ReversoLinea", true, false) != null, "la carta se da vuelta y explica la nota")
	(h.find_child("TodoElAnalisis", true, false) as Button).pressed.emit()
	for _i in range(3):
		await process_frame
	_cabe(p)
	var rollo := p.find_child("ScrollAnalisis", true, false) as ScrollContainer
	_check(rollo != null and rollo.size.y > 200.0, "el análisis tiene alto para leer")
	_check(rollo.get_child(0).get_combined_minimum_size().x <= rollo.size.x + 1.0, "el análisis no se sale a lo ancho (%.0f de %.0f)" % [rollo.get_child(0).get_combined_minimum_size().x, rollo.size.x])
	await _hojear(p, h)
	p._atras()
	_check(h.cara == "reverso", "atrás cierra el análisis y deja el reverso")
	p._atras()
	_check(p.fase == "carta" and p._hoja == h and h.cara == "carta", "atrás vuelve a la carta")
	await _bautizar(p, h)
	var ok := p.find_child("AprobarLinea", true, false) as Button
	_check(ok.disabled, "recién llegada la carta no se puede aprobar de un doble toque")
	await create_timer(HojaProyecto.ESPERA + 0.2).timeout
	ok = p.find_child("AprobarLinea", true, false) as Button
	_check(not ok.disabled, "y un momento después sí")
	ok.pressed.emit()
	_check(m.estado.lineas_jugador.size() == 6 and String(m.estado.lineas_jugador[5]["nombre"]) == "Línea Norte", "la sexta queda aprobada con su nombre")
	_check((m.estado.lineas_jugador[5]["nombres_estaciones"] as Array).has("Plaza Ñuble"), "y sus estaciones con los suyos")
	await process_frame


func _hojear(p: PantallaLinea, h: HojaProyecto) -> void:
	## El análisis es un mazo: todas las cartas caben, se pasan deslizando y tocando, y después de la última viene la primera.
	var mazo := h.find_child("MazoAnalisis", true, false) as MazoAnalisis
	var n := mazo._cartas.size()
	_check(n == 8 and mazo.cual == 0, "el análisis son ocho cartas y parte por la del equipo")
	for i in range(1, n):
		mazo.ir(i)
		for _k in range(3):
			await process_frame
		_cabe(p)
		var hoja: Control = mazo._rollo.get_child(0)
		_check(hoja.get_combined_minimum_size().x <= mazo._rollo.size.x + 1.0, "la carta «%s» cabe a lo ancho" % mazo._cartas[i]["largo"])
	mazo.ir(n)
	_check(mazo.cual == 0, "después de la última viene la primera")
	var desde := mazo._rollo.get_global_rect().get_center()
	for x in [[desde, true], [desde - Vector2(90, 6), false]]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.position = x[0]
		ev.pressed = x[1]
		mazo._input(ev)
	_check(mazo.cual == 1, "deslizar hacia la izquierda pasa a la que sigue")
	if mazo._mano != null:
		mazo._mano._tocar("gente")
		_check(String(mazo._cartas[mazo.cual]["id"]) == "gente", "tocar una carta del abanico la pone al frente")
	await process_frame


func _al_borde(p: PantallaLinea) -> void:
	## Llevar una estación al borde corre el mapa; al medio, no.
	var zoom := p.mapa.zoom
	var pan := p.mapa.pan
	p.mapa._movio = true
	p.mapa.zoom = 3.5
	p.mapa.pan = p.mapa._libre().get_center() - UrbanoBase.a_px([p.mapa.est[2].x, p.mapa.est[2].y], p.mapa.size, EditorLinea.MARGEN) * 3.5
	p.mapa._limitar()
	var antes := p.mapa.est.duplicate()
	var aqui := p.mapa._px(antes[2])
	for lugar in [p.mapa._libre().get_center() + Vector2(14, 14), Vector2(6, aqui.y)]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = true
		e.position = p.mapa._px(p.mapa.est[2])
		p.mapa._gui_input(e)
		var mv := InputEventMouseMotion.new()
		mv.position = lugar
		mv.relative = lugar - e.position
		p.mapa._gui_input(mv)
		var quieto := p.mapa.pan
		for _i in range(12):
			await process_frame
		_check((p.mapa.pan == quieto) == (lugar.x > 100.0), "el mapa se corre solo en el borde (%s: %s → %s)" % [lugar, quieto, p.mapa.pan])
		var s := e.duplicate() as InputEventMouseButton
		s.pressed = false
		s.position = lugar
		p.mapa._gui_input(s)
	while p.mapa.est != antes:
		p.mapa.deshacer()
	p.mapa.zoom = zoom
	p.mapa.pan = pan
	p.mapa._limitar()


func _bautizar(p: PantallaLinea, h: HojaProyecto) -> void:
	## Los nombres se ponen tocando cada estación en el mapa de la carta.
	(h.find_child("PonerNombres", true, false) as Button).pressed.emit()
	for _i in range(3):
		await process_frame
	_cabe(p)
	var letrero := h.find_child("LetreroLinea", true, false) as LetreroLinea
	var campo := h.find_child("NombreEnLetrero", true, false) as LineEdit
	_check(letrero.sel == -1 and campo.text == p.nombre, "parte por el nombre de la línea")
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = letrero._mapa._al_plano() * letrero._mapa.est[2]
	_check(Rect2(Vector2.ZERO, letrero._mapa.size).has_point(e.position), "la estación se ve en el mapa de la carta")
	letrero._mapa._gui_input(e)
	_check(letrero.sel == 2, "tocar una estación abre su letrero (%d)" % letrero.sel)
	var antes := p.nombre_propio(2)
	campo.text_changed.emit("Los Aromos")
	_check(p.nombre_propio(2) == "Los Aromos", "lo escrito queda en esa estación")
	campo.text_changed.emit(antes)
	letrero._ir(p.mapa.est.size())
	_check(letrero.sel == -1, "después de la última se vuelve a la línea")
	(h.find_child("NombresListos", true, false) as Button).pressed.emit()
	await process_frame
	_check(h.cara == "carta", "«Listo» vuelve a la carta")


func _tipo(p: PantallaLinea, modo: String) -> void:
	p._ir_a("tipo")
	p.mesa.mano.elegir(modo)
	p._seguir()


func _presentar(p: PantallaLinea, cual: int = 0) -> void:
	## Pasa por todas las decisiones con la opción `cual` de cada una.
	p.mesa.mano.elegir("proyecto")
	p._seguir()
	_check(p.fase == "decide", "presentar lleva a las decisiones")
	var vueltas := 0
	while p.fase == "decide" and vueltas < 9:
		vueltas += 1
		for _i in range(3):
			await process_frame
		_cabe(p)
		var ops: Array = p.presenta.pasos[p.presenta.paso]["opciones"]
		p.mesa.mano.elegir(String(ops[mini(cual, ops.size() - 1)]["id"]))
		p._seguir()
	_check(p.fase == "carta" and p._hoja != null, "tras las decisiones queda la carta final (%s)" % p.fase)


func _cartas(datos: Dictionary, partido: Dictionary) -> void:
	## Lo que rompía el flujo de cartas (repaso del 28-dic-2026): la alcaldía, el mapa mientras se decide, atrás, el doble toque y las salidas.
	_donde = "cartas"
	Idioma.aplicar("es")
	Disposicion.escritorio = false
	root.size = Vector2i(390, 844)
	root.content_scale_size = root.size
	var m := Partida.crear(datos, 11, partido)
	m.estado.etapa = "gobierno"
	Cap.con_cinco(m)
	var p := await _abrir(m)
	p.mesa.mano.elegir("tren")
	_salir(p)
	p = await _abrir(m)
	_check(p.modo == "metro", "mirar un tipo sin elegirlo no lo cambia")
	p.mesa.mano.elegir("tren")
	_tocar(p.mapa, Vector2(.3, .5))
	_check(p.modo == "tren" and p.fase == "traza" and p.mapa.est.size() == 1, "tocar el mapa con una carta elegida parte con esa carta")
	p.mapa.borrar()
	_tipo(p, "metro")
	for q in Cap.SEXTA:
		_tocar(p.mapa, Vector2(q[0], q[1]))
	var est := p.mapa.est.duplicate()
	var costo := float(p.estudio["costo"])
	# doble toque: el botón descansa al cambiar lo que hace
	p.mesa._pedir()
	_check(p.fase == "traza", "un toque pegado al anterior no presenta el proyecto")
	await create_timer(MesaObra.PAUSA_MS / 1000.0 + 0.1).timeout
	p.mesa._pedir()
	_check(p.fase == "decide", "un momento después sí")
	# el mapa se mira, no se cambia
	_tocar(p.mapa, Vector2(.30, .60))
	_raton(p.mapa, p.mapa._px(est[2]), p.mapa._px(est[2]) + Vector2(40, 30))
	_check(p.mapa.est == est and p.fase == "decide", "mientras se decide, el mapa no cambia el trazado")
	var ids: Array = p.presenta.pasos.map(func(d: Dictionary) -> String: return String(d["id"]))
	_check(ids[-1] == "ritmo" and ids.size() >= 2, "la última decisión es el ritmo: %s" % [ids])
	var op: String = p.presenta.pasos[0]["opciones"][1]["id"]
	p.mesa.mano.elegir(op)
	p._seguir()
	_check(p.presenta.paso == 1 and p.presenta.mazo.size() == 1 and p.dec.size() == 1, "elegir avanza y junta la carta")
	p._atras()
	_check(p.fase == "decide" and p.presenta.paso == 0 and p.dec.is_empty() and p.presenta.mazo.is_empty() and is_equal_approx(float(p.estudio["costo"]), costo), "atrás devuelve una sola decisión y su costo")
	p._atras()
	_check(p.fase == "traza" and p.mapa.est == est and not p.mapa.fijo, "en la primera, atrás vuelve al mapa")
	await _presentar(p, 1)
	_check(float(p.estudio["costo"]) != costo and not p.presenta.decididas().is_empty(), "lo decidido cambia la línea y se lee en la carta")
	p._atras()
	_check(p.fase == "decide" and p.presenta.paso == p.presenta.pasos.size() - 1, "de la carta final, atrás va a la última decisión")
	p._volver_al_mapa()
	_check(p.dec.is_empty() and p.ritmo == "normal" and is_equal_approx(float(p.estudio["costo"]), costo), "seguir trazando parte sin decisiones pegadas")
	# la alcaldía pide una estación: se pone, no saca de las decisiones, y al volver se quita
	p.presenta.empezar()
	var medio := LineasLibres.ajustar((est[2] + est[3]) * 0.5)
	p._ir_a_decidir()
	for d in DecisionesLinea.lista(p.l):
		if String(d["id"]) == "alcalde":
			p.presenta.pasos.insert(0, (d as Dictionary).merged({"datos": {"comuna": "Cerrillos", "p": medio, "tramo": 2}}))
	p.presenta.mostrar()
	p.mesa.mano.elegir("si")
	p._seguir()
	_check(p.fase == "decide" and p.presenta.paso == 1 and p.mapa.est.size() == est.size() + 1 and p.mapa.est[3] == medio, "decirle que sí a la alcaldía pone la estación y sigue decidiendo (%s)" % p.fase)
	p._volver_al_mapa()
	_check(p.mapa.est == est, "al volver al mapa, la estación de la alcaldía no queda pegada")
	# atrás nunca cierra de golpe
	p._ir_a("mias")
	p._atras()
	_check(p.fase == "tipo", "de elegir cuál ampliar se vuelve a los tipos")
	p._atras()
	_check(p.fase == "traza", "y de los tipos, al trazado")
	# un consejo se juega y se deshace
	while p.is_processing():
		await process_frame
	_check(not p.consejos.is_empty() and p.consejos.all(func(c: Dictionary) -> bool: return float(c["nota"]) >= float(p.estudio["nota"])), "los consejos suben la nota")
	var plan_antes := p.plan()
	p.mesa.mano.elegir("c0")
	_check(p.mapa.resalte.has("p") == p.consejos[0].has("p"), "la carta elegida se marca en el mapa")
	p._seguir()
	_check(p.plan() != plan_antes, "jugar el consejo cambia el plan")
	p.mapa.deshacer()
	_check(p.plan() == plan_antes, "y se puede deshacer")
	m.estado.indicadores["fiscal"] = 2.0
	p.analizar()
	_check(not bool(p.veredicto["ok"]) and not p.mesa.boton.disabled, "sin caja se puede presentar: una concesión la baja a la mitad (%s)" % p.veredicto["razon"])
	m.estado.indicadores["fiscal"] = 70.0
	m.estado.pa_actual = 0
	p.analizar()
	_check(p.mesa.boton.disabled, "sin movimientos no se presenta")
	_salir(p)
	BorradorLinea._todos = {}


func _salir(p: PantallaLinea) -> void:
	p._salir()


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
	BorradorLinea.guardar(p)
	var otra := PantallaLinea.crear(p.motor)
	root.add_child(otra)
	otra.mapa.poner(Vector2(.30, .75))
	_check(otra.mapa.est.size() == tenia.size() and not (otra.nombres_finales()["estaciones"] as Array).has("Mi Barrio"), "el nombre de una estación quitada pasa a otra al salir y volver")
	otra.free()
	p.mapa.restaurar(PackedVector2Array([m.red(p.l.propias())["est"][0]["p"], Vector2(.2, .7), Vector2(.23, .7)]), Vector2.INF)
	for x in [["Hernando de Magallanes", "Hernando de Magallanes"], ["Universidad de Santiago", "Universidad de Santiago"], ["Presidente Pedro Aguirre Cerda", "Pedro Aguirre Cerda"], ["Departamental Poniente", "Departamental Poniente"], ["San José de la Estrella Oriente", "Estrella Oriente"]]:
		_check(NombresEstacion.acortar(x[0], 26) == x[1], "el nombre «%s» no se corta mal (%s)" % [x[0], NombresEstacion.acortar(x[0], 26)])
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
	BorradorLinea.guardar(p)


func _ampliar(m: MotorTurno) -> void:
	m.estado.pa_actual = 10
	m.estado.indicadores["fiscal"] = 90.0
	var p := await _abrir(m)
	p.mesa.mano.elegir("ampliar")
	p._seguir()
	_check(p.fase == "mias", "ampliar pregunta cuál")
	p.mesa.mano.elegir("l:P2")
	p._seguir()
	_check(p.linea == "P2" and p.modo == "viaducto", "ampliar toma el tipo de su línea")
	var punta := p.mapa.puntas[1]
	_tocar(p.mapa, punta + Vector2(0.005, -0.05))
	_check(p.mapa.punta == punta and p.mapa.est.size() == 1, "la ampliación sale de la punta más cercana al toque")
	_check(bool(p.veredicto["ok"]), "se puede aprobar: %s" % p.veredicto.get("razon"))
	await _presentar(p)
	_check(not p.presenta.pasos.any(func(d: Dictionary) -> bool: return String(d["id"]) in ["andenes", "trenes"]), "al ampliar no se vuelven a elegir andenes ni vehículos")
	p._aprobar()
	_check((m.estado.lineas_jugador[1].get("ampliaciones", []) as Array).size() == 1, "la ampliación queda en obras")
	await process_frame
