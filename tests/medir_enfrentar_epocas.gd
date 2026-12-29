extends SceneTree
## Informe (no es prueba de CI): «Enfrentar al presidente real» con el bot «experto» (tools/epocas_elecciones.json). Para cada gobierno y
## semilla juega la campaña contra el ganador real hasta la elección y, si gana, SEMANAS semanas de gobierno; escribe si ganó, el voto
## final contra el umbral y la aprobación al final. Uso: godot --headless --path . -s tests/medir_enfrentar_epocas.gd [-- semanas
## semilla1,semilla2 gob1,gob2]

const GOBIERNOS := ["gob_gonzalez_videla_1946", "gob_alessandri_rodriguez_1958", "gob_allende_1970"]
const SEMILLAS := [1, 2, 3, 4, 5, 6, 7, 8]
const SEMANAS := 52


func _partido(datos: Dictionary, esc: Dictionary) -> Dictionary:
	var r: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		r.append(p["opciones"][1])
	var p := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", r, datos["ideologia"])
	p["escenario"] = esc
	return p


func _jugar(datos: Dictionary, c: Dictionary, semilla: int, semanas: int) -> Dictionary:
	var m := Partida.crear(datos, semilla, _partido(datos, c))
	var e := m.estado
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	var sem := int(m.catalogo_leyes["hemiciclo"]["semanas_campana"])
	var guardia := sem * 4
	var voto := {}
	while guardia > 0 and e.etapa == "campana":
		guardia -= 1
		if e.eleccion_pendiente(sem):
			var r := m.resolver_eleccion_presidencial()
			voto = r
			if bool(r["electo"]) or bool(r["balotaje"]):
				m.iniciar_turno()
			continue
		Bots.jugar_turno(m, "experto", rng)
		m.terminar_turno()
	var gano := e.etapa == "gobierno"
	var n := 0
	if gano:
		m.elegir_gabinete(e.gabinete.duplicate())
		for _s in range(semanas):
			if not (e.etapa in MotorTurno.ETAPAS_JUEGO):
				break
			Bots.jugar_turno(m, "experto", rng)
			m.terminar_turno()
			n += 1
	var out := {"gano": gano, "voto": float(voto.get("voto_final", 0.0)), "umbral": float(voto.get("umbral", 0.0)),
		"aprobacion": float(e.indicadores.get("aprobacion", 0.0)), "semanas": n, "etapa": e.etapa}
	m.cerrar()
	return out


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var semanas := int(args[0]) if args.size() > 0 else SEMANAS
	var semillas: Array = Array(args[1].split(",")).map(func(s: String) -> int: return int(s)) if args.size() > 1 else SEMILLAS
	var gobiernos: Array = Array(args[2].split(",")) if args.size() > 2 else GOBIERNOS
	var datos := Datos.cargar_todo()
	for gob in gobiernos:
		var p := Epoca.epoca_de(gob)
		var esc := Epoca.a_escenario(datos, p, gob)
		var c := EpocaModos.con_modo(esc, EpocaModos.ENFRENTAR, EpocaModos.info(datos, p, gob, esc))
		var ganadas := 0
		var aprob := 0.0
		for s in semillas:
			var r := _jugar(datos, c, s, semanas)
			ganadas += 1 if bool(r["gano"]) else 0
			aprob += float(r["aprobacion"]) if bool(r["gano"]) else 0.0
			print("ENFR,%s,%d,gano=%s,voto=%.1f/%.1f,aprob=%.1f,semanas=%d,etapa=%s" % [gob, s, r["gano"], r["voto"], r["umbral"], r["aprobacion"], r["semanas"], r["etapa"]])
		print("RESUMEN,%s,ganadas=%d/%d,aprob_media_ganadas=%.1f" % [gob, ganadas, semillas.size(), aprob / maxf(1.0, float(ganadas))])
	quit(0)
