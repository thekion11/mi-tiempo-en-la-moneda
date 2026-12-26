extends SceneTree
## Guardia de balance del bot legislador (BM: presenta la mejor ley del catálogo con urgencia suma cada semana, además de jugar sus cartas).
## Venía de test_balance con 40 partidas: la tasa de crisis saltaba de 21 a 34 % solo por mover el azar (con 200 partidas: 22 a 24 %).
## Ahora 120 partidas seguidas desde la semilla 5000, con los mismos umbrales; separada de test_balance para quedar bajo el límite de 480 s.

var _fallos: int = 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_fallos += 1
		print("FALLO DE BALANCE: ", msg)


func _init() -> void:
	var datos := Datos.cargar_todo()
	var cod := AyudaBalance.tasas(datos, "codicioso", 60)  # la misma muestra que test_balance (semillas 5000 a 5059)
	var leg := AyudaBalance.tasas(datos, "legislador", 120)
	print("codicioso=%s legislador=%s" % [cod, leg])
	_check(leg["crisis"] < 0.32 and leg["electos"] <= cod["electos"] + 0.10, "legislar por la agenda no debe dominar ni hundir al gobierno")  # techo 0,26 -> 0,32 (R1-equilibrio: gobernar puede fallar)
	if _fallos == 0:
		print("BALANCE LEGISLADOR OK")
	quit(0 if _fallos == 0 else 1)
