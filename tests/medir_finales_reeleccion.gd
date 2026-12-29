extends SceneTree
## Informe (no es prueba de CI): qué final del mandato sale en los tres grupos de partidas del repaso del 29-dic-2026 (G-G1 y G-G2):
## gobiernos con la reforma de reelección aprobada, segundos mandatos directos («Seguir gobernando») y gobiernos de época. Juega con el
## bot «experto» y escribe una línea por gobierno terminado; la simulación no depende del final elegido, así que correrlo antes y después
## de un cambio en Desenlaces compara los mismos gobiernos. Uso:
## godot --headless --path . -s tests/medir_finales_reeleccion.gd [-- actual|epocas semillas]
## (semillas: «1-60» para el grupo actual; «1-3» para épocas, con todos los gobiernos del índice).


func _rango(txt: String) -> Array:
	var p := txt.split("-")
	return range(int(p[0]), int(p[p.size() - 1]) + 1)


func _linea(grupo: String, id: String, semilla: int, m: MotorTurno) -> void:
	var e := m.estado
	var sobrio := FinLegitimidad.aplica(m) or not EscenarioFinales.historico(m).is_empty()
	var epi: Dictionary = {} if sobrio else m.mandato.epilogo()
	var fin := "(histórico)" if sobrio else String(epi["id"])
	var r := Desenlaces.resumen(m)
	print("FIN,%s,%s,%d,%s,%s,%.1f,reforma=%d,postula=%d,promesas=%d,campana=%d,mandatos=%d,extra=%s" % [grupo, id, semilla, e.etapa, fin,
			e.ind("aprobacion"), 1 if e.cartas_ejecutadas.has("reforma_reeleccion") else 0, 1 if m.mod.reeleccion.podra_postular() else 0,
			int(r["promesas"]), int(r.get("hubo_campana", -1)), int(r["mandatos"]), String((epi.get("reeleccion", {}) as Dictionary).get("id", ""))])


func _jugar_gobierno(m: MotorTurno, rng: RandomNumberGenerator, tope: int) -> void:
	var n := 0
	while m.estado.etapa in MotorTurno.ETAPAS_JUEGO and n < tope:
		Bots.jugar_turno(m, "experto", rng)
		m.terminar_turno()
		n += 1


func _actual(datos: Dictionary, semillas: Array) -> void:
	for s in semillas:
		var m := Bots.partida_completa(datos, int(s), "experto")
		if m.estado.etapa != "fin_mandato" and m.estado.etapa != "crisis":
			continue
		_linea("primero", "-", int(s), m)
		if not m.mandato.puede_segundo_mandato():
			continue
		m.mandato.continuar_segundo_mandato()
		m.iniciar_turno()
		var rng := RandomNumberGenerator.new()
		rng.seed = int(s) * 97 + 3
		_jugar_gobierno(m, rng, 400)
		_linea("segundo", "-", int(s), m)


func _partido(datos: Dictionary, esc: Dictionary) -> Dictionary:
	var respuestas: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		respuestas.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", respuestas, datos["ideologia"])
	partido["previa"] = true
	partido["semana_partido"] = true
	partido["escenario"] = esc
	return partido


func _epocas(datos: Dictionary, semillas: Array) -> void:
	for ep in Epoca.indice().get("epocas", []):
		for g in ep.get("gobiernos", []):
			var gob := String(g["id"])
			var esc := Epoca.a_escenario(datos, Epoca.epoca_de(gob), gob)
			for s in semillas:
				var m := Partida.crear(datos, int(s), _partido(datos, esc))
				m.elegir_gabinete(m.estado.gabinete.duplicate())
				var rng := RandomNumberGenerator.new()
				rng.seed = int(s)
				_jugar_gobierno(m, rng, 700)
				_linea("epoca", gob, int(s), m)


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var grupo := String(args[0]) if args.size() > 0 else "actual"
	var datos := Datos.cargar_todo()
	if grupo == "epocas":
		_epocas(datos, _rango(String(args[1]) if args.size() > 1 else "1-3"))
	else:
		_actual(datos, _rango(String(args[1]) if args.size() > 1 else "1-60"))
	quit(0)
