extends SceneTree
## Revisión independiente de los modos de época (§FD; docs/EPOCAS.md «Modos», revisión del 22-dic-2026). Complementa
## tests/test_epocas_modos.gd (que ya está cerca del límite de 450 líneas). Comprueba:
## E1, el rival genérico («la candidatura que ganó la elección real», nunca «oficialista») en los 8 gobiernos sin nombre utilizable y las
## frases que lo llevan (hoja «Jugar», pantalla final, ficha y debate) en español y en inglés; E2, «lo siguiente» en la Colonia cuando hay
## un hueco sin gobiernos (9 gobiernos) y no en el plebiscito de 1988; R2, el gobierno siguiente sin nombre utilizable va por su período;
## R1, sin nombre no hay estilo; R3, la nota de la ficha del personaje; R4, los logros de los modos solo en una época real; R5, el rival real
## solo en la primera campaña; M1, un nombre en blanco (también "\u3000" y "\u00a0") se rechaza en GDScript y en Python y no se muestra;
## M2, «Tu personaje» no pide un nombre que se ignoraría; M3, todo lo que vino después se traduce al inglés; M5, el nombre más largo cabe.

const EPOCA_1990 := "transicion_1990_hoy"
const AYLWIN := "Patricio Aylwin Azócar"
const GENERICO := "la candidatura que ganó la elección real"
const LARGO := "Francisco López de Zúñiga, marqués de Baides"
const SALTOS := ["gob_valdivia_1541", "gob_hurtado_1557", "gob_onez_loyola_1592", "gob_ribera_1601", "gob_baides_1639", "gob_manso_1737",
	"gob_guill_1762", "gob_jauregui_1773", "gob_ambrosio_ohiggins_1788"]
const CARPETA := "user://prueba_modos_rev"

var fallos := 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		print("FALLO: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _cuadros(n: int) -> void:
	for _i in range(n):
		await process_frame


func _escenario(datos: Dictionary, gid: String) -> Array:
	## [escenario de la época, EpocaModos.info] del gobierno `gid`.
	var p := Epoca.epoca_de(gid)
	var esc := Epoca.a_escenario(datos, p, gid)
	return [esc, EpocaModos.info(datos, p, gid, esc)]


func _partido(datos: Dictionary, c: Dictionary, propio := false) -> Dictionary:
	## Partido como lo arma la interfaz: «entrar a un partido» con el de `jugador`, o uno propio (para «Enfrentar»).
	var r: Array[Dictionary] = []
	for q in (datos["ideologia"]["preguntas"] as Array):
		r.append(q["opciones"][1])
	if propio:
		var pp := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", r, datos["ideologia"])
		pp["escenario"] = c
		return pp
	var base: Dictionary = {}
	for p in Escenario.aplicar(datos, c)["coalicion"]:
		if String(p["id"]) == String(c["jugador"]["partido"]):
			base = p
	var n := int(datos["leyes"]["afiliacion"]["opciones"]["existente"]["preguntas"])
	var partido := GeneradorPartido.construir_partido_afiliado("existente", base, String(base.get("nombre", "")), String(base.get("sigla", "")), "metropolitana",
			r.slice(0, n), datos["ideologia"], datos["leyes"]["afiliacion"])
	partido["escenario"] = c
	return partido


func _historias(datos: Dictionary) -> void:
	## E1, E2, R1, R2 y M3 en los 79 gobiernos.
	var saltos: Array = []
	var genericos := 0
	for e in Epoca.indice()["epocas"]:
		var p := Epoca.cargar(String(e["id"]))
		for g in p["gobiernos"]:
			var gid := String(g["id"])
			var esc := Epoca.a_escenario(datos, p, gid)
			var h := EscenarioModos.historia(esc)
			if h.contains("entre medio hubo otros gobernantes"):
				saltos.append(gid)
			_check(not h.contains("el gobierno de Presidente") and not h.contains("Presidente de la República"), "%s: el gobierno siguiente sin nombre va por su período: %s" % [gid, h])
			Idioma.aplicar("en")
			var en := TextosEpoca.historia(h)
			Idioma.aplicar("es")
			for es_palabra in ["historia real", "después vino", "colección", "llegó", "lo nombró", "lo proclamó", "época", "presidencia", "gobierno de"]:
				_check(not en.contains(es_palabra), "%s: lo que vino después queda en inglés («%s»): %s" % [gid, es_palabra, en])
			var inf := EpocaModos.info(datos, p, gid, esc)
			var en_m: Dictionary = inf[EpocaModos.ENFRENTAR]
			if not en_m.is_empty() and not bool(en_m["real"]):
				genericos += 1
				_check(String(en_m["nombre"]) == GENERICO and String(en_m["estilo"]) == "", "%s: rival genérico y sin estilo: %s" % [gid, str(en_m)])
				_check(not (EpocaModos.con_modo(esc, EpocaModos.ENFRENTAR, inf)[EscenarioModos.RIVAL] as Dictionary).has("estilo"), "%s: la copia no trae estilo" % gid)
	_check(saltos == SALTOS, "lo siguiente con hueco solo en los 9 gobiernos de la Colonia: %s" % str(saltos))
	_check(genericos == 8, "8 gobiernos enfrentan al rival genérico (%d)" % genericos)
	_check(not String(Epoca.indice()["escenario"]["modos"]["rival_generico"]).to_lower().contains("oficialista"), "el rival genérico no dice «oficialista»")
	var col := EscenarioModos.historia(_escenario(datos, "gob_valdivia_1541")[0])
	_check(col.begins_with("En esta colección, lo siguiente es el gobierno de ") and col.contains(", desde 1557; entre medio hubo otros gobernantes."), "Valdivia: %s" % col)
	var pleb := EscenarioModos.historia(_escenario(datos, "gob_plebiscito_1988")[0])
	_check(pleb.begins_with("En la historia real, después vino el gobierno de " + AYLWIN + ", desde 1990"), "plebiscito: sin hueco (el gobierno de 1985-1990 lo cubre): %s" % pleb)
	var ay := EscenarioModos.historia(_escenario(datos, "gob_aylwin_1990")[0])
	_check(ay == "En la historia real, después vino la presidencia 1994-2000: llegó por elección popular.", "1990: %s" % ay)
	Idioma.aplicar("en")
	_check(TextosEpoca.historia(ay) == "In real history, next came the 1994-2000 presidency: they came to power in a popular election.", "en: %s" % TextosEpoca.historia(ay))
	_check(TextosEpoca.historia(EscenarioModos.historia(_escenario(datos, "gob_allende_1970")[0])).contains("Military regime (1973-1990)"), "la época siguiente se traduce")
	Idioma.aplicar("es")


func _rival_generico(datos: Dictionary) -> void:
	## E1 (frases con el rival genérico y con un nombre real), R4, R5.
	var a := _escenario(datos, "gob_presidencia_2018")
	var c := EpocaModos.con_modo(a[0], EpocaModos.ENFRENTAR, a[1])
	var m := Partida.crear(datos, 61, _partido(datos, c, true))
	var riv := m.mod.debate._rival_de("")
	_check(String(riv["nombre"]) == GENERICO, "el rival de los debates es el genérico: %s" % str(riv))
	_check(String(CadenaDebateUI._rival_linea(m, "x", "molesto", riv)["quien"]) == "La candidatura que ganó la elección real", "en el debate habla con mayúscula inicial")
	_check(TextosEpoca.corto(GENERICO) == GENERICO and TextosEpoca.corto(AYLWIN) == "Patricio Aylwin", "el nombre corto no corta la descripción")
	m.estado.registrar_accion("eleccion_presidencial", {"electo": false})
	m.estado.etapa = "derrota_electoral"
	for idioma in ["es", "en"]:
		Idioma.aplicar(idioma)
		var t := SeccionHistoria.resultado(m)
		_check(t.contains("Perdiste la elección frente a " + GENERICO + ", como en la historia real.") if idioma == "es"
			else t.contains("You lost the election to the candidacy that won the real election, as in real history."), "%s: %s" % [idioma, t])
		var f := FichaEscenario.texto(c, datos)
		_check(f.contains(("- Rival: " + GENERICO + " (") if idioma == "es" else "- Rival: the candidacy that won the real election ("), "%s: ficha: %s" % [idioma, f])
	Idioma.aplicar("es")
	m.estado.registrar_accion("eleccion_presidencial", {"electo": true})
	_check(SeccionHistoria.resultado(m).contains("Le ganaste la elección a " + GENERICO + "."), "ganar: %s" % SeccionHistoria.resultado(m))
	# R5: el rival real solo en la primera campaña
	var b := _escenario(datos, "gob_aylwin_1990")
	var m2 := Partida.crear(datos, 62, _partido(datos, EpocaModos.con_modo(b[0], EpocaModos.ENFRENTAR, b[1]), true))
	_check(String(m2.mod.debate._rival_de("")["nombre"]) == AYLWIN, "1.ª campaña: el rival es Aylwin")
	m2.estado.ciclo = 2
	var orig: Dictionary = datos["leyes"]["cadena_debates"]["debate"]["rival_campana"]
	var r9 := m2.mod.campana_dec.rival()  # §R9: el rival del juego cambia con la semilla y el ciclo (campana_r9.rivales)
	if not r9.is_empty():
		orig = r9
	var r2 := m2.mod.debate._rival_de("")
	_check(String(r2["nombre"]) == String(orig["nombre"]) and String(r2["cargo"]) == String(orig["cargo"]), "en la campaña siguiente vuelve el rival del juego: %s" % str(r2))
	m2.estado.ciclo = 1
	# R4: los logros de los modos solo en una época real (no en una copia de la comunidad con otro id)
	var cond := {}
	for l in LogrosEscenario.catalogo():
		cond[String(l["id"])] = l["condicion"]
	var com := Partida.crear(datos, 63, _partido(datos, EpocaModos.con_modo(b[0], EpocaModos.ENFRENTAR, b[1]).merged({"id": "mi_aylwin"}, true), true))
	for x in [m2, com]:
		x.estado.registrar_accion("eleccion_presidencial", {"electo": true})
	_check(LogrosEscenario.cumple(m2, cond["esc_historia"]) and not LogrosEscenario.cumple(com, cond["esc_historia"]), "«Cambiaste la historia» solo en la época real")
	_check(LogrosEscenario.cumple(m2, cond["esc_epoca"]) and not LogrosEscenario.cumple(com, cond["esc_epoca"]), "«Viaje en el tiempo» con el id real (ep_aylwin_1990)")
	var jc := EpocaModos.con_modo(b[0], EpocaModos.JUGAR_COMO, b[1])
	var mc := Partida.crear(datos, 64, _partido(datos, jc))
	var mcc := Partida.crear(datos, 65, _partido(datos, jc.merged({"id": "mi_aylwin"}, true)))
	var umbral := float(datos["leyes"]["hemiciclo"]["umbral_victoria_presidencial"])
	for x in [mc, mcc]:
		x.mandato.finalizar("fin_mandato")
		x.estado.resultado_final["aprobacion"] = umbral + 5.0
	_check(LogrosEscenario.cumple(mc, cond["esc_mejor"]) and not LogrosEscenario.cumple(mcc, cond["esc_mejor"]), "«Mejor que el original» solo en la época real")
	# R3: la nota de la ficha del personaje
	_check(FichaPersonaje.nota(mc.estado.partido).begins_with("Personaje histórico"), "época real: personaje histórico")
	_check(FichaPersonaje.nota(mcc.estado.partido).begins_with("Personaje del escenario"), "escenario de la comunidad con nombre: nota neutra")
	_check(FichaPersonaje.nota(com.estado.partido).begins_with("Personaje ficticio"), "sin nombre de escenario: ficticio")
	for x in [m, m2, com, mc, mcc]:
		x.cerrar()


func _blancos(datos: Dictionary) -> void:
	## M1: un nombre en blanco se rechaza en GDScript y en Python, con la misma regla de blancos, y no se muestra.
	var b := _escenario(datos, "gob_aylwin_1990")
	var base := EpocaModos.con_modo(b[0], EpocaModos.JUGAR_COMO, b[1])
	var pid := String(base["jugador"]["partido"])
	for t in ["Ana", "  ", "\u3000", "\u00a0", "\u00a0 \u3000", "\u2003\t", " Ana\u00a0"]:
		var py: Array = []
		OS.execute("python3", ["-c", "import sys; sys.path.insert(0, sys.argv[2]); import validar_escenarios as v; print(v._en_blanco(sys.argv[1]))", t,
			ProjectSettings.globalize_path("res://tools")], py)
		_check("".join(py).strip_edges().to_lower() == str(Escenario.en_blanco(t)), "«%s»: la misma regla de blancos en Python (%s) y GDScript (%s)" % [t.c_escape(), "".join(py).strip_edges(), Escenario.en_blanco(t)])
	_check(Escenario.en_blanco("\u3000") and Escenario.en_blanco("\u00a0") and not Escenario.en_blanco(" Ana"), "«\\u3000» y «\\u00a0» son blancos")
	DirAccess.make_dir_recursive_absolute(CARPETA)
	var validar := ProjectSettings.globalize_path("res://tools/validar_escenarios.py")
	for t in ["   ", "\u3000", "\u00a0 "]:
		var e := base.merged({"jugador": {"partido": pid, "nombre": t}}, true)
		var errs := Escenario.errores(e, datos)
		_check(errs.has("«jugador.nombre» no puede quedar vacío."), "«%s» se rechaza: %s" % [t.c_escape(), str(errs)])
		_check(EscenarioModos.nombre_en(e) == "" and EscenarioModos.nombre_jugador({"escenario": e}) == "", "«%s» cuenta como sin nombre" % t.c_escape())
		var ruta := ProjectSettings.globalize_path(CARPETA + "/blanco.json")
		var f := FileAccess.open(ruta, FileAccess.WRITE)
		f.store_string(JSON.stringify(e))
		f.close()
		var out: Array = []
		_check(OS.execute("python3", [validar, ruta], out, true) == 1 and "".join(out).contains("jugador.nombre"), "Python rechaza «%s»: %s" % [t.c_escape(), "".join(out).left(200)])
		DirAccess.remove_absolute(ruta)
	_check(Escenario.errores(base.merged({"rival": {"nombre": "\u3000"}}, true), datos).has("«rival.nombre» no puede quedar vacío."), "un rival en blanco se rechaza")


func _cabe(raiz: Node, donde: String) -> void:
	## Botones de 44 px o más y nada fuera de la columna de 390 (márgenes de 20) ni cortado (como tests/test_epocas_modos.gd).
	for n in raiz.find_children("*", "Control", true, false):
		var c := n as Control
		if not ((c is Label or c is Button) and c.is_visible_in_tree() and not c.is_queued_for_deletion() and String(c.get("text")).strip_edges() != ""):
			continue
		var r := c.get_global_rect()
		var corto: bool = (c is Button or c is Label) and int(c.get("autowrap_mode")) == TextServer.AUTOWRAP_OFF and c.get_minimum_size().x > r.size.x + 1.0
		_check(r.position.x >= 19.5 and r.end.x <= 370.5 and not corto, "%s: «%s» cabe en 390 px (%s)" % [donde, String(c.get("text")).left(40), r])
		if c is Button:
			_check(r.size.y >= 44.0, "%s: «%s» mide al menos 44 px (%.0f)" % [donde, String(c.get("text")).left(40), r.size.y])


func _ui(datos: Dictionary) -> void:
	## M2 y M5: el nombre más largo en la hoja «Jugar», la afiliación, «Tu personaje» y la ficha, a 390 px (inglés con letra ×1,5).
	var largo := ""
	var gid_largo := ""
	for e in Epoca.indice()["epocas"]:
		var p := Epoca.cargar(String(e["id"]))
		for g in p["gobiernos"]:
			var n := String((EpocaModos.info(datos, p, String(g["id"]), Epoca.a_escenario(datos, p, String(g["id"])))[EpocaModos.JUGAR_COMO] as Dictionary).get("nombre", ""))
			if n.length() > largo.length():
				largo = n
				gid_largo = String(g["id"])
	_check(largo == LARGO, "el nombre más largo de «Jugar como»: %s (%s)" % [largo, gid_largo])
	var a := _escenario(datos, gid_largo)
	var c := EpocaModos.con_modo(a[0], EpocaModos.JUGAR_COMO, a[1])
	Movimiento.forzado = 0
	root.content_scale_size = Vector2i(390, 693)
	for idioma in ["es", "en"]:
		Idioma.aplicar(idioma)
		Ajustes.escala_prueba = 1.5 if idioma == "en" else 0.0
		var host := Control.new()
		host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		root.add_child(host)
		HojaInicio.abrir(host, a[0], func(_c: Dictionary) -> void: pass, a[1])
		await _cuadros(3)
		_check(host.find_children("Modo_jugar_como", "Button", true, false).any(func(x: Node) -> bool: return (x as Button).text.contains(LARGO)), "%s: la hoja dice «%s»" % [idioma, LARGO])
		_cabe(host, "hoja «Jugar» con el nombre más largo (%s)" % idioma)
		host.queue_free()
		FlujoEscenarios.elegir(c, datos)
		var af := PantallaAfiliacion.new()
		af.datos = FlujoEscenarios.datos(datos)
		root.add_child(af)
		await _cuadros(3)
		var bs := af.find_children("JugarComo", "Button", true, false)
		_check(bs.size() == 1 and (bs[0] as Button).text.contains(LARGO), "%s: la afiliación dice «%s»" % [idioma, LARGO])
		_cabe(af, "afiliación con el nombre más largo (%s)" % idioma)
		if not bs.is_empty():
			(bs[0] as Button).pressed.emit()
			await _cuadros(3)
		var pasos := af.find_children("*", "PasoPersonaje", true, false).filter(func(x: Node) -> bool: return not x.is_queued_for_deletion())
		_check(pasos.size() == 1, "%s: «Tu personaje» se abre" % idioma)
		if pasos.size() == 1:
			var paso: PasoPersonaje = pasos[0]
			var fijo := paso.find_children("NombreFijo", "Label", true, false)
			_check(paso.find_children("*", "LineEdit", true, false).is_empty() and fijo.size() == 1 and (fijo[0] as Label).text == LARGO, "%s: «Tu personaje» muestra el nombre del gobernante y no pide otro" % idioma)
			_cabe(paso, "«Tu personaje» con el nombre más largo (%s)" % idioma)
			var listo: Array = []
			paso.listo.connect(func(pj: Dictionary) -> void: listo.append(pj))
			paso._listo()
			_check(listo.size() == 1 and String(listo[0]["nombre"]) == "", "%s: el personaje no guarda un nombre aparte (manda el del escenario)" % idioma)
		af.queue_free()
		await _cuadros(1)
	Idioma.aplicar("es")
	Ajustes.escala_prueba = 0.0
	# sin nombre utilizable (2000) el campo sigue
	var g2 := _escenario(datos, "gob_presidencia_2000")
	FlujoEscenarios.elegir(EpocaModos.con_modo(g2[0], EpocaModos.JUGAR_COMO, g2[1]), datos)
	var af2 := PantallaAfiliacion.new()
	af2.datos = FlujoEscenarios.datos(datos)
	root.add_child(af2)
	await _cuadros(2)
	af2.paso_personaje("existente", {})
	await _cuadros(2)
	_check(not af2.find_children("*", "LineEdit", true, false).is_empty() and af2.find_children("NombreFijo", "Label", true, false).is_empty(), "sin nombre utilizable se pide tu nombre")
	af2.queue_free()
	FlujoEscenarios.elegir(null)
	# la ficha del personaje con el nombre más largo
	var m := Partida.crear(datos, 66, _partido(datos, c))
	var host2 := Control.new()
	host2.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(host2)
	host2.add_child(FichaPersonaje.crear(m, func(_t: String) -> void: pass, func() -> void: pass))
	await _cuadros(3)
	var nom := host2.find_children("NombreJugador", "Label", true, false)
	_check(not nom.is_empty() and (nom[0] as Label).text == LARGO, "la ficha muestra «%s»" % LARGO)
	if not nom.is_empty():
		var r := (nom[0] as Label).get_global_rect()
		_check(r.end.x <= 390.5 and ((nom[0] as Label).autowrap_mode != TextServer.AUTOWRAP_OFF or (nom[0] as Label).get_minimum_size().x <= r.size.x + 1.0), "el nombre cabe en la ficha (%s)" % r)
	host2.queue_free()
	m.cerrar()
	root.content_scale_size = Vector2i(390, 844)


func _correr() -> void:
	LogrosEscenario.prefijo = "user://prueba_modos_rev_"
	var datos := Datos.cargar_todo()
	var huella := Datos.huella(datos)
	_historias(datos)
	_rival_generico(datos)
	_blancos(datos)
	await _ui(datos)
	_check(Datos.huella(datos) == huella, "los datos del juego (y su huella) no cambian")
	LogrosEscenario.prefijo = "user://"
	print("test_epocas_modos_revision: ", "OK" if fallos == 0 else "%d fallos" % fallos)
	quit(1 if fallos > 0 else 0)
