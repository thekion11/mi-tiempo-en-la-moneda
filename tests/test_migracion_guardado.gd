extends SceneTree
## §R9 (revisión del 22-dic-2026): un guardado de otra versión de los datos se migra (Partida.migrar) en vez de descartarse.
## 1) Con los mismos datos la migración no pierde ninguna decisión y da exactamente la misma partida (cada acción válida se anota sola).
## 2) Con datos cambiados (cartas y eventos de menos, un evento nuevo) la partida sigue: queda en una semana razonable, las decisiones que
##    ya no aplican se cuentan, y el guardado migrado se reproduce después en modo estricto exactamente igual (desde ahí es un guardado normal).
## 3) El aviso para el jugador dice cuántas decisiones quedaron fuera.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO MIGRACIÓN: ", msg)


func _partida(datos: Dictionary, semilla: int, semanas_gob: int) -> MotorTurno:
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var m := Partida.crear(datos, semilla, GeneradorPartido.construir_partido("Migra", "MIG", "metropolitana", resp, datos["ideologia"]))
	Bots.jugar_previa(m)
	for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	if Bots.elegir(m, datos, "codicioso", rng):
		for _s in range(semanas_gob):
			if m.estado.etapa != "gobierno":
				break
			Bots.jugar_turno(m, "codicioso", rng)
			m.terminar_turno()
	return m


func _cerrados(g: Dictionary) -> int:
	var n := 0
	for e in g["entradas"]:
		n += 1 if String(e["tipo"]) == "cerrar" else 0
	return n


func _init() -> void:
	var datos := Datos.cargar_todo()
	for semilla in [7, 31]:
		var m := _partida(datos, semilla, 30)
		var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado("vieja")))
		# 1) mismos datos: nada se pierde y la partida es idéntica
		var r := Partida.migrar(datos, g)
		_check(not r.is_empty() and r["motor"] != null, "semilla %d: la migración con los mismos datos debe dar una partida" % semilla)
		if r.is_empty():
			continue
		_check((r["perdidas"] as Array).is_empty(), "semilla %d: con los mismos datos no debe perderse ninguna decisión (%d perdidas: %s)" % [semilla, (r["perdidas"] as Array).size(), str((r["perdidas"] as Array).slice(0, 3))])
		_check((r["motor"] as MotorTurno).estado.calcular_huella() == m.estado.calcular_huella(), "semilla %d: con los mismos datos la partida migrada es idéntica" % semilla)
		# 2) datos de otra versión: menos cartas y eventos, un evento nuevo
		var d2 := datos.duplicate()
		var cartas: Array = (datos["cartas"] as Array).duplicate()
		for i in range(6):
			cartas.remove_at(cartas.size() - 1 - i * 3)
		d2["cartas"] = cartas
		var eventos: Array = (datos["eventos"] as Array).duplicate()
		for i in range(5):
			eventos.remove_at(1 + i * 7)
		var nuevo: Dictionary = (eventos[0] as Dictionary).duplicate(true)
		nuevo["id"] = "evt_r9_prueba_migracion"
		eventos.append(nuevo)
		d2["eventos"] = eventos
		var r2 := Partida.migrar(d2, g)
		_check(not r2.is_empty() and r2["motor"] != null, "semilla %d: la migración a datos nuevos debe dar una partida" % semilla)
		if r2.is_empty():
			continue
		var m2: MotorTurno = r2["motor"]
		var g2: Dictionary = JSON.parse_string(JSON.stringify(m2.estado.exportar_guardado("nueva")))
		_check((g2["entradas"] as Array).size() == int(r2["total"]) - (r2["perdidas"] as Array).size(), "semilla %d: el guardado migrado lleva solo las decisiones que aplicaron" % semilla)
		_check(_cerrados(g2) >= _cerrados(g) - 4, "semilla %d: la partida migrada debe llegar casi a la misma semana (%d de %d cierres)" % [semilla, _cerrados(g2), _cerrados(g)])
		var rep := Partida.reproducir(d2, g2)
		_check(rep != null and rep.estado.calcular_huella() == m2.estado.calcular_huella(), "semilla %d: el guardado migrado se reproduce después exactamente igual" % semilla)
		print("semilla %d: %d decisiones, %d fuera tras cambiar los datos; etapa %s, semana %d" % [semilla, int(r2["total"]), (r2["perdidas"] as Array).size(), m2.estado.etapa, m2.estado.turno_actual])
		for x in [m, r["motor"], m2, rep]:
			if x != null:
				(x as MotorTurno).cerrar()
	# 3) aviso
	_check(MigracionGuardado.aviso(10, 0).contains("donde la dejaste"), "sin pérdidas el aviso dice que sigue donde la dejó")
	_check(MigracionGuardado.aviso(120, 3).contains("3 de tus 120"), "con pérdidas el aviso dice cuántas")
	_check(not MigracionGuardado.aplica({"semilla": 1, "entradas": [], "huella_datos": 5}, "x"), "una huella que no es texto no se migra (guardado dañado)")
	print("test_migracion_guardado: ", "OK" if _fallos == 0 else "%d fallos" % _fallos)
	quit(1 if _fallos > 0 else 0)
