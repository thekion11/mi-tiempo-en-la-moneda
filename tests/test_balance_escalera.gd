extends SceneTree
## Guardia de regresión del balance, tercera parte: la escalera de dificultad del bot codicioso (normal contra difícil).
## Sale de test_balance_dificultad (24-dic-2026). Con 40 semillas el error de la diferencia era de unos 10 puntos, y cualquier cambio de
## contenido podía tumbar el umbral de 15 sin que la escalera cambiara; con 200 seguía siendo poco (en las semillas 5000 a 5199 la rama de
## la vitrina daba 15,0 justos y main 20,0, y en las otras dos tandas las dos daban casi lo mismo). Por eso suma tres tandas de 200
## semillas y decide la suma: normal tiene que ganar más de 90 partidas (15 puntos de 600) que difícil, en números enteros.
## Solo cuenta elecciones ganadas, así que juega la campaña y la elección (con su segunda vuelta) igual que Bots.partida_completa y no
## juega el gobierno: el resultado es el mismo partido por partido y tarda una fracción.

const TANDAS := [5000, 30000, 60000]
const POR_TANDA := 200
const UMBRAL := 0.15

var _fallos: int = 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_fallos += 1
		print("FALLO DE BALANCE: ", msg)


func _gana(datos: Dictionary, semilla: int, dificultad: String) -> bool:
	## Las mismas llamadas, en el mismo orden, que Bots.partida_completa hasta la elección.
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla * 31 + 7
	var respuestas: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		respuestas.append(p["opciones"][rng.randi_range(0, 2)])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", respuestas, datos["ideologia"])
	partido["dificultad"] = dificultad
	var m := Partida.crear(datos, semilla, partido)
	Bots.jugar_previa(m)
	for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	var gano := Bots.elegir(m, datos, "codicioso", rng)
	m.cerrar()
	return gano


func _init() -> void:
	var datos := Datos.cargar_todo()
	var total := {"normal": 0, "dificil": 0}
	for t in TANDAS:
		var g := {"normal": 0, "dificil": 0}
		for dif in g:
			for s in range(t, t + POR_TANDA):
				if _gana(datos, s, dif):
					g[dif] += 1
			total[dif] += g[dif]
		print("tanda %d a %d: normal gana %d de %d, difícil %d (%d partidas de diferencia)" % [t, t + POR_TANDA - 1, g["normal"], POR_TANDA, g["dificil"], g["normal"] - g["dificil"]])
	var n := TANDAS.size() * POR_TANDA
	var minimo := roundi(n * UMBRAL)
	var dif_total: int = total["normal"] - total["dificil"]
	print("suma: normal %d de %d, difícil %d, diferencia %d (tiene que pasar de %d)" % [total["normal"], n, total["dificil"], dif_total, minimo])
	_check(float(total["normal"]) / n >= 0.55, "normal: jugar bien gana la elección (%d de %d)" % [total["normal"], n])
	_check(float(total["dificil"]) / n >= 0.30 and float(total["dificil"]) / n <= 0.75, "difícil: jugar bien gana a veces, no siempre (%d de %d)" % [total["dificil"], n])
	_check(dif_total > minimo, "la escalera de dificultad existe: normal gana %d partidas más que difícil y tiene que pasar de %d" % [dif_total, minimo])
	if _fallos == 0:
		print("ESCALERA DE DIFICULTAD OK")
	quit(0 if _fallos == 0 else 1)
