extends SceneTree
## Congreso de cada época (§FD, docs/EPOCAS.md «Lo que falta» 4 y «Propuesta» 3; sim/escenario_camaras.gd). (1) Los 79 gobiernos: la
## Colonia, la Independencia, el régimen militar de 1973 a 1990 y los gobiernos de 1924-1932 con el Congreso disuelto llevan
## «sin_congreso»; las épocas con cámaras propias, «congreso» con las del régimen (1891: 32 y 118; 1938: 45 y 146; 1990: 47 y 120); 2022 en adelante, las de
## hoy (sin campo). (2) Una partida de 1891 usa sus cámaras: hemiciclo de la interfaz, votos mínimos de un tipo de ley, una votación,
## la elección parlamentaria llevada a esas cámaras; las leyes de los datos no cambian; guardado e instantánea iguales. (3) Los cuatro
## gobiernos de 1973 a 1990 y uno de la Colonia: 52 semanas de bots por decreto, sin una sola votación del Congreso, sin elección
## parlamentaria y con la pestaña «Sin Congreso en esta época»; replay e instantánea iguales. (4) Campos malos rechazados (GDScript y
## Python) y una partida normal intacta.

const GOB_1891 := "gob_jorge_montt_1891"
const GOB_1938 := "gob_aguirre_cerda_1938"
const MILITARES := ["gob_junta_1973", "gob_reformas_1975", "gob_crisis_1981", "gob_apertura_1985"]
const COLONIA := "gob_valdivia_1541"
const SIN_ESPERADOS := ["gob_junta_altamirano_1924", "gob_junta_bello_1925", "gob_alessandri_1925", "gob_republica_socialista_1932", "gob_davila_1932",
	"gob_blanche_1932", "gob_plebiscito_1988", "gob_primera_junta_1810", "gob_ohiggins_1817"]

var fallos := 0


func _init() -> void:
	_correr.call_deferred()


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		print("FALLO: ", msg)


func _textos(n: Node, acc: Array) -> Array:
	if n is Label:
		acc.append((n as Label).text)
	for h in n.get_children():
		_textos(h, acc)
	return acc


func _partido(datos: Dictionary, esc: Variant) -> Dictionary:
	var respuestas: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		respuestas.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", respuestas, datos["ideologia"])
	if esc != null:
		partido["escenario"] = esc
	return partido


func _esc(datos: Dictionary, gob: String) -> Dictionary:
	return Epoca.a_escenario(datos, Epoca.epoca_de(gob), gob)


func _foto(m: MotorTurno) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(Instantanea.leer(Instantanea.tomar(m, "h", "s"))["estado"])), "", true)


func _guardado(datos: Dictionary, m: MotorTurno, quien: String) -> void:
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado("h")))
	_check(ValidarGuardado.guardado_valido(g), "%s: el guardado valida" % quien)
	var r := Partida.reproducir(datos, g)
	_check(r != null and _foto(r) == _foto(m), "%s: reproducir el guardado da la misma partida" % quien)
	var rest := Instantanea.restaurar(datos, int(m.estado.semilla), Instantanea.leer(Instantanea.tomar(m, "h", "s")))
	_check(rest != null and _foto(rest) == _foto(m), "%s: la instantánea restaura la misma partida" % quien)
	if rest != null:
		var h: Dictionary = m.catalogo_leyes["hemiciclo"]
		var hr: Dictionary = rest.catalogo_leyes["hemiciclo"]
		_check(int(hr["total_senadores"]) == int(h["total_senadores"]) and int(hr["total_diputados"]) == int(h["total_diputados"])
				and rest.legal.sin_congreso() == m.legal.sin_congreso(), "%s: la instantánea trae el mismo Congreso" % quien)
		rest.cerrar()
	if r != null:
		r.cerrar()


func _todos(datos: Dictionary) -> void:
	## (1) Qué gobiernos tienen Congreso y de qué tamaño.
	var sin := 0
	var con := 0
	for ep in Epoca.indice()["epocas"]:
		var p := Epoca.cargar(String(ep["id"]))
		var tipo := String(p["regimen"]["tipo"])
		for g in p["gobiernos"]:
			var gid := String(g["id"])
			var esc := Epoca.a_escenario(datos, p, gid)
			_check(Escenario.errores(esc, datos).is_empty(), "%s: escenario válido" % gid)
			var debe_sin := tipo in ["colonia", "regimen_militar"] or tipo.begins_with("junta") or gid in SIN_ESPERADOS
			_check(EscenarioCamaras.es_sin(esc) == debe_sin, "%s: sin Congreso = %s" % [gid, str(debe_sin)])
			_check(not (esc.has("congreso") and esc.has("sin_congreso")), "%s: los dos campos no van juntos" % gid)
			if esc.has("congreso"):
				con += 1
				var cc: Variant = (Epoca.indice()["escenario"]["cascara"]["congreso"] as Dictionary).get(gid)  # R2: 1823-1831 y 1861-1891, con fuente
				var s_esp: Variant = cc["senadores"] if cc is Dictionary else p["regimen"]["escanos_total_senado"]
				var c_esp: Variant = cc["diputados"] if cc is Dictionary else p["regimen"]["escanos_total_camara"]
				_check(int(esc["congreso"]["senadores"]) == int(s_esp) and int(esc["congreso"]["diputados"]) == int(c_esp), "%s: las cámaras del régimen" % gid)
			if EscenarioCamaras.es_sin(esc):
				sin += 1
				_check(String(esc["descripcion"]).contains("sin Congreso"), "%s: la descripción dice que no hay Congreso" % gid)
	print("gobiernos sin Congreso: %d; con cámaras de la época: %d" % [sin, con])
	_check(sin == 10 + 8 + 4 + 1 + 6, "sin Congreso: Colonia (10), Independencia (8), régimen militar (4 + plebiscito) y 1924-1932 (6) (hay %d)" % sin)
	_check(con == 7 + 3 + 5 + 9 + 7 + 7 + 2 + 1 + 7, "con cámaras propias: Organización (7), 1833 (3), República liberal (5, R2), parlamentaria (9), 1924-1932 (13 - 6 = 7), 1932-1958 (7), 1958-1970 (2), 1970 (1) y transición 1990-2018 (7, BCN: 120 diputados) (hay %d)" % con)
	var e38 := _esc(datos, GOB_1938)
	_check(e38.get("congreso") == {"senadores": 45, "diputados": 146}, "1938: 45 senadores y 146 diputados (BCN: elegidos en 1937 para 1937-1941)")
	_check(_esc(datos, "gob_aylwin_1990").get("congreso") == {"senadores": 47, "diputados": 120, "institucionales": {"senadores": 9, "partidos": ["ep_inst_designados"]}} and not _esc(datos, "gob_presidencia_2026").has("congreso"), "1990: 47 senadores (38 electos y 9 designados) y 120 diputados; 2026 usa las cámaras de hoy (sin campo)")


func _ui_camaras(m: MotorTurno) -> String:
	var panel := PanelesDia.congreso(m)
	root.add_child(panel)
	var tx := "\n".join(PackedStringArray(_textos(panel, [])))
	panel.free()
	return tx


func _era_1891(datos: Dictionary) -> void:
	## (2) Una partida de 1891 con su Congreso de 32 senadores y 118 diputados.
	var min_qc := int((datos["leyes"]["tipos_ley"] as Array).filter(func(t: Dictionary) -> bool: return t["id"] == "quorum_calificado")[0].get("votos_minimos", -1))
	var m := Partida.crear(datos, 17, _partido(datos, _esc(datos, GOB_1891)))
	m.elegir_gabinete(m.estado.gabinete.duplicate())
	var h: Dictionary = m.catalogo_leyes["hemiciclo"]
	_check(int(h["total_senadores"]) == 32 and int(h["total_diputados"]) == 118, "1891: el hemiciclo de la partida es de 32 y 118 (es %d y %d)" % [int(h["total_senadores"]), int(h["total_diputados"])])
	_check(int(datos["leyes"]["hemiciclo"]["total_senadores"]) == 50 and int(datos["leyes"]["hemiciclo"]["total_diputados"]) == 155, "las leyes de los datos siguen en 50 y 155")
	var qc := m.legal.tipo("quorum_calificado")
	var rc := m.legal.tipo("reforma_constitucional")
	_check(int(qc["votos_minimos"]) == 17 and int(qc["votos_minimos_camara"]) == 60, "quórum calificado: 17 de 32 y 60 de 118 (da %d y %d)" % [int(qc["votos_minimos"]), int(qc["votos_minimos_camara"])])
	_check(int(rc["votos_minimos"]) == 19 and int(rc["votos_minimos_camara"]) == 68, "reforma constitucional (4/7): 19 de 32 y 68 de 118 (da %d y %d)" % [int(rc["votos_minimos"]), int(rc["votos_minimos_camara"])])
	var min_qc2 := int((datos["leyes"]["tipos_ley"] as Array).filter(func(t: Dictionary) -> bool: return t["id"] == "quorum_calificado")[0].get("votos_minimos", -1))
	_check(min_qc2 == min_qc, "los votos mínimos de las leyes de los datos no cambian (%d y %d)" % [min_qc, min_qc2])
	var ce: Dictionary = m.estado.extra.get("congreso", {})
	_check(not ce.is_empty() and int(ce["diputados"]) <= 118 and int(ce["senadores"]) <= 32, "la elección parlamentaria cabe en las cámaras de 1891: %s" % str([ce.get("diputados"), ce.get("senadores")]))
	var cupos: Dictionary = m.catalogo_leyes["congreso_electo"]["diputados_por_region"]
	var suma := 0
	for k in cupos:
		suma += int(cupos[k])
	_check(suma == 118 and not bool(m.catalogo_leyes["distritos_electorales"]["activo"]), "los cupos por región suman 118 y se elige por región (suman %d)" % suma)
	var comp := m.legal.composicion(m.estado, true)
	_check(int(comp["total"]) == 118 and int(m.legal.composicion(m.estado, false)["total"]) == 32, "la composición de las cámaras usa 118 y 32")
	var tx := _ui_camaras(m)
	_check(tx.contains("118 miembros") and tx.contains("32 miembros") and not tx.contains("155 miembros"), "el hemiciclo de la pestaña Congreso muestra 118 y 32 miembros")
	_check(tx.contains("quórum calificado: 17 votos") or tx.contains("calificado: 60 votos"), "la mayoría necesaria sale de esas cámaras")
	var mv := Partida.crear(datos, 17, _partido(datos, _esc(datos, GOB_1891)))  # otra partida: votar usa el azar y cambiaría el replay
	var voto := mv.legal.votar(mv.estado, "ley_simple")
	mv.cerrar()
	_check(int(voto["total_senado"]) == 32 and int(voto["total_camara"]) == 118 and int(voto["senado"]) <= 32 and int(voto["camara"]) <= 118, "una votación cuenta 32 senadores y 118 diputados")
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	for _s in range(10):
		Bots.jugar_turno(m, "experto", rng)
		m.terminar_turno()
	_guardado(datos, m, "1891")
	m.cerrar()
	var m38 := Partida.crear(datos, 3, _partido(datos, _esc(datos, GOB_1938)))
	_check(int(m38.legal.tipo("ley_organica_constitucional")["votos_minimos_camara"]) == 74 and int(m38.legal.composicion(m38.estado, true)["total"]) == 146, "1938: la mayoría absoluta de 146 diputados es 74")
	m38.cerrar()


func _decreto(datos: Dictionary, gob: String, semanas: int, semilla: int) -> MotorTurno:
	## (3) Bots gobiernan por decreto: ninguna votación del Congreso, ni elección parlamentaria, ni acusación.
	var m := Partida.crear(datos, semilla, _partido(datos, _esc(datos, gob)))
	var e := m.estado
	m.elegir_gabinete(e.gabinete.duplicate())
	_check(m.legal.sin_congreso() and not bool(m.catalogo_leyes["congreso_electo"]["activo"]), "%s: sin Congreso y sin elección parlamentaria" % gob)
	_check(bool(datos["leyes"]["congreso_electo"]["activo"]) and bool((datos["leyes"]["tipos_ley"] as Array)[1]["requiere_votacion"]), "%s: las leyes de los datos no cambian" % gob)
	_check(not e.extra.has("congreso"), "%s: no hay Congreso electo" % gob)
	var tx := _ui_camaras(m)
	_check(tx.contains("Sin Congreso en esta época") and not tx.contains("miembros"), "%s: la pestaña Congreso dice «Sin Congreso en esta época» sin hemiciclo" % gob)
	_check(m.legal.prob_aprobacion(e, "reforma_constitucional")["senado"] == 1.0 and bool(m.legal.acuerdo_senado(e, {"regla": "mayoria"})["aprobada"]), "%s: una reforma y un acuerdo del Senado salen por decreto" % gob)
	_check(not bool(m.legal.acusacion(e, {"regla": "mayoria"}, {"regla": "mayoria"})["ha_lugar"]), "%s: no hay acusación constitucional" % gob)
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	var votaciones := 0
	var decretos := 0
	var jugadas := 0
	for _s in range(semanas):
		if e.etapa != "gobierno":
			break
		jugadas += 1
		Bots.jugar_turno(m, "experto", rng)
		m.terminar_turno()
		for vt in m.votaciones_semana:
			decretos += 1
			if not bool(vt["voto"].get("sin_votacion", false)) or not bool(vt["aprobada"]):
				votaciones += 1
		for ev in m.ultimos_eventos:
			if ev.get("votacion") != null:
				votaciones += 1
		for ov in OverlaysDia.eventos_de_votaciones(m):
			_check(ov["votacion"] == null and String(ov["hora"]) == "DECRETO", "%s: una ley se muestra como decreto, sin hemiciclo" % gob)
	_check(jugadas >= semanas, "%s: %d semanas de gobierno sin atascarse (%s)" % [gob, jugadas, e.etapa])
	_check(votaciones == 0, "%s: ninguna votación del Congreso (hubo %d)" % [gob, votaciones])
	_check(not e.extra.has("congreso"), "%s: sigue sin Congreso electo" % gob)
	print("%s: %d semanas por decreto, %d leyes promulgadas por decreto" % [gob, jugadas, decretos])
	return m


func _eventos_con_votacion(datos: Dictionary) -> void:
	## Un evento con votación (ley o acusación) en una época sin Congreso rige como decreto: sin hemiciclo y con sus efectos.
	var m := Partida.crear(datos, 11, _partido(datos, _esc(datos, MILITARES[0])))
	for id in ["evt_vota_presupuesto_a1", "evt_acusacion_interior"]:
		var evt: Dictionary = (datos["eventos"] as Array).filter(func(x: Dictionary) -> bool: return x["id"] == id)[0]
		var gab := m.estado.gabinete.duplicate()
		var res := m.eventos.aplicar_evento(evt)
		_check(res.get("votacion") == null, "%s: sin votación en una época sin Congreso" % id)
		_check(m.estado.gabinete == gab, "%s: nadie queda destituido" % id)
	m.cerrar()


func _malos(datos: Dictionary) -> void:
	## (4) Campos malos: Escenario.errores los rechaza y Partida.crear no aplica el escenario. Python: tools/validar_escenarios.py.
	var base := _esc(datos, GOB_1891)
	var malos := [{"congreso": "20/72"}, {"congreso": {}}, {"congreso": {"senadores": 20}}, {"congreso": {"senadores": 0, "diputados": 72}},
		{"congreso": {"senadores": 20, "diputados": 156}}, {"congreso": {"senadores": 2.5, "diputados": 72}}, {"congreso": {"senadores": true, "diputados": 72}},
		{"congreso": {"senadores": 20, "diputados": 72, "jueces": 5}}, {"sin_congreso": "si"}, {"sin_congreso": 1},
		{"sin_congreso": true, "congreso": {"senadores": 32, "diputados": 118}}, {"congreso": {"senadores": 2, "diputados": 2}}]
	for c in malos:
		var e: Dictionary = base.duplicate(true)
		e.merge(c, true)
		_check(not Escenario.errores(e, datos).is_empty(), "se rechaza %s" % str(c))
		var m := Partida.crear(datos, 5, _partido(datos, e))
		_check(not m.estado.partido.has("escenario") and int(m.catalogo_leyes["hemiciclo"]["total_senadores"]) == 50 and not m.legal.sin_congreso(), "Partida.crear no aplica %s" % str(c))
		m.cerrar()
	for c in [{"sin_congreso": false}, {"congreso": {"senadores": 50, "diputados": 155}}]:
		var e: Dictionary = base.duplicate(true)
		e.erase("congreso")
		e.merge(c, true)
		_check(Escenario.errores(e, datos).is_empty(), "se acepta %s: %s" % [str(c), str(Escenario.errores(e, datos))])
	var con_fz: Dictionary = base.duplicate(true)  # fuerza por región + cámaras propias: los partidos reparten la parte de esas cámaras
	con_fz["fuerza_regional"] = {"metropolitana": {String(base["partidos"]["agregar"][0]["id"]): 60, String(base["partidos"]["agregar"][1]["id"]): 40}}
	var cat := Escenario.catalogo_partidos(datos, con_fz)
	var sen := 0
	var cam := 0
	for p in cat:
		sen += int(p["escanos_senado"])
		cam += int(p["escanos_camara"])
	var tp := EscenarioCamaras.totales_partidos(datos, con_fz)
	_check(sen == int(tp["senado"]) and cam == int(tp["camara"]) and cam < 118, "con fuerza por región los partidos suman %d/%d (dan %d/%d)" % [int(tp["senado"]), int(tp["camara"]), sen, cam])
	var salida: Array = []
	var rc := OS.execute("python3", [ProjectSettings.globalize_path("res://tools/validar_escenarios.py")], salida, true)
	_check(rc == 0 and "".join(salida).contains("OK"), "tools/validar_escenarios.py (con las pruebas negativas del Congreso de la época) pasa: %s" % "".join(salida).left(400))


func _ficha(datos: Dictionary) -> void:
	## La ficha de la galería dice el Congreso de la época, igual en el juego y en tools/ficha_escenario.py.
	for par in [[GOB_1891, "- Cámaras de la época: 32 senadores y 118 diputados"], [MILITARES[0], "- Sin Congreso en esta época: se gobierna por decreto"]]:
		var esc := _esc(datos, String(par[0]))
		var hecha := FichaEscenario.texto(esc, datos)
		_check(hecha.contains(String(par[1])), "%s: la ficha dice «%s»" % par)
		var ruta := "user://ficha_%s.json" % String(par[0])
		var f := FileAccess.open(ruta, FileAccess.WRITE)
		f.store_string(JSON.stringify(esc))
		f.close()
		var salida: Array = []
		OS.execute("python3", [ProjectSettings.globalize_path("res://tools/ficha_escenario.py"), ProjectSettings.globalize_path(ruta)], salida, true)
		var sin_tam := func(t: String) -> String:  # el tamaño depende de cómo se escribe el JSON (enteros con o sin «.0»)
			return "\n".join(Array(t.split("\n")).filter(func(l: String) -> bool: return not l.begins_with("- Tamaño")))
		_check(sin_tam.call("".join(salida)) == sin_tam.call(hecha), "%s: la ficha es la misma en el juego y en Python" % String(par[0]))
		DirAccess.remove_absolute(ruta)


func _ui_junta() -> void:
	## Por la interfaz: 8 semanas de 1973 con la pestaña Congreso abierta cada semana («Sin Congreso en esta época», sin hemiciclo) y los
	## avisos de la semana (una ley llega como decreto), sin errores de script.
	Tutorial.ruta = "user://preferencias_epocas_congreso.json"
	for k in ["", "tutorial_visto", "ayuda_gobierno"]:
		if k == "":
			Tutorial.marcar_visto()
		else:
			Tutorial.marcar_visto(k)
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	for _i in range(2):
		await process_frame
	var d: Dictionary = main.datos
	var m := Partida.crear(d, 41, _partido(d, _esc(d, MILITARES[0])))
	main.motor = m
	m.elegir_gabinete(m.estado.gabinete.duplicate())
	main.mostrar_dia()
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var vistas := 0
	for _s in range(8):
		for _i in range(2):
			await process_frame
		var dia: Variant = main._pantalla
		if dia is PantallaDia:
			(dia as PantallaDia)._abrir_panel("congreso")
			for _i in range(2):
				await process_frame
			var tx := "\n".join(PackedStringArray(_textos(dia, [])))
			_check(tx.contains("Sin Congreso en esta época") and not tx.contains("miembros") and not tx.contains("CONGRESO NACIONAL"), "1973 por la interfaz: la pestaña Congreso sin cámaras")
			vistas += 1
			(dia as PantallaDia)._abrir_panel("mapa")
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
		main.mostrar_dia()
	_check(vistas >= 6, "se abrió la pestaña Congreso en varias semanas (%d)" % vistas)
	main.queue_free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.ruta))
	for _i in range(2):
		await process_frame


func _normal(datos: Dictionary) -> void:
	var m := Partida.crear(datos, 9, _partido(datos, null))
	_check(int(m.catalogo_leyes["hemiciclo"]["total_senadores"]) == 50 and int(m.catalogo_leyes["hemiciclo"]["total_diputados"]) == 155 and not m.legal.sin_congreso(), "una partida normal tiene el Congreso de hoy")
	_check(is_same(EscenarioCamaras.leyes(datos["leyes"], {}), datos["leyes"]), "sin los campos, las mismas leyes (sin copia)")
	m.cerrar()


func _correr() -> void:
	var datos := Datos.cargar_todo()
	_todos(datos)
	_era_1891(datos)
	for i in range(MILITARES.size()):
		var m := _decreto(datos, MILITARES[i], 52, 40 + i)
		if i == 0:
			_guardado(datos, m, MILITARES[i])
		m.cerrar()
	var mc := _decreto(datos, COLONIA, 52, 7)
	_guardado(datos, mc, COLONIA)
	mc.cerrar()
	_eventos_con_votacion(datos)
	_malos(datos)
	_ficha(datos)
	_normal(datos)
	await _ui_junta()
	print("test_epocas_congreso: ", "OK" if fallos == 0 else "%d fallos" % fallos)
	quit(1 if fallos > 0 else 0)
