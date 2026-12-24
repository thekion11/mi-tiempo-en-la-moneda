extends SceneTree
## Mide cuánto tarda el motor en simular una semana, para que tools/comparar_velocidad.py compare dos versiones del juego en la misma máquina.
##   preparar <carpeta> [semilla]: el bot juega las mismas 12 partidas de test_rendimiento y las guarda (no se mide).
##   medir <carpeta>: carga esas partidas y las reproduce una vez cada una. Imprime «VELOCIDAD [[semanas, ms], …]».
## No es una prueba: no tiene topes ni falla por lento.

const PARTIDAS := 12


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() < 2 or not a[0] in ["preparar", "medir"]:
		print("uso: medir_velocidad.gd -- preparar|medir <carpeta> [semilla]")
		quit(2)
		return
	var datos := Datos.cargar_todo()
	if a[0] == "preparar":
		_preparar(datos, a[1], int(a[2]) if a.size() > 2 else 100)
	else:
		_medir(datos, a[1])
	quit(0)


func _preparar(datos: Dictionary, carpeta: String, semilla: int) -> void:
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var n := 0
	for sd in range(PARTIDAS):
		var m := Partida.crear(datos, semilla + sd, GeneradorPartido.construir_partido("R", "RRR", "metropolitana", resp, datos["ideologia"]))
		var rng := RandomNumberGenerator.new()
		rng.seed = semilla + sd
		for _i in range(8):
			Bots.jugar_turno(m, "codicioso", rng)
			m.terminar_turno()
		Bots.elegir(m, datos, "codicioso", rng)
		var turnos := 0
		while m.estado.etapa == "gobierno" and turnos < 208:
			Bots.jugar_turno(m, "codicioso", rng)
			m.terminar_turno()
			turnos += 1
		if turnos < 150:  # una partida que cae a las pocas semanas no sirve para medir un mandato
			continue
		var f := FileAccess.open(carpeta.path_join("partida_%02d.json" % sd), FileAccess.WRITE)
		f.store_string(JSON.stringify({"semanas": turnos + 8, "guardado": m.estado.exportar_guardado(Datos.huella(datos))}))
		n += 1
	print("PREPARADAS %d" % n)


func _medir(datos: Dictionary, carpeta: String) -> void:
	var partidas: Array[Dictionary] = []
	for nombre in DirAccess.get_files_at(carpeta):
		partidas.append(JSON.parse_string(FileAccess.get_file_as_string(carpeta.path_join(nombre))))
	Partida.reproducir(datos, partidas[0]["guardado"])  # calienta las cachés de los datos: la primera siempre sale más lenta
	var res: Array = []
	for p in partidas:
		var t0 := Time.get_ticks_usec()
		Partida.reproducir(datos, p["guardado"])
		res.append([int(p["semanas"]), snappedf(float(Time.get_ticks_usec() - t0) / 1000.0, 0.01)])
	print("ruta nativa: ", "sí" if Nativo.disponible("NucleoPrensa") else "no")
	print("VELOCIDAD ", JSON.stringify(res))
