extends SceneTree
## Banda de diseño del Congreso (R1-equilibrio, 22-dic-2026): en una partida normal aprueba entre el 55 % y el 80 % de los proyectos
## (meta de diseño 60-75 %; la banda es ancha porque otras ramas cambian el ritmo de eventos) y la composición importa:
## con mayoría propia se aprueba más que con un Congreso fragmentado, y los aliados satisfechos suman votos. Corre en menos de 60 s.

var _fallos := 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_fallos += 1
		print("FALLO: ", msg)


static func _p(m: MotorTurno, tipo: String) -> float:
	var pr := m.legal.prob_aprobacion(m.estado, tipo)
	return float(pr["senado"]) * float(pr["camara"])


func _composicion(datos: Dictionary) -> void:
	## Misma partida y mismo día; solo cambia la bancada propia y la coalición.
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var respuestas: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		respuestas.append(p["opciones"][1])
	var m := Partida.crear(datos, 4242, GeneradorPartido.construir_partido("Prueba", "PRU", "metropolitana", respuestas, datos["ideologia"]))
	Bots.jugar_previa(m)
	for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	if not Bots.elegir(m, datos, "codicioso", rng):
		_check(false, "la partida de referencia debía ganar la elección")
		return
	var e := m.estado
	for _s in range(int(datos["leyes"]["luna_de_miel"]["semanas"]) + 1):  # pasada la luna de miel, que suma apoyo al principio
		m.terminar_turno()
		e.indicadores["aprobacion"] = 50.0  # un gobierno que no hace nada cae en unas 14 semanas; aquí se mide el Congreso, no si aguanta
	e.indicadores["capital"] = 50.0  # punto de referencia fijo: el resultado no depende de cómo jugó el bot
	e.indicadores["cohesion"] = 50.0
	var base: Dictionary = e.extra.get("congreso", {}).duplicate(true)
	var probar := func(sen: int, dip: int) -> float:
		var c := base.duplicate(true)
		c["senadores"] = sen
		c["diputados"] = dip
		c["pacto_senadores"] = 0
		c["pacto_diputados"] = 0
		e.extra["congreso"] = c
		return _p(m, "ley_simple")
	var mayoria: float = probar.call(26, 80)
	var media: float = probar.call(19, 62)
	var fragmentado: float = probar.call(12, 40)
	print("composición (ley simple): mayoría %.2f · media %.2f · fragmentado %.2f" % [mayoria, media, fragmentado])
	# Integración con main (23-dic-2026): con la estructura de §R7 (minoría y sin aliados) y los pesos de main, a capital 50 la bancada
	# media ya llega a 1,00 como la mayoría; la composición sigue separando (fragmentado ~0) y no se baja peso_capital porque sube la
	# crisis del codicioso sobre el techo de tests/test_balance.gd (docs/DECISIONES.md › R1/R2-integración con main).
	_check(mayoria >= media and media > fragmentado, "más escaños propios, más leyes aprobadas")
	_check(mayoria >= 0.9, "con mayoría propia casi todo se aprueba (%.2f)" % mayoria)
	_check(fragmentado <= 0.5, "con un Congreso fragmentado cuesta (%.2f)" % fragmentado)
	_check(mayoria - fragmentado >= 0.4, "la composición separa de verdad (%.2f)" % (mayoria - fragmentado))
	probar.call(17, 55)
	var sin_aliados := _p(m, "ley_simple")
	e.apoyo_coalicion = {"camara": 20, "senado": 6}
	var con_aliados := _p(m, "ley_simple")
	print("coalición satisfecha: sin %.2f · con %.2f" % [sin_aliados, con_aliados])
	_check(con_aliados >= sin_aliados + 0.2, "los aliados satisfechos suman votos")
	m.cerrar()


func _banda(datos: Dictionary) -> void:
	var votos := 0
	var ok := 0
	for i in range(20):
		var m := Bots.partida_completa(datos, 5000 + i, "humano", "normal")
		for r in m.estado.registro_acciones:
			if String(r["tipo"]) == "votacion" and String(r["etapa"]) == "gobierno":
				votos += 1
				ok += 1 if bool(r["detalle"]["aprobada"]) else 0
			elif String(r["tipo"]) == "tabla" and String(r["detalle"].get("accion", "")) == "archivo":
				votos += 1  # r17: un proyecto que la comisión congela hasta archivarlo también se cae (sin pasar por la Sala)
		m.cerrar()
	var tasa := float(ok) / maxf(1.0, float(votos))
	print("Congreso en partida normal (bot humano, 20 partidas): %.1f %% de %d votaciones" % [100.0 * tasa, votos])
	_check(votos > 0, "hubo votaciones")
	_check(tasa >= 0.55 and tasa <= 0.80, "el Congreso aprueba entre 55 y 80 %% (%.1f %%)" % (100.0 * tasa))


func _init() -> void:
	var t0 := Time.get_ticks_msec()
	var datos := Datos.cargar_todo()
	_composicion(datos)
	_banda(datos)
	print("tiempo: %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	if _fallos == 0:
		print("CONGRESO BANDA OK")
	quit(0 if _fallos == 0 else 1)
