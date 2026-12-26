extends SceneTree
## §CJ: el director lleva un reloj aparte de los eventos de pantalla completa (un aviso menor no lo reinicia) y, pasadas silencio_max semanas sin ninguno,
## entrega uno que no es aviso menor. El reloj general, el de la probabilidad semanal, no cambia.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO DIRECTOR SILENCIO: ", msg)


func _init() -> void:
	var datos := Datos.cargar_todo()
	var m := AyudaV2.gobierno(datos, 41, [])
	var d := m.eventos.director
	var umbral := float(datos["leyes"]["director_eventos"]["umbral_menor"])
	var menor := {}
	var mayor := {}
	var decision := {}
	for e in datos["eventos"]:
		if String(e["tipo"]) != "aleatorio_semilla" or String(e.get("etapa", "gobierno")) != "gobierno":
			continue
		var suma := 0.0
		for ef in e["efectos_base"]:
			suma += absf(float(ef["delta"]))
		if e.has("opciones") and decision.is_empty():
			decision = e
		elif not e.has("opciones") and e["votacion"] == null and suma <= umbral and menor.is_empty():
			menor = e
		elif not e.has("opciones") and suma > umbral and mayor.is_empty():
			mayor = e
	if mayor.is_empty() and not menor.is_empty():  # limpieza 24-dic: los hechos grandes al azar ahora traen decisión; uno de prueba
		mayor = menor.duplicate(true)
		mayor["id"] = "evt_prueba_mayor"
		mayor["efectos_base"] = [{"ind": "aprobacion", "delta": -4.0}]
	_check(not menor.is_empty() and not mayor.is_empty() and not decision.is_empty(), "el catálogo tiene un aviso menor, un evento mayor y una decisión")
	_check(d.es_menor(menor) and not d.es_menor(mayor) and not d.es_menor(decision), "es_menor distingue los tres")
	var smax := int(datos["leyes"]["director_eventos"]["silencio_max"])
	d.registrar(mayor, 10)
	_check(d._silencio(15) == 5 and d._ultima_mayor == 10, "tras un evento mayor en la semana 10: reloj general y reloj de pantalla completa en 10")
	d.registrar(menor, 13)
	_check(d._silencio(15) == 2, "un aviso menor sí cuenta para el reloj general, el de la probabilidad semanal (%d)" % d._silencio(15))
	_check(d._ultima_mayor == 10, "pero no reinicia el reloj de pantalla completa (%d)" % d._ultima_mayor)
	_check(int(m.estado.eventos_ocurridos[String(menor["id"])]) == 13, "el aviso menor queda registrado (descanso por evento y familia)")
	var antes := d.exportar_memoria()
	_check(int(antes["ultima"]) == 13 and int(antes["ultima_mayor"]) == 10, "la memoria exportada lleva los dos relojes")
	d.importar_memoria({"ult_fam": {}, "ult_dec": -1000, "dec_sem": {}, "ultima": 13, "n_visto": 2})
	_check(d._ultima_mayor == 13, "una memoria antigua sin el reloj nuevo se lee sin fallar (toma el reloj general)")
	d.importar_memoria(antes)
	_check(d._ultima == 13 and d._ultima_mayor == 10, "importar restaura los dos relojes")
	# Garantía: pasadas silencio_max semanas sin pantalla completa, el director entrega un evento y no es un aviso menor.
	m.estado.etapa = "gobierno"
	m.eventos._indice()
	var grupo: Dictionary = m.eventos._por_etapa["gobierno"]
	var forzados := 0
	var menores_forzados := 0
	for k in range(40):
		m.estado.eventos_ocurridos = {String(mayor["id"]): 10, String(menor["id"]): 10 + smax - 1}
		d.importar_memoria({"ult_fam": {}, "ult_dec": -1000, "dec_sem": {}, "ultima": 10 + smax - 1, "ultima_mayor": 10, "n_visto": 2})
		m.estado.turno_actual = 10 + smax - m.estado.dias_carrera / m.estado.dias_por_turno
		m.rng.seed = 1000 + k
		var evt: Dictionary = d.elegir_evento(grupo)
		if not evt.is_empty():
			forzados += 1
			menores_forzados += 1 if d.es_menor(evt) else 0
	_check(forzados == 40 and menores_forzados == 0, "con %d semanas sin pantalla completa: 40 de 40 sorteos dan evento y ninguno es aviso menor (%d con evento, %d menores)" % [smax, forzados, menores_forzados])
	var menores_con_decision := 0  # con una decisión reciente, el silencio igual trae pantalla completa (los hechos grandes al azar ahora traen decisión)
	for k in range(20):
		m.estado.eventos_ocurridos = {String(menor["id"]): 10 + smax - 1, String(decision["id"]): 10 + smax - 1}
		d.importar_memoria({"ult_fam": {}, "ult_dec": 10 + smax - 1, "dec_sem": {String(decision["id"]): 10 + smax - 1}, "ultima": 10 + smax - 1, "ultima_mayor": 10, "n_visto": 2})
		m.estado.turno_actual = 10 + smax - m.estado.dias_carrera / m.estado.dias_por_turno
		m.rng.seed = 2000 + k
		var evt2: Dictionary = d.elegir_evento(grupo)
		menores_con_decision += 1 if evt2.is_empty() or d.es_menor(evt2) else 0
	_check(menores_con_decision == 0, "con una decisión reciente y %d semanas sin pantalla completa, el sorteo no cae en un aviso menor (%d de 20)" % [smax, menores_con_decision])
	d.registrar(decision, 14)
	_check(d._ultima_mayor == 14, "una decisión reinicia el reloj de pantalla completa")
	m.cerrar()
	print("DIRECTOR SILENCIO: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)
