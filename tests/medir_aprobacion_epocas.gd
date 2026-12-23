extends SceneTree
## Informe (no es prueba de CI): aprobación final del bot «experto» en gobiernos de época, con y sin las cartas propias de la época
## (docs/EPOCAS.md › «Cartas y eventos de la época», balance de la revisión de PR #262). Para cada gobierno y semilla juega SEMANAS
## semanas desde el inicio del escenario y escribe la aprobación nacional final con cartas propias y sin ellas (mismo escenario sin el
## campo `cartas`). Uso: godot --headless --path . -s tests/medir_aprobacion_epocas.gd [-- semanas semilla1,semilla2 gob1,gob2]

const GOBIERNOS := ["gob_valdivia_1541", "gob_prieto_1831", "gob_jorge_montt_1891", "gob_allende_1970"]
const SEMILLAS := [13, 7]
const SEMANAS := 120


func _partido(datos: Dictionary, esc: Dictionary) -> Dictionary:
	var respuestas: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		respuestas.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", respuestas, datos["ideologia"])
	partido["previa"] = true
	partido["semana_partido"] = true
	partido["escenario"] = esc
	return partido


func _jugar(datos: Dictionary, esc: Dictionary, semilla: int, semanas: int) -> Array:
	var m := Partida.crear(datos, semilla, _partido(datos, esc))
	var e := m.estado
	m.elegir_gabinete(e.gabinete.duplicate())
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	var n := 0
	for _s in range(semanas):
		if not (e.etapa in MotorTurno.ETAPAS_JUEGO):
			break
		Bots.jugar_turno(m, "experto", rng)
		m.terminar_turno()
		n += 1
	var jugadas := {}
	for a in e.registro_acciones:
		var det: Dictionary = a.get("detalle", {}) if a.get("detalle") is Dictionary else {}
		for k in ["id", "carta", "carta_id"]:
			if String(a.get("tipo", "")) == "carta" and det.get(k) is String and String(det[k]).begins_with(EscenarioCartasPropias.PREFIJO):
				jugadas[String(det[k])] = int(jugadas.get(String(det[k]), 0)) + 1
				break
	var ind := {}
	for k in ["fiscal", "capital", "cohesion", "riesgo_ejecucion", "rival"]:
		ind[k] = snappedf(float(e.indicadores.get(k, 0.0)), 0.1)
	return [float(e.indicadores.get("aprobacion", 0.0)), n, e.etapa, jugadas, ind]


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var semanas := int(args[0]) if args.size() > 0 else SEMANAS
	var semillas: Array = Array(args[1].split(",")).map(func(s: String) -> int: return int(s)) if args.size() > 1 else SEMILLAS
	var gobiernos: Array = Array(args[2].split(",")) if args.size() > 2 else GOBIERNOS
	var datos := Datos.cargar_todo()
	for gob in gobiernos:
		var esc := Epoca.a_escenario(datos, Epoca.epoca_de(gob), gob)
		var sin := esc.duplicate(true)
		sin.erase("cartas")
		for s in semillas:
			var con_r := _jugar(datos, esc, s, semanas)
			var sin_r := _jugar(datos, sin, s, semanas)
			print("APROB,%s,%d,con=%.1f,sin=%.1f,semanas=%d/%d,etapa=%s/%s" % [gob, s, con_r[0], sin_r[0], con_r[1], sin_r[1], con_r[2], sin_r[2]])
			if OS.get_environment("DETALLE") != "":
				print("  propias jugadas: ", con_r[3])
				print("  con: ", con_r[4], "\n  sin: ", sin_r[4])
	quit(0)
