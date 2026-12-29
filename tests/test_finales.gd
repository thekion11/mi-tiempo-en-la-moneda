extends SceneTree
## Finales variados: cada motivo tiene epílogo y los distintos estados dan distintos epílogos.

func _init() -> void:
	var datos := Datos.cargar_todo()
	var fallos := 0
	var ids := {}
	for semilla in range(40, 52):
		for pol in ["codicioso>codicioso", "codicioso>pasivo", "azar"]:
			var m := Bots.partida_completa(datos, semilla, pol)
			var e := m.mandato.epilogo()
			if String(e["id"]) == "" and m.estado.etapa in ["fin_mandato", "crisis", "derrota_electoral"]:
				print("FALLO: sin epílogo para ", m.estado.etapa); fallos += 1
			ids[String(e["id"])] = true
			if (m.estado.etapa == "fin_mandato" and not m.estado.cartas_ejecutadas.has("reforma_reeleccion")) != (m.mandato.sucesion() != ""):
				print("FALLO: la sucesión solo existe al terminar el mandato sin reforma de reelección"); fallos += 1
			if m.estado.etapa == "fin_mandato" and m.mandato.hitos().is_empty():
				print("FALLO: un mandato completo debe tener hitos"); fallos += 1
	var mr := Bots.partida_completa(datos, 61, "codicioso>codicioso")
	if mr.estado.etapa == "fin_mandato":
		mr.estado.cartas_ejecutadas["reforma_reeleccion"] = true
		var er := String((mr.mandato.epilogo()["reeleccion"] as Dictionary).get("id", ""))  # repaso 29-dic: línea aparte del epílogo
		if er != "reelegido" and er != "reeleccion_fallida":
			print("FALLO: la reforma de reelección debe dar su línea en el epílogo (%s)" % er); fallos += 1
	mr.estado.promesas_campana.clear()  # §ED «1 reducido»: sin promesas el legado no es cero ni completo
	var fr := mr.mandato.fraccion_legado()
	if not (fr > 0.0 and fr < 1.0 and is_equal_approx(fr, float(datos["leyes"]["legado"]["fraccion_sin_promesas"]))):
		print("FALLO: sin promesas el legado debe ser reducido (%s)" % fr); fallos += 1
	print("epílogos vistos: ", ids.keys())
	if ids.size() < 3:
		print("FALLO: muy poca variedad de finales"); fallos += 1
	print("test_finales: ", "OK" if fallos == 0 else "FALLO")
	quit(1 if fallos > 0 else 0)
