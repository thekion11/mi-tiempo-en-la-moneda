extends SceneTree
## Guardia de regresión del balance (Monte Carlo reducido). Falla si el juego se vuelve trivial o imposible.
## La escalera por dificultad está en test_balance_dificultad (las dos juntas pasaban el límite de 480 s en las máquinas lentas).

var _fallos: int = 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_fallos += 1
		print("FALLO DE BALANCE: ", msg)


func _init() -> void:
	var datos := Datos.cargar_todo()
	var n := 60
	var pasivo := AyudaBalance.tasas(datos, "pasivo", n)
	var azar := AyudaBalance.tasas(datos, "azar", n)
	var cod := AyudaBalance.tasas(datos, "codicioso", n)
	var cod_pasivo := AyudaBalance.tasas(datos, "codicioso>pasivo", n)
	print("pasivo=%s azar=%s codicioso=%s cod>pasivo=%s" % [pasivo, azar, cod, cod_pasivo])
	_check(pasivo["electos"] < 0.15, "no jugar no debe ganar elecciones")
	_check(azar["electos"] > 0.10 and azar["electos"] <= 0.70, "el azar debería ganar a veces, no siempre")  # §R13: 0,65 → 0,70 de techo (sin dificultad elegida; el mazo de campaña suma algo de huella también al azar)
	_check(cod["electos"] > azar["electos"] + 0.15, "jugar bien debe pesar en la campaña")
	_check(cod["electos"] > 0.70, "la campaña bien jugada debe ser ganable")
	_check(cod_pasivo["crisis"] > 0.50, "gobernar sin hacer nada debe terminar en crisis")
	_check(cod["crisis"] < 0.26, "gobernar activamente no debe colapsar")  # techo 0,20 -> 0,26 con el ahorro de movimientos (BL): ya no se pierden movimientos, el codicioso juega ~20 % más y la crisis medida subió de ≈ 11 a ≈ 20 % (n = 80)
	var aho := AyudaBalance.tasas(datos, "ahorrador", 40)  # BL: ahorrar (jugar solo semanas alternas y gastar todo de golpe) no debe ser mejor que gastar cada semana
	print("ahorrador=%s" % [aho])
	_check(aho["electos"] <= cod["electos"] + 0.10, "ahorrar movimientos no debe dominar en campaña")
	var leg := AyudaBalance.tasas(datos, "legislador", 40)  # BM: presentar leyes por la agenda (extra a las cartas de la mano) no debe volver trivial el gobierno
	print("legislador=%s" % [leg])
	_check(leg["crisis"] < 0.32 and leg["electos"] <= cod["electos"] + 0.10, "legislar por la agenda no debe dominar ni hundir al gobierno")  # techo 0,26 -> 0,32 (R1-equilibrio: gobernar puede fallar)
	if _fallos == 0:
		print("BALANCE OK")
	quit(0 if _fallos == 0 else 1)
