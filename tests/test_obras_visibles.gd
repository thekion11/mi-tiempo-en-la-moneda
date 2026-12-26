extends SceneTree
## Ronda 12 (dueño, 16-dic-2026: «generalmente se ve poco los avances de la infrscatutura»): el avance de las obras se ve.
## Comprueba ObrasVista (semana, inauguradas, estimación de fecha, anillo y onda del mapa), la lista «Obras del Estado» del Comité,
## la ficha de obra con etapas y fecha estimada, la línea del telón y la ceremonia de inauguración. Y que todo es solo presentación:
## leer y dibujar no cambia las obras, los indicadores ni el azar del motor, y la fecha estimada coincide con la simulación.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO OBRAS VISIBLES: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _foto_motor(m: MotorTurno) -> String:
	return JSON.stringify([m.estado.obras_en_curso, m.estado.obras_terminadas, m.estado.indicadores, m.estado.aprobacion_regional, m.obras.rng.state, m.estado.entradas.size()])


func _correr() -> void:
	Idioma.aplicar("es")
	var d := Datos.cargar_todo()
	var m := AyudaV2.gobierno(d, 20261216)
	m.obras.iniciar(m.estado, "Hospital Regional de Prueba", 210, "antofagasta", "", [{"ind": "aprobacion", "delta": 1.2}])
	m.obras.iniciar(m.estado, "Liceo Corto de Prueba", 14, "araucania", "", [{"ind": "aprobacion", "delta": 0.8}])
	m.obras.iniciar(m.estado, "Puente de Prueba", 300, "antofagasta", "", [])
	var hosp: Dictionary = m.estado.obras_en_curso[0]

	# --- Estimación de fecha: coherente con la simulación ---
	var est := ObrasVista.estimacion(m, hosp)
	_check((est["etapas"] as Array).size() == 5, "cinco etapas en la estimación")
	_check(String((est["etapas"] as Array)[0]["estado"]) == "actual", "la licitación es la etapa en curso al empezar")
	_check(String(est["fecha_iso"]).length() == 10, "hay fecha estimada (%s)" % est["fecha_iso"])
	var previa_f := ""
	for e: Dictionary in est["etapas"]:
		_check(String(e["fecha_iso"]) >= previa_f, "las fechas de las etapas no retroceden")
		previa_f = String(e["fecha_iso"])
	_check(String(est["fecha_iso"]) >= previa_f, "la inauguración va después de la última etapa")
	_check(float(est["ritmo"]) > 0.0 and float(est["ritmo"]) <= float(m.estado.dias_por_turno) * 2.0, "ritmo razonable (%s)" % est["ritmo"])
	var semanas_est := int(est["semanas"])

	# --- Solo presentación: leer y armar todo no toca el motor ---
	var antes := _foto_motor(m)
	ObrasVista.foto_previa(m)
	ObrasVista.linea(m)
	ObrasVista.avance_por_region(m.estado)
	ObrasVista.texto_region(m.estado, "antofagasta")
	var lista := ObrasLista.crear(m, Callable())
	root.add_child(lista)
	var hito := PantallaHito.crear(hosp, d["leyes"]["fases_obra"], func() -> void: pass, func() -> void: pass, [], 0.0, m)
	root.add_child(hito)
	var ina := Inauguracion.crear(m, hosp)
	root.add_child(ina)
	await process_frame
	_check(_foto_motor(m) == antes, "leer y dibujar las obras no cambia el motor")
	_check(lista.find_children("FilaObra*", "Button", true, false).size() == 3, "una fila por obra en curso")
	_check(hito.find_child("EtapasObra", true, false) != null, "la ficha trae las etapas con fecha")
	_check(hito.find_child("InauguracionEstimada", true, false) != null, "la ficha dice la inauguración estimada")
	_check(hito.find_child("PildoraInauguracion", true, false) != null, "la fecha estimada va sobre la maqueta")
	lista.queue_free()
	hito.queue_free()
	ina.queue_free()

	# --- La semana: foto, cierre y lo que cambió ---
	ObrasVista.foto_previa(m)
	m.terminar_turno()
	var s := ObrasVista.semana(m)
	_check((s["inauguradas"] as Array).is_empty(), "el liceo de dos semanas no se inaugura en la primera")
	var avanzo := 0
	for a: Dictionary in s["avanzaron"]:
		avanzo += 1
		_check(int(a["dias"]) > 0, "lo avanzado es positivo")
	_check(avanzo + (s["retrasadas"] as Array).size() >= 2, "cada obra en curso avanzó o se retrasó (%d)" % avanzo)
	var linea := ObrasVista.linea(m)
	_check(linea.begins_with("Obras: "), "la línea de la semana resume las obras (%s)" % linea)
	var region_txt := ObrasVista.texto_region(m.estado, "antofagasta")
	_check(region_txt.contains("la más avanzada va en"), "la tarjeta de región dice cuánto lleva (%s)" % region_txt)
	var mapa := MapaChile.new()
	CapasMapa.aplicar(mapa, m, Hitos.inicio_semana(m))
	var mejor := 0.0
	for o in m.estado.obras_en_curso:
		if String(o["region"]) == "antofagasta":
			mejor = maxf(mejor, ObrasVista.avance(o))
	_check(is_equal_approx(float(mapa.obra_avance.get("antofagasta", -1.0)), mejor), "el anillo del mapa muestra la obra más avanzada de la región")
	mapa.free()

	# --- Inauguración: el liceo corto termina y se cuenta ---
	var inaugurado := false
	for i in range(4):
		ObrasVista.foto_previa(m)
		m.terminar_turno()
		if not ObrasVista.inauguradas(m).is_empty():
			inaugurado = true
			var s2 := ObrasVista.semana(m)
			_check(String((s2["inauguradas"] as Array)[0]["nombre"]) == "Liceo Corto de Prueba", "la inaugurada es el liceo")
			_check(ObrasVista.linea(m).contains("inauguraste Liceo Corto de Prueba"), "el telón cuenta la inauguración (%s)" % ObrasVista.linea(m))
			var dets := Inauguracion.detalles(m, (s2["inauguradas"] as Array)[0])
			_check(dets.size() == 1 and String(dets[0]).begins_with("Aprobación +0,8"), "la ceremonia dice lo que deja (%s)" % [dets])
			break
	_check(inaugurado, "el liceo de 14 días se inaugura en pocas semanas")
	var lista2 := ObrasLista.crear(m, Callable())
	_check(lista2.find_child("ObrasInauguradas", true, false) != null, "la lista nombra las inauguradas del gobierno")
	lista2.free()

	# --- La ceremonia: cortar la cinta y seguir ---
	var seguido := [false]
	var c := Inauguracion.crear(m, m.estado.obras_terminadas[0], 0, 1, [], func() -> void: seguido[0] = true)
	root.add_child(c)
	await process_frame
	var b := c.find_child("BotonCinta", true, false) as Button
	_check(b != null and b.text == "Tocar la campana", "un liceo se inaugura tocando la campana (inauguraciones con detalle; antes «Cortar la cinta» para toda obra)")
	b.pressed.emit()
	_check(c.cortada and b.text == "Seguir", "al cortar, el botón pasa a «Seguir» (%s)" % b.text)
	b.pressed.emit()
	_check(bool(seguido[0]), "«Seguir» continúa la semana")
	var fin_directo := [false]
	var capa0 := Control.new()
	root.add_child(capa0)
	Inauguracion.mostrar(capa0, m, func() -> void: fin_directo[0] = true)
	_check(capa0.get_child_count() == 0, "sin pantalla no se agrega la ceremonia")
	capa0.queue_free()
	_check(bool(fin_directo[0]), "sin pantalla (headless) la ceremonia no se abre y la semana sigue")

	# --- Telón: la línea de obras aparece con animaciones ---
	Movimiento.forzado = 1
	var capa := Control.new()
	root.add_child(capa)
	TelonSemana.mostrar(capa, ["Semana 1", ""], ["Semana 2", ""], m.estado.indicadores, m.estado.indicadores, false, func() -> void: pass, [], [], 0, [], "", 0, "Obras: 2 obras avanzaron.")
	await process_frame
	_check(capa.find_child("ObrasTelon", true, false) != null, "el telón muestra la línea de obras")
	Movimiento.forzado = -1
	capa.queue_free()

	# --- La fecha estimada coincide con la simulación (sin constructoras ni gobernadores, con el riesgo de esta partida) ---
	var m2 := AyudaV2.gobierno(d, 20261217)
	m2.obras.iniciar(m2.estado, "Obra de control", 140, "maule", "", [])
	var e2 := ObrasVista.estimacion(m2, m2.estado.obras_en_curso[0])
	var prob0 := ObrasVista.prob_semana(m2, m2.estado.obras_en_curso[0])
	var reales := 0
	while not m2.estado.obras_en_curso.is_empty() and reales < 80:
		m2.terminar_turno()
		reales += 1
	var ret := int(m2.estado.obras_terminadas[0]["retrasos"]) if not m2.estado.obras_terminadas.is_empty() else 99
	# La estimación es la media (ya descuenta los retrasos esperados, p por semana): la tolerancia crece con lo que la partida se
	# apartó de esa media hacia arriba o hacia abajo (antes solo hacia arriba, + ret; con 0 retrasos la obra llegaba antes y fallaba).
	var desvio := absf(float(ret) - prob0 * float(reales))
	_check(absf(float(reales - int(e2["semanas"]))) <= 2.0 + desvio, "la estimación (%d semanas) se cumple: %d semanas reales, %d retrasos (esperados %.1f)" % [int(e2["semanas"]), reales, ret, prob0 * float(reales)])
	_check(semanas_est >= 30, "el hospital de 210 días estima al menos 30 semanas (%d)" % semanas_est)

	# --- Cambio de etapa: onda dorada en el mapa y «pasó a» en la línea ---
	var m3 := AyudaV2.gobierno(d, 20261218)
	m3.obras.iniciar(m3.estado, "Obra de etapa", 100, "biobio", "", [])
	m3.estado.obras_en_curso[0]["dias_avanzados"] = 19  # un día antes de la faena (20 % de 100)
	ObrasVista.foto_previa(m3)
	m3.terminar_turno()
	if int(m3.estado.obras_en_curso[0]["retrasos"]) == 0:
		_check(ObrasVista.hitos_por_region(m3).has("biobio"), "la región con cambio de etapa late en el mapa")
		_check(ObrasVista.linea(m3).contains("Obra de etapa pasó a faena"), "la línea dice la etapa nueva (%s)" % ObrasVista.linea(m3))
		var mapa3 := MapaChile.new()
		CapasMapa.aplicar(mapa3, m3, Hitos.inicio_semana(m3))
		_check(mapa3.obra_hito.has("biobio"), "el mapa recibe la onda de la región")
		mapa3.free()
	var otra_semana := ObrasVista.previa(m3.estado.obras_en_curso[0], m3)
	m3.terminar_turno()
	_check(not otra_semana.is_empty() and ObrasVista.previa(m3.estado.obras_en_curso[0], m3).is_empty(), "la foto vale solo para la semana recién cerrada")

	# --- Fase continua de la maqueta ---
	_check(is_equal_approx(ObrasVista.fase_continua({"dias_avanzados": 0, "dias_totales": 100}), 1.0), "fase 1,0 al empezar")
	_check(ObrasVista.fase_continua({"dias_avanzados": 30, "dias_totales": 100}) > ObrasVista.fase_continua({"dias_avanzados": 23, "dias_totales": 100}), "la maqueta avanza con cada semana")
	_check(is_equal_approx(ObrasVista.fase_continua({"dias_avanzados": 100, "dias_totales": 100}), 5.0), "fase 5,0 al terminar")

	await process_frame
	if _fallos == 0:
		print("OBRAS VISIBLES OK")
	quit(1 if _fallos > 0 else 0)
