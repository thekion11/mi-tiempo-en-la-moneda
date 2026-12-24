extends SceneTree
## Rendimiento de la simulación: 12 partidas completas (semillas distintas) jugadas por el bot y reproducidas desde su guardado.
## Metas del usuario (26-nov-2026): un turno del motor (cartas + cierre + amanecer + eventos) en menos de 1 ms (tope de la prueba 1,2 ms desde el 7-dic-2026) y cargar un guardado de mandato completo
## en menos de 100 ms (con la instantánea de carga; si no sirve, se reproduce el historial: se mide aparte). El informe imprime los valores reales.
## Desde el 24-dic-2026 (dueño: «cambia la prueba») el tiempo por semana y el de rehacer una partida se informan contra su meta y no hacen fallar esta prueba: dependen de la
## máquina que toque. Lo que bloquea es tools/comparar_velocidad.py, que mide el cambio y main en la misma máquina. Cargar un guardado sigue con su tope.
## Además: las cachés no deben dar resultados viejos al cambiar el gabinete y el replay debe ser idéntico.

const PARTIDAS := 12
const META_TURNO_MS := 2.0  # media de las partidas largas; dueño, 15-dic-2026: «vale, con ese 1,90 ms esta bien, sube» (antes «baja a 1.7 ms y con eso estamos»; antes 1,4); dueño, 7-dic-2026: «si sube el margen y sigue» (antes 1,0); §FB: 1,2 → 1,4 por las mecánicas del 12-dic (más cartas, empresas e indicadores por semana)
const TOPE_CARGA_MS := 100.0  # media
const TOPE_CARGA_PEOR_MS := 160.0
const META_REPRODUCIR_MS := 450.0  # sin instantánea: simular todo el historial de un mandato; dueño, 23-dic-2026: «Subir a 450 ms» (antes 400: con los árboles de §R14 el personaje fuerte juega ~50 % más cartas por semana; solo se usa si falla la instantánea)

var _fallos := 0

func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	var datos := Datos.cargar_todo()
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var turnos_ms: Array[float] = []
	var cargas_ms: Array[float] = []
	var repro_ms: Array[float] = []
	var huella_datos := Datos.huella(datos)
	for sd in range(PARTIDAS):
		var partido := GeneradorPartido.construir_partido("R", "RRR", "metropolitana", resp, datos["ideologia"])
		var m := Partida.crear(datos, 100 + sd, partido)
		var rng := RandomNumberGenerator.new()
		rng.seed = 100 + sd
		for _i in range(8):
			Bots.jugar_turno(m, "codicioso", rng)
			m.terminar_turno()
		Bots.elegir(m, datos, "codicioso", rng)
		var turnos := 0
		while m.estado.etapa == "gobierno" and turnos < 208:
			Bots.jugar_turno(m, "codicioso", rng)
			m.terminar_turno()
			turnos += 1
		var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(datos))))
		var t0 := Time.get_ticks_usec()
		var re := Partida.reproducir(datos, g)
		var tiempos: Array[float] = [float(Time.get_ticks_usec() - t0) / 1000.0]
		for _rep in range(2):  # 3 repeticiones en total: se toma la MEDIANA (decisión del usuario del 30-nov-2026: «la mediana 3»), así un tropiezo del equipo no da un falso rojo ni un golpe de suerte un falso verde; el umbral no cambia
			t0 = Time.get_ticks_usec()
			Partida.reproducir(datos, g)
			tiempos.append(float(Time.get_ticks_usec() - t0) / 1000.0)
		tiempos.sort()
		var ms: float = tiempos[1]
		_check(re.estado.calcular_huella() == m.estado.calcular_huella(), "el replay de la partida %d es idéntico" % sd)
		# con instantánea (lo que hace el juego al continuar): leer + restaurar, incluida la creación del motor
		var bytes := Instantanea.tomar(m, huella_datos, "sha")  # se toma en el cierre de la semana; aquí solo se mide cargarla
		var t1 := Time.get_ticks_usec()
		var rapida := Partida.cargar(datos, g, Instantanea.leer(bytes), huella_datos, "sha")
		var ms_snap := float(Time.get_ticks_usec() - t1) / 1000.0
		t1 = Time.get_ticks_usec()
		Partida.cargar(datos, g, Instantanea.leer(bytes), huella_datos, "sha")
		ms_snap = minf(ms_snap, float(Time.get_ticks_usec() - t1) / 1000.0)
		_check(rapida.estado.calcular_huella() == m.estado.calcular_huella(), "la carga con instantánea de la partida %d es idéntica" % sd)
		if turnos >= 150:  # las partidas que caen en crisis a las pocas semanas no sirven para medir un mandato
			turnos_ms.append(ms / float(turnos + 8))
			cargas_ms.append(ms_snap)
			repro_ms.append(ms)
	_check(Datos.huella(datos) == huella_datos, "reproducir no cambia los datos: el motor de un guardado reproducido comparte las leyes sin copiarlas (Partida.leyes_motor)")
	_check(turnos_ms.size() >= 6, "al menos 6 de las %d partidas llegan a 150 turnos (%d)" % [PARTIDAS, turnos_ms.size()])
	var t_media := 0.0
	var c_media := 0.0
	for x in turnos_ms:
		t_media += x
	for x in cargas_ms:
		c_media += x
	t_media /= float(maxi(1, turnos_ms.size()))
	c_media /= float(maxi(1, cargas_ms.size()))
	var t_peor: float = turnos_ms.max() if not turnos_ms.is_empty() else 0.0
	var c_peor: float = cargas_ms.max() if not cargas_ms.is_empty() else 0.0
	var r_peor: float = repro_ms.max() if not repro_ms.is_empty() else 0.0
	print("ruta nativa: ", "sí" if Nativo.disponible("NucleoPrensa") else "no (SIM_SIN_NATIVO=1 o sin binario: ruta GDScript)")
	print("%d partidas largas · turno medio %.2f ms, peor %.2f ms · cargar un guardado: medio %.0f ms, peor %.0f ms · reproducir el historial (sin instantánea), peor %.0f ms" % [turnos_ms.size(), t_media, t_peor, c_media, c_peor, r_peor])
	print("meta de %.1f ms por semana: %s · meta de %.0f ms al reproducir: %s (se informan; quien decide es tools/comparar_velocidad.py, contra main)" % [META_TURNO_MS, "cumple" if t_media < META_TURNO_MS else "no cumple en esta máquina",
			META_REPRODUCIR_MS, "cumple" if r_peor < META_REPRODUCIR_MS else "no cumple en esta máquina"])
	_check(c_media < TOPE_CARGA_MS, "cargar un guardado < %.0f ms de media (%.0f)" % [TOPE_CARGA_MS, c_media])
	_check(c_peor < TOPE_CARGA_PEOR_MS, "cargar un guardado < %.0f ms en el peor caso (%.0f)" % [TOPE_CARGA_PEOR_MS, c_peor])
	# caché de categorías activas y de ministros titulares: cambiar el gabinete debe cambiar el resultado
	var m2 := AyudaV2.gobierno(datos, 9)
	var antes: Array = m2.gabinete.categorias_activas().keys()
	_check(antes == m2.gabinete.categorias_activas().keys(), "la caché devuelve lo mismo si el gabinete no cambia")
	var tit_antes := m2.gabinete.titular("salud")
	m2.estado.gabinete.clear()
	_check(m2.gabinete.categorias_activas().keys().size() < antes.size(), "al vaciar el gabinete la caché de categorías se invalida")
	_check(m2.gabinete.titular("salud") == "" and tit_antes != "", "al vaciar el gabinete la caché de titulares se invalida")
	print("test_rendimiento: ", "OK" if _fallos == 0 else "FALLO")
	quit(1 if _fallos > 0 else 0)
