extends SceneTree
## Guardia de regresión del balance, segunda parte: la escalera por dificultad (ver test_balance).

var _fallos: int = 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_fallos += 1
		print("FALLO DE BALANCE: ", msg)


func _init() -> void:
	var datos := Datos.cargar_todo()
	# matriz por dificultad (n=40: error típico ≈ 8 puntos, por eso las bandas son anchas); la escalera normal-difícil está en test_balance_escalera
	var f := AyudaBalance.tasas(datos, "codicioso", 40, "facil")
	var comp := AyudaBalance.tasas(datos, "completo", 40, "normal")
	var azar_dif := AyudaBalance.tasas(datos, "azar", 40, "dificil")
	var pasivo_dif := AyudaBalance.tasas(datos, "pasivo", 40, "dificil")
	print("codicioso fácil=%s · completo normal=%s · azar difícil=%s · pasivo difícil=%s" % [f, comp, azar_dif, pasivo_dif])
	# §R13 (evaluación 2: «normal y fácil se ganan casi sin jugar»): el codicioso juega cartas pero no hace campaña de terreno ni spots;
	# la meta nueva es que en normal quien no hace campaña gane 55-70 % y quien la hace 80-90 % (tests/test_dificultad_campana.gd). Antes 0,90 y 0,80.
	_check(f["electos"] >= 0.75, "fácil: jugar bien casi siempre gana la elección (%.2f)" % f["electos"])
	# el codicioso en normal y en difícil, y la escalera entre los dos, van con 200 semillas en test_balance_escalera.gd
	_check(azar_dif["electos"] <= 0.15, "difícil: el azar casi nunca gana (%.2f)" % azar_dif["electos"])
	_check(pasivo_dif["electos"] <= 0.05, "difícil: no jugar no gana (%.2f)" % pasivo_dif["electos"])
	_check(comp["crisis"] <= 0.22, "usar todas las mecánicas rara vez termina en crisis (%.2f)" % comp["crisis"])  # techo 0,10 -> 0,22 (R1-equilibrio: el Congreso ya no aprueba todo y gobernar puede fallar)
	_check(comp["electos"] >= 0.55, "usar todas las mecánicas gana la elección en normal (%.2f)" % comp["electos"])  # §R13: 0,80 → 0,55 (el completo tampoco graba spots ni hace terreno)
	if _fallos == 0:
		print("BALANCE POR DIFICULTAD OK")
	quit(0 if _fallos == 0 else 1)
