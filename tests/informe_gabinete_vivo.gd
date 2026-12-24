extends SceneTree
## Informe (no es parte de la suite): ¿renuncian los ministros según tu aprobación y chocan entre ellos? (dueño, 16-dic-2026: «que los
## ministros renuncien o se peleen entre ellos según tu aprobación, para que el gabinete se sienta vivo»). Juega partidas completas con
## bots y cuenta, por gobierno: semanas con aprobación baja, arcos de renuncia y traición abiertos, renuncias efectivas (salidas del
## gabinete sin que el jugador las pida) y choques entre ministros, separados según la aprobación de esa semana.
## Uso: godot --headless --path . -s tests/informe_gabinete_vivo.gd -- [partidas=12] [politicas=humano,codicioso,pasivo]

const BAJA := 35.0  # aprobación bajo la cual la semana cuenta como «baja»


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 and args[0].is_valid_int() else 12
	var pols := String(args[1]).split(",") if args.size() > 1 else PackedStringArray(["humano", "codicioso", "pasivo"])
	var datos := Datos.cargar_todo()
	print("| política | semanas de gobierno | % semanas con aprobación < 35 | arcos de renuncia (baja / alta) | traiciones (baja / alta) | salidas del gabinete (baja / alta) | choques (baja / alta) | choques duros |")
	print("|---|---|---|---|---|---|---|---|")
	for pol in pols:
		var t := {"sem": 0, "baja": 0, "ren": [0, 0], "tra": [0, 0], "sal": [0, 0], "chq": [0, 0], "duro": 0}
		for i in range(n):
			_partida(datos, 7100 + i, pol, t)
		var sem := maxf(1.0, float(t["sem"]))
		print("| %s | %d | %.0f %% | %d / %d | %d / %d | %d / %d | %d / %d | %d |" % [pol, int(t["sem"]), 100.0 * float(t["baja"]) / sem,
			t["ren"][0], t["ren"][1], t["tra"][0], t["tra"][1], t["sal"][0], t["sal"][1], t["chq"][0], t["chq"][1], int(t["duro"])])
	quit(0)


func _partida(datos: Dictionary, semilla: int, pol: String, t: Dictionary) -> void:
	## Como Bots.partida_completa, pero anota la aprobación al empezar cada semana de gobierno para clasificar lo que pasa en ella.
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla * 31 + 7
	var respuestas: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		respuestas.append(p["opciones"][rng.randi_range(0, 2)])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", respuestas, datos["ideologia"])
	var m := Partida.crear(datos, semilla, partido)
	Bots.jugar_previa(m)
	for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	if not Bots.elegir(m, datos, "codicioso", rng):
		return
	var e := m.estado
	while e.etapa == "gobierno":
		var baja := e.ind("aprobacion") < BAJA
		var k := 0 if baja else 1
		var desde := e.registro_acciones.size()
		Bots.jugar_turno(m, pol, rng)
		m.terminar_turno()
		t["sem"] = int(t["sem"]) + 1
		if baja:
			t["baja"] = int(t["baja"]) + 1
		for j in range(desde, e.registro_acciones.size()):
			var a: Dictionary = e.registro_acciones[j]
			var d: Dictionary = a["detalle"]
			match String(a["tipo"]):
				"personaje_arco":
					if String(d.get("fase", "")) == "abre" and String(d.get("arco", "")) == "renuncia":
						t["ren"][k] += 1
					if String(d.get("fase", "")) == "abre" and String(d.get("arco", "")) == "traicion":
						t["tra"][k] += 1
				"renuncia":
					t["sal"][k] += 1
				"choque_ministros":
					if String(d.get("fase", "")) == "abre":
						t["chq"][k] += 1
						if bool(d.get("duro", false)):
							t["duro"] = int(t["duro"]) + 1
