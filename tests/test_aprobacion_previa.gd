extends SceneTree
## La aprobación se mueve en la etapa previa (r12, docs/DECISIONES.md §R12-aprobacion; nota del dueño del 16-dic-2026: «la aprobacion durante la semana
## previa a las eleciones , las primeras semanas esa tambien deben mover la aprobacion»). Antes, las 9 semanas de la etapa previa dejaban la
## aprobación nacional y regional congelada (ninguna carta, evento ni dinámica la tocaba). Ahora: cada carta de la precampaña sube la
## aprobación en la región de su lista, cada semana la aprobación vuelve un poco hacia la base del partido y la mueve el clima de la
## precampaña (determinista, sin el azar de la partida). Se comprueba también que la campaña, el balotaje y las primeras semanas de gobierno
## siguen moviéndola, que el efecto llega diluido a la elección (no rompe el balance) y que el replay es idéntico.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO APROBACION PREVIA: ", msg)


func _partido(datos: Dictionary) -> Dictionary:
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var p := GeneradorPartido.construir_partido_afiliado("propio", {}, "S", "SSS", "metropolitana", resp, datos["ideologia"], datos["leyes"]["afiliacion"])
	p["previa"] = true
	p["semana_partido"] = true
	return p


func _indice_jugable(m: MotorTurno) -> int:
	## La carta jugable de la mano con más aprobación (la de campaña): con la mano de main (R1) la primera jugable puede no traer
	## aprobación y quedar en el piso, que no mide lo que esta prueba quiere medir.
	var mejor := -1
	var mejor_ap := -INF
	for i in range(m.estado.mano.size()):
		var c: Dictionary = m.estado.mano[i]
		if m.costo_carta(c) > m.estado.pa_actual:
			continue
		var ap := 0.0
		for x in c.get("efectos", []):
			if x["ind"] == "aprobacion":
				ap += float(x.get("campana", x["delta"]))
		if ap > mejor_ap:
			mejor_ap = ap
			mejor = i
	return mejor


func _init() -> void:
	var datos := Datos.cargar_todo()
	var cfg: Dictionary = datos["leyes"]["etapa_previa"].get("aprobacion", {})
	_check(not cfg.is_empty() and float(cfg.get("reversion_semanal", 0.0)) > 0.0 and float(cfg.get("clima_semanal", 0.0)) > 0.0 and float(cfg.get("fraccion_campana", 0.0)) > 0.0,
			"leyes.json › etapa_previa › aprobacion trae reversión, clima y fracción de la campaña")
	# 1) sin jugar cartas, la aprobación de la etapa previa no queda congelada
	var m := Partida.crear(datos, 7, _partido(datos))
	m.mod.previa.inscribir_todas()
	var serie: Array[float] = [m.estado.ind("aprobacion")]
	var base := m.estado.ind("aprobacion")
	var motivo_clima := false
	while m.estado.etapa == "previa":
		m.terminar_turno()
		serie.append(m.estado.ind("aprobacion"))
		for f in m.motivos_semana():
			motivo_clima = motivo_clima or String(f["causa"]) == String(cfg.get("texto_clima", "?"))
	var distintos := {}
	var enteros := {}
	for v in serie:
		distintos[snappedf(v, 0.01)] = true
		enteros[roundi(v)] = true
	_check(serie.size() >= 9, "la etapa previa dura al menos 9 semanas (%d)" % serie.size())
	_check(distintos.size() >= serie.size() - 2, "la aprobación cambia semana a semana en la etapa previa: %s" % str(serie))
	_check(enteros.size() >= 2, "el número de la cabecera (entero) cambia al menos una vez en la etapa previa: %s" % str(serie))
	_check(motivo_clima, "el cambio se explica en «¿Por qué pasó esto?» con el clima de la precampaña")
	var mx := 0.0
	for v in serie.slice(0, serie.size() - 1):  # el último valor ya es la 1ª semana de campaña (con sus eventos)
		mx = maxf(mx, absf(v - base))
	_check(mx <= 2.0 * float(cfg.get("clima_semanal", 0.0)) / float(cfg.get("reversion_semanal", 1.0)) + 0.01, "sin cartas la aprobación oscila cerca de la base del partido (máx. %.2f)" % mx)
	m.cerrar()
	# 2) una carta de la etapa previa sube la aprobación en la región de su lista (y algo la nacional), y se diluye en las semanas siguientes
	var m2 := Partida.crear(datos, 11, _partido(datos))
	m2.terminar_turno()  # fuera de la semana del partido
	var idx := _indice_jugable(m2)
	_check(idx >= 0, "hay una carta jugable en la etapa previa")
	if idx >= 0:
		var r0 := float(m2.estado.aprobacion_regional["biobio"])
		var n0 := m2.estado.ind("aprobacion")
		var r := m2.jugar_carta(idx, "", "biobio")
		var r1 := float(m2.estado.aprobacion_regional["biobio"])
		_check(bool(r.get("ok", false)) and bool(r.get("previa", false)), "la carta se juega como preparación de la lista")
		_check(r1 > r0 + 0.2 and m2.estado.ind("aprobacion") > n0, "la carta sube la aprobación en el Biobío (%.2f → %.2f) y la nacional (%.2f → %.2f)" % [r0, r1, n0, m2.estado.ind("aprobacion")])
		_check(absf(float(r.get("apr_region", 0.0)) - (r1 - r0)) < 0.001 and float(r.get("delta_aprobacion", 0.0)) > 0.0, "el resultado informa lo que subió (región y país) para el aviso de la pantalla")
		var ganado := r1 - float(m2.estado.aprobacion_base["biobio"])
		m2.terminar_turno()
		var tras := float(m2.estado.aprobacion_regional["biobio"]) - float(m2.estado.aprobacion_base["biobio"])
		_check(tras < ganado, "la semana siguiente lo ganado se diluye hacia la base (%.2f → %.2f)" % [ganado, tras])
	# 3) a la elección llega muy diluido: la etapa previa no decide la elección (balance)
	var m3 := Partida.crear(datos, 11, _partido(datos))
	var m4 := Partida.crear(datos, 11, _partido(datos))
	while m3.estado.etapa == "previa":
		var j := _indice_jugable(m3)
		while j >= 0 and m3.estado.etapa == "previa":
			m3.jugar_carta(j, "", "metropolitana")
			j = _indice_jugable(m3)
		m3.terminar_turno()
	Bots.jugar_previa(m4)
	_check(m3.estado.etapa == "campana" and m4.estado.etapa == "campana", "ambas llegan a la campaña")
	var sem := int(datos["leyes"]["hemiciclo"]["semanas_campana"])
	while not m3.estado.eleccion_pendiente(sem):
		m3.terminar_turno()
		m4.terminar_turno()
	var dif := absf(m3.estado.ind("aprobacion") - m4.estado.ind("aprobacion"))
	_check(dif < 1.0, "jugar todas las semanas de la etapa previa cambia poco la aprobación al votar (%.2f puntos)" % dif)
	# 4) replay idéntico (las cartas y el clima de la etapa previa se reproducen igual)
	var g := m3.estado.exportar_guardado()
	var rep := Partida.reproducir(datos, JSON.parse_string(JSON.stringify(g)))
	_check(rep != null and rep.estado.calcular_huella() == m3.estado.calcular_huella(), "replay idéntico con la aprobación de la etapa previa")
	# 5) la campaña y el balotaje la siguen moviendo cada semana (sin cartas: reversión y eventos), y el gobierno desde su primera semana
	var camp: Array[float] = []
	var m5 := Partida.crear(datos, 10, _partido(datos))
	Bots.jugar_previa(m5)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	while not m5.estado.eleccion_pendiente(sem):
		Bots.jugar_turno(m5, "codicioso", rng)
		m5.terminar_turno()
		camp.append(m5.estado.ind("aprobacion"))
	var cambios := 0
	for i in range(1, camp.size()):
		cambios += 1 if absf(camp[i] - camp[i - 1]) > 0.05 else 0
	_check(cambios >= camp.size() - 2, "en la campaña la aprobación se mueve semana a semana (incluida la última antes de votar): %s" % str(camp))
	if Bots.elegir(m5, datos, "codicioso", rng):
		var gob: Array[float] = [m5.estado.ind("aprobacion")]
		for _i in 4:
			m5.terminar_turno()
			gob.append(m5.estado.ind("aprobacion"))
		var mov := 0
		for i in range(1, gob.size()):
			mov += 1 if absf(gob[i] - gob[i - 1]) > 0.05 else 0
		_check(mov == gob.size() - 1, "las primeras semanas de gobierno mueven la aprobación: %s" % str(gob))
	# 6) el telón de fin de semana no dice «= 0» cuando la aprobación se movió menos de un punto
	_check(TelonSemana.texto_delta(45.0, 45.4).ends_with("0,4") and TelonSemana.texto_delta(45.4, 45.0).ends_with("0,4") and TelonSemana.texto_delta(45.4, 45.0) != TelonSemana.texto_delta(45.0, 45.4),
			"el telón muestra +0,4 / −0,4 en vez de «= 0» (%s, %s)" % [TelonSemana.texto_delta(45.0, 45.4), TelonSemana.texto_delta(45.4, 45.0)])
	_check(TelonSemana.texto_delta(45.0, 45.01) == "=" and TelonSemana.texto_delta(44.0, 46.0) == "+2", "sin cambio real dice «=» y con cambio entero, el entero")
	for x in [m2, m3, m4, m5]:
		x.cerrar()
	if rep != null:
		rep.cerrar()
	print("test_aprobacion_previa: ", "OK" if _fallos == 0 else "%d FALLOS" % _fallos)
	quit(1 if _fallos > 0 else 0)
