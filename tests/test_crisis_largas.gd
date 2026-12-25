extends SceneTree
## Crisis largas (sim/crisis_largas.gd, data/crisis_largas.json, data/eventos_crisis.json; dueño, 23-dic-2026: «Las cinco, en orden»).
## Cada crisis se juega entera por caminos distintos: llega a 4 capítulos o más, la hoja dice qué crisis sigue y en qué capítulo va, y se
## acaba; las ramas cambian el final según el gobierno y según lo que elegiste; y una partida con crisis se reproduce idéntica.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO CRISIS LARGAS: ", msg)


func _motor(datos: Dictionary, sd: int) -> MotorTurno:
	var resp: Array[Dictionary] = []
	for pr in datos["ideologia"]["preguntas"]:
		resp.append(pr["opciones"][1])
	return Partida.crear(datos, sd, GeneradorPartido.construir_partido("Prueba", "PRU", "metropolitana", resp, datos["ideologia"]))


func _en_gobierno(datos: Dictionary, sd: int) -> MotorTurno:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var m := _motor(datos, sd)
	while m.estado.etapa != "gobierno" or m.estado.turno_actual < 3:
		Bots.jugar_turno(m, "humano", rng)
		m.terminar_turno()
		if m.estado.etapa == "campana" and m.estado.eleccion_pendiente(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.elegir(m, datos, "humano", rng)
	return m


func _camino(m: MotorTurno, c: Dictionary, elige: Callable, salud: float) -> Array[String]:
	## Juega la crisis eligiendo con `elige(evento, n opciones)` y devuelve los capítulos vistos. `salud`: aprobación y caja durante la crisis.
	var vistos: Array[String] = []
	m.estado.pendientes.clear()
	var evs: Array[Dictionary] = []
	for e in c["eventos"]:
		m.estado.eventos_ocurridos.erase(String(e))
		m.estado.decisiones.erase(String(e))
	evs.append(m.eventos.aplicar_evento(m.eventos._por_id[String(c["inicio"])]))
	m.estado.eventos_ocurridos[String(c["inicio"])] = m.eventos.semana_abs()
	while not evs.is_empty() and vistos.size() < 12:
		var ev := evs[0]
		vistos.append(String(ev["id"]))
		if vistos.size() > 1:
			_check(ev.has("crisis") and int(ev["crisis"]["capitulo"]) == vistos.size() and String(ev["crisis"]["nombre"]) == String(c["nombre"]), "%s: capítulo %s en la posición %d" % [ev["id"], ev.get("crisis"), vistos.size()])
		else:
			_check(not ev.has("crisis"), "el primer aviso no dice capítulo")
		for k in ["aprobacion", "fiscal", "capital", "cohesion"]:
			m.estado.indicadores[k] = salud
		_check(bool(m.eventos.decidir(String(ev["id"]), int(elige.call(ev["id"], (ev["opciones"] as Array).size())))["ok"]), "%s: se puede responder" % ev["id"])
		m.estado.indicadores["aprobacion"] = salud
		m.estado.indicadores["fiscal"] = salud
		for p in m.estado.pendientes:
			p["semana"] = m.eventos.semana_abs()
		evs = m.eventos._cumplir_pendientes().filter(func(e: Dictionary) -> bool: return e.has("opciones"))
	_check(m.estado.pendientes.is_empty(), "%s: la crisis termina" % c["inicio"])
	return vistos


func _init() -> void:
	var datos := Datos.cargar_todo()
	var cs: Dictionary = datos["leyes"]["crisis_largas"]["crisis"]
	_check(cs.size() >= 10, "diez crisis")
	var m := _en_gobierno(datos, 77)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	m.eventos._indice()
	for k in cs:
		var finales := {}
		var todos := {}
		var largo := 0
		for i in range(60):
			var v := _camino(m, cs[k], func(_id: String, n: int) -> int: return rng.randi() % n, 70.0 if i % 2 == 0 else 15.0)
			largo = maxi(largo, v.size())
			for x in v:
				todos[x] = true
			if v.size() >= 4:
				finales[v[-1]] = true
		_check(largo >= 4, "%s: dura %d capítulos" % [k, largo])
		_check(finales.size() >= 2, "%s: un solo final" % k)
		for x in cs[k]["eventos"]:
			_check(todos.has(String(x)), "%s: nunca llega %s" % [k, x])
		print("%s: hasta %d capítulos, %d finales" % [k, largo, finales.size()])
	LiberarMotor.liberar(m)
	var total := 0
	var semillas := [41, 77, 78, 79, 80, 81, 82, 83]  # partida entera con las crisis que toquen (#291, 25-dic-2026: 2 → 8 partidas, mismo mínimo de 2 capítulos por partida)
	for sd in semillas:
		rng.seed = sd
		var p := _motor(datos, sd)
		var caps := 0
		for _t in range(230):
			Bots.jugar_turno(p, "humano", rng)
			p.terminar_turno()
			if p.estado.etapa == "campana" and p.estado.eleccion_pendiente(int(datos["leyes"]["hemiciclo"]["semanas_campana"])) and not Bots.elegir(p, datos, "humano", rng) and p.estado.etapa != "campana":
				break
			if not p.estado.etapa in ["previa", "campana", "gobierno"]:
				break
			for ev in p.ultimos_eventos:
				caps += 1 if ev.has("crisis") else 0
		print("semilla %d: %d capítulos" % [sd, caps])
		total += caps
		var g: Dictionary = JSON.parse_string(JSON.stringify(p.estado.exportar_guardado(Datos.huella(datos))))
		var b := Partida.reproducir(datos, g)
		_check(b != null and b.estado.calcular_huella() == p.estado.calcular_huella(), "semilla %d: replay idéntico" % sd)
		LiberarMotor.liberar(b)
		LiberarMotor.liberar(p)
	_check(total >= 2 * semillas.size(), "en una partida normal se viven crisis largas (%d capítulos en %d partidas; mínimo 2 por partida)" % [total, semillas.size()])
	print("test_crisis_largas: ", "OK" if _fallos == 0 else "%d fallos" % _fallos)
	quit(1 if _fallos > 0 else 0)
