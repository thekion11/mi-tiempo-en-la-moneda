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
	while m.estado.etapa == "oposicion" and guard < 400:
		Bots.jugar_turno(m, "experto", rng)
		m.terminar_turno()
		guard += 1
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
		var reg := String(m.mod.previa.regiones()[0])
		vis["cambia"] = bool(m.mod.previa.inscribir(reg, 1, 1)["ok"]) and int(m.mod.previa.lista(reg)["m"]) == 1
		var gd: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(datos))))  # guardar a mitad de la etapa corta
		var rep := Partida.cargar(datos, gd)
		vis["recarga"] = rep != null and rep.estado.etapa == "previa" and rep.estado.calcular_huella() == m.estado.calcular_huella()
		var lc := m.mod.previa.lista_completa(reg)
		m.mod.previa.inscribir(reg, int(lc["m"]), int(lc["h"]))
		while m.estado.etapa == "previa" and guard < 420:
			Bots.jugar_turno(m, "experto", rng)
			m.terminar_turno()
			guard += 1
		vis["cerrada"] = bool(m.estado.extra["previa"]["cerrada"]) and not bool(m.estado.extra["previa"]["rechazada"])
	vis["etapa_campana"] = m.estado.etapa
	vis["ciclo"] = m.estado.ciclo
	vis["turno_campana"] = m.estado.turno_actual
	vis["fecha_campana"] = Barras.fecha_iso(m.catalogo_leyes, m.estado.etapa, m.estado.turno_actual, m.estado.dia_actual, m.estado.ciclo, m.estado.dias_carrera)
	vis["listas"] = m.mod.previa.listas_para_eleccion()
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
		_check(String(con["fecha_campana"]) == String(sin["fecha_campana"]), "%d: la campaña parte el mismo día con y sin etapa previa (%s / %s)" % [semilla, con["fecha_campana"], sin["fecha_campana"]])
		_check(not (con["listas"] as Dictionary).is_empty() and (sin["listas"] as Dictionary).is_empty(), "%d: la elección usa las listas inscritas (sin etapa previa, las automáticas)" % semilla)
		_check(bool((con["previa1"] as Dictionary).get("delegada", false)), "%d: la primera campaña tuvo etapa previa con las listas delegadas (para que lo que sigue pruebe algo)" % semilla)
		_check(not bool(con.get("delegada", true)), "%d: la etapa corta no hereda la delegación de la primera campaña" % semilla)
		_check(bool(con.get("recarga", false)), "%d: un guardado hecho en la etapa previa corta se carga igual" % semilla)
		_check(int(con["turno_campana"]) == 1, "%d: la campaña parte en su semana 1" % semilla)
		# Sin salto de calendario (épocas, escenarios, modo historia): la oposición termina antes y la etapa previa ocupa sus últimas semanas
		var sf := _carrera(datos, semilla, true, true)
		var sf0 := _carrera(datos, semilla, false, true)
		if String(sf["ciclo1"]) == "oposicion" and String(sf["etapa_tras_oposicion"]) == "previa":
			_check(int(sf["a_previa"]) == int(cfg["semanas"]) and int(sf["semanas_oposicion"]) == int(sf0["semanas_oposicion"]) - int(cfg["semanas"]), "%d: sin salto, la oposición dura %d semanas menos (%d contra %d)" % [semilla, int(cfg["semanas"]), sf["semanas_oposicion"], sf0["semanas_oposicion"]])
			_check(String(sf["fecha_campana"]) == String(sf0["fecha_campana"]), "%d: sin salto, la campaña parte el mismo día (%s / %s)" % [semilla, sf["fecha_campana"], sf0["fecha_campana"]])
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
	print("test_previa_ciclos: %s (%d carreras)" % ["OK" if _fallos == 0 else "%d fallos" % _fallos, hechos])
	quit(1 if _fallos > 0 else 0)
