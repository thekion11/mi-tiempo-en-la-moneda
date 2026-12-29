extends SceneTree
## Deporte, ciencia y cultura (docs/VITRINA.md): mide con bots que invertir en cada área cambia lo que deja (nivel, logros e índice del área)
## sin dominar la partida (aprobación al final del mandato y gobiernos terminados parecidos a los del bot que no se enfoca).
## Uso: godot --headless --path . -s tools/medir_vitrina.gd -- [semillas] [estrategias separadas por coma]
##   estrategias: codicioso | area_<deporte|ciencia|cultura> (juega primero las cartas de esa área que tenga en la mano; luego, codicioso)
##   | ruta_vida (codicioso que además avanza la rama «La vida de todos los días» de la Hoja de ruta, la del gimnasio que abre de noche)
## Imprime una línea «MEDIDA,» por estrategia con los promedios del primer gobierno y una «REPARTO,» con el nivel final de cada área
## (mínimo, mediana y máximo entre semillas, y cuántas partidas lo dejan en «Se nota» o en «Orgullo nacional»).


func _area(m: MotorTurno, area: String) -> void:
	var est := m.estado
	for _g in range(8):
		if est.etapa != "gobierno":
			return
		var elegido := -1
		for i in range(est.mano.size()):
			var c: Dictionary = est.mano[i]
			if String(c.get("area", "")) != area or m.costo_carta(c) > est.pa_actual or MotorCartas.costo_capital(c) > est.ind("capital"):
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


func _jugar(datos: Dictionary, semilla: int, estrategia: String) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla * 31 + 7
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][rng.randi_range(0, 2)])
	var m := Partida.crear(datos, semilla, GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", resp, datos["ideologia"]))
	Bots.jugar_previa(m)
	for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	if not Bots.elegir(m, datos, "codicioso", rng):
		return {}
	var area := estrategia.trim_prefix("area_") if estrategia.begins_with("area_") else ""
	var ultimo := {}
	var semanas := 0
	while m.estado.etapa == "gobierno":
		if area != "":
			_area(m, area)
		if estrategia == "ruta_vida" and m.mod.ruta.abierta() and m.mod.ruta.activo() == "":
			for id in m.mod.ruta.pasos_de("vida"):
				if bool(m.mod.ruta.verificar_inicio(String(id)).get("ok", false)):
					m.mod.ruta.iniciar(String(id))
					break
		Bots.jugar_turno(m, "codicioso", rng)
		semanas += 1
		ultimo = {"aprob": m.estado.ind("aprobacion"), "caja": m.estado.ind("fiscal"), "ind": m.mod.indices.resumen_mandato(), "vit": m.mod.vitrina.vista()}
		m.terminar_turno()
	ultimo["semanas"] = semanas
	ultimo["termina"] = 1.0 if semanas >= 200 else 0.0
	return ultimo


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 else 4
	var estrategias := (String(args[1]) if args.size() > 1 else "codicioso,area_deporte,area_ciencia,area_cultura").split(",")
	var datos := Datos.cargar_todo()
	var indice := {"deporte": "actividad_fisica", "ciencia": "gasto_id", "cultura": "participacion_cultural"}
	for est in estrategias:
		var suma := {}
		var niveles := {}
		var cuenta := 0
		for s in range(1, n + 1):
			var r := _jugar(datos, 2000 + s, est)
			if r.is_empty():
				continue
			cuenta += 1
			for k in ["aprob", "caja", "semanas", "termina"]:
				suma[k] = float(suma.get(k, 0.0)) + float(r[k])
			var filas := {}
			for f in (r["ind"] as Dictionary).get("filas", []):
				filas[String(f["id"])] = f
			for a in (r["vit"] as Dictionary).get("areas", []):
				var id := String(a["id"])
				for k in ["nivel", "cartas", "dec", "obras", "logros", "inv", "otros"]:
					suma[id + "_" + k] = float(suma.get(id + "_" + k, 0.0)) + float(a.get(k, 0.0))
				if not niveles.has(id):
					niveles[id] = []
				(niveles[id] as Array).append(float(a["nivel"]))
				suma[id + "_indice"] = float(suma.get(id + "_indice", 0.0)) + float((filas.get(indice[id], {}) as Dictionary).get("cambio", 0.0))
		var partes: Array[String] = []
		var claves := suma.keys()
		claves.sort()
		for k in claves:
			partes.append("%s=%.3f" % [k, float(suma[k]) / maxf(1.0, float(cuenta))])
		print("MEDIDA,%s,%d partidas,%s" % [est, cuenta, ",".join(partes)])
		var rep: Array[String] = []
		for id in niveles:
			var xs: Array = niveles[id]
			xs.sort()
			rep.append("%s: min %.1f, mediana %.1f, max %.1f, se_nota %d, orgullo %d" % [id, xs[0], xs[xs.size() / 2], xs[-1], xs.filter(func(x: float) -> bool: return x >= 55.0).size(), xs.filter(func(x: float) -> bool: return x >= 75.0).size()])
		print("REPARTO,%s,%s" % [est, " | ".join(rep)])
	quit()
