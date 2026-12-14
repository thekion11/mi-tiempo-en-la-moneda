extends SceneTree
## Prensa y encuestas (dueño, 14-dic-2026: «Encuestas y prensa: titulares semanales que reaccionan a tus decisiones, con medios de distinta
## línea editorial»). Revisa: (1) los datos (cada medio, hecho, tono y encuestadora tiene texto; ninguna plantilla deja marcas sin poner);
## (2) los titulares salen de lo que pasó la semana (leyes, escándalos, impuestos, obras, visitas…); (3) el mismo hecho se enmarca distinto
## según el medio, y la relación con su periodista mueve el encuadre; (4) el efecto de casa y el error de cada encuestadora quedan dentro de
## sus cotas y su promedio se nota; (5) publicar encuestas no toca la aprobación verdadera ni el azar; (6) la prensa hostil resta con tope;
## (7) el replay da lo mismo; (8) sin spam: una edición por semana, un titular por medio, columnas espaciadas, historiales con tope;
## (9) la pantalla: tres pestañas tocables, portada, tarjetas y ficha técnica como nota al pie.

var _fallos := 0
var _vistas := 0


func _check(c: bool, msg: String) -> void:
	_vistas += 1
	if not c:
		_fallos += 1
		print("FALLO PRENSA: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _bot(datos: Dictionary, semilla: int, semanas: int) -> MotorTurno:
	## Bot que gana la elección y gobierna `semanas` semanas (devuelve null si no llega al gobierno).
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var m := Partida.crear(datos, semilla, GeneradorPartido.construir_partido("Prensa", "PRE", "metropolitana", resp, datos["ideologia"]))
	Bots.jugar_previa(m)
	for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	if not Bots.elegir(m, datos, "codicioso", rng):
		m.cerrar()
		return null
	for _w in range(semanas):
		if m.estado.etapa != "gobierno":
			break
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	return m


func _datos_y_textos(datos: Dictionary) -> void:
	var cfg: Dictionary = datos["leyes"]["prensa"]
	var tx := TextosPrensa.datos()
	_check(not tx.is_empty(), "data/prensa.json se lee")
	_check((cfg["medios"] as Array).size() >= 6, "hay al menos seis medios (%d)" % (cfg["medios"] as Array).size())
	var lineas := {}
	var estilos := {}
	for md in cfg["medios"]:
		var t := TextosPrensa.medio(String(md["id"]))
		_check(String(t.get("nombre", "")) != "" and String(t.get("linea", "")) != "", "el medio %s tiene nombre y línea editorial" % md["id"])
		lineas[String(t.get("linea", ""))] = true
		estilos[String(md["estilo"])] = true
		var per := String(md.get("personaje", ""))
		_check(per == "" or (datos["elenco_ampliado"]["personajes"] as Array).any(func(p: Dictionary) -> bool: return String(p["id"]) == per and String(p["grupo"]) == "prensa"), "el periodista de %s es de la prensa del elenco (%s)" % [md["id"], per])
	_check(lineas.size() == (cfg["medios"] as Array).size(), "cada medio tiene una línea editorial distinta")
	for tipo in cfg["hechos"]:
		for tono in ["favorable", "neutral", "hostil"]:
			for est in estilos:
				var t := {"medio": "", "tipo": tipo, "ref": "Ley de prueba", "cat": "salud", "cifra": 2.5, "tono": tono, "h": 7}
				var s := TextosPrensa.titular(t, String(est))
				_check(s != "" and not s.contains("{") and not s.contains("}"), "titular %s/%s/%s sin marcas: «%s»" % [est, tipo, tono, s])
	for e in cfg["encuestadoras"]:
		_check(String(TextosPrensa.encuestadora(String(e["id"])).get("nombre", "")) != "", "la encuestadora %s tiene nombre" % e["id"])
		_check(int(e["cadencia"]) in [1, 2, 4], "cadencia semanal, quincenal o mensual (%s)" % e["id"])
	for t in cfg["temas"]:
		_check(TextosPrensa.tema(String(t["id"])) != String(t["id"]), "el tema %s tiene nombre" % t["id"])
	var cads := {}
	for e in cfg["encuestadoras"]:
		cads[int(e["cadencia"])] = true
	_check(cads.size() >= 3, "hay encuestadoras semanales, quincenales y mensuales")


func _hechos(datos: Dictionary) -> void:
	## (2) Los hechos de la semana salen del registro con su nombre legible.
	var m := AyudaV2.gobierno(datos, 11)
	var e := m.estado
	var desde := e.registro_acciones.size()
	var carta: Dictionary = (datos["cartas"] as Array).filter(func(c: Dictionary) -> bool: return String(c["categoria"]) == "salud")[0]
	e.registrar_accion("votacion", {"carta": carta["id"], "aprobada": true})
	e.registrar_accion("escandalo_ministro", {"ministro": "min_hacienda"})
	e.registrar_accion("impuestos", {"dir": 1, "nivel": 1})
	e.registrar_accion("obra_terminada", {"obra": "x", "nombre": "Hospital de Prueba", "retrasos": 0})
	e.registrar_accion("visita_estado", {"pais": "ATG", "objetivo": "x", "exito": true})
	e.registrar_accion("coalicion_ruptura", {"id": String(datos["coalicion"][0]["id"])})
	var cats := {}
	var hs := HechosPrensa.leer(m, desde, cats)
	var por := {}
	for h in hs:
		por[String(h["tipo"])] = h
	_check(por.has("ley_aprobada") and String(por["ley_aprobada"]["ref"]) == String(carta["titulo"]) and String(por["ley_aprobada"]["cat"]) == "salud", "ley aprobada con su título y categoría")
	_check(por.has("escandalo") and String(por["escandalo"]["ref"]) == "Ministerio de Hacienda", "escándalo con su ministerio")
	_check(por.has("impuestos_sube"), "alza de impuestos")
	_check(por.has("obra_terminada") and String(por["obra_terminada"]["ref"]) == "Hospital de Prueba", "obra terminada con su nombre")
	_check(por.has("visita_exito") and String(por["visita_exito"]["ref"]) == "Antigua y Barbuda", "visita de Estado con el país")
	_check(por.has("ruptura_coalicion") and String(por["ruptura_coalicion"]["ref"]) == String(datos["coalicion"][0]["nombre"]), "ruptura de la coalición con el partido")
	# La edición de la semana siguiente los recoge y los titulares los nombran.
	m.terminar_turno()
	var ed := m.mod.prensa.ultima()
	var tipos: Array = (ed["hechos"] as Array).map(func(h: Dictionary) -> String: return String(h["tipo"]))
	_check(tipos.has("escandalo") and tipos.has("ley_aprobada"), "la edición siguiente trae el escándalo y la ley (%s)" % str(tipos))
	var textos: Array = m.mod.prensa.titulares(ed).map(func(t: Dictionary) -> String: return PanelPrensa.texto_titular(m, t))
	_check(textos.any(func(s: String) -> bool: return s.contains("Ministerio de Hacienda")) and textos.any(func(s: String) -> bool: return s.contains(String(carta["titulo"]))), "los titulares nombran el ministerio y la ley: %s" % str(textos))
	m.cerrar()


func _encuadre(datos: Dictionary) -> void:
	## (3) El mismo hecho, distintos encuadres; la relación con el periodista mueve el del medio.
	var m := AyudaV2.gobierno(datos, 12)
	var pr := m.mod.prensa
	var sem := m.eventos.semana_abs()
	for tipo in ["ley_aprobada", "escandalo", "crisis", "impuestos_sube"]:
		var ed := pr._edicion(sem, [HechosPrensa._hecho(tipo, "Hecho de prueba", "salud")])
		var textos := {}
		var tonos := {}
		for t in pr.titulares(ed):
			_check(int(t["hecho"]) == 0, "todos los medios cubren el único hecho de la semana")
			textos[PanelPrensa.texto_titular(m, t)] = true
			tonos[String(t["tono"])] = true
		_check(textos.size() >= 4, "«%s»: al menos cuatro titulares distintos entre seis medios (%d)" % [tipo, textos.size()])
	var md := pr.medio("vocero")
	var st := m.mod.profundidad.estado_de("benavente", true)
	st["relacion"] = 95.0
	var alta := pr.postura(md)
	st["relacion"] = 5.0
	var baja := pr.postura(md)
	_check(alta > baja + 0.5, "con buena relación con su periodista el medio es más amable (%.2f frente a %.2f)" % [alta, baja])
	var h := HechosPrensa._hecho("ley_aprobada", "Ley X", "politica")
	_check(pr.tono(md, h, alta) == "favorable" and pr.tono(md, h, baja) != "favorable", "la misma ley se lee a favor con buena relación y no con mala")
	var ed2 := pr._edicion(sem, [HechosPrensa._hecho("obra_terminada", "Puente", "obras"), HechosPrensa._hecho("economia_mala", "@desempleo", "", 9.1), HechosPrensa._hecho("escandalo", "Ministerio de Salud")])
	var elige := {}
	for t in pr.titulares(ed2):
		elige[String(t["medio"])] = String(t["tipo"])
	_check(elige["pulso"] == "economia_mala" and elige["chispazo"] == "escandalo" and elige["sur"] == "obra_terminada", "cada medio elige el hecho que le interesa: %s" % str(elige))
	m.cerrar()


func _encuestas(m: MotorTurno, cfg: Dictionary) -> void:
	## (4) Cotas del efecto de casa y del error; (5) publicar no toca la aprobación.
	var enc := m.mod.prensa.encuestas
	var por := {}
	for x in enc.publicadas():
		var e: Dictionary = {}
		for k in cfg["encuestadoras"]:
			if String(k["id"]) == String(x["enc"]):
				e = k
		var cota := absf(float(e["efecto_casa"])) + float(e["ruido"]) + 0.11
		_check(absf(float(x["aprob"]) - float(x["real"])) <= cota, "%s semana %d: %.1f frente a %.1f, dentro de ±%.1f" % [x["enc"], int(x["semana"]), float(x["aprob"]), float(x["real"]), cota])
		for t in x["temas"]:
			_check(float(x["temas"][t]) >= 0.0 and float(x["temas"][t]) <= 100.0, "tema %s entre 0 y 100" % t)
		if not por.has(x["enc"]):
			por[x["enc"]] = []
		por[x["enc"]].append(float(x["aprob"]) - float(x["real"]))
	for e in cfg["encuestadoras"]:
		var l: Array = por.get(String(e["id"]), [])
		_check(l.size() >= 3, "%s publicó varias veces (%d)" % [e["id"], l.size()])
		if l.size() >= 6:
			var media := 0.0
			for d in l:
				media += float(d)
			media /= float(l.size())
			_check(absf(media - float(e["efecto_casa"])) <= float(e["ruido"]) * 0.75, "%s: el desvío medio (%.2f) refleja su efecto de casa (%.1f)" % [e["id"], media, float(e["efecto_casa"])])
	var antes := str(m.estado.indicadores) + str(m.estado.aprobacion_regional)
	var azar := m.rng.state
	var copia: Array = (m.estado.extra["encuestas_prensa"] as Array).duplicate(true)
	for s in range(4):
		enc.publicar(1000 + s)
	_check(str(m.estado.indicadores) + str(m.estado.aprobacion_regional) == antes and m.rng.state == azar, "publicar encuestas no cambia la aprobación verdadera ni el azar")
	_check(int(enc.publicadas().back()["semana"]) >= 1000, "publicar agrega encuestas")
	m.estado.extra["encuestas_prensa"] = copia  # deja el estado como estaba (el replay de más abajo lo compara)


func _spam(m: MotorTurno, cfg: Dictionary) -> void:
	## (8) Una edición por semana, un titular por medio, columnas espaciadas, historiales con tope y efecto con tope.
	var eds := m.mod.prensa.ediciones()
	_check(eds.size() == mini(int(cfg["historial_ediciones"]), m.estado.turno_actual), "una edición por semana de gobierno, con tope (%d)" % eds.size())
	var semanas := {}
	var cols := 0
	for ed in eds:
		_check(not semanas.has(int(ed["semana"])), "no hay dos ediciones en la misma semana")
		semanas[int(ed["semana"])] = true
		_check(m.mod.prensa.titulares(ed).size() == (cfg["medios"] as Array).size() and (ed["posturas"] as Dictionary).size() == (cfg["medios"] as Array).size(), "un titular y una postura por medio")
		_check((ed["hechos"] as Array).size() <= int(cfg["hechos_por_edicion"]), "hechos con tope")
		_check(float(ed["efecto"]) <= 0.0 and float(ed["efecto"]) >= -float(cfg["influencia"]["tope_semana"]) - 0.001, "efecto de la prensa dentro del tope (%.2f)" % float(ed["efecto"]))
		if not (ed["columna"] as Dictionary).is_empty():
			cols += 1
			_check(int(ed["semana"]) % int(cfg["columna_cada"]) == 0, "columna solo cada %d semanas" % int(cfg["columna_cada"]))
	_check(cols >= 1 and cols <= eds.size() / 2, "hay columnas, pero no todas las semanas (%d de %d)" % [cols, eds.size()])
	var n := eds.size()
	m.mod.prensa.amanecer()
	_check(m.mod.prensa.ediciones().size() == n, "un segundo amanecer en la misma semana no publica otra edición")
	_check(m.mod.prensa.encuestas.publicadas().size() <= int(cfg["historial_encuestas"]), "encuestas con tope")
	var sem := m.eventos.semana_abs()
	for e in cfg["encuestadoras"]:
		for x in m.mod.prensa.encuestas.de(String(e["id"])):
			_check(m.mod.prensa.encuestas.toca(e, int(x["semana"])), "%s publica solo en sus semanas" % e["id"])
	_check(sem > 0, "semana válida")


func _influencia(datos: Dictionary) -> void:
	## (6) Con malas relaciones y malas noticias la prensa hostil resta, con tope; con buenas relaciones, no.
	var cfg: Dictionary = datos["leyes"]["prensa"]
	for rel in [5.0, 95.0]:
		var m := AyudaV2.gobierno(datos, 13)
		for md in cfg["medios"]:
			if String(md.get("personaje", "")) != "":
				m.mod.profundidad.estado_de(String(md["personaje"]), true)["relacion"] = rel
		var ed := m.mod.prensa._edicion(m.eventos.semana_abs(), [HechosPrensa._hecho("escandalo", "Ministerio de Salud")])
		var antes := m.estado.ind("aprobacion")
		m.mod.prensa._influir(ed)
		var d := m.estado.ind("aprobacion") - antes
		if rel < 50.0:
			_check(float(ed["efecto"]) < 0.0 and d < 0.0 and d >= -float(cfg["influencia"]["tope_semana"]) - 0.01, "mala relación: la prensa hostil resta un poco (%.3f)" % d)
		else:
			_check(is_zero_approx(float(ed["efecto"])), "buena relación: la prensa no amplifica (%.3f)" % float(ed["efecto"]))
		m.cerrar()


func _pantalla(m: MotorTurno) -> void:
	## (9) Tres pestañas tocables, portada con titular, tarjetas y ficha técnica como nota al pie.
	var vista := PanelPrensa.crear_vista(m, func(_t: String) -> void: pass)
	root.add_child(vista)
	var tabs := ["PestanaMuro", "PestanaPrensa", "PestanaEncuestas"].map(func(n: String) -> Node: return vista.find_child(n, true, false))
	_check(tabs.all(func(b: Variant) -> bool: return b is Button and (b as Button).custom_minimum_size.y >= 44.0), "tres pestañas de al menos 44 px")
	(tabs[1] as Button).pressed.emit()
	var portada: Label = vista.find_child("TitularPortada", true, false)
	_check(portada != null and portada.text != "" and not portada.text.contains("{"), "la portada muestra su titular")
	var tarjetas := vista.find_children("Titular_*", "Label", true, false)
	_check(tarjetas.size() == (m.catalogo_leyes["prensa"]["medios"] as Array).size() - 1, "una tarjeta por cada otro medio (%d)" % tarjetas.size())
	(tabs[2] as Button).pressed.emit()
	_check(vista.find_child("GraficoEncuestas", true, false) != null and vista.find_child("PromedioEncuestas", true, false) != null, "la pestaña de encuestas trae gráfico y promedio")
	var notas := vista.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.has_meta("nota_legal") and l.text.begins_with("Ficha técnica"))
	_check(not notas.is_empty() and notas.all(func(l: Label) -> bool: return l.text.contains("ficticia")), "ficha técnica como nota al pie con «ficticia» (%d)" % notas.size())
	var punto := RegEx.create_from_string("\\d\\.\\d(?!\\d)|\\d\\.\\d\\d(?!\\d)")  # coma decimal; el punto queda para los miles
	for l in vista.find_children("*", "Label", true, false):
		_check(punto.search((l as Label).text) == null, "sin punto decimal: «%s»" % (l as Label).text.left(60))
	vista.queue_free()


func _correr() -> void:
	var datos := Datos.cargar_todo()
	var cfg: Dictionary = datos["leyes"]["prensa"]
	_datos_y_textos(datos)
	_hechos(datos)
	_encuadre(datos)
	_influencia(datos)
	var m := _bot(datos, 77, 30)
	_check(m != null and m.estado.etapa == "gobierno", "el bot gobierna 30 semanas")
	if m != null:
		_encuestas(m, cfg)
		_spam(m, cfg)
		await process_frame
		_pantalla(m)
		await process_frame
		# (7) Replay: el guardado reproduce la prensa y las encuestas.
		var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(datos))))
		var re := Partida.reproducir(datos, g)
		_check(re != null and re.estado.calcular_huella() == m.estado.calcular_huella(), "el replay da el mismo estado")
		if re != null:
			_check(str(re.estado.extra.get("prensa")) == str(m.estado.extra.get("prensa")) and str(re.estado.extra.get("encuestas_prensa")) == str(m.estado.extra.get("encuestas_prensa")), "el replay da las mismas ediciones y encuestas")
			re.cerrar()
		var m2 := _bot(datos, 77, 30)
		_check(m2 != null and str(m2.estado.extra.get("prensa")) == str(m.estado.extra.get("prensa")), "misma semilla y jugadas: misma prensa")
		if m2 != null:
			m2.cerrar()
		m.cerrar()
	print("PRENSA Y ENCUESTAS: %s (%d comprobaciones)" % ["OK" if _fallos == 0 else "%d fallos" % _fallos, _vistas])
	quit(1 if _fallos > 0 else 0)
