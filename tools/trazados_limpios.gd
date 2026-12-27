extends SceneTree
## Propuesta (no se corre en el juego): recalcula el trazado de cada variante del Comité con RecorridoTrazado.ruta_limpia, que pasa
## por las mismas estaciones en orden sin brazos de ida y vuelta y con curvas suaves. Sin argumentos solo informa; con «escribir»
## reemplaza los trazados en data/propuestas.json (las estaciones, costos y efectos no cambian).

func _init() -> void:
	var props: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/propuestas.json"))
	var g := GrafoTrazado.new()
	g.cargar(JSON.parse_string(FileAccess.get_file_as_string("res://data/geo/grafo_urbano.json")))
	for p in props:
		for v in p["variantes"]:
			var ids: Array = g.estaciones_base(v)
			var r := RecorridoTrazado.ruta_limpia(g, ids)
			var pts: Array = []
			for q in r["puntos"]:
				pts.append([snappedf(float(q[0]), 0.00001), snappedf(float(q[1]), 0.00001)])
			var lejos := 0.0
			for id in ids:
				var best := INF
				for q in pts:
					best = minf(best, (g.pos[id] as Vector2).distance_to(Vector2(q[0], q[1])))
				lejos = maxf(lejos, best)
			var rep := 0
			var vistos := {}
			for q in pts:
				var k := "%.4f,%.4f" % [q[0], q[1]]
				rep += 1 if vistos.has(k) else 0
				vistos[k] = true
			print("%s %s: %d -> %d puntos; estación más lejos de la línea %.4f; puntos repetidos %d; sin conexión %s" % [p["id"], v["id"], (v["trazado"] as Array).size(), pts.size(), lejos, rep, str(r["sin_conexion"])])
			v["trazado"] = pts
	if OS.get_cmdline_user_args().has("escribir"):  # solo los trazados, a un archivo aparte; tools/aplicar_trazados.py los pone en data/
		var nuevos := {}
		for p in props:
			for v in p["variantes"]:
				nuevos["%s/%s" % [p["id"], v["id"]]] = v["trazado"]
		var f := FileAccess.open("user://trazados_limpios.json", FileAccess.WRITE)
		f.store_string(JSON.stringify(nuevos))
		print("escrito ", ProjectSettings.globalize_path("user://trazados_limpios.json"))
	quit()
