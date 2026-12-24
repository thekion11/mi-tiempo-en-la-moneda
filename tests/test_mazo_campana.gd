extends SceneTree
## §R13 (23-dic-2026): mazo de eventos de campaña con sorteo (data/campana_mazo.json, sim/mazo_campana.gd). Comprueba:
## - el mazo tiene 60+ eventos, cada uno con 2 a 4 opciones, y su capa en inglés los cubre todos;
## - con 12 semillas, el bot humano ve eventos del mazo en casi todas las campañas, muchos distintos, y la coincidencia media
##   entre dos campañas (Jaccard de los eventos con decisión de la campaña) baja de la de antes (0,93 en la evaluación 2; 0,65 con el
##   mazo de §R13); §R15: con las versiones alternativas de los eventos fijos (data/campana_variantes.json) queda en 0,27 y la prueba
##   exige a lo más 0,4 (un evento fijo en otra versión cuenta como otra decisión);
## - el sorteo es determinista (misma semilla, mismos eventos);
## - los eventos y opciones de rasgo solo salen con ese rasgo, y la opción lleva su insignia.

const N := 12
var _fallos := 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_fallos += 1
		print("FALLO: ", msg)


func _partida(datos: Dictionary, semilla: int) -> MotorTurno:
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla * 13 + 5
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][rng.randi_range(0, 2)])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", resp, datos["ideologia"])
	return Partida.crear(datos, semilla, partido)


func _campana(datos: Dictionary, semilla: int) -> Dictionary:
	## Juega la campaña con el bot humano y devuelve {vistos: {id: true}, mazo: [ids del mazo]}.
	var m := _partida(datos, semilla)
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	Bots.jugar_previa(m)
	var vistos := {}
	for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
		for ev in m.ultimos_eventos:
			if not ev.get("menor", false) and not (ev.get("opciones", []) as Array).is_empty():
				var p := m.mod.campana_dec.pendiente()
				var clave := String(ev["id"])
				if clave.begins_with(CampanaDecisiones.PREFIJO) and not p.is_empty() and String(p["id"]) == clave:
					clave = "%s:%s" % [p["tipo"], p.get("ev", p.get("tema", ""))]
				elif (m.estado.extra.get("camp_var", {}) as Dictionary).has(clave):  # §R15: un evento fijo en otra versión cuenta como otro
					clave = "%s~%s" % [clave, m.estado.extra["camp_var"][clave]]
				vistos[clave] = true
		Bots.jugar_turno(m, "humano", rng)
		m.terminar_turno()
	var res := {"vistos": vistos, "mazo": (m.estado.extra.get("campana_mazo", {}) as Dictionary).get("usados", []).duplicate()}
	m.cerrar()
	return res


func _jaccard(a: Dictionary, b: Dictionary) -> float:
	var inter := 0
	for k in a:
		if b.has(k):
			inter += 1
	var union := a.size() + b.size() - inter
	return float(inter) / float(maxi(1, union))


func _init() -> void:
	var datos := Datos.cargar_todo()
	var mazo: Dictionary = datos["leyes"]["campana_mazo"]
	var eventos: Array = mazo["eventos"]
	_check(eventos.size() >= 60, "el mazo tiene 60+ eventos (%d)" % eventos.size())
	var en: Dictionary = Datos.leer_json("res://data/i18n/en/campana_mazo.json")["textos"]
	var rasgos_con_evento := {}
	for ev: Dictionary in eventos:
		var n := (ev["opciones"] as Array).size()
		_check(n >= 2 and n <= 4, "%s: 2 a 4 opciones" % ev["id"])
		_check(en.has(String(ev["id"])) and (en[String(ev["id"])] as Dictionary).size() == n + 2, "%s: inglés completo" % ev["id"])
		if (ev.get("requiere", {}) as Dictionary).has("rasgo"):
			rasgos_con_evento[String(ev["requiere"]["rasgo"])] = true
	for r in datos["leyes"]["personaje"]["rasgos"]:
		_check(rasgos_con_evento.has(String(r)), "el rasgo %s tiene un evento propio" % r)

	# Variedad con 12 semillas
	var campanas: Array[Dictionary] = []
	var distintos := {}
	var con_mazo := 0
	var total_mazo := 0
	for i in range(N):
		var c := _campana(datos, 2300 + i)
		campanas.append(c["vistos"])
		total_mazo += (c["mazo"] as Array).size()
		if not (c["mazo"] as Array).is_empty():
			con_mazo += 1
		for k in c["mazo"]:
			distintos[k] = true
	var suma := 0.0
	var pares := 0
	for a in range(N):
		for b in range(a + 1, N):
			suma += _jaccard(campanas[a], campanas[b])
			pares += 1
	var jac := suma / float(pares)
	var suma0 := 0.0  # la misma medida sin los eventos del mazo: lo que había antes
	var sin_mazo: Array[Dictionary] = []
	for c in campanas:
		var d := {}
		for k in c:
			if not String(k).begins_with(MazoCampana.TIPO + ":"):
				d[k] = true
		sin_mazo.append(d)
	for a in range(N):
		for b in range(a + 1, N):
			suma0 += _jaccard(sin_mazo[a], sin_mazo[b])
	var jac0 := suma0 / float(pares)
	var todos := {}
	for c in campanas:
		todos.merge(c)
	print("MAZO CAMPAÑA: %d de %d campañas con eventos del mazo, %d eventos del mazo (%d distintos); decisiones distintas en total %d; coincidencia media %.2f (sin el mazo %.2f)" % [con_mazo, N, total_mazo, distintos.size(), todos.size(), jac, jac0])
	_check(con_mazo >= N - 2, "casi todas las campañas sacan eventos del mazo (%d)" % con_mazo)
	_check(distintos.size() >= 15, "15+ eventos distintos del mazo en 12 campañas (%d)" % distintos.size())
	_check(jac < jac0, "el mazo baja la coincidencia media entre campañas (%.2f → %.2f)" % [jac0, jac])
	_check(jac <= 0.4, "§R15: con el mazo y las versiones de los eventos fijos, dos campañas comparten a lo más 40 %% de sus decisiones (%.2f; 0,65 antes de §R15)" % jac)

	# Determinismo
	_check(JSON.stringify(_campana(datos, 2301)["mazo"]) == JSON.stringify(_campana(datos, 2301)["mazo"]), "misma semilla, mismos eventos del mazo")

	# Rasgos: sin rasgo no aparecen; con él, sí y con insignia
	var m := _partida(datos, 2400)
	m.estado.etapa = "campana"
	m.estado.ronda_electoral = 1
	m.estado.partido["personaje"] = {"rasgos": []}
	var ids := MazoCampana.elegibles(m).map(func(ev: Dictionary) -> String: return String(ev["id"]))
	_check(not ids.has("cm_r_orador"), "sin rasgo, no sale el evento del gran orador")
	var p := {"tipo": MazoCampana.TIPO, "region": "", "ev": "cm_cara_a_cara", "id": ""}
	_check(MazoCampana.opciones(m, p).size() == 2, "sin rasgo, la opción del gran orador no aparece")
	m.estado.partido["personaje"] = {"rasgos": ["gran_orador", "austero"]}
	ids = MazoCampana.elegibles(m).map(func(ev: Dictionary) -> String: return String(ev["id"]))
	_check(ids.has("cm_r_orador") and ids.has("cm_r_austero") and not ids.has("cm_r_tuitero"), "con el rasgo, sale su evento (y no el de otro)")
	var ops := MazoCampana.opciones(m, p)
	_check(ops.size() == 3 and String(ops[2].get("insignia", "")) == "Gran orador", "con el rasgo, su opción aparece con insignia")
	m.cerrar()

	if _fallos == 0:
		print("MAZO CAMPAÑA OK")
	quit(0 if _fallos == 0 else 1)
