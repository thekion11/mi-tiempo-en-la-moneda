extends SceneTree
## Análisis (§FB): en partidas del bot, ¿cuántas cartas que esperan un hecho llegan a ver ese hecho? Lista los hechos que nunca ocurren.
## Uso: godot --headless --path . -s tests/analisis_hechos_cartas.gd -- [partidas=6]

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 else 6
	var datos := Datos.cargar_todo()
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var espera := {}  # evento -> [cartas]
	for c in datos["cartas"]:
		var d: Variant = c.get("disponibilidad", null)
		if d != null and d.get("evento", null) != null:
			if not espera.has(String(d["evento"])):
				espera[String(d["evento"])] = []
			espera[String(d["evento"])].append(String(c["id"]))
	var visto := {}
	for sd in range(n):
		var m := Partida.crear(datos, 300 + sd, GeneradorPartido.construir_partido("A", "AAA", "metropolitana", resp, datos["ideologia"]))
		var rng := RandomNumberGenerator.new()
		rng.seed = 300 + sd
		for _i in range(8):
			Bots.jugar_turno(m, "codicioso", rng)
			m.terminar_turno()
		Bots.elegir(m, datos, "codicioso", rng)
		var t := 0
		while m.estado.etapa == "gobierno" and t < 208:
			Bots.jugar_turno(m, "codicioso", rng)
			m.terminar_turno()
			t += 1
		for ev in espera.keys():
			if m.estado.eventos_ocurridos.has(ev):
				visto[ev] = int(visto.get(ev, 0)) + 1
	var nunca: Array = espera.keys().filter(func(e: String) -> bool: return not visto.has(e))
	var cartas_muertas := 0
	for e in nunca:
		cartas_muertas += (espera[e] as Array).size()
	print("hechos que esperan cartas: %d · ocurren en alguna partida: %d · nunca: %d (%d cartas)" % [espera.size(), visto.size(), nunca.size(), cartas_muertas])
	for e in nunca:
		print("  nunca: %s (%d cartas)" % [e, (espera[e] as Array).size()])
	quit()
