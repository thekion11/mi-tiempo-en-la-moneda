extends SceneTree
## «Tu red» (dueño, 26-dic-2026: «Prepara las cinco», idea 3): hitos de la red leídos del registro, la red como estaba en cada fecha,
## la pantalla con su barra de tiempo y la imagen para compartir. No cambia la partida.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO TU RED: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _tipos(hs: Array[Dictionary], id: String) -> Array:
	return hs.filter(func(h: Dictionary) -> bool: return h["id"] == id).map(func(h: Dictionary) -> String: return h["tipo"])


func _correr() -> void:
	Idioma.aplicar("es")
	var d := Datos.cargar_todo()
	var vacio := AyudaV2.gobierno(d, 7)
	_check(not PantallaRed.hay(vacio) and RedCrecimiento.hitos(vacio).is_empty(), "sin líneas propias no hay red que mostrar")
	_check(_botones(vacio).is_empty(), "sin líneas propias el mapa urbano no ofrece «Tu red»")

	var m := AyudaRed.con_lineas(d, 20261226, 3, 45)
	var antes := JSON.stringify([m.estado.lineas_jugador, m.estado.registro_acciones, m.estado.extra, m.estado.indicadores])
	var hs := RedCrecimiento.hitos(m)
	_check(_tipos(hs, "P1") == ["aprobada", "tramo", "abierta"], "la línea de Metro pasa por aprobada, primer tramo y completa (%s)" % [_tipos(hs, "P1")])
	_check(_tipos(hs, "P3") == ["aprobada"] or _tipos(hs, "P3") == ["aprobada", "abierta"], "el tranvía no abre por tramos (%s)" % [_tipos(hs, "P3")])
	for i in range(1, hs.size()):
		_check(int(hs[i - 1]["dia"]) <= int(hs[i]["dia"]), "los hitos van en orden de fecha")
	var fechas := {}
	for h in hs:
		fechas["%s %s" % [h["id"], h["tipo"]]] = h
		_check(RedCrecimiento.texto(h) != "" and not RedCrecimiento.texto(h).contains("%"), "el hito se lee bien: %s" % RedCrecimiento.texto(h))
	_check(String(fechas["P1 aprobada"]["iso"]) == String(m.catalogo_leyes["calendario"]["fecha_inicio_mandato"]), "la primera se aprobó la semana 1")

	# La red de cada fecha: antes de aprobarse no está; aprobada va en obras; completa va operativa.
	_check(RedCrecimiento.lineas(m, -1, hs).is_empty(), "antes de la primera aprobación no hay líneas propias")
	var t1 := RedCrecimiento.lineas(m, int(fechas["P1 tramo"]["dia"]), hs)
	_check(String(t1[0]["estado"]) == "en_construccion" and float(t1[0]["primer_tramo"]) > 0.0, "con el primer tramo abierto la línea sigue en obras")
	var t2 := RedCrecimiento.lineas(m, int(fechas["P1 abierta"]["dia"]), hs)
	_check(String(t2[0]["estado"]) == "operativa", "completa va operativa")
	var hoy := RedCrecimiento.lineas(m, RedCrecimiento.hoy(m), hs)
	_check(hoy.size() == m.estado.lineas_jugador.size(), "hoy están todas")
	for i in range(hoy.size()):
		_check(String(hoy[i]["estado"]) == String(m.estado.lineas_jugador[i]["estado"]), "el estado de hoy de %s coincide con la partida" % hoy[i]["id"])
	_check(RedCrecimiento.km(m.estado.lineas_jugador[0]) > 15.0 and RedCrecimiento.km(m.estado.lineas_jugador[0]) < 30.0, "kilómetros verosímiles (%s)" % RedCrecimiento.km(m.estado.lineas_jugador[0]))

	_carrera(d)
	_final(d)
	_otra_partida(d)
	_check(RedCrecimiento.estacion("Estación 3") == "Estación 3" and RedCrecimiento.estacion("Las Torres") == "Las Torres", "nombres de estación en español")
	Idioma.aplicar("en")
	_check(RedCrecimiento.estacion("Estación 3") == "Station 3" and RedCrecimiento.estacion("Esquema") == "Esquema", "en inglés solo se traduce la numerada (%s)" % RedCrecimiento.estacion("Estación 3"))
	Idioma.aplicar("es")
	await _pantalla(m)
	_check(JSON.stringify([m.estado.lineas_jugador, m.estado.registro_acciones, m.estado.extra, m.estado.indicadores]) == antes, "mirar la red no cambia la partida")
	if _fallos == 0:
		print("PRUEBA DE TU RED SUPERADA")
	else:
		print("PRUEBA DE TU RED: %d fallos" % _fallos)
	quit(0 if _fallos == 0 else 1)


func _carrera(d: Dictionary) -> void:
	## Segundo gobierno: el registro vuelve a contar desde la semana 1 y los hitos siguen en orden, con sus fechas de la carrera.
	var m := AyudaRed.con_lineas(d, 11, 1, 10)
	var e := m.estado
	var dias := e.turno_actual * e.dias_por_turno
	e.dias_carrera = 1461
	e.ciclo = 2
	e.turno_actual = 1
	e.dia_actual = 1
	RelojPeriodos.marcar(e)
	_check(dias < 1461, "el primer periodo del caso cabe en la carrera")
	AyudaRed.avanzar(m, 3)
	e.propuestas_abiertas.append("prop_metro_norte")
	e.pa_actual = 9
	e.indicadores["fiscal"] = 80.0
	_check(bool(m.aprobar_propuesta("prop_metro_norte", "A")["ok"]), "se aprueba la segunda línea en el segundo gobierno")
	var hs := RedCrecimiento.hitos(m)
	var ap := {}
	for h in hs:
		if h["tipo"] == "aprobada":
			ap[h["id"]] = int(h["dia"])
	_check(ap.has("P1") and ap.has("P2"), "cada gobierno conserva sus líneas (%s)" % [ap])
	_check(int(ap.get("P2", 0)) == 1461 + 3 * e.dias_por_turno, "la segunda lleva la fecha del segundo gobierno (%s)" % [ap])
	_check(int(ap.get("P1", 0)) < int(ap.get("P2", 0)) and int(ap.get("P1", -1)) >= 0, "la primera queda antes (%s)" % [ap])


func _final(d: Dictionary) -> void:
	## Al terminar el gobierno la fecha de hoy no retrocede y la red sigue completa (segundo repaso, 26-dic-2026).
	var m := AyudaRed.con_lineas(d, 12, 2, 180)
	var antes := RedCrecimiento.hoy(m)
	_check(RedCrecimiento.iso(m, antes) == Barras.fecha_iso(m.catalogo_leyes, "gobierno", m.estado.turno_actual, m.estado.dia_actual), "en el gobierno, hoy es la fecha del encabezado")
	m.mandato.finalizar("fin_mandato")
	_check(m.estado.etapa != "gobierno" and RedCrecimiento.hoy(m) == antes, "al terminar, hoy es el mismo día")
	_check(Barras.fecha_iso(m.catalogo_leyes, m.estado.etapa, m.estado.turno_actual, m.estado.dia_actual) == RedCrecimiento.iso(m, antes), "la fecha de «Tu legado» es la misma")
	var hs := RedCrecimiento.hitos(m)
	_check(RedCrecimiento.lineas(m, RedCrecimiento.hoy(m), hs).size() == 2, "la red del final tiene todas las líneas")
	_check(int(hs[-1]["dia"]) <= RedCrecimiento.hoy(m), "ningún hito queda después de hoy")


func _otra_partida(d: Dictionary) -> void:
	## La misma línea P1 por otro lado, el mismo día y con el mismo tamaño: el plano no reutiliza el de la partida anterior.
	var a := AyudaRed.con_lineas(d, 13, 1, 10)
	var b := AyudaRed.con_lineas(d, 13, 1, 10)
	var est: Array = b.estado.lineas_jugador[0]["estaciones"]
	est[1] = [float(est[1][0]) + 0.05, float(est[1][1])]
	var ga := UrbanoEsquema.preparar(Vector2(300, 300), Vector2(10, 10), a.estado.lineas_jugador)
	var gb := UrbanoEsquema.preparar(Vector2(300, 300), Vector2(10, 10), b.estado.lineas_jugador)
	_check(ga["lineas"][-1]["estaciones"][1] != gb["lineas"][-1]["estaciones"][1], "cada partida dibuja sus estaciones")
	var l: Dictionary = ga["lineas"][-1]
	var t := RedVista.primer_tramo(l, 0.45)
	_check(t.size() > 1 and t.size() < (l["ruta"] as PackedVector2Array).size(), "el primer tramo es una parte de la línea")
	_check(RedVista.primer_tramo(l, 0.0).is_empty(), "sin primer tramo no se dibuja nada abierto")


func _botones(m: MotorTurno) -> Array:
	var u := PantallaUrbano.crear(m, UrbanoBase.datos(), func() -> void: pass, func(_o: Dictionary) -> void: pass)
	root.add_child(u)
	var b := u.find_children("BotonTuRed", "Button", true, false)
	u.queue_free()
	return b


func _pantalla(m: MotorTurno) -> void:
	_check(_botones(m).size() == 1, "con líneas propias el mapa urbano ofrece «Tu red»")
	var p := PantallaRed.crear(m)
	root.add_child(p)
	await process_frame
	var plano: RedVista = p.find_child("Plano", true, false)
	var barra: HSlider = p.find_child("Tiempo", true, false)
	_check(plano.lineas.size() == 3, "abre en el día de hoy")
	barra.value = barra.min_value
	_check(plano.lineas.is_empty(), "al principio de la película no hay líneas propias")
	_check(PantallaRed.cifras(plano.lineas)[1][0] == "0" and PantallaRed.por_abrir(plano.lineas) == "", "al principio no hay nada abierto ni en obras")
	_check(p.find_child("Lineas", true, false).get_child_count() == 1, "la lista de abajo también es la de esa fecha")
	var pasos := {}
	for v in range(int(barra.min_value), int(barra.max_value) + 1):
		barra.value = v
		var ab: Array = PantallaRed.cifras(plano.lineas)
		_check(int(ab[0][0]) == plano.lineas.filter(func(x: Dictionary) -> bool: return String(x["estado"]) == "operativa" or float(x["primer_tramo"]) > 0.0).size(), "cuenta como abierta solo la que funciona (%d)" % v)
		pasos[ab[1][0]] = true
	_check(pasos.has("0") and pasos.size() >= 4, "las estaciones abiertas suben con cada inauguración (%s)" % [pasos.keys()])
	var colores := {}
	for ln in m.estado.lineas_jugador:
		colores[RedVista.color_de(ln)] = true
	for x in UrbanoBase.ids_lineas():
		if not String(x["id"]).begins_with("P"):
			_check(not colores.has(x["color"]), "ninguna línea tuya usa el color de la %s" % x["id"])
	_check(colores.size() == 3, "cada línea tuya tiene su color")
	barra.value = barra.min_value
	var antes := UrbanoBase.fecha_iso
	plano.size = Vector2(358, 420)
	var g := plano.geometria()
	_check(UrbanoBase.fecha_iso == antes, "dibujar el pasado no cambia la fecha de los demás mapas")
	_check(not g["lineas"].is_empty(), "el plano tiene la red real")
	barra.value = barra.max_value
	g = plano.geometria()
	for l in g["lineas"]:
		for q in l["estaciones"]:
			_check(Rect2(Vector2.ZERO, plano.size).has_point(q), "la estación queda dentro del plano (%s %s)" % [l["id"], q])
	(p.find_child("VerCrecer", true, false) as Button).pressed.emit()
	_check(barra.value == barra.min_value, "«Ver cómo creció» parte desde el principio")
	var img: Image = await ImagenFinal.pintar(root, PantallaRed.lienzo(m), 2.0)
	_check(img.get_size() == ImagenFinal.TAM, "la imagen mide lo mismo que la del final")
	var ruta := ImagenFinal.guardar_en(img, "user://imagenes_prueba", ImagenFinal.nombre_archivo("mi_red_de_transporte"))
	_check(ruta != "" and FileAccess.file_exists(ruta), "la imagen se guarda")
	if ruta != "":
		DirAccess.remove_absolute(ruta)
	var avisos: Array = []
	var b := PantallaRed.boton_guardar(p, m, func(t: String) -> void: avisos.append(t))
	p.add_child(b)
	b.pressed.emit()
	p.queue_free()  # cerrar mientras se dibuja: ni aviso ni imagen vacía
	for i in range(6):
		await process_frame
	_check(avisos.is_empty(), "cerrar mientras se guarda no deja nada a medias (%s)" % [avisos])
