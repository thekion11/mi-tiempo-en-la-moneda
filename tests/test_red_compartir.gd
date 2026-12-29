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
	_check(RedCrecimiento.km(m.estado.lineas_jugador[0]) > 12.0 and RedCrecimiento.km(m.estado.lineas_jugador[0]) < 20.0, "kilómetros verosímiles (%s)" % RedCrecimiento.km(m.estado.lineas_jugador[0]))

	_medidas(d)
	_epoca(d)
	_leyenda(d)
	_rotulos(d)
	await _todos_con_nombre(d)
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


func _medidas(d: Dictionary) -> void:
	## Repaso del 27-dic-2026: los kilómetros no cuentan dos veces la misma calle, las estaciones compartidas se cuentan una vez y las
	## cifras suman las líneas.
	var m := AyudaRed.con_lineas(d, 5, 5, 60)
	var ls := RedCrecimiento.lineas(m, RedCrecimiento.hoy(m), RedCrecimiento.hitos(m))
	for ln in ls:
		var ida: Dictionary = ln.duplicate(true)
		ida["trazado"] = (ln["trazado"] as Array) + (ln["trazado"] as Array)
		_check(is_equal_approx(RedCrecimiento.km(ida), RedCrecimiento.km(ln)), "un trazado que va y vuelve no suma kilómetros")
	var suma := 0
	for ln in ls:
		ln["estado"] = "operativa"
		suma += (ln["estaciones"] as Array).size()
	_check(RedCrecimiento.distintas(ls) < suma, "Estación Central y Puente Cal y Canto se cuentan una vez (%d de %d)" % [RedCrecimiento.distintas(ls), suma])
	var parte: Dictionary = ls[0].duplicate(true)
	parte["estado"] = "en_construccion"
	parte["primer_tramo"] = 0.45
	var a := RedCrecimiento.abierto(parte)
	_check(is_equal_approx(float(a["km"]), RedCrecimiento.km(parte, int(a["estaciones"]) - 1)), "el primer tramo mide hasta su última estación abierta")
	var obras: Dictionary = ls[1].duplicate(true)
	obras["estado"] = "en_construccion"
	var tres := [ls[2], parte, obras]
	_check(PantallaRed.cifras(tres)[0] == ["2", "líneas funcionando"] and PantallaRed.por_abrir(tres).begins_with("Falta abrir: 1 línea y parte de otra"), "las cifras suman las tres líneas (%s · %s)" % [PantallaRed.cifras(tres), PantallaRed.por_abrir(tres)])
	_check(PantallaRed.cifras([obras])[0] == ["1", "línea en obras"] and PantallaRed.por_abrir([obras]) == "", "sin nada abierto, destaca lo que está en obras")


func _epoca(d: Dictionary) -> void:
	## En un gobierno de 1990 no se dibuja la red de Metro de 2026.
	var m := AyudaRed.con_lineas(d, 6, 1, 20)
	var v := RedVista.new()
	v.size = Vector2(350, 440)
	PantallaRed.preparar(v, m, RedCrecimiento.hoy(m), RedCrecimiento.hitos(m))
	_check(v.geometria()["lineas"].size() > 5, "en 2026 se ve la red real")
	m.estado.turno_actual = 200
	m.estado.dia_actual = 1 + 199 * m.estado.dias_por_turno
	var l7 := func() -> String: return String(RedCrecimiento.hitos(m).filter(func(h: Dictionary) -> bool: return h["id"] == "L7")[0]["iso"])
	var oficial: String = l7.call()
	m.estado.extra["lineas_reales"] = {"L7": {"adelanto": 90}}
	_check(String(l7.call()) < oficial, "la L7 adelantada por su carta abre antes (%s y %s)" % [oficial, l7.call()])
	PantallaRed.preparar(v, m, RedCrecimiento.hoy(m), RedCrecimiento.hitos(m))
	_check(UrbanoBase.aperturas["L7"] == l7.call(), "el mapa y la línea de tiempo usan la misma fecha")
	m.estado.extra.erase("lineas_reales")
	m.catalogo_leyes = m.catalogo_leyes.duplicate(true)
	m.catalogo_leyes["calendario"]["fecha_inicio_mandato"] = "1990-03-11"
	PantallaRed.preparar(v, m, RedCrecimiento.hoy(m), RedCrecimiento.hitos(m))
	var ls: Array = v.geometria()["lineas"]
	_check(ls.size() == 1 and String(ls[0]["id"]) == "P1", "en 1990, solo la tuya")
	_check(RedCrecimiento.hitos(m).all(func(h: Dictionary) -> bool: return h["tipo"] != "real"), "y ninguna línea real entre los hitos")
	v.free()


func _leyenda(d: Dictionary) -> void:
	## El mapa Metro dice «primer tramo abierto» cuando «Tus líneas» también lo dice.
	var m := AyudaRed.con_lineas(d, 5, 1, 20)
	_check(m.estado.obras_en_curso.any(func(o: Dictionary) -> bool: return o.has("tramo")), "la P1 abrió su primer tramo y sigue en obras")
	UrbanoBase.propias = m.estado.lineas_jugador
	UrbanoBase.por_tramo = RedCrecimiento.con_tramo(m)
	var ley := LeyendaMetro.new()
	root.add_child(ley)
	_check(ley.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text.contains("con su primer tramo abierto: P1")), "la leyenda del mapa lo dice")
	ley.free()


func _rotulos(d: Dictionary) -> void:
	## Ningún nombre sin guía queda más cerca de otra estación tuya que de la suya, no se tapan entre sí y los terminales siempre están.
	for n in [2, 3, 5]:
		var m := AyudaRed.con_lineas(d, 20261226, n, 60)
		for tam: Vector2 in [Vector2(326, 380), Vector2(350, 440), Vector2(492, 340), Vector2(820, 620)]:
			var v := RedVista.new()
			v.size = tam
			PantallaRed.preparar(v, m, RedCrecimiento.hoy(m), RedCrecimiento.hitos(m))
			var r := v.rotular(v.geometria())
			var mal: Array = []
			for i in range(r["puestos"].size()):
				var x: Dictionary = r["puestos"][i]
				if x.is_empty():
					if float(r["pedidos"][i]["omitir"]) >= RedVista.IMPORTA["terminal"]:
						mal.append("sin nombre: %s" % r["pedidos"][i]["n"])
					continue
				var p: Vector2 = r["pedidos"][i]["p"]
				for q: Vector2 in r["mias"]:
					if not bool(x["guia"]) and q.distance_to(p) > 34.0 * v._escala() and RedRotulos.distancia(q, x["caja"]) < RedRotulos.distancia(p, x["caja"]):
						mal.append("confunde: %s" % x["texto"])
				for j in range(i):
					if not (r["puestos"][j] as Dictionary).is_empty() and (x["caja"] as Rect2).grow(-2.0).intersects((r["puestos"][j]["caja"] as Rect2).grow(-2.0)):
						mal.append("se tapan: %s y %s" % [x["texto"], r["puestos"][j]["texto"]])
			_check(mal.is_empty(), "%d líneas en %s: %s" % [n, tam, mal])
			v.free()


func _todos_con_nombre(d: Dictionary) -> void:
	## En la imagen para compartir cada estación tuya lleva su nombre completo: con una a cinco líneas, con las estaciones que trae el Comité y
	## con siete por línea (el máximo al mover el trazado).
	for n in range(1, 6):
		for siete in [false, true]:
			var m := AyudaRed.con_lineas(d, 20261226, n, 60)
			for ln in m.estado.lineas_jugador if siete else []:
				var est: Array = []
				var nom: Array = []
				for k in range(7):
					var t := float(k) / 6.0 * float((ln["estaciones"] as Array).size() - 1)
					var i := mini(int(t), (ln["estaciones"] as Array).size() - 2)
					est.append([lerpf(ln["estaciones"][i][0], ln["estaciones"][i + 1][0], t - float(i)), lerpf(ln["estaciones"][i][1], ln["estaciones"][i + 1][1], t - float(i))])
					nom.append("%s %s" % [["Plaza Baquedano", "Los Leones", "Cementerio General", "Pudahuel Norponiente", "Mercado Central", "Las Rejas", "Santa Julia Norte"][k], ln["id"]])
				ln["estaciones"] = est
				ln["nombres_estaciones"] = nom
			var lz := PantallaRed.lienzo(m)
			root.add_child(lz)
			await process_frame
			await process_frame
			var v: RedVista = lz.find_child("Plano", true, false)
			var r := v.rotular(v.geometria())
			var puestos := {}
			var tapan := []
			for i in range(r["puestos"].size()):
				var x: Dictionary = r["puestos"][i]
				if x.is_empty():
					continue
				puestos[x["texto"]] = true
				if not Rect2(Vector2.ZERO, v.size).encloses(x["caja"]):
					tapan.append("fuera: %s" % x["texto"])
				for j in range(i):
					if not (r["puestos"][j] as Dictionary).is_empty() and (x["caja"] as Rect2).grow(-2.0).intersects((r["puestos"][j]["caja"] as Rect2).grow(-2.0)):
						tapan.append("%s y %s" % [x["texto"], r["puestos"][j]["texto"]])
			var faltan := []
			for ln in m.estado.lineas_jugador:
				for x in ln["nombres_estaciones"]:
					if not puestos.has(RedCrecimiento.estacion(String(x))):
						faltan.append(x)
			_check(faltan.is_empty() and tapan.is_empty(), "imagen con %d líneas%s: sin nombre %s; se tapan %s" % [n, " de siete estaciones" if siete else "", faltan, tapan])
			lz.queue_free()
			await process_frame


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
		_check(String(ab[0][1]).contains("obras") or int(ab[0][0]) == plano.lineas.filter(func(x: Dictionary) -> bool: return String(x["estado"]) == "operativa" or float(x["primer_tramo"]) > 0.0).size(), "cuenta como abierta solo la que funciona (%d)" % v)
		pasos["0" if String(ab[0][1]).contains("obras") else ab[1][0]] = true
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
	_check(PantallaRed.lienzo(m, -1).find_children("*", "Label", true, false).size() < PantallaRed.lienzo(m).find_children("*", "Label", true, false).size(), "la imagen es la del día que se mira")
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
