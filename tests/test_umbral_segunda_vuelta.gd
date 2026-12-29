extends SceneTree
## Repaso conjunto 2, I-G2: la segunda vuelta se gana con más del 50 % de los votos en toda dificultad, y lo que el juego dice
## (aviso tras la primera vuelta, encuesta, consejo del spot) coincide con lo que decide (resolver_eleccion). Antes, el aviso, la
## encuesta y el consejo usaban el umbral de la primera vuelta (47, 52 o 54,2 % según la dificultad) y la decisión usaba 50.

const DIFICULTADES := ["facil", "normal", "dificil"]

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _partido(datos: Dictionary) -> Dictionary:
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	return GeneradorPartido.construir_partido("V", "VVV", "metropolitana", resp, datos["ideologia"])


func _motor(datos: Dictionary, semilla: int, dif: String) -> MotorTurno:
	var m := Partida.crear(datos, semilla, _partido(datos))
	m.estado.partido["dificultad"] = dif
	return m


func _a_segunda_vuelta(m: MotorTurno) -> void:
	m.estado.ronda_electoral = 2  # semanas de la segunda vuelta (la etapa sigue siendo «campana»)
	m.estado.turno_actual = int(m.catalogo_leyes["hemiciclo"]["semanas_campana"]) + 1


func _textos(raiz: Node) -> Array[String]:
	var r: Array[String] = []
	for n in raiz.find_children("*", "Label", true, false):
		r.append((n as Label).text)
	return r


func _correr() -> void:
	var datos := Datos.cargar_todo()
	var h: Dictionary = datos["leyes"]["hemiciclo"]
	var u2 := float(h["umbral_victoria_balotaje"])
	_check(is_equal_approx(u2, 50.0), "la segunda vuelta se decide con mayoría absoluta (50), no %s" % u2)
	var umbral_script := "res://sim/umbral_eleccion.gd"
	_check(ResourceLoader.exists(umbral_script), "hay una sola función para el umbral de cada vuelta (sim/umbral_eleccion.gd)")
	var U: Script = load(umbral_script) if ResourceLoader.exists(umbral_script) else null
	for dif in DIFICULTADES:
		var u1 := float(h["umbral_victoria_presidencial"]) + float(datos["leyes"]["dificultad"]["niveles"][dif]["umbral_delta"])
		var m := _motor(datos, 7, dif)
		if U != null:
			_check(is_equal_approx(float(U.call("de_ronda", m, 1)), u1), "%s: 1.ª vuelta, umbral del juego %s" % [dif, u1])
			_check(is_equal_approx(float(U.call("de_ronda", m, 2)), u2), "%s: 2.ª vuelta, 50 sin ajuste por dificultad" % dif)
			_check(not bool(U.call("gana", m, 50.0, 2)) and bool(U.call("gana", m, 50.05, 2)), "%s: 2.ª vuelta, gana con más del 50 %% (un 50 exacto no es mayoría)" % dif)
		# 1) el aviso de la noche de la primera vuelta dice lo que se va a exigir: más del 50 %
		var res := {"electo": false, "balotaje": true, "ronda": 1, "voto_final": 44.0, "umbral": u1}
		var p: Control = PantallaEleccion.crear(m, datos["regiones"], m.estado.aprobacion_regional.duplicate(), res, func() -> void: pass)
		root.add_child(p)
		await process_frame
		var aviso := ""
		for t in _textos(p):
			if t.contains("segunda vuelta necesitas"):
				aviso = t
		_check(aviso != "", "%s: hay aviso de segunda vuelta" % dif)
		_check(aviso.contains("%.0f %%" % u2), "%s: el aviso pide %.0f %% («%s»)" % [dif, u2, aviso])
		_check(dif == "normal" and absf(u1 - u2) < 0.5 or not aviso.contains("%.0f %%" % u1), "%s: el aviso no repite el umbral de la 1.ª vuelta (%.0f %%)" % [dif, u1])
		p.queue_free()
		# 2) la encuesta de las semanas de la segunda vuelta trae ese mismo umbral
		_a_segunda_vuelta(m)
		Encuestas.registrar(m)
		var q: Dictionary = m.estado.encuestas.back()
		_check(q["umbral"] != null and is_equal_approx(float(q["umbral"]), u2), "%s: la encuesta de 2.ª vuelta dice umbral %s (dice %s)" % [dif, u2, q["umbral"]])
		# 3) el consejo del spot («detrás» o «adelante») se mide contra 50, no contra el umbral de la primera vuelta
		for caso in [[48.5, "detras"], [50.0, "detras"], [51.0, "adelante"]]:
			q["intencion"] = float(caso[0])
			var sit := String(m.mod.campana.momento()["situacion"])
			_check(sit == String(caso[1]), "%s: con %s %% en 2.ª vuelta el momento es «%s» (dice «%s»)" % [dif, caso[0], caso[1], sit])
	# 4) lo que se decide: en 2.ª vuelta el umbral es 50 en toda dificultad y gana solo quien pasa de 50
	var vistos := 0
	for dif in DIFICULTADES:
		for s in range(12):
			var m := _motor(datos, 100 + s, dif)
			_a_segunda_vuelta(m)
			m.estado.turno_actual = int(h["semanas_campana"]) + int(h["semanas_balotaje"]) + 1
			m.estado.indicadores["aprobacion"] = 46.0 + float(s) * 0.7
			var r := m.mandato.resolver_eleccion()
			_check(bool(r["ok"]), "%s/%d: la segunda vuelta se vota" % [dif, s])
			_check(is_equal_approx(float(r["umbral"]), u2), "%s/%d: decide con %s (usó %s)" % [dif, s, u2, r["umbral"]])
			_check(bool(r["electo"]) == (float(r["voto_final"]) > u2), "%s/%d: %s %% %s" % [dif, s, r["voto_final"], "gana" if r["electo"] else "pierde"])
			_check(not bool(r["balotaje"]), "%s/%d: no hay tercera vuelta" % [dif, s])
			vistos += 1
	_check(vistos == 36, "se resolvieron 36 segundas vueltas")
	# 5) la pantalla final de quien pierde la segunda vuelta en fácil con 48 % no dice «bajo el umbral de 47 %»
	var mf := AyudaV2.gobierno(datos, 11)
	mf.estado.partido["dificultad"] = "facil"
	mf.estado.etapa = "derrota_electoral"
	mf.estado.ronda_electoral = 2
	mf.estado.ultima_eleccion = {"ronda": 2, "umbral": u2, "voto_final": 48.0}
	mf.estado.resultado_final = {"motivo": "derrota_electoral", "voto_final": 48.0, "puntaje": 0}
	var f := PantallaFin.new()
	f.motor = mf
	f.datos = datos
	root.add_child(f)
	await process_frame
	var linea := ""
	for t in _textos(f):
		if t.contains("bajo el umbral de"):
			linea = t
	_check(linea.contains("bajo el umbral de %.0f %%" % u2), "pantalla final de la 2.ª vuelta en fácil: «%s»" % linea)
	f.queue_free()
	print("test_umbral_segunda_vuelta: %s (%d fallos)" % ["OK" if _fallos == 0 else "FALLÓ", _fallos])
	quit(1 if _fallos > 0 else 0)
