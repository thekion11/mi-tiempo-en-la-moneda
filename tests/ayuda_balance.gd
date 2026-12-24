class_name AyudaBalance
extends RefCounted
## Tasas de un bot en `n` partidas completas (semillas 5000 en adelante), para test_balance y test_balance_dificultad.


static func tasas(datos: Dictionary, politica: String, n: int, dificultad: String = "") -> Dictionary:
	var electos := 0
	var crisis := 0
	var ap := 0.0
	for i in range(n):
		var m := Bots.partida_completa(datos, 5000 + i, politica, dificultad)
		var e := m.estado
		if e.etapa != "derrota_electoral":
			electos += 1
			ap += e.ind("aprobacion")
		if e.etapa == "crisis":
			crisis += 1
		m.cerrar()  # libera los ciclos de referencias: sin esto cada partida se queda en memoria
	return {"electos": float(electos) / n, "crisis": float(crisis) / maxf(1.0, float(electos)), "aprobacion": ap / maxf(1.0, float(electos))}
