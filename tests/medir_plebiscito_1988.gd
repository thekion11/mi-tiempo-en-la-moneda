extends SceneTree
## Informe (no es prueba de CI): cuántas veces gana el Sí el plebiscito de 1988 por estilo de bot (R25, 25-dic-2026; dueño: «Difícil pero
## posible»). Juega el gobierno del plebiscito desde el inicio del escenario hasta la semana del final histórico y cuenta si el final
## se evitó (gana el Sí: legitimidad sobre el umbral de `finales`). Uso: godot --headless --path . -s tests/medir_plebiscito_1988.gd
## [-- estilos semilla_desde semilla_hasta]

const GOB := "gob_plebiscito_1988"


func _partido(datos: Dictionary, esc: Dictionary) -> Dictionary:
	var respuestas: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		respuestas.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", respuestas, datos["ideologia"])
	partido["previa"] = true
	partido["semana_partido"] = true
	partido["escenario"] = esc
	return partido


func _jugar(datos: Dictionary, esc: Dictionary, estilo: String, semilla: int) -> Array:
	var m := Partida.crear(datos, semilla, _partido(datos, esc))
	var e := m.estado
	m.elegir_gabinete(e.gabinete.duplicate())
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	var f: Dictionary = EscenarioFinales.de(esc)[0]
	var semana := EscenarioFinales.semana_de(m, f)
	var leg := 0.0
	while e.etapa in MotorTurno.ETAPAS_JUEGO and e.turno_actual <= semana:
		Bots.jugar_turno(m, estilo, rng)
		if e.turno_actual == semana:
			leg = e.ind("aprobacion")
		m.terminar_turno()
	var gana := (e.extra.get(EscenarioFinales.EXTRA, []) as Array).has(String(f["id"]))
	return [gana, leg]


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var estilos: Array = Array((args[0] if args.size() > 0 else "experto,sistemas,legislador,codicioso,humano,azar").split(","))
	var s0 := int(args[1]) if args.size() > 1 else 1
	var s1 := int(args[2]) if args.size() > 2 else 30
	var datos := Datos.cargar_todo()
	var esc := Epoca.a_escenario(datos, Epoca.epoca_de(GOB), GOB)
	if OS.get_environment("UMBRAL") != "":  # para explorar: otro umbral de legitimidad para ganar el Sí
		esc["finales"][0]["si"][0]["bajo"] = float(OS.get_environment("UMBRAL"))
	for estilo in estilos:
		var gana := 0
		var legs: Array[float] = []
		for s in range(s0, s1 + 1):
			var r := _jugar(datos, esc, String(estilo), s)
			gana += 1 if r[0] else 0
			legs.append(r[1])
		legs.sort()
		print("PLEB,%s,gana_si=%d/%d,leg_min=%.1f,leg_med=%.1f,leg_max=%.1f" % [estilo, gana, legs.size(), legs[0], legs[legs.size() / 2], legs[-1]])
	quit(0)
