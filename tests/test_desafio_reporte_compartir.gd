extends SceneTree
## Ideas 8, 10 y 11 del dueño (15-dic-2026): desafío de la semana (misma semana ⇒ misma semilla y mismo modificador; semanas
## distintas difieren; el empuje económico se reproduce desde el guardado; ranking local sin duplicados y texto para compartir),
## reporte de fallo (campos pedidos, sin datos personales) e imagen para compartir (1080 × 1350, también en modo headless).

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


func _semanas_iso() -> void:
	var casos := [[2026, 12, 15, "2026-W51", "2026-12-14", "2026-12-20"], [2027, 1, 1, "2026-W53", "2026-12-28", "2027-01-03"],
		[2021, 1, 3, "2020-W53", "2020-12-28", "2021-01-03"], [2024, 12, 30, "2025-W01", "2024-12-30", "2025-01-05"],
		[2026, 1, 1, "2026-W01", "2025-12-29", "2026-01-04"], [2025, 6, 15, "2025-W24", "2025-06-09", "2025-06-15"]]
	for c in casos:
		var s := DesafioSemanal.semana_iso(c[0], c[1], c[2])
		_check(s["clave"] == c[3] and s["lunes"] == c[4] and s["domingo"] == c[5], "semana ISO de %d-%d-%d: %s (esperada %s, %s a %s)" % [c[0], c[1], c[2], s, c[3], c[4], c[5]])
	_check(DesafioSemanal.dias_civiles(1970, 1, 1) == 0 and DesafioSemanal.dias_civiles(2000, 3, 1) == 11017, "días civiles desde 1970")
	var ok := true
	for n in range(-800, 25000, 97):
		var f := DesafioSemanal.fecha_civil(n)
		ok = ok and DesafioSemanal.dias_civiles(f.x, f.y, f.z) == n
	_check(ok, "fecha_civil es la inversa de dias_civiles")
	_check(DesafioSemanal.fnv32("") == 0x811C9DC5 and DesafioSemanal.fnv32("a") == 0xE40C292C, "FNV-1a de 32 bits con sus valores de referencia")
	_check(DesafioSemanal.texto_rango(DesafioSemanal.semana_iso(2026, 12, 15)) == "del 14 al 20 de diciembre de 2026", "rango de la semana en palabras")
	_check(DesafioSemanal.texto_rango(DesafioSemanal.semana_iso(2027, 1, 1)) == "del 28 de diciembre de 2026 al 3 de enero de 2027", "rango que cruza el año")


func _condiciones(datos: Dictionary) -> void:
	var lunes := String(DesafioSemanal.semana_iso(2026, 12, 14)["clave"])
	var domingo := String(DesafioSemanal.semana_iso(2026, 12, 20)["clave"])
	var a := DesafioSemanal.condiciones(lunes, datos["leyes"], datos["regiones"], datos["ideologia"])
	var b := DesafioSemanal.condiciones(domingo, datos["leyes"], datos["regiones"], datos["ideologia"])
	_check(a == b, "el lunes y el domingo de la misma semana dan las mismas condiciones")
	_check(JSON.stringify(DesafioSemanal.partido(a, datos)) == JSON.stringify(DesafioSemanal.partido(b, datos)), "misma semana ⇒ mismo partido inicial")
	var semillas := {}
	var mods := {}
	var regiones := {}
	for w in range(1, 53):
		var c := DesafioSemanal.condiciones("2027-W%02d" % w, datos["leyes"], datos["regiones"], datos["ideologia"])
		semillas[c["semilla"]] = true
		mods[c["modificador"]["id"]] = true
		regiones[c["region"]] = true
		_check(int(c["semilla"]) >= 0 and int(c["semilla"]) < 2000000000, "semilla en rango (%s)" % c["semilla"])
	_check(semillas.size() == 52, "52 semanas distintas dan 52 semillas distintas (%d)" % semillas.size())
	_check(mods.size() >= 4 and regiones.size() >= 8, "a lo largo del año rotan los modificadores (%d) y las regiones (%d)" % [mods.size(), regiones.size()])
	var w51 := DesafioSemanal.condiciones("2026-W51", datos["leyes"], datos["regiones"], datos["ideologia"])
	var w52 := DesafioSemanal.condiciones("2026-W52", datos["leyes"], datos["regiones"], datos["ideologia"])
	_check(w51["semilla"] != w52["semilla"] and w51 != w52, "semanas distintas dan desafíos distintos")
	for m in datos["leyes"]["desafio_semanal"]["modificadores"]:  # cada modificador mueve el partido o la economía
		var c := a.duplicate()
		c["modificador"] = m
		var p := DesafioSemanal.partido(c, datos)
		var sin := c.duplicate()
		sin["modificador"] = {"id": "nada", "nombre": "", "descripcion": ""}
		var p0 := DesafioSemanal.partido(sin, datos)
		_check(ValidarGuardado.partido_valido(p), "el partido del modificador %s es válido" % m["id"])
		_check(p["indicadores_iniciales"] != p0["indicadores_iniciales"] or p["desafio"].has("economia") or p["desafio"].has("aprobacion_al_asumir"), "el modificador %s cambia algo" % m["id"])
		_check(p["duracion"] == "corta" and p["desafio"]["semana"] == String(a["clave"]), "el desafío es corto y lleva su semana")


func _choque_y_replay(datos: Dictionary) -> void:
	var c := DesafioSemanal.condiciones("2026-W51", datos["leyes"], datos["regiones"], datos["ideologia"])
	c["modificador"] = DesafioSemanal.modificador(datos["leyes"], "cobre_baja")
	var p := DesafioSemanal.partido(c, datos)
	var m := Partida.crear(datos, int(c["semilla"]), p)
	var inicial := 0.0
	for ind in datos["leyes"]["economia"]["indicadores"]:
		if ind["id"] == "cobre":
			inicial = float(ind["inicial"])
	var serie0: Dictionary = m.estado.economia["serie"][0]["valores"]
	_check(float(serie0["cobre"]) < inicial - 1.0, "«Cobre a la baja» parte con el cobre bajo (semana 0: %.2f, inicial %.2f)" % [float(serie0["cobre"]), inicial])
	var normal := p.duplicate(true)
	normal.erase("desafio")
	var m0 := Partida.crear(datos, int(c["semilla"]), normal)
	_check(is_equal_approx(float(m0.estado.economia["serie"][0]["valores"]["cobre"]), inicial), "sin desafío la economía no recibe empuje")
	for i in range(5):
		m.terminar_turno()
	var g := m.estado.exportar_guardado("x")
	var r := Partida.reproducir(datos, JSON.parse_string(JSON.stringify(g)))
	_check(r != null and r.estado.calcular_huella() == m.estado.calcular_huella(), "el desafío se reproduce exacto desde el guardado")
	var malo := g.duplicate(true)
	malo["partido"]["desafio"]["economia"] = {"cobre": "mucho"}
	_check(not ValidarGuardado.guardado_valido(malo), "un desafío con economía no numérica se descarta")
	malo["partido"]["desafio"] = "2026-W51"
	_check(not ValidarGuardado.guardado_valido(malo), "un desafío que no es diccionario se descarta")
	_check(Datos.huella(datos) == Datos.huella(_sin_presentacion(datos)), "desafio_semanal y compartir_final no entran en la huella de los datos")
	m.cerrar()
	m0.cerrar()
	r.cerrar()


func _sin_presentacion(datos: Dictionary) -> Dictionary:
	var d := datos.duplicate()
	d["leyes"] = (datos["leyes"] as Dictionary).duplicate()
	d["leyes"].erase("desafio_semanal")
	d["leyes"].erase("compartir_final")
	return d


func _fin_desafio(datos: Dictionary, puntaje: int) -> MotorTurno:
	var m := AyudaV2.gobierno(datos, 17)
	m.estado.partido["desafio"] = {"semana": "2026-W51", "modificador": "caja_estrecha"}
	m.estado.partido["nombre"] = "Partido Secreto Zeta"
	m.estado.etapa = "fin_mandato"
	m.estado.resultado_final = {"motivo": "fin_mandato", "puntaje": puntaje, "aprobacion": 47.0, "turnos": 52}
	return m


func _ranking(datos: Dictionary) -> void:
	RankingDesafio.ruta = "user://prueba_desafio_ranking.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(RankingDesafio.ruta))
	var m := _fin_desafio(datos, 1234)
	var r := RankingDesafio.registrar(m)
	_check(int(r.get("lugar", 0)) == 1 and RankingDesafio.de_semana("2026-W51").size() == 1, "el primer intento queda primero")
	RankingDesafio.registrar(m)
	_check(RankingDesafio.de_semana("2026-W51").size() == 1, "volver a ver el final no repite el intento")
	var t := RankingDesafio.texto_compartir(r, datos["leyes"])
	_check(t.contains("2026-W51") and t.contains("1.234") and t.contains(String(r["codigo"])) and t.contains("Caja estrecha"), "el texto para compartir lleva semana, modificador, puntaje y código: " + t)
	_check(not t.contains("Partido Secreto Zeta"), "el texto para compartir no lleva el nombre del partido")
	_check(DesafioSemanal.verificador("2026-W51", 1234, "abc") != DesafioSemanal.verificador("2026-W51", 1235, "abc"), "el código cambia si cambia el puntaje")
	var m2 := _fin_desafio(datos, 2000)
	m2.estado.cartas_ejecutadas["x_distinta"] = 1  # otra huella: otro intento
	var r2 := RankingDesafio.registrar(m2)
	_check(int(r2.get("lugar", 0)) == 1 and RankingDesafio.de_semana("2026-W51")[1]["puntaje"] == 1234, "un intento mejor pasa al primer lugar")
	m.estado.partido.erase("desafio")
	_check(RankingDesafio.registrar(m).is_empty(), "una partida normal no entra al ranking")
	var archivo := FileAccess.get_file_as_string(RankingDesafio.ruta)
	_check(not archivo.contains("Partido Secreto Zeta"), "el archivo del ranking no guarda el nombre del partido")
	m.cerrar()
	m2.cerrar()


func _reporte(datos: Dictionary) -> void:
	var m := AyudaV2.gobierno(datos, 23)
	m.estado.partido["nombre"] = "Partido Secreto Zeta"
	m.estado.partido["personaje"] = {"nombre": "Fulana Ejemplo"}
	var t := ReporteFallo.texto(m)
	for campo in ["Versión: ", "Plataforma: ", "Etapa: gobierno", "semana %d" % m.estado.turno_actual, "Indicadores: aprobación", "caja", "Semilla: %d" % m.estado.semilla, "huella: "]:
		_check(t.contains(campo), "el reporte lleva «%s»" % campo)
	var ver: Dictionary = Datos.leer_json("res://data/version.json")
	_check(t.contains(String(ver["version"])), "el reporte lleva la versión de data/version.json")
	var prohibidos := ["Partido Secreto Zeta", "Fulana Ejemplo", ProjectSettings.globalize_path("user://"), OS.get_user_data_dir()]
	for k in ["USER", "USERNAME", "HOME"]:
		if OS.get_environment(k).length() >= 3:
			prohibidos.append(OS.get_environment(k))
	for p in prohibidos:
		_check(not t.contains(String(p)), "el reporte no lleva datos personales («%s»)" % p)
	ReporteFallo._ultimo = {}
	_check(ReporteFallo.texto(null).contains("no había una partida abierta"), "sin partida, el reporte lo dice")
	ReporteFallo.recordar(m)
	_check(ReporteFallo.texto(null).contains("Etapa: gobierno"), "desde el menú, el reporte usa la última partida cerrada")
	_check(ReporteFallo.URL_COMENTARIOS.begins_with("https://") and ReporteFallo.URL_COMENTARIOS.contains("itch.io"), "el reporte abre la página del juego en itch.io")
	var avisos: Array[String] = []
	var copiado := ReporteFallo.enviar(m, func(x: String) -> void: avisos.append(x))
	_check(avisos.size() == 1 and avisos[0].begins_with("Reporte copiado"), "enviar muestra una confirmación corta")
	_check(copiado == ReporteFallo.texto(m), "enviar copia el mismo texto del reporte")
	m.cerrar()


func _imagen(datos: Dictionary) -> void:
	var cfg: Dictionary = datos["leyes"]["compartir_final"]
	_check(ImagenFinal.categoria("crisis", 80.0, cfg) == "crisis" and ImagenFinal.categoria("fin_mandato", 60.0, cfg) == "fin_alta"
		and ImagenFinal.categoria("fin_mandato", 30.0, cfg) == "fin_baja" and ImagenFinal.categoria("fin_mandato", 45.0, cfg) == "fin_media", "categorías del titular")
	var m := _fin_desafio(datos, 900)
	var c := ImagenFinal.contenido(m, datos)
	_check(String(c["titular"]) != "" and not String(c["titular"]).contains("{"), "el titular satírico se completa: " + String(c["titular"]))
	_check((c["cifras"] as Array).size() == 6 and String(c["desafio"]).contains("2026-W51"), "la imagen lleva las cifras clave y el desafío")
	_check(c["valores"].size() == 16 and c["mejor"] != c["peor"], "la imagen pinta las 16 regiones y marca la mejor y la peor")
	var lienzo := ImagenFinal.armar(c)
	_check(not _textos(lienzo).any(func(x: String) -> bool: return x.contains("Partido Secreto Zeta")), "la imagen no lleva el nombre del partido")
	lienzo.free()
	var padre := Control.new()
	root.add_child(padre)
	var img: Image = await ImagenFinal.generar(padre, m, datos)
	_check(img != null and img.get_size() == ImagenFinal.TAM and ImagenFinal.TAM == Vector2i(1080, 1350), "la imagen mide 1080 × 1350 (%s)" % (img.get_size() if img != null else "nula"))
	var ruta := ImagenFinal.guardar_en(img, "user://imagenes_prueba", "prueba.png")
	_check(ruta != "" and Image.load_from_file(ProjectSettings.globalize_path(ruta)).get_size() == ImagenFinal.TAM, "la imagen se guarda como PNG del mismo tamaño")
	await process_frame
	_check(padre.get_child_count() == 0, "el SubViewport se libera tras generar")
	padre.queue_free()
	m.cerrar()


func _pantallas(datos: Dictionary) -> void:
	var menu := PantallaMenu.new()
	menu.datos = datos
	root.add_child(menu)
	await process_frame
	var b := menu.find_child("DesafioSemana", true, false) as Button
	_check(b != null and b.get_global_rect().size.y >= 44.0, "el menú ofrece «Desafío de la semana» con zona táctil de 44 px")
	var recibido := []
	menu.desafio.connect(func(p: Dictionary, s: int) -> void: recibido.append([p, s]))
	b.pressed.emit()
	await process_frame
	var pd := menu.find_children("*", "PantallaDesafio", true, false)
	_check(pd.size() == 1, "el botón abre la pantalla del desafío")
	if pd.size() == 1:
		var txt := _textos(pd[0])
		_check(txt.has("Modificador") and txt.has("Jugar el desafío") and txt.has("Tus intentos de esta semana") and txt.has("Tabla de la semana"), "la pantalla muestra modificador, botón, intentos y tabla")
		_check(txt.any(func(x: String) -> bool: return x.contains("no se envía nada")), "la pantalla dice que todo es local")
		(pd[0].find_child("JugarDesafio", true, false) as Button).pressed.emit()
		var hoy := DesafioSemanal.semana_de_hoy(datos["leyes"]["desafio_semanal"]["hora_chile"])
		_check(recibido.size() == 1 and int(recibido[0][1]) == DesafioSemanal.semilla(hoy["clave"]) and recibido[0][0]["desafio"]["semana"] == hoy["clave"], "«Jugar el desafío» entrega el partido y la semilla de esta semana")
	menu.queue_free()
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(main.RUTA_ULTIMA))
	var cond := DesafioSemanal.condiciones("2026-W51", datos["leyes"], datos["regiones"], datos["ideologia"])
	(main._pantalla as PantallaMenu).desafio.emit(DesafioSemanal.partido(cond, datos), int(cond["semilla"]))
	await process_frame
	_check(main.motor != null and main.motor.estado.semilla == int(cond["semilla"]) and main.motor.estado.partido.has("desafio"), "el menú arranca la partida del desafío con la semilla de la semana")
	_check(not FileAccess.file_exists(main.RUTA_ULTIMA), "el desafío no pasa a ser la configuración de «Partida rápida»")
	var rehecho := Partida.crear(datos, int(cond["semilla"]), Partida.partido_nuevo(DesafioSemanal.partido(cond, datos), datos["leyes"]))
	_check(JSON.stringify(rehecho.estado.partido) == JSON.stringify(main.motor.estado.partido) and rehecho.estado.calcular_huella() == main.motor.estado.calcular_huella(), "Partida.partido_nuevo arma el mismo partido que el menú (el código del desafío lo reconstruye así)")
	rehecho.cerrar()
	main.queue_free()
	await process_frame
	var aj := PantallaAjustes.new()
	root.add_child(aj)
	await process_frame
	_check(aj.find_child("ReportarFallo", true, false) != null, "Ajustes ofrece «Reportar un fallo»")
	aj.queue_free()
	RankingDesafio.ruta = "user://prueba_desafio_ranking_fin.json"
	var m := _fin_desafio(datos, 1500)
	var f := PantallaFin.new()
	f.motor = m
	f.datos = datos
	root.add_child(f)
	await process_frame
	_check(f.find_child("CopiarResultado", true, false) != null and f.find_child("GuardarImagen", true, false) != null, "el fin de un desafío ofrece copiar el resultado y guardar la imagen")
	_check(RankingDesafio.de_semana("2026-W51").size() == 1, "el fin de un desafío lo anota en el ranking local")
	f.queue_free()
	await process_frame
	m.cerrar()


func _correr() -> void:
	var datos := Datos.cargar_todo()
	_semanas_iso()
	_condiciones(datos)
	_choque_y_replay(datos)
	_ranking(datos)
	_reporte(datos)
	await _imagen(datos)
	await _pantallas(datos)
	print("test_desafio_reporte_compartir: %s" % ("OK" if _fallos == 0 else "%d FALLOS" % _fallos))
	quit(1 if _fallos > 0 else 0)
