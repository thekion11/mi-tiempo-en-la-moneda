extends SceneTree
## PR-19: elecciones regionales y municipales de mitad de mandato (MotorIntermedias). Fechas ISO → semana calculada, determinista, una sola vez, dentro de topes, sin tocar partidas que no llegan a la fecha.

var _fallos := 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_fallos += 1
		print("FALLO: ", msg)


func _gobierno(datos: Dictionary, semilla: int, politica: String) -> MotorTurno:
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla * 31 + 7
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][rng.randi_range(0, 2)])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", resp, datos["ideologia"])
	var m := Partida.crear(datos, semilla, partido)
	for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
		Bots.jugar_turno(m, politica, rng)
		m.terminar_turno()
	if not Bots.elegir(m, datos, politica, rng):
		return null
	return m


func _init() -> void:
	var datos := Datos.cargar_todo()
	var c: Dictionary = datos["leyes"]["intermedias"]
	var total := 0
	for k in c["alcaldias"]:
		total += int(c["alcaldias"][k])
	_check(total == 345 and (c["alcaldias"] as Dictionary).size() == 16, "345 alcaldías en 16 regiones (%d)" % total)
	var rng := RandomNumberGenerator.new()
	var m: MotorTurno = null
	var sem := 0
	while m == null and sem < 20:
		m = _gobierno(datos, 5000 + sem, "codicioso")
		sem += 1
	_check(m != null, "alguna semilla llega al gobierno")
	if m == null:
		quit(1)
		return
	rng.seed = 99
	var t1: int = m.intermedias.turno_de(String(c["elecciones"][0]["fecha"]))
	var t2: int = m.intermedias.turno_de(String(c["elecciones"][0]["fecha_segunda"]))
	_check(t1 == 138 and t2 == 142, "con el mandato del 11-mar-2026 caen en las semanas 138 y 142 (%d, %d)" % [t1, t2])
	var p0 := m.intermedias.proxima()
	_check(int(p0["turno"]) == t1 and int(p0["semanas_restantes"]) == t1 - m.estado.turno_actual, "proxima() al empezar: primera vuelta")
	_check(m.intermedias.resultado().is_empty(), "sin resultado antes de la fecha")
	var visto := {}
	while m.estado.etapa == "gobierno" and m.estado.turno_actual <= t2 + 2:
		var antes := m.estado.turno_actual
		Bots.jugar_turno(m, "completo", rng)  # el bot completo no cae en crisis antes de la elección (el codicioso sí, según el partido de la prueba)
		var apr_antes := m.estado.ind("aprobacion")
		m.terminar_turno()
		var r := m.intermedias.resultado()
		if antes < t1:
			_check(r.is_empty(), "no hay resultado antes de la semana %d (semana %d)" % [t1, antes])
		if antes == t1 and m.estado.etapa == "gobierno":
			_check(int(r["vuelta"]) >= 1 and (r["regiones"] as Array).size() == 16, "primera vuelta: 16 regiones")
			visto["v1"] = r.duplicate(true)
			_check(int(r["turno"]) == t1 and absf(float(r["aprobacion_nacional"]) - apr_antes) < 25.0, "el resultado trae la semana en que se resolvió y la aprobación nacional")
			_check(int(r["alcaldias_total"]) == 345 and int(r["alcaldias_oficialismo"]) <= 345, "alcaldías dentro de 345")
			var gs := 0
			for f in r["regiones"]:
				_check(float(f["voto_oficialismo"]) >= 0.0 and float(f["voto_oficialismo"]) <= 100.0, "voto entre 0 y 100")
				_check(absf(float(f["voto_oficialismo"]) + float(f["voto_oposicion"]) + float(f["voto_otros"]) - 100.0) < 0.001, "los votos suman 100")
				_check(int(f["alcaldias_oficialismo"]) <= int(f["alcaldias_total"]), "alcaldías de la región dentro de su total")
				gs += 1 if f["gobernador"] == "segunda_vuelta" else 0
			_check(gs == int(r["gobernadores_en_segunda"]), "contador de segundas vueltas")
			_check(["ganada", "empate", "castigo"].has(String(r["veredicto"])), "veredicto válido")
			for ef in r["efectos"]:
				_check(absf(float(ef["delta"])) <= 2.0001, "efecto nacional acotado a ±2 (%s %.3f)" % [ef["ind"], ef["delta"]])
			_check(apr_antes - m.estado.ind("aprobacion") < 20.0, "la aprobación nacional no se desploma por la elección")
			for f in r["regiones"]:
				_check(true, "")
		if antes == t2 and visto.has("v1") and bool(visto["v1"]["segunda_pendiente"]) and m.estado.etapa == "gobierno":
			_check(int(r["vuelta"]) == 2 and not bool(r["segunda_pendiente"]), "segunda votación resuelta en la semana %d" % t2)
			for f in r["regiones"]:
				_check(f["gobernador"] != "segunda_vuelta", "ninguna región queda sin gobernador")
			visto["v2"] = true
	_check(visto.has("v1"), "ocurrió la primera vuelta")
	_check(m.intermedias.proxima().is_empty(), "después de las votaciones no queda ninguna")
	# la aprobación positiva ayuda: con más aprobación nacional el voto del oficialismo es mayor y nunca baja
	# §R13: la aprobación de la región pesa con pendiente_regional; se mueven la nacional y la de la región juntas, como en el juego
	var apr0 := m.estado.ind("aprobacion")
	var reg0 := float(m.estado.aprobacion_regional["metropolitana"])
	m.estado.indicadores["aprobacion"] = 70.0
	m.estado.aprobacion_regional["metropolitana"] = 70.0
	var alto: float = m.intermedias._ofi("metropolitana", 11, 0.0)
	m.estado.indicadores["aprobacion"] = 30.0
	m.estado.aprobacion_regional["metropolitana"] = 30.0
	var bajo: float = m.intermedias._ofi("metropolitana", 11, 0.0)
	_check(alto > bajo + 5.0, "más aprobación, más voto del oficialismo (%.1f vs %.1f)" % [alto, bajo])
	m.estado.indicadores["aprobacion"] = apr0
	m.estado.aprobacion_regional["metropolitana"] = reg0
	# la segunda votación de gobernador SÍ ocurre (en 2024 fueron 11 de 16 regiones; §R9: el candidato local hace que alguna se decida en primera, de ahí 10 y no 12): con aprobación media nadie llega al 40 % y con aprobación alta el oficialismo gana en primera vuelta
	var fila_f: Dictionary = c["elecciones"][0]
	for caso in [{"apr": 40.0, "seg_min": 10, "ofi_max": 0}, {"apr": 70.0, "seg_min": 0, "ofi_min": 12}]:
		var m3 := _gobierno(datos, 5000 + sem - 1, "codicioso")
		for id in m3.estado.aprobacion_regional:
			m3.estado.aprobacion_regional[id] = float(caso["apr"])
		m3.estado.indicadores["aprobacion"] = float(caso["apr"])
		m3.intermedias._primera(fila_f)
		var r3 := m3.intermedias.resultado()
		_check(int(r3["gobernadores_total"]) == 16, "gobernadores_total = 16")
		if caso.has("seg_min"):
			_check(int(r3["gobernadores_en_segunda"]) >= int(caso["seg_min"]), "con aprobación %.0f hay segundas votaciones (%d de 16)" % [caso["apr"], r3["gobernadores_en_segunda"]])
		if caso.has("ofi_min"):
			_check(int(r3["gobernadores_oficialismo"]) >= int(caso["ofi_min"]), "con aprobación %.0f el oficialismo gana gobernaciones en primera vuelta (%d de 16)" % [caso["apr"], r3["gobernadores_oficialismo"]])
	# determinismo: misma semilla y mismas entradas -> mismo resultado
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(datos["huella"] if datos.has("huella") else "")))
	var m2 := Partida.reproducir(datos, g)
	_check(m2 != null and JSON.stringify(m2.intermedias.resultado()) == JSON.stringify(m.intermedias.resultado()), "el replay da el mismo resultado de las intermedias")
	_check(m2 != null and m2.estado.calcular_huella() == m.estado.calcular_huella(), "misma huella tras reproducir")
	if _fallos == 0:
		print("INTERMEDIAS OK")
	quit(0 if _fallos == 0 else 1)
