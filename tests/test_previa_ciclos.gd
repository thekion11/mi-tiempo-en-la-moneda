extends SceneTree
## Preparación electoral antes de cada campaña (27-dic-2026, sim/previa_ciclos.gd). Una carrera con dos elecciones: tras el primer periodo
## y la oposición, la segunda campaña empieza con una etapa previa corta (semanas de leyes.json › etapa_previa › ciclos) con listas
## completas inscritas que se pueden cambiar hasta el cierre; la campaña parte en la misma fecha que sin etapa previa; el replay es idéntico;
## un guardado anterior (entrada «continuar» sin «previa») sigue sin etapa previa en la segunda campaña.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO PREVIA CICLOS: ", msg)


func _primer_periodo(datos: Dictionary, semilla: int) -> MotorTurno:
	## Partida de bot como la empieza la interfaz (Partida.partido_nuevo: con etapa previa y semana del partido en la primera campaña), con
	## las listas delegadas en la secretaría general, jugada hasta el fin del primer periodo.
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla * 31 + 7
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][rng.randi_range(0, 2)])
	var partido := Partida.partido_nuevo(GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", resp, datos["ideologia"]), datos["leyes"])
	var m := Partida.crear(datos, semilla, partido)
	if m.estado.etapa == "previa":
		m.mod.previa.listas("delegar")
	Bots.jugar_previa(m)
	for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
		Bots.jugar_turno(m, "experto", rng)
		m.terminar_turno()
	if Bots.elegir(m, datos, "experto", rng):
		while m.estado.etapa == "gobierno":
			Bots.jugar_turno(m, "experto", rng)
			m.terminar_turno()
	return m


func _carrera(datos: Dictionary, semilla: int, con_previa: bool, sin_salto: bool = false) -> Dictionary:
	## Primer periodo, oposición y etapa previa (si hay) hasta la segunda campaña. Devuelve lo visto. sin_salto: como en épocas, escenarios y
	## modo historia, el reloj no salta a la elección siguiente al cerrar la oposición.
	var m := _primer_periodo(datos, semilla)
	var vis := {"m": m, "previa1": (m.estado.extra.get("previa", {}) as Dictionary).duplicate(true)}
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	var r := m.continuar_carrera(true, con_previa)
	if sin_salto:
		m.estado.extra.erase(SucesionCarrera.CLAVE)  # SucesionCarrera.salto da 0, como en un escenario
	vis["ok"] = bool(r["ok"])
	vis["ciclo1"] = m.estado.etapa
	vis["a_previa"] = PreviaCiclos.semanas_de_la_oposicion(m)
	m.iniciar_turno()
	var guard := 0
	var hoy_opo := -1
	while m.estado.etapa == "oposicion" and guard < 400:
		hoy_opo = LineasReales.hoy(m)
		Bots.jugar_turno(m, "experto", rng)
		m.terminar_turno()
		guard += 1
	vis["hoy_opo"] = hoy_opo
	vis["semanas_oposicion"] = guard
	vis["etapa_tras_oposicion"] = m.estado.etapa
	if m.estado.etapa == "previa":
		vis["semanas"] = m.mod.previa.semanas()
		vis["cierre"] = m.mod.previa.ultima_semana_inscripcion()
		vis["sin_inscribir"] = m.mod.previa.regiones_sin_inscribir().size()
		vis["cuota"] = bool(m.mod.previa.cuota()["ok"])
		vis["semana_partido"] = m.mod.previa.es_semana_partido()
		vis["delegada"] = m.mod.previa.delegada()
		vis["fecha_previa"] = Barras.fecha_iso(m.catalogo_leyes, m.estado.etapa, m.estado.turno_actual, m.estado.dia_actual, m.estado.ciclo, m.estado.dias_carrera)
		vis["hoy_previa"] = LineasReales.hoy(m)  # el reloj de las líneas reales: último día de la semana que muestra la cabecera
		vis["hoy_barras"] = EscenarioCalendario.dias(String(vis["fecha_previa"])) + m.estado.dias_por_turno - 1
		var reg := String(m.mod.previa.regiones()[0])
		vis["cambia"] = bool(m.mod.previa.inscribir(reg, 1, 1)["ok"]) and int(m.mod.previa.lista(reg)["m"]) == 1
		var gd: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(datos))))  # guardar a mitad de la etapa corta
		var rep := Partida.cargar(datos, gd)
		vis["recarga"] = rep != null and rep.estado.etapa == "previa" and rep.estado.calcular_huella() == m.estado.calcular_huella()
		if rep != null:  # 29-dic: en la copia cargada, una elección de 2029 con listas que incumplen la cuota de género: el Servel las rechaza
			var rng2 := RandomNumberGenerator.new()
			rng2.seed = semilla + 1
			vis["cuota_hoy"] = _sin_cuota(rep, rng2)
			rep.cerrar()
		var lc := m.mod.previa.lista_completa(reg)
		m.mod.previa.inscribir(reg, int(lc["m"]), int(lc["h"]))
		while m.estado.etapa == "previa" and guard < 420:
			Bots.jugar_turno(m, "experto", rng)
			m.terminar_turno()
			guard += 1
		vis["cerrada"] = bool(m.estado.extra["previa"]["cerrada"]) and not bool(m.estado.extra["previa"]["rechazada"])
	vis["red_sigue"] = RedCrecimiento.hoy(m) == (m.estado.dias_carrera if m.estado.ciclo > 1 else 0) + (m.estado.turno_actual - 1) * m.estado.dias_por_turno
	vis["etapa_campana"] = m.estado.etapa
	vis["ciclo"] = m.estado.ciclo
	vis["turno_campana"] = m.estado.turno_actual
	vis["fecha_campana"] = Barras.fecha_iso(m.catalogo_leyes, m.estado.etapa, m.estado.turno_actual, m.estado.dia_actual, m.estado.ciclo, m.estado.dias_carrera)
	vis["listas"] = m.mod.previa.listas_para_eleccion()
	return vis


func _botones_duracion(m: MotorTurno) -> Dictionary:
	## {id de la duración: [marcado, texto]} de los botones de duración del panel de oposición.
	var panel := PanelOposicion.crear(m, func(_t: String) -> void: pass)
	root.add_child(panel)
	var out := {}
	for b in panel.find_children("", "Button", true, false):
		var acc := String(b.get_meta("accion", ""))
		if acc.begins_with("duracion:"):
			out[acc.trim_prefix("duracion:")] = [bool(b.get_meta("marcado", false)), (b as Button).text]
	panel.free()
	return out


func _panel_sin_salto(datos: Dictionary, semilla: int) -> Dictionary:
	## Panel de oposición en una carrera sin salto de calendario (la etapa corta toma semanas de la oposición): la duración elegida (o la
	## de por omisión) sale marcada y cada opción dice cuántas semanas son de oposición y cuántas de etapa previa.
	var m := _primer_periodo(datos, semilla)
	var r := m.continuar_carrera(true, true)
	m.estado.extra.erase(SucesionCarrera.CLAVE)
	m.iniciar_turno()
	var vis := {"ok": bool(r["ok"]) and m.estado.etapa == "oposicion", "antes": _botones_duracion(m)}
	vis["elige"] = bool(m.oposicion.actuar("duracion", "larga")["ok"])
	vis["despues"] = _botones_duracion(m)
	m.cerrar()
	return vis


func _sin_cuota(m: MotorTurno, rng: RandomNumberGenerator) -> Dictionary:
	## En la etapa previa corta: inscribe solo hombres en cada región (incumple la cuota del 60 %), mira el panel y los pendientes, y juega
	## hasta que cierra la inscripción. Devuelve si rige la cuota, si el panel o los pendientes la nombran y si el Servel rechazó las listas.
	var pv = m.mod.previa
	var umbral := _umbral_cuota(m)
	for r in pv.regiones():
		var lc: Dictionary = pv.lista_completa(String(r))
		pv.inscribir(String(r), 0, int(lc["m"]) + int(lc["h"]))
	var panel := PanelInscripcion.crear(m, Callable())
	root.add_child(panel)
	var textos := ""
	for l in panel.find_children("", "Label", true, false) + panel.find_children("", "RichTextLabel", true, false):
		textos += String(l.text) + "\n"
	var vis := {"rige": PreviaCiclos.rige_cuota(m), "anio": PreviaCiclos.anio_eleccion(m), "incumple": not bool(pv.cuota()["ok"]),
		"nodo": panel.find_child("Cuota", true, false) != null, "texto": textos.to_lower().contains("cuota"),
		"pendiente": Pendientes.lista(m).any(func(p: Dictionary) -> bool: return String(p["texto"]).contains("cuota")), "umbral": umbral}
	panel.free()
	var guard := 0
	while m.estado.etapa == "previa" and not bool(m.estado.extra["previa"]["cerrada"]) and guard < 20:
		Bots.jugar_turno(m, "experto", rng)
		m.terminar_turno()
		guard += 1
	vis["cerrada"] = bool(m.estado.extra["previa"]["cerrada"])
	vis["rechazada"] = bool(m.estado.extra["previa"]["rechazada"])
	return vis


func _umbral_cuota(m: MotorTurno) -> Dictionary:
	## 29-dic: mueve el reloj de la carrera (semanas enteras) para que la elección que prepara la etapa previa caiga en 2015, 2016 y 2017,
	## anota si rige la cuota en cada año y deja el reloj como estaba. Ley 20.840, art. 2 transitorio: la cuota rige desde la elección de 2017.
	var antes: int = m.estado.dias_carrera
	var res := {}
	for anio in [2015, 2016, 2017]:
		m.estado.dias_carrera = antes
		m.estado.dias_carrera += (anio - PreviaCiclos.anio_eleccion(m)) * 52 * 7
		var guard := 0
		while PreviaCiclos.anio_eleccion(m) != anio and guard < 10:
			m.estado.dias_carrera += 7 if PreviaCiclos.anio_eleccion(m) < anio else -7
			guard += 1
		if PreviaCiclos.anio_eleccion(m) == anio:  # sin entrada si el reloj no llegó a ese año (la prueba lo nota)
			res[anio] = PreviaCiclos.rige_cuota(m)
	m.estado.dias_carrera = antes
	return res


func _epoca(datos: Dictionary, gob: String, hacia: String = "") -> Dictionary:
	## Gobierno de época (Epoca.a_escenario) jugado por el bot hasta el fin del mandato, la carrera seguida con la regla nueva y la oposición
	## jugada entera. Devuelve si la etapa corta quedó activa y qué etapa vino tras la oposición. hacia: fecha a la que se adelanta el reloj
	## de la carrera al abrir la oposición, como si hubiera seguido muchos periodos (una carrera de 1910 que llega a 1989 o a 1991); se
	## anota si activa() cambió de una semana a otra de la oposición. Con etapa previa, prueba también la cuota (_sin_cuota).
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var partido := Partida.partido_nuevo(GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", resp, datos["ideologia"]), datos["leyes"])
	partido["escenario"] = Epoca.a_escenario(datos, Epoca.epoca_de(gob), gob)
	var m := Partida.crear(datos, 77, partido)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var guard := 0
	while m.estado.etapa == "gobierno" and guard < 400:
		Bots.jugar_turno(m, "experto", rng)
		m.terminar_turno()
		guard += 1
	var vis := {"anio": PreviaCiclos.anio_ciclo(m), "ok": bool(m.continuar_carrera(true, true)["ok"])}
	if hacia != "":
		var inicio := EscenarioCalendario.dias(String(m.catalogo_leyes["calendario"]["fecha_inicio_mandato"])) + m.estado.dias_carrera
		m.estado.dias_carrera += (EscenarioCalendario.dias(hacia) - inicio) / 7 * 7
	vis["anio_opo"] = PreviaCiclos.anio_ciclo(m)
	vis["activa"] = PreviaCiclos.activa(m)
	var vistas := {}
	var anios := {}
	m.iniciar_turno()
	while m.estado.etapa == "oposicion" and guard < 800:
		vistas[PreviaCiclos.activa(m)] = true
		anios[EscenarioCalendario.iso(LineasReales.hoy(m)).left(4).to_int()] = true
		Bots.jugar_turno(m, "experto", rng)
		m.terminar_turno()
		guard += 1
	vis["cambia"] = vistas.size() > 1
	vis["anios_opo"] = anios.keys()
	vis["tras"] = m.estado.etapa
	if m.estado.etapa == "previa":
		vis["cuota"] = _sin_cuota(m, rng)
	return vis


func _init() -> void:
	var datos := Datos.cargar_todo()
	var cfg: Dictionary = datos["leyes"]["etapa_previa"]["ciclos"]
	var hechos := 0
	for semilla in [5101, 5102, 5103, 5104]:
		var con := _carrera(datos, semilla, true)
		if String(con["ciclo1"]) != "oposicion":
			continue  # el bot perdió o fue a reelección: esta semilla no prueba la oposición
		hechos += 1
		var sin := _carrera(datos, semilla, false)
		_check(String(con["etapa_tras_oposicion"]) == "previa", "%d: tras la oposición viene la etapa previa (%s)" % [semilla, con["etapa_tras_oposicion"]])
		_check(String(sin["etapa_tras_oposicion"]) == "campana", "%d: sin «previa» en la entrada, la campaña llega directo (guardados anteriores)" % semilla)
		_check(int(con.get("semanas", 0)) == int(cfg["semanas"]) and int(con.get("cierre", 0)) == int(cfg["semana_cierre"]), "%d: %d semanas, cierre en la %d (%s)" % [semilla, int(cfg["semanas"]), int(cfg["semana_cierre"]), con])
		_check(int(con.get("sin_inscribir", -1)) == 0 and bool(con.get("cuota", false)), "%d: parte con listas completas en todas las regiones y la cuota cumplida" % semilla)
		_check(not bool(con.get("semana_partido", true)), "%d: la etapa corta no repite la semana del partido" % semilla)
		_check(bool(con.get("cambia", false)), "%d: se puede cambiar una lista mientras la inscripción está abierta" % semilla)
		_check(bool(con.get("cerrada", false)), "%d: la inscripción cierra con la cuota cumplida" % semilla)
		_check(String(con["etapa_campana"]) == "campana" and int(con["ciclo"]) == 3, "%d: después viene la segunda campaña (ciclo 3: gobierno, oposición, campaña) (%s, ciclo %d)" % [semilla, con["etapa_campana"], con["ciclo"]])
		_check(bool(con["red_sigue"]), "%d: «Tu red» sigue el reloj de la carrera al pasar a la campaña" % semilla)
		_check(String(con["fecha_campana"]) == String(sin["fecha_campana"]), "%d: la campaña parte el mismo día con y sin etapa previa (%s / %s)" % [semilla, con["fecha_campana"], sin["fecha_campana"]])
		_check(not (con["listas"] as Dictionary).is_empty() and (sin["listas"] as Dictionary).is_empty(), "%d: la elección usa las listas inscritas (sin etapa previa, las automáticas)" % semilla)
		_check(bool((con["previa1"] as Dictionary).get("delegada", false)), "%d: la primera campaña tuvo etapa previa con las listas delegadas (para que lo que sigue pruebe algo)" % semilla)
		_check(not bool(con.get("delegada", true)), "%d: la etapa corta no hereda la delegación de la primera campaña" % semilla)
		_check(bool(con.get("recarga", false)), "%d: un guardado hecho en la etapa previa corta se carga igual" % semilla)
		var ch: Dictionary = con.get("cuota_hoy", {})
		_check(int(ch.get("anio", 0)) >= 2018 and bool(ch.get("rige", false)) and bool(ch.get("incumple", false)) and bool(ch.get("rechazada", false)), "%d: en una elección de 2018 o después la cuota rige y el Servel rechaza las listas que la incumplen (%s)" % [semilla, ch])
		_check(bool(ch.get("nodo", false)) and bool(ch.get("texto", false)) and bool(ch.get("pendiente", false)), "%d: desde 2015 el panel y los pendientes muestran la cuota (%s)" % [semilla, ch])
		_check(int(con["turno_campana"]) == 1, "%d: la campaña parte en su semana 1" % semilla)
		# El reloj de las líneas reales en la etapa corta va con el de la carrera (no con la fecha de la primera etapa previa, 2025)
		_check(int(con.get("hoy_previa", -1)) == int(con.get("hoy_barras", -2)), "%d: en la etapa corta, LineasReales.hoy coincide con la cabecera (%s / %s)" % [semilla, con.get("hoy_previa"), con.get("hoy_barras")])
		_check(int(con.get("hoy_previa", -1)) > int(con["hoy_opo"]), "%d: el reloj de las líneas reales no retrocede al pasar de la oposición a la etapa corta (%s → %s)" % [semilla, con["hoy_opo"], con.get("hoy_previa")])
		# Sin salto de calendario (épocas, escenarios, modo historia): la oposición termina antes y la etapa previa ocupa sus últimas semanas
		var sf := _carrera(datos, semilla, true, true)
		var sf0 := _carrera(datos, semilla, false, true)
		if String(sf["ciclo1"]) == "oposicion" and String(sf["etapa_tras_oposicion"]) == "previa":
			_check(int(sf["a_previa"]) == int(cfg["semanas"]) and int(sf["semanas_oposicion"]) == int(sf0["semanas_oposicion"]) - int(cfg["semanas"]), "%d: sin salto, la oposición dura %d semanas menos (%d contra %d)" % [semilla, int(cfg["semanas"]), sf["semanas_oposicion"], sf0["semanas_oposicion"]])
			_check(String(sf["fecha_campana"]) == String(sf0["fecha_campana"]), "%d: sin salto, la campaña parte el mismo día (%s / %s)" % [semilla, sf["fecha_campana"], sf0["fecha_campana"]])
			_check(int(sf.get("hoy_previa", -1)) == int(sf["hoy_opo"]) + (sf["m"] as MotorTurno).estado.dias_por_turno, "%d: sin salto, el reloj de las líneas reales sigue de corrido de la oposición a la etapa corta (%s → %s)" % [semilla, sf["hoy_opo"], sf.get("hoy_previa")])
			_check(not (sf["m"] as MotorTurno).estado.extra.has("salto_aviso"), "%d: sin salto no hay aviso de años que pasaron (las semanas de la etapa previa no son un salto)" % semilla)
		elif String(sf["ciclo1"]) == "oposicion" and String(sf["etapa_tras_oposicion"]) != "derrota_electoral":  # perder las primarias no prueba esto
			_check(false, "%d: sin salto igual hay etapa previa corta (%s)" % [semilla, sf["etapa_tras_oposicion"]])
		var m: MotorTurno = con["m"]
		var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(datos))))
		var rep := Partida.reproducir(datos, g)
		_check(rep != null and rep.estado.calcular_huella() == m.estado.calcular_huella(), "%d: el replay con la etapa previa corta es idéntico" % semilla)
		var ms: MotorTurno = sin["m"]  # guardado con la entrada «continuar» de antes (sin «previa»): se reproduce sin etapa corta
		var gs: Dictionary = JSON.parse_string(JSON.stringify(ms.estado.exportar_guardado(Datos.huella(datos))))
		var reps := Partida.reproducir(datos, gs)
		_check(reps != null and reps.estado.calcular_huella() == ms.estado.calcular_huella() and reps.estado.etapa == "campana", "%d: el replay de un guardado sin «previa» es idéntico y sin etapa corta" % semilla)
		if hechos >= 2:
			break
	_check(hechos >= 1, "al menos una semilla llega a la oposición")
	# Panel de oposición sin salto: la duración marcada es la elegida, no la que compara 26 o 52 con las semanas jugadas (23 o 49)
	var panel_visto := false
	for semilla in [5101, 5102, 5103, 5104]:
		var pn := _panel_sin_salto(datos, semilla)
		if not bool(pn["ok"]):
			continue
		var n := int(cfg["semanas"])
		var dur: Dictionary = datos["leyes"]["oposicion_activa"]["duraciones"]
		var a: Dictionary = pn["antes"]
		var d: Dictionary = pn["despues"]
		_check(a.has("corta") and bool(a["corta"][0]) and not bool(a["larga"][0]), "%d: sin elegir, el panel marca la oposición breve (la de por omisión) (%s)" % [semilla, a])
		_check(bool(pn["elige"]) and d.has("larga") and bool(d["larga"][0]) and not bool(d["corta"][0]), "%d: tras elegir la larga, el panel la marca a ella (%s)" % [semilla, d])
		var txt := Idioma.t("%d semanas de oposición + %d de etapa previa antes de la próxima campaña") % [int(dur["corta"]["semanas"]) - n, n]
		_check(String(a["corta"][1]).contains(txt), "%d: la opción dice «%s» (%s)" % [semilla, txt, a["corta"][1]])
		panel_visto = true
		break
	_check(panel_visto, "al menos una semilla llega a la oposición para mirar el panel")
	# Gobierno de época anterior a 1990 (desde_anio): la etapa corta (Ley 18.700, Servel, cuota de género) no se abre; en 1911 se abría.
	var desde := int(cfg.get("desde_anio", 0))
	var ep := _epoca(datos, "gob_figueroa_larrain_1910")
	_check(desde == 1990 and int(ep["anio"]) < desde and bool(ep["ok"]), "la época de prueba empieza antes de %d y la carrera sigue (%s)" % [desde, ep])
	_check(not bool(ep["activa"]) and String(ep["tras"]) == "campana", "en un gobierno de época anterior a %d no hay etapa previa corta: tras la oposición viene la campaña (%s)" % [desde, ep])
	var ep90 := _epoca(datos, "gob_aylwin_1990")  # desde 1990 sí (para que la prueba anterior pruebe la fecha y no las épocas en general)
	_check(bool(ep90["activa"]) and String(ep90["tras"]) == "previa", "en un gobierno de época desde %d la etapa previa corta se abre (%s)" % [desde, ep90])
	# 29-dic: la cuota de género es de la Ley 20.840 (2015; art. 2 transitorio: desde la elección de 2017): en la elección que prepara la
	# carrera de Aylwin (la de 1994) no se verifica ni se muestra
	var cuota_desde := int(datos["leyes"]["etapa_previa"].get("cuota_desde_anio", 0))
	var c90: Dictionary = ep90.get("cuota", {})
	_check(cuota_desde == 2017 and int(c90.get("anio", 9999)) < cuota_desde and bool(c90.get("incumple", false)), "la carrera de Aylwin prepara una elección anterior a %d con listas que incumplen la cuota (%s)" % [cuota_desde, c90])
	_check(not bool(c90.get("rige", true)) and bool(c90.get("cerrada", false)) and not bool(c90.get("rechazada", true)), "antes de %d el Servel no rechaza las listas por la cuota de género (%s)" % [cuota_desde, c90])
	_check(not bool(c90.get("nodo", true)) and not bool(c90.get("texto", true)) and not bool(c90.get("pendiente", true)), "antes de %d ni el panel ni los pendientes hablan de cuota (%s)" % [cuota_desde, c90])
	var umbral: Dictionary = c90.get("umbral", {})
	_check(umbral.has(2015) and umbral.has(2016) and not bool(umbral[2015]) and not bool(umbral[2016]), "en una elección de 2015 o 2016 no rige la cuota de género (la ley es de 2015, pero rige desde la de 2017) (%s)" % [umbral])
	_check(umbral.has(2017) and bool(umbral[2017]), "en la elección de 2017 rige la cuota de género (%s)" % [umbral])
	# Una carrera que empieza en 1910 y llega a una oposición de 1991 abre la etapa corta en ese ciclo; una que la empieza en 1989 (y la
	# termina en 1990) no la abre, y activa() no cambia a mitad de la oposición (la etapa corta descuenta semanas de ella: debe ser fija).
	var ep91 := _epoca(datos, "gob_figueroa_larrain_1910", "1991-03-20")
	_check(int(ep91["anio_opo"]) == 1991 and bool(ep91["activa"]) and String(ep91["tras"]) == "previa", "una carrera de 1910 que llega a una oposición de 1991 abre la etapa corta (%s)" % [ep91])
	var ep89 := _epoca(datos, "gob_figueroa_larrain_1910", "1989-09-01")
	_check(int(ep89["anio_opo"]) == 1989 and ep89["anios_opo"].has(1990) and not bool(ep89["activa"]) and String(ep89["tras"]) == "campana", "una oposición que empieza en 1989 no abre la etapa corta aunque termine en 1990 (%s)" % [ep89])
	_check(not bool(ep91["cambia"]) and not bool(ep89["cambia"]), "activa() no cambia a mitad de la oposición (%s / %s)" % [ep91["cambia"], ep89["cambia"]])
	# Aviso de nombramientos directos de la ADP: estaba dentro del bloque de la etapa previa y nunca salía (la ventana es del gobierno).
	# Sale en las últimas semanas del plazo (Pendientes.SEMANAS_AVISO_ADP), no las 13.
	var g := AyudaV2.gobierno(datos, 5105)
	var adp = g.mod.adp
	var con_aviso := func() -> bool: return Pendientes.lista(g).any(func(p: Dictionary) -> bool: return String(p["texto"]).contains("ADP"))
	_check(not con_aviso.call(), "en la primera semana del gobierno el aviso de la ADP todavía no sale")
	var guard := 0
	while adp.semanas_restantes() > Pendientes.SEMANAS_AVISO_ADP and guard < 20:
		g.terminar_turno()
		g.iniciar_turno()
		guard += 1
	var ok_adp: bool = adp.activa() and adp.en_plazo() and adp.cupos_restantes() > 0
	_check(not ok_adp or con_aviso.call(), "al final del plazo, con nombramientos directos de la ADP pendientes, el aviso de pendientes lo dice (%s)" % [Pendientes.lista(g)])
	_check(ok_adp, "al final del plazo sigue abierta la ventana de la ADP con cupos (para que la prueba anterior pruebe algo)")
	# En la última semana del plazo, número y palabra concuerdan: «(queda 1 semana)», nunca «1 semanas» ni «1 nombramientos».
	while adp.semanas_restantes() > 1 and guard < 40:
		g.terminar_turno()
		g.iniciar_turno()
		guard += 1
	var txt_adp := ""
	for p in Pendientes.lista(g):
		if String(p["texto"]).contains("ADP"):
			txt_adp = String(p["texto"])
	var esperado := "%s de la ADP (queda 1 semana)" % Tema.cuantos(adp.cupos_restantes(), "nombramiento directo", "nombramientos directos")
	_check(not adp.en_plazo() or adp.cupos_restantes() == 0 or txt_adp == esperado, "en la última semana el aviso dice «%s» (%s)" % [esperado, txt_adp])
	_check(not txt_adp.contains("1 semanas") and not txt_adp.contains(" 1 nombramientos"), "el aviso de la ADP no dice «1 semanas» ni «1 nombramientos» (%s)" % txt_adp)
	_check(adp.semanas_restantes() == 1 and txt_adp != "", "se llegó a la última semana del plazo con el aviso a la vista (%d, %s)" % [adp.semanas_restantes(), txt_adp])
	print("test_previa_ciclos: %s (%d carreras)" % ["OK" if _fallos == 0 else "%d fallos" % _fallos, hechos])
	quit(1 if _fallos > 0 else 0)
