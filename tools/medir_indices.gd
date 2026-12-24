extends SceneTree
## Índices sociales (docs/INDICES_SOCIALES.md): mide con bots que estrategias distintas dejan índices distintos al final del mandato.
## Uso: godot --headless --path . -s tools/medir_indices.gd -- [semillas] [estrategias separadas por coma]
##   estrategias: pasivo | humano | codicioso | experto | enfoque_<categoría> (juega primero las cartas de esa categoría; luego, codicioso)
## Imprime, por estrategia, el promedio del cambio de cada índice en el primer gobierno («MEDIDA,» al inicio de cada línea).


func _enfoque(m: MotorTurno, cat: String) -> void:
	var est := m.estado
	var guard := 0
	while guard < 8 and est.etapa == "gobierno":
		guard += 1
		var elegido := -1
		for i in range(est.mano.size()):
			var c: Dictionary = est.mano[i]
			if String(c.get("categoria", "")) != cat or m.costo_carta(c) > est.pa_actual or MotorCartas.costo_capital(c) > est.ind("capital"):
				continue
			if m.es_unica(c) and est.cartas_ejecutadas.has(String(c["id"])):
				continue
			var caja := m.legal.presupuesto(c["efectos"], est)
			if not caja.is_empty() and not m.cartas._version_viable(c, caja):
				continue
			elegido = i
			break
		if elegido < 0:
			return
		m.jugar_carta(elegido, "", "")


func _jugar(datos: Dictionary, semilla: int, estrategia: String) -> MotorTurno:
	var pol := "codicioso" if estrategia.begins_with("enfoque_") else estrategia
	var m := Bots.partida_completa(datos, semilla, "codicioso>" + pol) if not estrategia.begins_with("enfoque_") else null
	if m != null:
		return m
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla * 31 + 7
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][rng.randi_range(0, 2)])
	m = Partida.crear(datos, semilla, GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", resp, datos["ideologia"]))
	Bots.jugar_previa(m)
	for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	if Bots.elegir(m, datos, "codicioso", rng):
		var cat := estrategia.trim_prefix("enfoque_")
		while m.estado.etapa == "gobierno":
			_enfoque(m, cat)
			Bots.jugar_turno(m, pol, rng)
			m.terminar_turno()
	return m


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 else 3
	var estrategias := (String(args[1]) if args.size() > 1 else "pasivo,humano,codicioso,experto,enfoque_seguridad,enfoque_social,enfoque_vivienda").split(",")
	var datos := Datos.cargar_todo()
	for est in estrategias:
		var suma := {}
		var cuenta := 0
		var semanas := 0
		for s in range(1, n + 1):
			var m := _jugar(datos, 1000 + s, est)
			var r := m.mod.indices.resumen_mandato(0) if not m.mod.indices.resumen_mandato(0).is_empty() else m.mod.indices.resumen_mandato()
			if r.is_empty() or int(r["semanas"]) < 1:
				continue
			cuenta += 1
			semanas += int(r["semanas"])
			for f in r["filas"]:
				suma[f["id"]] = float(suma.get(f["id"], 0.0)) + float(f["cambio"])
		var partes: Array[String] = []
		for id in suma:
			partes.append("%s=%+.3f" % [id, float(suma[id]) / maxf(1.0, float(cuenta))])
		print("MEDIDA,%s,%d partidas,%d semanas,%s" % [est, cuenta, semanas / maxi(1, cuenta), ",".join(partes)])
	quit()
