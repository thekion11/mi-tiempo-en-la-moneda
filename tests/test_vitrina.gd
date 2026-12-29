extends SceneTree
## Que se note la inversión en deporte, ciencia y cultura (docs/VITRINA.md; dueño, 23-dic-2026: «la inversion de deporte, ciencias y cultura
## debe notarse, eventos de eso, campeonatos de deportes, poder ser sede con todo lo que conlleva»). Comprueba: los datos (12 cartas con área,
## 27 eventos (con la sede que pide el jugador), los cuatro con fecha real con su fuente y meta.fecha_real, la candidatura del ministro que lleva a la carpeta); una carta del
## área sube su nivel al tiro y su índice recién tras el rezago; el nivel se olvida hasta su piso; las temporadas rinden más con más nivel
## y salen como aviso breve (no ocupan el cupo de eventos); respaldar la candidatura abre la carpeta de la sede; dos partidas iguales y el
## replay dan lo mismo; un gobierno de época no trae temporadas ni los eventos con fecha de hoy; y Gestión › «Vitrina» se arma a 390 px y
## en horizontal con toques de 44 px, también en inglés.

const SEMILLA := 31

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO VITRINA: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _partido(datos: Dictionary, esc: Variant = null) -> Dictionary:
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", resp, datos["ideologia"])
	if esc != null:
		partido["previa"] = true
		partido["semana_partido"] = true
		partido["escenario"] = esc
	return partido


func _hasta_gobierno(datos: Dictionary, semilla: int) -> MotorTurno:
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	var m := Partida.crear(datos, semilla, _partido(datos))
	Bots.jugar_previa(m)
	for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	_check(not m.estado.extra.has(MotorVitrina.CLAVE), "en campaña la vitrina no escribe nada")
	return m if Bots.elegir(m, datos, "codicioso", rng) else null


func _jugar(m: MotorTurno, semanas: int, semilla: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla * 7 + 3
	for _s in range(semanas):
		if m.estado.etapa != "gobierno":
			return
		Bots.jugar_turno(m, "experto", rng)
		m.terminar_turno()


func _datos(datos: Dictionary) -> void:
	var por_area := {}
	for c in datos["cartas"]:
		if c.has("area") and not c.has("area_peso"):  # las de la vitrina; las de siempre marcadas por lista: test_areas_vitrina
			por_area[String(c["area"])] = int(por_area.get(String(c["area"]), 0)) + 1
	_check(por_area == {"deporte": 4, "ciencia": 4, "cultura": 4}, "cuatro cartas por área (%s)" % por_area)
	var evs := {}
	for e in datos["eventos"]:
		if e.has("area") and not e.has("area_lista"):
			evs[String(e["id"])] = e
	_check(evs.size() == 27, "27 eventos de las tres áreas (%d)" % evs.size())
	var fuentes := {}
	for f in datos["fuentes"] if datos.has("fuentes") else Datos.leer_json("res://data/fuentes.json"):
		fuentes[String(f["id"])] = f
	for id in ["evt_vit_cie_eclipse", "evt_vit_dep_inclusion", "evt_vit_cul_feria", "evt_vit_cie_telescopio"]:
		var e: Dictionary = evs.get(id, {})
		var f: Dictionary = fuentes.get(String(e.get("fuente", "")).trim_prefix("fuentes.json#"), {})
		_check(String(e.get("tipo", "")) == "programado" and (e.get("meta", {}) as Dictionary).has("fecha_real"), "%s: con fecha real (una sola vez, nunca en épocas)" % id)
		_check(not f.is_empty() and not bool(f["es_ilustrativa"]), "%s: fuente oficial verificada" % id)
	var md: Dictionary = {}
	for e in datos["eventos"]:
		if String(e["id"]) == "evt_min_deporte":
			md = e
	_check(String(md["opciones"][0].get("cadena", {}).get("evento", "")) == "evt_vit_sede_carpeta" and not (md["opciones"][2] as Dictionary).has("cadena"), "respaldar la candidatura lleva a la carpeta; declinar no")


func _carta(datos: Dictionary, area: String) -> Dictionary:
	for c in datos["cartas"]:
		if String(c.get("area", "")) == area and not c.has("obra"):
			return c
	return {}


func _efectos(datos: Dictionary) -> void:
	## Cinco cartas de deporte: el nivel sube al tiro; el índice recién después de su rezago.
	var a := _hasta_gobierno(datos, SEMILLA)
	var b := _hasta_gobierno(datos, SEMILLA)
	if a == null or b == null:
		_check(false, "el bot llega al gobierno")
		return
	var c := _carta(datos, "deporte")
	var n0 := b.mod.vitrina.nivel("deporte")
	for _i in range(5):
		b.mod.indices.carta_jugada(String(c["categoria"]), 1.0, false, "deporte")
		b.mod.vitrina.carta_jugada(c, 1.0)
	var por := float(datos["leyes"]["vitrina"]["nivel"]["por_carta"])
	_check(is_equal_approx(b.mod.vitrina.nivel("deporte"), n0 + 5.0 * por), "cada carta sube el nivel de su área (%.1f)" % b.mod.vitrina.nivel("deporte"))
	var v := b.mod.vitrina.vista()
	var dep: Dictionary = (v["areas"] as Array).filter(func(x: Dictionary) -> bool: return String(x["id"]) == "deporte")[0]
	_check(int(dep["cartas"]) == 5 and float(dep["inv"]) > 0.0 and float(dep["en_camino"]) > 1.0, "la vitrina cuenta lo invertido y lo que viene en camino")
	var rez := int(a.mod.indices._def("actividad_fisica")["rezago"])
	for s in range(rez + 20):
		a.mod.indices.amanecer()
		b.mod.indices.amanecer()
		if s < rez - 1:
			_check(is_equal_approx(a.mod.indices.valor("actividad_fisica"), b.mod.indices.valor("actividad_fisica")), "antes del rezago no se nota (semana %d)" % s)
	_check(b.mod.indices.valor("actividad_fisica") > a.mod.indices.valor("actividad_fisica") + 0.2, "tras el rezago hay más gente que se mueve")
	var efs := a.mod.indices.efectos_carta("educacion", false, "cultura")
	var pc := efs.filter(func(e: Dictionary) -> bool: return String(e["ind"]) == "participacion_cultural")
	_check(pc.size() == 1 and is_equal_approx(float(pc[0]["delta"]), float(datos["leyes"]["vitrina"]["indices_por_area"]["cultura"]["participacion_cultural"])), "la cultura no se cuenta dos veces")
	_check(a.mod.indices.efectos_carta("educacion").size() == a.mod.indices.efectos_carta("educacion", false, "").size(), "sin área, efectos_carta sigue igual (contrato del legado)")
	# olvido: sin hacer nada el nivel baja hasta su piso
	var nv: Dictionary = datos["leyes"]["vitrina"]["nivel"]
	var x0 := a.mod.vitrina.nivel("ciencia")
	for _s in range(10):
		a.mod.vitrina.semana()
	_check(a.mod.vitrina.nivel("ciencia") < x0 and a.mod.vitrina.nivel("ciencia") >= float(nv["piso_olvido"]), "sin inversión el nivel se olvida de a poco")


func _temporadas(datos: Dictionary) -> void:
	## Con el nivel alto, las temporadas dejan más logros que con el nivel bajo; los avisos son breves.
	var logros := []
	var avisos_ok := true
	for alto in [false, true]:
		var m := _hasta_gobierno(datos, SEMILLA)
		if m == null:
			return
		var st: Dictionary = m.mod.vitrina._st()
		var total := 0.0
		for _s in range(130):
			for a in m.mod.vitrina.areas():
				st["n"][a] = 95.0 if alto else 15.0
			for av in m.mod.vitrina.semana():
				avisos_ok = avisos_ok and bool(av["menor"]) and String(av["titulo"]) != ""
			m.estado.turno_actual += 1
		for a in m.mod.vitrina.areas():
			total += float(st["logros"][a])
		_check((st["hitos"] as Array).size() >= 9, "en 130 semanas cada área rinde al menos tres temporadas (%d)" % (st["hitos"] as Array).size())
		logros.append(total)
	_check(avisos_ok, "las temporadas salen como aviso breve, fuera del cupo de eventos")
	_check(float(logros[1]) > float(logros[0]) + 10.0, "invertir rinde más logros (%s)" % str(logros))


func _sede(datos: Dictionary) -> void:
	var m := _hasta_gobierno(datos, SEMILLA)
	if m == null:
		return
	m.eventos._indice()
	m.eventos.aplicar_evento(m.eventos._por_id["evt_min_deporte"])
	_check(bool(m.eventos.decidir("evt_min_deporte", 0)["ok"]), "respaldar la candidatura")
	_jugar(m, 6, SEMILLA)
	_check(m.estado.eventos_ocurridos.has("evt_vit_sede_carpeta"), "a las pocas semanas llega la carpeta de la sede")


func _determinismo(datos: Dictionary) -> MotorTurno:
	var m := _hasta_gobierno(datos, SEMILLA)
	var m2 := _hasta_gobierno(datos, SEMILLA)
	if m == null or m2 == null:
		return null
	_jugar(m, 80, SEMILLA)
	_jugar(m2, 80, SEMILLA)
	var st: Variant = m.estado.extra.get(MotorVitrina.CLAVE)
	_check(st is Dictionary and not (st["hitos"] as Array).is_empty(), "en 80 semanas ya hubo temporadas")
	_check(JSON.stringify(st) == JSON.stringify(m2.estado.extra.get(MotorVitrina.CLAVE)), "misma semilla y mismas jugadas: misma vitrina")
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(datos))))
	var rep := Partida.reproducir(datos, g)
	_check(rep != null and rep.estado.calcular_huella() == m.estado.calcular_huella(), "el replay da la misma partida")
	_check(rep != null and JSON.stringify(rep.estado.extra.get(MotorVitrina.CLAVE)) == JSON.stringify(st), "el replay da la misma vitrina")
	return m


func _epoca(datos: Dictionary) -> void:
	var esc := Epoca.a_escenario(datos, Epoca.epoca_de("gob_aylwin_1990"), "gob_aylwin_1990")
	var m := Partida.crear(datos, 11, _partido(datos, esc))
	m.elegir_gabinete(m.estado.gabinete.duplicate())
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for _s in range(60):
		if m.estado.etapa != "gobierno":
			break
		Bots.jugar_turno(m, "experto", rng)
		m.terminar_turno()
	var ids: Array = m.catalogo_eventos.map(func(e: Dictionary) -> String: return String(e["id"]))
	_check(not ids.has("evt_vit_cie_eclipse") and not ids.has("evt_vit_cul_feria"), "1990: sin los eventos con fecha de hoy")
	var st: Variant = m.estado.extra.get(MotorVitrina.CLAVE)
	_check(not st is Dictionary or (st["hitos"] as Array).is_empty(), "1990: sin temporadas inventadas")
	_check(bool(m.mod.vitrina.vista()["epoca"]), "1990: la vitrina lo dice")


func _ui(m: MotorTurno) -> void:
	for idioma in ["es", "en"]:
		Idioma.aplicar(idioma)
		for tam in [Vector2i(390, 693), Vector2i(1280, 720)]:
			root.size = tam
			Disposicion.escritorio = tam.x > tam.y
			var fila := HojasGestion.fila(m, func(_t: String) -> void: pass, func() -> void: pass)
			_check(fila.find_child("Hoja_vitrina", true, false) != null, "%s %s: botón Vitrina en Gestión" % [idioma, tam])
			fila.free()
			var capa := HojasGestion.crear("vitrina", m, func(_t: String) -> void: pass, func() -> void: pass)
			root.add_child(capa)
			await process_frame
			await process_frame
			_check(capa.find_child("PanelVitrina", true, false) != null, "%s %s: el panel" % [idioma, tam])
			for a in ["deporte", "ciencia", "cultura"]:
				var t := capa.find_child("Area_" + a, true, false) as Control
				_check(t != null and t.get_global_rect().end.x <= float(tam.x) + 0.5, "%s %s: tarjeta de %s y cabe" % [idioma, tam, a])
				if t != null:
					var ver := t.find_child("VerIndice", true, false) as Button
					_check(ver != null and ver.size.y >= 44.0, "%s %s: %s abre su índice con un toque de 44 px" % [idioma, tam, a])
					_check(t.find_child("Invertido", true, false) != null and t.find_child("Logros", true, false) != null, "%s %s: %s muestra lo invertido y los logros" % [idioma, tam, a])
			var volver := capa.find_child("BotonVolverHoja", true, false) as Button
			_check(volver != null and volver.size.y >= 44.0, "%s %s: volver de 44 px" % [idioma, tam])
			if idioma == "en":
				var tit := capa.find_child("Tramo", true, false) as Label
				_check(tit != null and ["Forgotten", "Getting by", "It shows", "National pride"].has(tit.text), "en: el tramo en inglés (%s)" % (tit.text if tit else ""))
				_check(Idioma.t("Deporte, ciencia y cultura") == "Sport, science and culture", "en: el título en inglés")
			capa.free()
	Idioma.aplicar("es")


func _correr() -> void:
	var datos := Datos.cargar_todo()
	_datos(datos)
	_efectos(datos)
	_temporadas(datos)
	_sede(datos)
	var m := _determinismo(datos)
	_epoca(datos)
	if m != null:
		await _ui(m)
	print("VITRINA: ", "OK" if _fallos == 0 else "FALLO", " (%d fallos)" % _fallos)
	quit(1 if _fallos > 0 else 0)
