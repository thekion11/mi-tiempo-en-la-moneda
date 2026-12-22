extends SceneTree
## Informe (no es parte de la suite; ronda 16, 22-dic-2026): ¿dónde es plano el gobierno? Juega mandatos completos con bots y mide, por
## semana de gobierno: decisiones de pantalla (eventos con opciones), semanas sin nada que decidir, eventos que se repiten, cuánto responde la
## economía a la caja fiscal (gasto → inflación → tasa) y cuántas votaciones hay y cómo terminan.
## Uso: godot --headless --path . -s tests/informe_mecanicas.gd -- [partidas=6] [politicas=humano,codicioso]


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 and args[0].is_valid_int() else 6
	var pols := String(args[1]).split(",") if args.size() > 1 else PackedStringArray(["humano", "codicioso"])
	var datos := Datos.cargar_todo()
	for pol in pols:
		var t := {"sem": 0, "sem_sin": 0, "dec": 0, "ev_ids": {}, "rep": 0, "votos": 0, "rech": 0, "tasa_cambios": 0, "corr": [],
			"cohe": [], "tipos": {}, "cartas": 0, "sin_cartas": 0}
		for i in range(n):
			_partida(datos, 9100 + i, pol, t)
		var s := float(maxi(1, int(t["sem"])))
		print("== %s (%d mandatos, %d semanas de gobierno) ==" % [pol, n, int(t["sem"])])
		print("decisiones de pantalla por semana %.2f; semanas sin ninguna %.0f %%" % [float(t["dec"]) / s, 100.0 * float(t["sem_sin"]) / s])
		print("cartas por semana %.2f; semanas sin jugar carta %.0f %%" % [float(t["cartas"]) / s, 100.0 * float(t["sin_cartas"]) / s])
		var ids: Dictionary = t["ev_ids"]
		var mas: Array = ids.keys()
		mas.sort_custom(func(a: String, b: String) -> bool: return int(ids[a]) > int(ids[b]))
		print("eventos distintos %d; repetidos dentro del mismo mandato %d; los más frecuentes %s" % [ids.size(), int(t["rep"]),
				str(mas.slice(0, 6).map(func(k: String) -> String: return "%s×%d" % [k, int(ids[k])]))])
		print("votaciones por mandato %.1f; rechazadas %.0f %%" % [float(t["votos"]) / n, 100.0 * float(t["rech"]) / maxf(1.0, float(t["votos"]))])
		print("cambios de la tasa (pasos de 0,25) por mandato %.1f" % (float(t["tasa_cambios"]) / n))
		var c: Array = t["corr"]
		print("correlación gasto de la semana → inflación 8 semanas después: %.2f; → tasa: %.2f" % [_corr(c, 0, 1), _corr(c, 0, 2)])
		var ch: Array = t["cohe"]
		ch.sort()
		print("cohesión semanal p10/p50/p90: %.1f / %.1f / %.1f" % [float(ch[int(ch.size() * 0.1)]), float(ch[ch.size() / 2]), float(ch[int(ch.size() * 0.9)])])
		var tp: Dictionary = t["tipos"]
		var tk: Array = tp.keys()
		tk.sort_custom(func(a: String, b: String) -> bool: return int(tp[a]) > int(tp[b]))
		print("acciones del registro por mandato: %s" % str(tk.slice(0, 40).map(func(k: String) -> String: return "%s %.1f" % [k, float(tp[k]) / n])))
	quit(0)


func _corr(filas: Array, a: int, b: int) -> float:
	var n := float(filas.size())
	if n < 3.0:
		return 0.0
	var ma := 0.0
	var mb := 0.0
	for f in filas:
		ma += float(f[a]) / n
		mb += float(f[b]) / n
	var sab := 0.0
	var saa := 0.0
	var sbb := 0.0
	for f in filas:
		sab += (float(f[a]) - ma) * (float(f[b]) - mb)
		saa += pow(float(f[a]) - ma, 2.0)
		sbb += pow(float(f[b]) - mb, 2.0)
	return sab / sqrt(maxf(1e-9, saa * sbb))


func _partida(datos: Dictionary, semilla: int, pol: String, t: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla * 31 + 7
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][rng.randi_range(0, 2)])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", resp, datos["ideologia"])
	var m := Partida.crear(datos, semilla, partido)
	var e := m.estado
	Bots.jugar_previa(m)
	for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
		Bots.jugar_turno(m, pol, rng)
		m.terminar_turno()
	if not Bots.elegir(m, datos, pol, rng):
		return
	var vistos := {}
	var gasto: Array[float] = []
	var infl: Array[float] = []
	var tasa: Array[float] = []
	var tasa_prev := snappedf(m.economia.valor("tasa"), 0.25)
	var desde := e.registro_acciones.size()
	while e.etapa == "gobierno":
		t["sem"] = int(t["sem"]) + 1
		var dec := 0
		for ev in m.ultimos_eventos:
			var id := String(ev.get("id", ""))
			t["ev_ids"][id] = int(t["ev_ids"].get(id, 0)) + 1
			if vistos.has(id):
				t["rep"] = int(t["rep"]) + 1
			vistos[id] = true
			if ev.has("opciones") and not (ev["opciones"] as Array).is_empty():
				dec += 1
		if not m.mod.sala.pendiente().is_empty():
			dec += 1
		t["dec"] = int(t["dec"]) + dec
		if dec == 0:
			t["sem_sin"] = int(t["sem_sin"]) + 1
		var f0 := e.ind("fiscal")
		var j0 := e.registro_acciones.size()
		Bots.jugar_turno(m, pol, rng)
		var jugadas := 0
		for k in range(j0, e.registro_acciones.size()):
			if String(e.registro_acciones[k]["tipo"]) == "carta":
				jugadas += 1
		t["cartas"] = int(t["cartas"]) + jugadas
		if jugadas == 0:
			t["sin_cartas"] = int(t["sin_cartas"]) + 1
		gasto.append(maxf(0.0, f0 - e.ind("fiscal")))
		m.terminar_turno()
		if e.etapa != "gobierno":
			break
		infl.append(m.economia.valor("inflacion"))
		tasa.append(m.economia.valor("tasa"))
		var tq := snappedf(m.economia.valor("tasa"), 0.25)
		if not is_equal_approx(tq, tasa_prev):
			t["tasa_cambios"] = int(t["tasa_cambios"]) + 1
		tasa_prev = tq
		(t["cohe"] as Array).append(e.ind("cohesion"))
	for k in range(gasto.size() - 8):
		if k + 8 < infl.size():
			(t["corr"] as Array).append([gasto[k], infl[k + 8], tasa[k + 8]])
	for k in range(desde, e.registro_acciones.size()):
		var a: Dictionary = e.registro_acciones[k]
		var tipo := String(a["tipo"])
		t["tipos"][tipo] = int(t["tipos"].get(tipo, 0)) + 1
		if tipo == "votacion":
			t["votos"] = int(t["votos"]) + 1
			if not bool((a["detalle"] as Dictionary).get("aprobada", true)):
				t["rech"] = int(t["rech"]) + 1
