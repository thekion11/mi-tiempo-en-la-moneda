extends SceneTree
## Editor de escenarios, Fase 4 (§FD): inicio directo en el gobierno, bancada propia y gabinete sugerido. Una partida con «inicio»:
## «gobierno» parte en la semana 1 de gobierno con el gabinete por confirmar (como tras ganar la elección), se juega con los bots, el guardado
## valida y se reproduce igual, la instantánea la restaura igual, y un escenario sin «inicio» se comporta exactamente como antes.
## El jugador elige el inicio en cada partida (HojaInicio, «pero uno decide»): las dos opciones dan su partida, validan y se reproducen igual.

var fallos := 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		print("FALLO: ", msg)


func _muestra(id: String) -> Dictionary:
	return Datos.leer_json("res://data/escenarios/%s.json" % id)


func _con(base: Dictionary, campos: Dictionary) -> Dictionary:
	var e := base.duplicate(true)
	e.merge(campos, true)
	return e


func _partido(datos: Dictionary, esc: Variant, previa := true) -> Dictionary:
	## Como una partida nueva de la interfaz (Main._iniciar_campana): con etapa previa y semana del partido.
	var respuestas: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		respuestas.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", respuestas, datos["ideologia"])
	if previa:
		partido["previa"] = true
		partido["semana_partido"] = true
	if esc != null:
		partido["escenario"] = esc
	return partido


func _foto(m: MotorTurno, sin_partido := false) -> String:
	## Estado completo pasado por JSON (un entero del partido guardado vuelve como decimal: 15 y 15.0 son el mismo valor).
	var est: Dictionary = JSON.parse_string(JSON.stringify(Instantanea.leer(Instantanea.tomar(m, "h", "s"))["estado"]))
	if sin_partido:
		est.erase("partido")
	return JSON.stringify(est, "", true)


func _jugar(m: MotorTurno, semilla: int, semanas: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	for _s in range(semanas):
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()


func _errores(datos: Dictionary) -> void:
	var base := _muestra("chile_2025")
	var casos := [
		[{"inicio": "presidencia"}, "«inicio» va como"],
		[{"inicio": 1}, "«inicio» va como"],
		[{"bancada_propia": {"senadores": 2, "diputados": 2}}, "solo sirve si el escenario empieza en el gobierno"],
		[{"inicio": "gobierno", "bancada_propia": {"senadores": 7, "diputados": 2}}, "Tu bancada (7 senadores)"],
		[{"inicio": "gobierno", "bancada_propia": {"senadores": 2, "diputados": 7}}, "Tu bancada (7 diputados)"],
		[{"inicio": "gobierno", "bancada_propia": {"senadores": -1, "diputados": 2}}, "«bancada_propia.senadores» va de 0"],
		[{"inicio": "gobierno", "bancada_propia": {"senadores": 2}}, "«bancada_propia.diputados» va de 0"],
		[{"inicio": "gobierno", "bancada_propia": {"senadores": 2, "diputados": 2, "alcaldes": 3}}, "campo desconocido «alcaldes»"],
		[{"inicio": "gobierno", "bancada_propia": [2, 2]}, "lleva «senadores» y «diputados»"],
		[{"gabinete_sugerido": {"min_interior": "min_hacienda"}}, "no es un candidato a «min_interior»"],
		[{"gabinete_sugerido": {"min_inventado": "min_interior"}}, "no es un candidato a «min_inventado»"],
		[{"gabinete_sugerido": ["min_interior"]}, "va como {ministerio: ministro}"],
	]
	for c in casos:
		var errs := Escenario.errores(_con(base, c[0]), datos)
		_check(errs.any(func(t: String) -> bool: return t.contains(String(c[1]))), "error esperado «%s» con %s (hay %s)" % [c[1], str(c[0]), str(errs)])
		_check(not Escenario.errores(_con(base, c[0]), datos, false).is_empty(), "la seguridad también lo rechaza: %s" % str(c[0]))
	_check(not Escenario.forma_valida(_con(base, {"inicio": 3})), "forma: «inicio» debe ser texto")
	_check(not Escenario.forma_valida(_con(base, {"gabinete_sugerido": "x"})), "forma: «gabinete_sugerido» debe ser un objeto")
	_check(Escenario.forma_valida(_con(base, {"inicio": "gobierno", "bancada_propia": {"senadores": 6, "diputados": 6}})), "forma: los campos de inicio válidos pasan")
	var ok := _con(base, {"inicio": "gobierno", "bancada_propia": {"senadores": 6, "diputados": 6}})
	_check(Escenario.errores(ok, datos).is_empty(), "bancada que cabe junto a los partidos: válida (%s)" % str(Escenario.errores(ok, datos)))
	var malo := _con(base, {"inicio": "presidencia"})
	var m := Partida.crear(datos, 5, _partido(datos, malo))
	_check(not m.estado.partido.has("escenario") and m.estado.etapa == "previa", "un escenario con «inicio» no válido no se aplica: la partida empieza como siempre")


func _gobierno(datos: Dictionary) -> void:
	var esc := _con(_muestra("chile_2025"), {"inicio": "gobierno"})
	var m := Partida.crear(datos, 11, _partido(datos, esc))
	var e := m.estado
	_check(e.etapa == "gobierno" and e.turno_actual == 1 and e.dia_actual == 1 and e.ciclo == 1, "empieza en la semana 1 de gobierno (%s, semana %d)" % [e.etapa, e.turno_actual])
	_check(not e.partido.has("previa") and not e.partido.has("semana_partido"), "sin etapa previa ni semana del partido")
	_check(m.gabinete.pendiente_confirmar() and PanelGabinete.transicion_pendiente(m), "el selector del gabinete se abre en la semana 1, como tras ganar la elección")
	_check(PanelGabinete.puede_editar(m), "el gabinete se puede editar en la semana 1")
	_check(not PantallaDesarrolloPartido.corresponde(m), "no pasa por «Arma tu partido» (no hay etapa previa)")
	var umbral := float(datos["leyes"]["hemiciclo"]["umbral_victoria_presidencial"]) + float(m.mandato.nivel()["umbral_delta"])
	var asume: Array = e.registro_acciones.filter(func(a: Dictionary) -> bool: return String(a["tipo"]) == "inicio_gobierno")
	_check(asume.size() == 1 and float(asume[0]["detalle"]["aprobacion"]) >= umbral - 0.01, "asume con al menos la aprobación que pide ganar (%s); luego corre su primera semana" % str(asume))
	var cong: Dictionary = e.extra.get("congreso", {})
	_check(not cong.is_empty() and int(cong["diputados"]) > 0 and not (cong["por_region"] as Dictionary).is_empty(), "el Congreso sale de la elección conjunta de la 1ª vuelta (%s)" % str(cong.get("diputados")))
	_check(LunaDeMiel.intensidad(e, m.catalogo_leyes) > 0.0, "la luna de miel corre desde la semana 1")
	_check(not e.mano.is_empty(), "hay mano en la semana 1")
	var g0: Dictionary = e.exportar_guardado("h")
	var r0 := Partida.reproducir(datos, JSON.parse_string(JSON.stringify(g0)))
	_check(r0 != null and r0.gabinete.pendiente_confirmar() and _foto(r0) == _foto(m), "recargar antes de nombrar el gabinete: misma partida y la transición sigue pendiente")
	_check(bool(m.elegir_gabinete(e.gabinete.duplicate())["ok"]), "confirmar el gabinete preseleccionado")
	_check(not m.gabinete.pendiente_confirmar(), "confirmado el gabinete, la transición se cierra")
	_jugar(m, 11, 6)
	_check(e.etapa == "gobierno" and e.turno_actual == 7, "se juegan 6 semanas de gobierno (%s, semana %d)" % [e.etapa, e.turno_actual])
	_check(not m.gabinete.pendiente_confirmar(), "la transición no vuelve a abrirse")
	var g: Dictionary = e.exportar_guardado("h")
	var gj: Dictionary = JSON.parse_string(JSON.stringify(g))
	_check(ValidarGuardado.guardado_valido(gj), "el guardado valida")
	var r := Partida.reproducir(datos, gj)
	_check(r != null and _foto(r) == _foto(m), "reproducir el guardado da la misma partida")
	_check(r != null and int(r.estado.extra["congreso"]["diputados"]) == int(cong["diputados"]) and int(r.estado.extra["congreso"]["senadores"]) == int(cong["senadores"]), "el Congreso se reproduce igual")
	var inst := Instantanea.leer(Instantanea.tomar(m, "h", "s"))
	var rest := Instantanea.restaurar(datos, int(e.semilla), inst)
	_check(rest != null and _foto(rest) == _foto(m), "la instantánea restaura la misma partida")
	var m2 := Partida.crear(datos, 11, _partido(datos, esc))
	m2.elegir_gabinete(m2.estado.gabinete.duplicate())
	_jugar(m2, 11, 6)
	_check(_foto(m2) == _foto(m), "misma semilla y mismo escenario: misma partida")


func _bancada(datos: Dictionary) -> void:
	var esc := _con(_muestra("chile_2025"), {"inicio": "gobierno", "bancada_propia": {"senadores": 6, "diputados": 6}})
	var m := Partida.crear(datos, 3, _partido(datos, esc))
	var cong: Dictionary = m.estado.extra.get("congreso", {})
	_check(int(cong.get("senadores", -1)) == 6 and int(cong.get("diputados", -1)) == 6, "la bancada propia es la del escenario")
	_check(int(m.legal.composicion(m.estado, false)["propios"]) == 6 and int(m.legal.composicion(m.estado, true)["propios"]) == 6, "el Congreso cuenta esa bancada")
	_check(PantallaCongresoElecto.resumen(m).is_empty(), "sin elección parlamentaria no se muestra un resultado electoral")
	m.elegir_gabinete(m.estado.gabinete.duplicate())
	_jugar(m, 3, 3)
	var r := Partida.reproducir(datos, JSON.parse_string(JSON.stringify(m.estado.exportar_guardado("h"))))
	_check(r != null and _foto(r) == _foto(m), "con bancada propia el replay es idéntico")


func _gabinete(datos: Dictionary) -> void:
	var otro := ""
	var m0 := Partida.crear(datos, 4, _partido(datos, _muestra("chile_2025")))
	for mi in datos["ministros"]:
		if String(mi["ministerio"]) == "min_hacienda" and not m0.estado.gabinete.has(String(mi["id"])):
			otro = String(mi["id"])
			break
	_check(otro != "", "hay un candidato a Hacienda fuera del gabinete por defecto")
	for inicio in ["campana", "gobierno"]:
		var esc := _con(_muestra("chile_2025"), {"inicio": inicio, "gabinete_sugerido": {"min_hacienda": otro}})
		_check(Escenario.errores(esc, datos).is_empty(), "gabinete sugerido válido")
		var m := Partida.crear(datos, 4, _partido(datos, esc))
		var gab := m.estado.gabinete
		var slots := {}
		for id in gab:
			slots[m.gabinete.slot_de(id)] = true
		_check(gab.has(otro) and gab.size() == int(datos["leyes"]["gabinete"]["tamano"]) and slots.size() == gab.size(), "inicio %s: el gabinete trae al sugerido y cubre los 25 ministerios" % inicio)
		var r := Partida.reproducir(datos, JSON.parse_string(JSON.stringify(m.estado.exportar_guardado("h"))))
		_check(r != null and r.estado.gabinete == gab, "inicio %s: el gabinete sugerido se reproduce igual" % inicio)


func _como_antes(datos: Dictionary) -> void:
	## Sin «inicio» (o con «campana») todo sigue como antes de la Fase 4.
	var base := _muestra("chile_2025")
	var m := Partida.crear(datos, 9, _partido(datos, base))
	_check(m.estado.etapa == "previa" and m.estado.partido.has("previa"), "sin «inicio» la partida empieza en la etapa previa")
	_check(not m.gabinete.pendiente_confirmar(), "sin «inicio» no hay gabinete por confirmar al empezar")
	_check(not m.estado.extra.has("congreso"), "sin «inicio» el Congreso sale de la elección, no al empezar")
	var m_c := Partida.crear(datos, 9, _partido(datos, _con(base, {"inicio": "campana"})))
	Bots.jugar_previa(m)
	Bots.jugar_previa(m_c)
	_jugar(m, 9, 3)
	_jugar(m_c, 9, 3)
	_check(_foto(m, true) == _foto(m_c, true), "«inicio»: «campana» es lo mismo que no decir nada")
	var s1 := Partida.crear(datos, 9, _partido(datos, null))
	var s2 := Partida.crear(datos, 9, _partido(datos, null))
	_check(_foto(s1) == _foto(s2) and s1.estado.etapa == "previa", "sin escenario, la partida de siempre")


func _cuadros(n: int) -> void:
	for i in range(n):
		await process_frame


func _interfaz() -> void:
	## Por la interfaz: con el escenario elegido, la partida nueva salta «Arma tu partido» y abre el gabinete; continuar el guardado también.
	Movimiento.forzado = 0
	Tutorial.ruta = "user://preferencias_escenario_inicio.json"
	Tutorial.marcar_visto()
	var main: Node = (load("res://game/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _cuadros(2)
	FlujoEscenarios.elegir(_con(_muestra("chile_2025"), {"inicio": "gobierno"}), main.datos)
	var part := _partido(main.datos, null, false)
	main._iniciar_campana(part)
	await _cuadros(2)
	_check(main.motor != null and main.motor.estado.etapa == "gobierno", "la partida nueva de la interfaz empieza en el gobierno")
	_check(main._pantalla is PantallaGabinete, "la primera pantalla es la del gabinete, no «Arma tu partido» (%s)" % str(main._pantalla))
	main.mostrar_menu()
	await _cuadros(2)
	main.continuar_guardado()
	await _cuadros(2)
	_check(main._pantalla is PantallaGabinete, "al continuar el guardado sigue pendiente el gabinete")
	for r in [main.RUTA_GUARDADO, main.RUTA_RESPALDO, main.RUTA_CACHE, main.RUTA_ULTIMA]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(r))
	FlujoEscenarios.elegir(null)
	main.queue_free()
	await _cuadros(2)


func _boton(raiz: Node, nombre: String) -> Button:
	var hs := raiz.find_children(nombre, "Button", true, false).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())
	return hs[0] if not hs.is_empty() else null


func _editor(datos: Dictionary) -> void:
	## EditorInicio (pestaña General): elegir el inicio y la bancada escribe en el escenario solo lo que cambia.
	var ed := PantallaEditorEscenario.new()
	ed.datos = datos
	ed.escenario = _muestra("chile_2025")
	root.add_child(ed)
	await _cuadros(2)
	# la pestaña General ya trae el selector (PantallaEditorEscenario._general): su aviso de cambio es ed.cambio
	_check(_boton(ed, "Inicio_campana") != null and _boton(ed, "Inicio_gobierno") != null, "el selector tiene las dos opciones")
	_check(_boton(ed, "Inicio_gobierno").size.y >= 44.0, "las opciones miden al menos 44 px")
	_boton(ed, "Inicio_gobierno").pressed.emit()
	await _cuadros(1)
	_check(String(ed.escenario.get("inicio", "")) == "gobierno" and ed.sucio, "«Empieza en el gobierno» escribe inicio = gobierno")
	_check(not ed.escenario.has("bancada_propia"), "sin tocar la bancada, la elige la elección")
	var fila: Node = ed.find_children("Bancada_senadores", "HBoxContainer", true, false).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())[0]
	_boton(fila, "Mas").pressed.emit()
	await _cuadros(1)
	_check(ed.escenario.get("bancada_propia", {}) == {"senadores": 1, "diputados": 0}, "+ fija la bancada (%s)" % str(ed.escenario.get("bancada_propia")))
	_check(Escenario.errores(ed.escenario, datos).is_empty(), "el escenario editado valida (%s)" % str(Escenario.errores(ed.escenario, datos)))
	for i in range(12):
		fila = ed.find_children("Bancada_senadores", "HBoxContainer", true, false).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())[0]
		_boton(fila, "Mas").pressed.emit()
		await _cuadros(1)
	_check(int(ed.escenario["bancada_propia"]["senadores"]) == int(EditorInicio.libres(ed, ed.escenario)["senadores"]) and Escenario.errores(ed.escenario, datos).is_empty(), "la bancada no pasa de lo que dejan libre los partidos")
	_boton(ed, "BancadaEleccion").pressed.emit()
	await _cuadros(1)
	_check(not ed.escenario.has("bancada_propia"), "«Que la elija la elección» quita la bancada fija")
	_boton(ed, "Mas").pressed.emit()
	await _cuadros(1)
	_boton(ed, "Inicio_campana").pressed.emit()
	await _cuadros(1)
	_check(not ed.escenario.has("inicio") and not ed.escenario.has("bancada_propia"), "«Empieza en campaña» deja el escenario como antes")
	ed.queue_free()
	await _cuadros(1)


func _borrar(ruta: String) -> void:
	if FileAccess.file_exists(ruta):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(ruta))


func _logros(datos: Dictionary) -> void:
	## Logros de escenario aparte: una partida con escenario no suma a la colección normal, a Steam ni al contador; suma a su propia lista.
	Coleccion.prefijo = "user://prueba_inicio_col_"
	LogrosEscenario.prefijo = "user://prueba_inicio_"
	Estadisticas.ruta = "user://prueba_inicio_estadisticas.json"
	for r in [Coleccion.ruta(), LogrosEscenario.ruta(), Estadisticas.ruta]:
		_borrar(r)
	var desbloqueados: Array = []
	Coleccion.al_desbloquear = func(tipo: String, id: String) -> void: desbloqueados.append(tipo + ":" + id)
	_check(LogrosEscenario.catalogo().size() >= 4 and LogrosEscenario.catalogo().size() <= 24, "entre 4 y 24 logros de escenario (7 generales y 11 de las épocas, R25)")
	var epoca := _con(_muestra("chile_2025"), {"id": "ep_aylwin_1990", "inicio": "gobierno"})  # el id del escenario de un gobierno real del índice de épocas (Epoca.a_escenario)
	var m := Partida.crear(datos, 21, _partido(datos, epoca))
	Estadisticas.partida_empezada(m.estado.partido)
	_check(int(Estadisticas.cargar()["partidas_empezadas"]) == 0, "una partida con escenario no cuenta en las estadísticas")
	_check(LogrosEscenario.revisar(m) == ["esc_epoca"], "jugar un escenario de época da su logro (y nada más al empezar)")
	var copia_ep := Partida.crear(datos, 22, _partido(datos, _con(_muestra("chile_2025"), {"id": "ep_aylwin_1990_copia"})))
	_check(not LogrosEscenario.revisar(copia_ep).has("esc_epoca"), "una copia editada o un id inventado no da el logro de época")
	copia_ep.cerrar()
	_check(LogrosEscenario.revisar(m).is_empty(), "revisar otra vez no repite")
	m.elegir_gabinete(m.estado.gabinete.duplicate())
	m.mandato.finalizar("fin_mandato")
	var n := Coleccion.registrar_partida(m)
	_check((n["escenario"] as Array).has("esc_mandato") and (n["escenario"] as Array).has("esc_directo"), "terminar el mandato de un escenario que empezó en el gobierno (%s)" % str(n["escenario"]))
	_check(not bool(n["periodo_nuevo"]) and (n["finales"] as Array).is_empty() and (n["logros"] as Array).is_empty(), "la pantalla de fin no suma a la colección normal")
	var col := Coleccion.cargar()
	_check((col["finales"] as Dictionary).is_empty() and (col["logros"] as Dictionary).is_empty() and int(col["progreso"]["partidas"]) == 0, "la colección normal sigue vacía")
	_check(desbloqueados.is_empty(), "nada llega a Steam (Coleccion.al_desbloquear)")
	Estadisticas.al_terminar(m, n)
	_check(int(Estadisticas.cargar()["partidas_terminadas"]) == 0, "el contador anónimo no cuenta el fin de un escenario")
	_check(Coleccion.texto_nuevos(n, "").begins_with("Nuevo"), "el fin muestra los logros de escenario nuevos")
	var camp := Partida.crear(datos, 22, _partido(datos, _muestra("chile_2025"), false))
	camp.estado.registrar_accion("eleccion_presidencial", {"electo": true})
	_check(LogrosEscenario.revisar(camp).has("esc_electo"), "ganar la elección en un escenario da su logro")
	var sin := Partida.crear(datos, 23, _partido(datos, null, false))
	sin.estado.registrar_accion("eleccion_presidencial", {"electo": true})
	_check(LogrosEscenario.revisar(sin).is_empty(), "sin escenario no hay logros de escenario")
	sin.mandato.finalizar("fin_mandato")
	_check(bool(Coleccion.registrar_partida(sin)["periodo_nuevo"]), "sin escenario la colección cuenta como siempre")
	var filas := LogrosEscenario.filas()
	_check(filas.size() == LogrosEscenario.catalogo().size() and bool(filas[0]["logrado"]), "las filas de la colección van con los alcanzados primero")
	Coleccion.al_desbloquear = Callable()
	for r in [Coleccion.ruta(), LogrosEscenario.ruta(), Estadisticas.ruta]:
		_borrar(r)
	Coleccion.prefijo = "user://"
	LogrosEscenario.prefijo = "user://"
	Estadisticas.ruta = Estadisticas.RUTA


func _galeria(datos: Dictionary) -> void:
	LogrosEscenario.prefijo = "user://prueba_inicio_gal_"
	var f := FileAccess.open(LogrosEscenario.ruta(), FileAccess.WRITE)
	f.store_string(JSON.stringify({"logros": {"esc_epoca": "2026-12-22"}}))
	f.close()
	var g := GaleriaFinales.crear(datos["leyes"])
	root.add_child(g)
	await _cuadros(2)
	_check(not g.find_children("Ficha_esc_epoca", "", true, false).is_empty(), "la colección muestra los logros de escenario en su sección")
	g.queue_free()
	_borrar(LogrosEscenario.ruta())
	LogrosEscenario.prefijo = "user://"
	await _cuadros(1)


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	var datos := Datos.cargar_todo()
	_errores(datos)
	_gobierno(datos)
	_bancada(datos)
	_gabinete(datos)
	_como_antes(datos)
	_logros(datos)
	await _galeria(datos)
	await _editor(datos)
	await _interfaz()
	_eleccion(datos)
	await _hoja(datos)
	if fallos > 0:
		print("test_escenario_inicio: %d fallos" % fallos)
		quit(1)
		return
	print("test_escenario_inicio OK")
	quit(0)


func _eleccion(datos: Dictionary) -> void:
	## HojaInicio.con_inicio: la copia del escenario empieza donde eligió el jugador; valida siempre, se juega y se reproduce igual.
	for e in AlmacenEscenarios.del_juego():
		var sug := "gobierno" if e.get("inicio") == "gobierno" else "campana"  # R2-editor: cinco muestras empiezan en el gobierno con su bancada
		_check(HojaInicio.sugerido(e) == sug and HojaInicio.con_inicio(e, sug) == e, "«%s»: lo sugerido deja el escenario idéntico" % String(e["id"]))
		_check(Escenario.errores(HojaInicio.con_inicio(e, "gobierno"), datos).is_empty(), "«%s»: elegir el gobierno valida" % String(e["id"]))
	var con_bancada := _con(_muestra("chile_2025"), {"inicio": "gobierno", "bancada_propia": {"senadores": 6, "diputados": 6}})
	var a_camp := HojaInicio.con_inicio(con_bancada, "campana")
	_check(not a_camp.has("inicio") and not a_camp.has("bancada_propia") and Escenario.errores(a_camp, datos).is_empty() and con_bancada.has("bancada_propia"),
			"elegir la campaña en un escenario de gobierno quita la bancada fija de la copia (no del original) y valida")
	for inicio in ["campana", "gobierno"]:
		var esc := HojaInicio.con_inicio(_muestra("congreso_fragmentado"), inicio)
		var m := Partida.crear(datos, 31, _partido(datos, esc))
		var en_gob: bool = inicio == "gobierno"
		_check(m.estado.etapa == ("gobierno" if en_gob else "previa") and m.coalicion.partidos.size() == 19, "eligió %s: la partida empieza ahí (%s)" % [inicio, m.estado.etapa])
		if en_gob:
			m.elegir_gabinete(m.estado.gabinete.duplicate())
		else:
			Bots.jugar_previa(m)
		_jugar(m, 31, 4)
		var gj: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado("h")))
		_check(ValidarGuardado.guardado_valido(gj) and String(gj["partido"]["escenario"].get("inicio", "campana")) == inicio, "eligió %s: el guardado lo dice y valida" % inicio)
		var r := Partida.reproducir(datos, gj)
		_check(r != null and _foto(r) == _foto(m), "eligió %s: el replay es idéntico" % inicio)
		var m2 := Partida.crear(datos, 31, _partido(datos, esc))
		_check(LogrosEscenario.cumple(m2, {"tipo": "fin_mandato", "inicio": "gobierno"}) == false, "eligió %s: al empezar no hay logro de fin de mandato" % inicio)
		m2.mandato.finalizar("fin_mandato")
		_check(LogrosEscenario.cumple(m2, {"tipo": "fin_mandato", "inicio": "gobierno"}) == en_gob, "eligió %s: «Directo a La Moneda» solo si empezó en el gobierno" % inicio)
	# épocas: sugieren el gobierno; la campaña también sirve, en los 79 gobiernos
	var n := 0
	for ep in Epoca.indice().get("epocas", []):
		var paquete := Epoca.cargar(String(ep["id"]))
		for g in ep.get("gobiernos", []):
			var esc := Epoca.a_escenario(datos, paquete, String(g["id"]))
			n += 1
			if HojaInicio.sugerido(esc) != "gobierno" or not Escenario.errores(HojaInicio.con_inicio(esc, "campana"), datos).is_empty():
				_check(false, "época %s: sugiere el gobierno y la campaña valida (%s)" % [String(g["id"]), str(Escenario.errores(HojaInicio.con_inicio(esc, "campana"), datos))])
	_check(n >= 79, "se revisaron los gobiernos de todas las épocas (%d)" % n)
	var esc_ep: Dictionary = {}  # la primera época con Congreso (las épocas sin Congreso empiezan en la campaña sin etapa previa: test_epocas_revision)
	for ep in Epoca.indice()["epocas"]:
		var c := Epoca.a_escenario(datos, Epoca.cargar(String(ep["id"])), String(ep["gobiernos"][0]["id"]))
		if esc_ep.is_empty() and not EscenarioCamaras.es_sin(c):
			esc_ep = HojaInicio.con_inicio(c, "campana")
	var me := Partida.crear(datos, 41, _partido(datos, esc_ep))
	_check(me.estado.etapa == "previa" and me.coalicion.partidos.size() == (esc_ep["partidos"]["agregar"] as Array).size(), "una época jugada desde la campaña: etapa previa con los bandos de la época")
	Bots.jugar_previa(me)
	_jugar(me, 41, 3)
	var rj := Partida.reproducir(datos, JSON.parse_string(JSON.stringify(me.estado.exportar_guardado("h"))))
	_check(rj != null and _foto(rj) == _foto(me), "una época desde la campaña se reproduce igual")


func _hoja(datos: Dictionary) -> void:
	## La hoja de la interfaz: «Jugar» la abre con la sugerencia del autor marcada; las dos opciones miden 44 px y caben a 390 px con letra máxima.
	Ajustes.escala_prueba = 1.5
	root.content_scale_size = Vector2i(390, 693)
	var pe := PantallaEscenarios.new()
	pe.datos = datos
	pe.set_anchors_preset(Control.PRESET_FULL_RECT)  # como Main._cambiar
	PantallaEscenarios.pestana = "juego"
	root.add_child(pe)
	await _cuadros(3)
	var elegidos: Array = []
	pe.jugar.connect(func(e: Dictionary) -> void: elegidos.append(e))
	var tarjeta: Node = pe.find_children("Escenario_chile_2025", "PanelContainer", true, false)[0]
	_boton(tarjeta, "Jugar").pressed.emit()
	await _cuadros(3)
	var hoja: Node = pe.find_child("HojaInicio", false, false)
	_check(hoja != null and elegidos.is_empty(), "«Jugar» abre la hoja del inicio y todavía no juega")
	if hoja == null:
		pe.queue_free()
		return
	for id in ["campana", "gobierno"]:
		var b := _boton(hoja, "JugarDesde_" + id)
		_check(b != null and b.size.y >= 44.0 and b.size.x >= 300.0 and b.get_global_rect().position.x >= 0.0 and b.get_global_rect().end.x <= 390.0 and b.get_global_rect().end.y <= 693.0,
				"«%s» mide al menos 44 px y cabe en 390×693 con letra máxima (%s)" % [id, str(b.get_global_rect()) if b != null else "sin botón"])
	var sug: Node = _boton(hoja, "JugarDesde_campana").get_parent()
	_check(sug.get_child(0) is Label and (sug.get_child(0) as Label).text == "Sugerencia del autor", "la campaña sale como sugerencia del autor en un escenario sin «inicio»")
	_boton(hoja, "CancelarInicio").pressed.emit()
	await _cuadros(2)
	_check(pe.find_child("HojaInicio", false, false) == null and elegidos.is_empty(), "Cancelar cierra la hoja sin jugar")
	_boton(tarjeta, "Jugar").pressed.emit()
	await _cuadros(2)
	_boton(pe.find_child("HojaInicio", false, false), "JugarDesde_gobierno").pressed.emit()
	await _cuadros(2)
	_check(elegidos.size() == 1 and String(elegidos[0].get("inicio", "")) == "gobierno" and String(elegidos[0]["id"]) == "chile_2025", "elegir el gobierno juega una copia que empieza en el gobierno")
	# Épocas: el gobierno viene sugerido; la campaña es la alternativa
	var ep0: Dictionary = Epoca.indice()["epocas"][0]
	ListaEpocas.abierta = String(ep0["id"])
	pe._ir("epocas")
	await _cuadros(3)
	var gob: Node = pe.find_children("Gobierno_" + String(ep0["gobiernos"][0]["id"]), "PanelContainer", true, false)[0]
	_boton(gob, "Jugar").pressed.emit()
	await _cuadros(3)
	hoja = pe.find_child("HojaInicio", false, false)
	_check(hoja != null and _boton(hoja, "JugarDesde_gobierno").get_parent().get_child(0) is Label, "en una época, el gobierno sale como sugerencia")
	if hoja != null:
		_boton(hoja, "JugarDesde_campana").pressed.emit()
		await _cuadros(2)
	_check(elegidos.size() == 2 and not (elegidos[1] as Dictionary).has("inicio") and Escenario.errores(elegidos[1], datos).is_empty(), "una época jugada desde la campaña sale sin «inicio» y valida")
	ListaEpocas.abierta = ""
	PantallaEscenarios.pestana = "juego"
	pe.queue_free()
	Ajustes.escala_prueba = 0.0
	root.content_scale_size = Vector2i(390, 844)
	await _cuadros(2)
