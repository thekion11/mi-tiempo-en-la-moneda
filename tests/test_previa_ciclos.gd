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


func _carrera(datos: Dictionary, semilla: int, con_previa: bool) -> Dictionary:
	## Partida completa de bot hasta el fin del primer periodo, oposición y etapa previa (si hay) hasta la segunda campaña. Devuelve lo visto.
	var m := Bots.partida_completa(datos, semilla, "experto")
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	var r := m.continuar_carrera(true, con_previa)
	var vis := {"m": m, "ok": bool(r["ok"]), "ciclo1": m.estado.etapa}
	m.iniciar_turno()
	var guard := 0
	while m.estado.etapa == "oposicion" and guard < 400:
		Bots.jugar_turno(m, "experto", rng)
		m.terminar_turno()
		guard += 1
	vis["etapa_tras_oposicion"] = m.estado.etapa
	if m.estado.etapa == "previa":
		vis["semanas"] = m.mod.previa.semanas()
		vis["cierre"] = m.mod.previa.ultima_semana_inscripcion()
		vis["sin_inscribir"] = m.mod.previa.regiones_sin_inscribir().size()
		vis["cuota"] = bool(m.mod.previa.cuota()["ok"])
		vis["semana_partido"] = m.mod.previa.es_semana_partido()
		var reg := String(m.mod.previa.regiones()[0])
		vis["cambia"] = bool(m.mod.previa.inscribir(reg, 1, 1)["ok"]) and int(m.mod.previa.lista(reg)["m"]) == 1
		var lc := m.mod.previa.lista_completa(reg)
		m.mod.previa.inscribir(reg, int(lc["m"]), int(lc["h"]))
		while m.estado.etapa == "previa" and guard < 420:
			Bots.jugar_turno(m, "experto", rng)
			m.terminar_turno()
			guard += 1
		vis["cerrada"] = bool(m.estado.extra["previa"]["cerrada"]) and not bool(m.estado.extra["previa"]["rechazada"])
	vis["etapa_campana"] = m.estado.etapa
	vis["ciclo"] = m.estado.ciclo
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
		var m: MotorTurno = con["m"]
		var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(datos))))
		var rep := Partida.reproducir(datos, g)
		_check(rep != null and rep.estado.calcular_huella() == m.estado.calcular_huella(), "%d: el replay con la etapa previa corta es idéntico" % semilla)
		if hechos >= 2:
			break
	_check(hechos >= 1, "al menos una semilla llega a la oposición")
	# Aviso de nombramientos directos de la ADP: estaba dentro del bloque de la etapa previa y nunca salía (la ventana es del gobierno).
	var g := AyudaV2.gobierno(datos, 5105)
	var adp = g.mod.adp
	var ok_adp: bool = adp.activa() and adp.en_plazo() and adp.cupos_restantes() > 0
	var avisa := Pendientes.lista(g).any(func(p: Dictionary) -> bool: return String(p["texto"]).contains("ADP"))
	_check(not ok_adp or avisa, "con nombramientos directos de la ADP pendientes, el aviso de pendientes lo dice (%s)" % [Pendientes.lista(g)])
	_check(ok_adp, "un gobierno recién asumido tiene la ventana de la ADP abierta (para que la prueba anterior pruebe algo)")
	print("test_previa_ciclos: %s (%d carreras)" % ["OK" if _fallos == 0 else "%d fallos" % _fallos, hechos])
	quit(1 if _fallos > 0 else 0)
