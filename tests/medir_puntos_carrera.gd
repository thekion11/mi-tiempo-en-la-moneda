extends SceneTree
## Informe (no es parte de la suite): cuánto cambian el equilibrio los puntos de habilidad que deja la Carrera (MotorHabilidades.fijar_externos).
## Partidas pareadas (misma semilla, mismo bot, solo cambian los puntos): aprobación media del gobierno, caídas y elecciones ganadas.
## Uso: godot --headless --path . -s tests/medir_puntos_carrera.gd -- [partidas=24] [normal|dificil] [bot=prudente] [semilla=9100] [0,2,3,4]


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var n := int(a[0]) if a.size() > 0 else 24
	var dif := String(a[1]) if a.size() > 1 else "normal"
	var pol := String(a[2]) if a.size() > 2 else "prudente"
	var ini := int(a[3]) if a.size() > 3 else 9100
	var casos := (String(a[4]) if a.size() > 4 else "0,2,3,4").split(",")
	var datos := Datos.cargar_todo()
	for i in range(n):
		for c in casos:
			var r := _partida(datos, ini + i, pol, dif, int(c))
			print("FILA,%s,%s,%d,%s,%d,%d,%.3f,%.3f,%d" % [dif, pol, ini + i, c, int(r["gana"]), int(r["cae"]), r["media"], r["final"], r["nodos"]])
	quit()


func _partida(datos: Dictionary, semilla: int, pol: String, dif: String, puntos: int) -> Dictionary:
	## = Bots.partida_completa con los puntos de la Carrera fijados al crear la partida.
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla * 31 + 7
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][rng.randi_range(0, 2)])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", resp, datos["ideologia"])
	partido["dificultad"] = dif
	var m := Partida.crear(datos, semilla, partido)
	if puntos > 0:
		m.mod.habilidad.fijar_externos("carrera", puntos)
	Bots.jugar_previa(m)
	for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
		Bots.jugar_turno(m, pol, rng)
		m.terminar_turno()
	var gana := Bots.elegir(m, datos, pol, rng)
	var suma := 0.0
	var sem := 0
	while m.estado.etapa == "gobierno":
		Bots.jugar_turno(m, pol, rng)
		m.terminar_turno()
		suma += m.estado.ind("aprobacion")
		sem += 1
	var out := {"gana": gana, "cae": m.estado.etapa == "crisis", "media": suma / maxf(1.0, float(sem)), "final": m.estado.ind("aprobacion"), "nodos": m.mod.habilidad.comprados().size()}
	m.cerrar()
	return out
