extends SceneTree
## Guardia de regresión del balance, tercera parte: la escalera de dificultad del bot codicioso (normal contra difícil), con 200 semillas.
## Sale de test_balance_dificultad (24-dic-2026): con 40 semillas el error de la diferencia era de unos 10 puntos y cualquier cambio de
## contenido podía tumbar el umbral de 15 sin que la escalera cambiara. Medido con 200 semillas nuevas (30000 a 30199): main da 19,5 puntos
## [14,0 a 25,0] y la rama de la vitrina (#291) exactamente lo mismo. Aquí se alarga el rango de siempre (desde la 5000) a 200 semillas,
## con el mismo umbral; va en su propio archivo para que cada prueba tenga su tiempo.

const SEMILLAS := 200

var _fallos: int = 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_fallos += 1
		print("FALLO DE BALANCE: ", msg)


func _init() -> void:
	var datos := Datos.cargar_todo()
	var nor := AyudaBalance.tasas(datos, "codicioso", SEMILLAS, "normal")
	var dif := AyudaBalance.tasas(datos, "codicioso", SEMILLAS, "dificil")
	print("codicioso (%d semillas) normal=%s difícil=%s" % [SEMILLAS, nor, dif])
	# §R13: en normal quien no hace campaña gana 55-70 % (tests/test_dificultad_campana.gd)
	_check(nor["electos"] >= 0.55, "normal: jugar bien gana la elección (%.2f)" % nor["electos"])
	_check(dif["electos"] >= 0.30 and dif["electos"] <= 0.75, "difícil: jugar bien gana a veces, no siempre (%.2f)" % dif["electos"])
	# en partidas ganadas, enteras, para que el redondeo no decida: «más de 15 puntos» de 200 es ganar más de 30 partidas de diferencia
	var g_nor := roundi(float(nor["electos"]) * SEMILLAS)
	var g_dif := roundi(float(dif["electos"]) * SEMILLAS)
	var minimo := roundi(SEMILLAS * 0.15)
	_check(g_nor - g_dif > minimo, "la escalera de dificultad existe: normal gana %d de %d y difícil %d; la diferencia (%d) tiene que pasar de %d" % [g_nor, SEMILLAS, g_dif, g_nor - g_dif, minimo])
	if _fallos == 0:
		print("ESCALERA DE DIFICULTAD OK")
	quit(0 if _fallos == 0 else 1)
