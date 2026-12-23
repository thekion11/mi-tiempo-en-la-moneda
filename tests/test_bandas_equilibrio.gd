extends SceneTree
## Bandas de diseño del equilibrio (R1-equilibrio, 22-dic-2026), con tolerancia porque n es chico y otras ramas cambian el ritmo de eventos:
## en normal gobernar puede fallar (R1: el casual caía en crisis 10-20 %; con §R14, a lo más 1 de cada 10), en fácil el azar sin campaña gana a
## veces (R1: 70-90 %; con la campaña de §R13, cerca de 35 %) y hacer todo cada semana no domina: las acciones de cada semana del bot completo (delegar, internos y redes) suman a lo más
## unos 8 puntos de aprobación sobre la misma estrategia sin ellas (coalición, asesores y cuotas). Antes se comparaba el completo con el codicioso,
## pero esa brecha es el valor de la coalición (R1-integración, 23-dic-2026: unos 11 puntos de media en 200 partidas, de 2 a 18 según las 20
## semillas; ver docs/DECISIONES.md › R1-integración).
## La banda del Congreso vive en tests/test_congreso_banda.gd y la escalera de dificultad en tests/test_balance.gd.

var _fallos := 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_fallos += 1
		print("FALLO DE BANDA: ", msg)


func _medir(datos: Dictionary, politica: String, n: int, dificultad: String) -> Dictionary:
	var electos := 0
	var crisis := 0
	var ap := 0.0
	for i in range(n):
		var m := Bots.partida_completa(datos, 5000 + i, politica, dificultad)
		var e := m.estado
		if e.etapa != "derrota_electoral":
			electos += 1
			ap += e.ind("aprobacion")
			crisis += 1 if e.etapa == "crisis" else 0
		m.cerrar()
	return {"electos": float(electos) / n, "crisis": float(crisis) / maxf(1.0, float(electos)), "aprobacion": ap / maxf(1.0, float(electos))}


func _init() -> void:
	var t0 := Time.get_ticks_msec()
	var datos := Datos.cargar_todo()
	var hum := _medir(datos, "humano", 30, "normal")
	var azar_f := _medir(datos, "azar", 30, "facil")
	var cod := _medir(datos, "codicioso", 20, "normal")
	var comp := _medir(datos, "completo", 20, "normal")
	Bots.sin_extras_semanales = true  # ablación: la misma coalición sin las acciones de cada semana
	var coal := _medir(datos, "completo", 20, "normal")
	Bots.sin_extras_semanales = false
	print("humano normal=%s\nazar fácil=%s\ncodicioso normal=%s\ncompleto normal=%s\ncompleto sin acciones semanales=%s" % [hum, azar_f, cod, comp, coal])
	# Integración de las rondas 12 a 14 (23-dic-2026), dos metas de otras rondas que reemplazan las de R1 (docs/DECISIONES.md › §R12-R14):
	# - §R14 pide que el casual caiga a lo más 1 de cada 10 gobiernos en normal (R1 pedía 10-20 %): queda el techo de R1 y sin piso.
	# - §R13 hace la campaña más difícil: en fácil el azar sin campaña gana cerca del 35 % (guardia tests/test_dificultad_campana.gd).
	_check(hum["crisis"] <= 0.35, "normal: el jugador casual no cae casi siempre (techo 35 %%; %.2f)" % hum["crisis"])
	_check(azar_f["electos"] >= 0.15 and azar_f["electos"] <= 0.55, "fácil: el azar sin campaña gana a veces (meta de §R13 cerca de 35 %%; %.2f)" % azar_f["electos"])
	_check(comp["aprobacion"] - coal["aprobacion"] <= 8.0, "hacer todo cada semana no domina: las acciones semanales suman a lo más ~8 puntos sobre la misma estrategia (%.1f)" % (comp["aprobacion"] - coal["aprobacion"]))
	_check(comp["aprobacion"] >= cod["aprobacion"] - 5.0, "usar las mecánicas no debe restar (%.1f)" % (comp["aprobacion"] - cod["aprobacion"]))
	print("tiempo: %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	if _fallos == 0:
		print("BANDAS DE EQUILIBRIO OK")
	quit(0 if _fallos == 0 else 1)
