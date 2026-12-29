extends SceneTree
## Modo historia (ronda 13, «Súmalas todas», dueño, 16-dic-2026): escenarios de un año con punto de partida y objetivos fijos.
## Datos válidos (3 a 5 escenarios, 3 a 5 objetivos medibles, cartas, metas, indicadores y obras que existen), la partida empieza
## en la semana 1 de gobierno con la economía y la obra del escenario, termina a las 52 semanas, se reproduce exacta desde el
## guardado, los objetivos y las estrellas se calculan bien (cumplidos, en camino, fallidos, gobierno caído), la sección no entra en
## la huella de los datos, y la interfaz: menú, pantalla de escenarios a 390 px, pastilla y hoja de objetivos, y el final.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _textos(raiz: Node) -> Array[String]:
	var r: Array[String] = []
	for n in raiz.find_children("*", "Control", true, false):
		if n is Label:
			r.append((n as Label).text)
		elif n is Button:
			r.append((n as Button).text)
	return r


func _datos(datos: Dictionary) -> void:
	var leyes: Dictionary = datos["leyes"]
	var lista := ModoHistoria.escenarios(leyes)
	_check(lista.size() >= 3 and lista.size() <= 5, "entre 3 y 5 escenarios (%d)" % lista.size())
	var cartas := {}
	for c in datos["cartas"]:
		cartas[String(c["id"])] = c
	var sectores := {}
	for mt in datos["metas"]:
		sectores[String(mt["sector"])] = int(sectores.get(String(mt["sector"]), 0)) + 1
	var eco := {}
	for ind in leyes["economia"]["indicadores"]:
		eco[String(ind["id"])] = true
	var ids := {}
	for e in lista:
		var id := String(e["id"])
		_check(not ids.has(id), "id de escenario único: " + id)
		ids[id] = true
		for k in ["nombre", "resumen", "contexto"]:
			_check(String(e[k]).length() > 0 and String(e[k]).length() <= 260, "%s.%s con texto de 1 a 260 caracteres" % [id, k])
		_check(String(e["contexto"]).contains("ficticio"), id + ": el contexto dice que el escenario es ficticio")
		var objs: Array = e["objetivos"]
		_check(objs.size() >= 3 and objs.size() <= 5, "%s: entre 3 y 5 objetivos (%d)" % [id, objs.size()])
		for o in objs:
			var oid := "%s.%s" % [id, o["id"]]
			_check(String(o["texto"]).length() <= 260 and String(o.get("pista", "")).length() <= 260 and String(o["texto"]) != "", oid + ": textos de hasta 260 caracteres")
			match String(o["tipo"]):
				"indicador":
					_check(ValidarGuardado.INDICADORES.has(String(o["dato"])) and ModoHistoria.OPS.has(String(o["op"])), oid + ": indicador y operador válidos")
				"economia":
					_check(eco.has(String(o["dato"])) and ModoHistoria.OPS.has(String(o["op"])), oid + ": indicador económico y operador válidos")
				"aprobacion_minima":
					_check(float(o["valor"]) > 0.0 and float(o["valor"]) < float(e["indicadores"]["aprobacion"]), oid + ": el piso queda bajo la aprobación de partida")
				"ley":
					for c in o["cartas"]:
						var carta: Dictionary = cartas.get(String(c), {})
						_check(not carta.is_empty() and carta["requisitos"]["ley"] != null, oid + ": la carta %s existe y es una ley" % c)
				"leyes":
					_check(int(o["n"]) >= 1, oid + ": cuántas leyes")
				"metas":
					_check(int(sectores.get(String(o["sector"]), 0)) >= int(o["n"]), oid + ": el sector %s tiene %d metas" % [o["sector"], int(o["n"])])
				"obra":
					_check((e["obras"] as Array).any(func(ob: Dictionary) -> bool: return String(ob["id"]) == String(o["obra"])), oid + ": la obra es del escenario")
				_:
					_check(false, oid + ": tipo desconocido " + String(o["tipo"]))
		var p := ModoHistoria.partido(e, datos)
		_check(ValidarGuardado.partido_valido(p), id + ": el partido del escenario pasa la validación del guardado")
	var cal: Array = leyes["modo_historia"]["calificaciones"]
	_check(ModoHistoria.calificacion(leyes, 4, 4, false)["estrellas"] == 3 and ModoHistoria.calificacion(leyes, 3, 4, false)["estrellas"] == 2
		and ModoHistoria.calificacion(leyes, 2, 4, false)["estrellas"] == 1 and ModoHistoria.calificacion(leyes, 0, 4, false)["estrellas"] == 0
		and ModoHistoria.calificacion(leyes, 4, 4, true)["estrellas"] == 0 and cal.size() == 4, "estrellas por fracción cumplida (4/4: 3, 3/4: 2, 2/4: 1, 0: 0; caído: 0)")


func _inicio_y_replay(datos: Dictionary) -> void:
	var leyes: Dictionary = datos["leyes"]
	var esc := ModoHistoria.escenario(leyes, "linea_sur")
	var m := Partida.crear(datos, int(esc["semilla"]), ModoHistoria.partido(esc, datos))
	_check(m.estado.etapa == "gobierno" and m.estado.turno_actual == 1 and not m.estado.extra.has("previa"), "el escenario empieza en la semana 1 de gobierno, sin etapa previa ni campaña")
	_check(m.mandato.es_corta() and m.turnos_mandato() == int(leyes["partida_corta"]["semanas_gobierno"]), "el escenario es una partida corta de 52 semanas")
	_check(Barras.fecha_iso(leyes, m.estado.etapa, 1, 1, m.estado.ciclo, m.estado.dias_carrera, false) == "2026-03-11", "la semana 1 es la del cambio de mando (11 de marzo de 2026)")
	var obra: Dictionary = {}
	for o in m.estado.obras_en_curso:
		if String(o.get("historia", "")) == "linea_sur":
			obra = o
	_check(not obra.is_empty() and int(obra["dias_avanzados"]) >= roundi(0.6 * float(obra["dias_totales"])), "la Línea Sur parte a medio construir")
	_check(int(obra["fase"]) == MotorObras.fase_de(obra) and int(obra["fase"]) > 1, "y en la etapa que le toca desde el primer día (%d)" % int(obra["fase"]))
	var esc2 := ModoHistoria.escenario(leyes, "lista_espera")
	var m2 := Partida.crear(datos, int(esc2["semilla"]), ModoHistoria.partido(esc2, datos))
	var inicial := 0.0
	for ind in leyes["economia"]["indicadores"]:
		if ind["id"] == "listas_espera":
			inicial = float(ind["inicial"])
	_check(float(m2.estado.economia["serie"][0]["valores"]["listas_espera"]) >= inicial + 300.0, "la lista de espera parte alta (semana 0)")
	_check(is_equal_approx(float(m2.estado.partido["indicadores_iniciales"]["fiscal"]), float(esc2["indicadores"]["fiscal"])), "los indicadores de partida son los del escenario")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in range(6):
		if i == 1:
			m.acelerar_proyecto(0)
			m.agenda.presentar(String(m.agenda.agenda_catalogo("transportes")[0]["carta_id"]), "simple")
		Bots.jugar_turno(m, "humano", rng)
		m.terminar_turno()
	var g := m.estado.exportar_guardado("x")
	var r := Partida.reproducir(datos, JSON.parse_string(JSON.stringify(g)))
	_check(r != null and r.estado.calcular_huella() == m.estado.calcular_huella(), "el escenario se reproduce exacto desde el guardado")
	_check(r != null and JSON.stringify(ModoHistoria.objetivos(r, leyes)) == JSON.stringify(ModoHistoria.objetivos(m, leyes)), "los objetivos reproducidos son los mismos")
	var malo := g.duplicate(true)
	malo["partido"]["historia"]["obras"][0]["avance"] = 3.0
	_check(not ValidarGuardado.guardado_valido(malo), "una obra heredada con avance fuera de 0 a 1 se descarta")
	malo["partido"]["historia"] = "linea_sur"
	_check(not ValidarGuardado.guardado_valido(malo), "un modo historia que no es diccionario se descarta")
	var normal := ModoHistoria.partido(esc, datos)
	normal.erase("historia")
	normal["previa"] = true
	var m0 := Partida.crear(datos, int(esc["semilla"]), normal)
	_check(m0.estado.etapa == "previa" and m0.estado.obras_en_curso.is_empty(), "sin «historia» la partida empieza como siempre (etapa previa, sin obras)")
	var sin := datos.duplicate()
	sin["leyes"] = (datos["leyes"] as Dictionary).duplicate()
	(sin["leyes"] as Dictionary).erase("modo_historia")
	_check(Datos.huella(datos) == Datos.huella(sin), "modo_historia no entra en la huella de los datos")
	for x in [m, m2, m0, r]:
		if x != null:
			x.cerrar()


func _estado_de(lista: Array, id: String) -> String:
	for o in lista:
		if String(o["id"]) == id:
			return String(o["estado"])
	return ""


func _objetivos(datos: Dictionary) -> void:
	var leyes: Dictionary = datos["leyes"]
	var esc := ModoHistoria.escenario(leyes, "lista_espera")
	var m := Partida.crear(datos, int(esc["semilla"]), ModoHistoria.partido(esc, datos))
	var o := ModoHistoria.objetivos(m, leyes)
	_check(o.size() == (esc["objetivos"] as Array).size() and _estado_de(o, "reforma") == "pendiente" and _estado_de(o, "plan") == "pendiente", "al empezar, los hitos están pendientes")
	_check(_estado_de(o, "apoyo") == "en_camino" and _estado_de(o, "espera") == "pendiente", "la aprobación de partida ya cumple (en camino) y la lista de espera no")
	m.agenda.presentar("sal_reforma_isapres", "inmediata")
	_check(ModoHistoria.objetivos(m, leyes).any(func(x: Dictionary) -> bool: return String(x["id"]) == "reforma" and bool(x["tramite"])), "la reforma presentada figura en trámite")
	var semanas := 0
	while semanas < 12 and _estado_de(ModoHistoria.objetivos(m, leyes), "reforma") != "logrado":
		if bool(m.mod.tabla.verificar("indicaciones", "sal_reforma_isapres", "")["ok"]):
			m.mod.tabla.decidir("indicaciones", "sal_reforma_isapres")  # r17: si la comisión la congela, el jugador acepta las indicaciones
		m.terminar_turno()
		semanas += 1
	_check(_estado_de(ModoHistoria.objetivos(m, leyes), "reforma") == "logrado", "aprobar la reforma cumple el objetivo (%d semanas)" % semanas)
	for id in ["meta_salud_1", "meta_salud_2", "meta_salud_3"]:
		var hecho := false
		for _i in range(4):
			if bool(m.buscar_meta(id)["ok"]):
				hecho = true
				break
			m.terminar_turno()
		_check(hecho, "se puede cumplir " + id)
	_check(_estado_de(ModoHistoria.objetivos(m, leyes), "plan") == "logrado", "las tres metas de salud cumplen el plan")
	var r := ModoHistoria.resultado(m, leyes)
	_check(not bool(r["terminado"]) and int(r["cumplidos"]) == 2 and int(r["semanas"]) == 52, "en curso: 2 cumplidos de 4 (%s)" % r)
	m.estado.etapa = "fin_mandato"
	m.estado.indicadores["aprobacion"] = 20.0
	var fin := ModoHistoria.objetivos(m, leyes)
	_check(_estado_de(fin, "apoyo") == "fallido" and _estado_de(fin, "reforma") == "logrado", "al cierre, la aprobación baja no cumple y los hitos logrados siguen")
	r = ModoHistoria.resultado(m, leyes)
	_check(bool(r["terminado"]) and int(r["estrellas"]) == (1 if int(r["cumplidos"]) == 2 else int(r["estrellas"])) and String(r["calificacion"]) != "", "calificación final con estrellas (%s)" % r)
	m.estado.etapa = "crisis"
	_check(int(ModoHistoria.resultado(m, leyes)["estrellas"]) == 0 and String(ModoHistoria.resultado(m, leyes)["calificacion"]) == "Gobierno caído", "un gobierno caído vale 0 estrellas")
	m.cerrar()
	var esc3 := ModoHistoria.escenario(leyes, "linea_sur")
	var m3 := Partida.crear(datos, int(esc3["semilla"]), ModoHistoria.partido(esc3, datos))
	m3.estado.obras_en_curso[0]["dias_avanzados"] = int(m3.estado.obras_en_curso[0]["dias_totales"]) - 1  # a un día: con el ritmo de las obras de main (§R7, < 1) una semana avanza menos de 7 días
	for _i in range(6):  # una semana con retraso no avanza (el escenario parte con riesgo alto): a lo más unas semanas
		m3.terminar_turno()
		if m3.estado.obras_en_curso.is_empty():
			break
	_check(_estado_de(ModoHistoria.objetivos(m3, leyes), "linea") == "logrado", "inaugurar la obra heredada cumple el objetivo")
	m3.estado.registrar_accion("cierre_turno", {"aprobacion": 10.0})
	_check(_estado_de(ModoHistoria.objetivos(m3, leyes), "piso") == "fallido", "una semana bajo el piso pierde el objetivo de aprobación mínima")
	m3.cerrar()
	var m4 := Partida.crear(datos, 7, ModoHistoria.partido(ModoHistoria.escenario(leyes, "barrios"), datos))
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var g := 0
	while m4.estado.etapa == "gobierno" and g < 60:
		g += 1
		Bots.jugar_turno(m4, "estratega", rng)
		m4.terminar_turno()
	_check(m4.estado.etapa != "gobierno" and (m4.estado.etapa == "crisis" or int(m4.estado.resultado_final.get("turnos", 0)) == 53), "el escenario termina tras sus 52 semanas (%s, turno %d)" % [m4.estado.etapa, m4.estado.turno_actual])
	var rf := ModoHistoria.resultado(m4, leyes)
	_check(bool(rf["terminado"]) and int(rf["cumplidos"]) + ModoHistoria.objetivos(m4, leyes).filter(func(x: Dictionary) -> bool: return String(x["estado"]) == "fallido").size() == int(rf["total"]),
		"al terminar, cada objetivo queda cumplido o no cumplido (%s)" % rf)
	RegistroHistoria.ruta = "user://prueba_historia_mejores.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(RegistroHistoria.ruta))
	var rec := RegistroHistoria.registrar(m4, leyes)
	_check(bool(rec.get("record", false)) and int(RegistroHistoria.mejor("barrios")["estrellas"]) == int(rf["estrellas"]), "el primer final queda como tu mejor resultado")
	RegistroHistoria.registrar(m4, leyes)
	_check((RegistroHistoria.mejor("barrios")["huellas"] as Array).size() == 1, "volver a ver el final no lo anota de nuevo")
	m4.cerrar()


func _pantallas(datos: Dictionary) -> void:
	var menu := PantallaMenu.new()
	menu.datos = datos
	root.add_child(menu)
	await process_frame
	var b := menu.find_child("ModoHistoria", true, false) as Button
	_check(b != null and b.get_global_rect().size.y >= 44.0, "el menú ofrece «Modo historia» con zona táctil de 44 px")
	var recibido := []
	menu.desafio.connect(func(p: Dictionary, s: int) -> void: recibido.append([p, s]))
	b.pressed.emit()
	await process_frame
	await process_frame
	var ph := menu.find_children("*", "PantallaHistoria", true, false)
	_check(ph.size() == 1, "el botón abre la pantalla de escenarios")
	if ph.size() == 1:
		var ancho := (ph[0] as Control).get_viewport_rect().size.x
		var jugar := ph[0].find_children("Jugar_*", "Button", true, false)
		_check(jugar.size() == ModoHistoria.escenarios(datos["leyes"]).size(), "un botón «Jugar este año» por escenario")
		for bj: Button in jugar:
			_check(bj.get_global_rect().end.x <= ancho + 0.5 and bj.get_global_rect().size.y >= 44.0, "%s cabe en %d px y mide al menos 44 px" % [bj.name, ancho])
		var txt := _textos(ph[0])
		_check(txt.has("La lista de espera") and txt.has("OBJETIVOS"), "la pantalla muestra los escenarios y sus objetivos")
		(ph[0].find_child("Jugar_lista_espera", true, false) as Button).pressed.emit()
		_check(recibido.size() == 1 and String(recibido[0][0]["historia"]["id"]) == "lista_espera" and int(recibido[0][1]) == int(ModoHistoria.escenario(datos["leyes"], "lista_espera")["semilla"]), "«Jugar este año» entrega el partido y la semilla del escenario")
	menu.queue_free()
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(main.RUTA_ULTIMA))
	var esc := ModoHistoria.escenario(datos["leyes"], "barrios")
	(main._pantalla as PantallaMenu).desafio.emit(ModoHistoria.partido(esc, datos), int(esc["semilla"]))
	await process_frame
	await process_frame
	_check(main.motor != null and main.motor.estado.etapa == "gobierno" and main.motor.estado.semilla == int(esc["semilla"]), "el menú arranca el escenario gobernando, con su semilla")
	_check(not FileAccess.file_exists(main.RUTA_ULTIMA), "el escenario no pasa a ser la configuración de «Partida rápida»")
	var dia := main._pantalla as PantallaDia
	_check(dia != null, "el escenario abre la pantalla del día (sin gabinete ni «Arma tu partido»)")
	if dia != null:
		var p := dia.find_child("AccesoObjetivos", true, false) as Button
		_check(p != null and p.is_visible_in_tree() and p.get_global_rect().size.y >= 44.0, "la pastilla «Objetivos» está a la vista sobre el mapa")
		if p != null:
			var g := p.find_child("Pendientes", true, false) as Label
			_check(g != null and g.text.strip_edges() == "0/5", "la pastilla dice cuántos objetivos llevas (%s)" % (g.text if g != null else "nada"))
			_check(p.get_global_rect().end.x <= dia.get_viewport_rect().size.x, "la pastilla cabe en la pantalla")
			var intro := dia.find_child("HojaObjetivos", true, false)
			_check(intro != null and _textos(intro).has("Empezar el año"), "la primera semana abre la situación y los objetivos («Empezar el año»)")
			if intro != null:
				intro.free()
			p.pressed.emit()
			await process_frame
			var hoja := dia.find_child("HojaObjetivos", true, false)
			_check(hoja != null and _textos(hoja).has("Cerrar") and hoja.find_children("*", "ProgressBar", true, false).size() == 5, "la hoja muestra los 5 objetivos con su barra")
			if hoja != null:
				hoja.queue_free()
	main.queue_free()
	await process_frame
	RegistroHistoria.ruta = "user://prueba_historia_fin.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(RegistroHistoria.ruta))
	var m := Partida.crear(datos, 9, ModoHistoria.partido(ModoHistoria.escenario(datos["leyes"], "caja_vacia"), datos))
	m.estado.etapa = "fin_mandato"
	m.estado.resultado_final = {"motivo": "fin_mandato", "puntaje": 400, "aprobacion": 47.0, "turnos": 53}
	var f := PantallaFin.new()
	f.motor = m
	f.datos = datos
	root.add_child(f)
	await process_frame
	var sec := f.find_child("ResultadoHistoria", true, false)
	_check(sec != null and sec.find_child("Estrellas", true, false) != null, "el final del escenario muestra las estrellas y los objetivos")
	_check(not f.find_children("*", "Button", true, false).any(func(x: Button) -> bool: return x.text.begins_with("Seguir tu carrera") and x.is_visible_in_tree()), "el escenario no ofrece seguir la carrera")
	_check(not RegistroHistoria.mejor("caja_vacia").is_empty(), "el final anota tu resultado en el escenario")
	_check(_textos(f).any(func(x: String) -> bool: return x.begins_with("Completaste el año del escenario «Caja vacía»")) and not _textos(f).any(func(x: String) -> bool: return x.contains("Art. 25")),
		"el final nombra el escenario y no la nota del mandato de 4 años")
	f.queue_free()
	await process_frame
	m.cerrar()


func _correr() -> void:
	var datos := Datos.cargar_todo()
	_datos(datos)
	_inicio_y_replay(datos)
	_objetivos(datos)
	await _pantallas(datos)
	print("test_modo_historia: %s" % ("OK" if _fallos == 0 else "%d FALLOS" % _fallos))
	quit(1 if _fallos > 0 else 0)
