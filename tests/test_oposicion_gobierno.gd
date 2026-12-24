extends SceneTree
## Oposición que actúa cuando gobiernas (sim/oposicion_gobierno.gd, sim/oposicion_blanco.gd, data/oposicion_gobierno.json; dueño,
## 23-dic-2026: «Las cinco, en orden»). Datos: textos completos, inglés con las mismas marcas. Juego: en cada gobierno hay jugadas, espaciadas
## y sin marcas sin llenar; el blanco es verdad (el área olvidada no tiene cartas, el ministerio existe); respetan los escaños que exige la
## Constitución; tu respuesta cambia los votos del proyecto; el informe, el acuerdo y la acusación se resuelven; replay idéntico; y las
## semanas sin jugada no hacen nada.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO OPOSICIÓN: ", msg)


func _datos(d: Dictionary, en: Dictionary, elenco: Dictionary) -> void:
	var ids: Array = (elenco["personajes"] as Array).map(func(p: Dictionary) -> String: return String(p["id"]))
	for id in d["acciones"]:
		var a: Dictionary = d["acciones"][id]
		_check(ids.has(a["lider"]), "%s: líder fuera del elenco" % id)
		_check((a["opciones"] as Dictionary).size() == 3 and (a["linea"] as Array).size() >= 3 and (a["descripcion"] as Array).size() >= 2, "%s: 3 opciones y variantes de texto" % id)
		for o in a["opciones"].values():
			_check(String(o["texto"]).length() <= 60 and not (o["efectos"] as Array).is_empty(), "%s: opción larga o sin efecto" % id)
	var marcas := RegEx.create_from_string("\\{[a-z]+\\}")
	for ruta in en["textos"]:
		var o: Variant = IdiomaDatos._en_ruta(d, ruta)
		_check(o is String, "inglés de una ruta que no existe: " + ruta)
		if o is String:
			var a := marcas.search_all(String(o)).map(func(x: RegExMatch) -> String: return x.get_string())
			var b := marcas.search_all(String(en["textos"][ruta])).map(func(x: RegExMatch) -> String: return x.get_string())
			a.sort()
			b.sort()
			_check(a == b, "marcas distintas en " + ruta)


func _motor(datos: Dictionary, sd: int) -> MotorTurno:
	var resp: Array[Dictionary] = []
	for pr in datos["ideologia"]["preguntas"]:
		resp.append(pr["opciones"][1])
	return Partida.crear(datos, sd, GeneradorPartido.construir_partido("Prueba", "PRU", "metropolitana", resp, datos["ideologia"]))


func _hoja(m: MotorTurno, ev: Dictionary, sd: int) -> void:
	for t in [ev["titulo"], ev["descripcion"], String(ev.get("linea", "x"))] + (ev.get("opciones", []) as Array).map(func(o: Dictionary) -> String: return String(o["texto"])):
		_check(String(t) != "" and not String(t).contains("{") and not String(t).contains("«»") and not String(t).contains("Ministerio"), "semilla %d: texto con marcas o vacío: %s" % [sd, t])
	var act: Dictionary = m.mod.opos_gob.estado()["act"]
	if not ev.has("opciones"):
		return
	_check(String(act["id"]) == String(ev["id"]), "la hoja es la jugada abierta")
	var cam := m.legal.composicion(m.estado, true)
	var a: Dictionary = m.mod.opos_gob.cfg()["acciones"][act["a"]]
	if a.has("camara"):
		_check(int(cam["oposicion"]) * int(a["camara"][1]) >= int(cam["total"]) * int(a["camara"][0]), "%s sin los escaños que exige la Constitución" % act["a"])
	if String(act["slot"]) != "":
		_check(m.gabinete.tiene_ministerio(String(act["slot"])), "ministerio que no existe")
		if int(act["motivo"]) >= 0 and String(m.mod.opos_gob.cfg()["motivos"][int(act["motivo"])]["id"]) == "olvido":
			var vistas := OposicionBlanco.categorias(m)
			var cats: Dictionary = m.mod.opos_gob.cfg()["motivos"][int(act["motivo"])]["categorias"]
			_check(cats.keys().any(func(k: String) -> bool: return cats[k] == act["slot"] and not vistas.has(k)), "dice que olvidaste un área en la que sí jugaste")


func _partida(datos: Dictionary, sd: int, politica: String, vistos: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var m := _motor(datos, sd)
	var semanas: Array[int] = []
	var gob := 0
	for _t in range(230):
		Bots.jugar_turno(m, politica, rng)  # deciden también las jugadas de la oposición, como cualquier evento
		for ev in m.ultimos_eventos:
			if String(ev["id"]).begins_with(OposicionGobierno.PREFIJO) and ev.has("opciones"):
				vistos[ev["oposicion"]["accion"]] = int(vistos.get(ev["oposicion"]["accion"], 0)) + 1
		m.terminar_turno()
		if m.estado.etapa == "gobierno":
			gob += 1
		for ev in m.ultimos_eventos:
			if String(ev["id"]).begins_with(OposicionGobierno.PREFIJO) and m.estado.etapa == "gobierno":
				_hoja(m, ev, sd)
				if ev.has("opciones"):
					semanas.append(m.eventos.semana_abs())
				else:
					vistos["res:" + String(m.mod.opos_gob.estado()["h"][-1]["op"])] = true
		if m.estado.etapa == "campana" and m.estado.eleccion_pendiente(int(datos["leyes"]["hemiciclo"]["semanas_campana"])) and not Bots.elegir(m, datos, politica, rng) and m.estado.etapa != "campana":
			break
		if not m.estado.etapa in ["previa", "campana", "gobierno"]:
			break
	for i in range(1, semanas.size()):
		_check(semanas[i] - semanas[i - 1] >= 6, "semilla %d: dos jugadas con %d semanas" % [sd, semanas[i] - semanas[i - 1]])
	if gob > 60:
		_check(semanas.size() >= gob / 34 and semanas.size() <= gob / 7, "semilla %d: %d jugadas en %d semanas" % [sd, semanas.size(), gob])
	print("semilla %d %s: %d jugadas en %d semanas, aprobación %.0f, fuerza %.0f, relación %.0f" % [sd, politica, semanas.size(), gob, m.estado.ind("aprobacion"), m.mod.opos_gob.fuerza(), SectoresCadena.relacion(m, "oposicion")])
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(datos))))
	_check(ValidarGuardado.guardado_valido(g), "guardado válido")
	var b := Partida.reproducir(datos, g)
	_check(b != null and b.estado.calcular_huella() == m.estado.calcular_huella(), "semilla %d: replay idéntico" % sd)
	LiberarMotor.liberar(b)
	LiberarMotor.liberar(m)


func _en_gobierno(datos: Dictionary, sd: int) -> MotorTurno:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var m := _motor(datos, sd)
	while m.estado.etapa != "gobierno" or m.estado.turno_actual < 30:
		Bots.jugar_turno(m, "humano", rng)
		m.terminar_turno()
		if m.estado.etapa == "campana" and m.estado.eleccion_pendiente(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.elegir(m, datos, "humano", rng)
	return m


func _abrir(m: MotorTurno, x: Dictionary) -> Dictionary:
	var og := m.mod.opos_gob
	og.estado()["act"] = {}
	var y := {"a": "", "slot": "min_salud", "motivo": 5, "area": "salud", "carta": "", "n": 0}
	y.merge(x, true)
	return og._abrir(m, og.estado(), y, m.eventos.semana_abs())


func _reglas(datos: Dictionary) -> void:
	## Efecto de cada respuesta, con la jugada puesta a mano.
	var m := _en_gobierno(datos, 77)
	var og := m.mod.opos_gob
	_check(og.activo() and not og.vista().is_empty(), "activa en gobierno, con su resumen")
	m.estado.agenda.clear()
	m.estado.proyectos_ley.clear()
	var carta := ""
	for c in m.catalogo_cartas:
		if c["requisitos"].get("ley") != null and bool(m.legal.tipo(String(c["requisitos"]["ley"])).get("requiere_votacion", true)):
			carta = String(c["id"])
			break
	m.estado.indicadores["capital"] = 90.0
	m.agenda.abrir(m._cartas_por_id[carta], 1.0, "", "simple", false)
	var p := m.mod.bancadas.proyecto(carta)
	var ev := _abrir(m, {"a": "alternativa", "carta": carta})
	_check(String(ev["descripcion"]).contains(String(m._cartas_por_id[carta]["titulo"])), "nombra tu proyecto")
	var previos := int(p["neg"]["camara"])
	_check(previos < 0, "el proyecto rival le quita votos al tuyo")
	var r := m.eventos.decidir(String(ev["id"]), 0)
	_check(bool(r["ok"]) and int(p["neg"]["camara"]) > previos and is_equal_approx(float(p["escala"]), 0.85), "sumar su propuesta: más votos y menos efecto")
	_check(not og.reaccion(String(ev["id"]), 0).is_empty() and og.reaccion(String(ev["id"]), 1).is_empty(), "responde quien encabezó")
	_check(not bool(m.eventos.decidir(String(ev["id"]), 0)["ok"]), "no se responde dos veces")
	ev = _abrir(m, {"a": "bloqueo", "n": 1})
	previos = int(p["neg"]["camara"])
	_check(previos < 0, "el frente común quita votos apenas se anuncia")
	_check(int(og.estado()["frente"]["hasta"]) > m.eventos.semana_abs(), "y sigue por unas semanas")
	m.eventos.decidir(String(ev["id"]), 0)
	_check(int(p["neg"]["camara"]) > previos and not og.estado().has("frente"), "la mesa recupera votos y termina el frente")
	var f0 := og.fuerza()
	m.estado.indicadores["aprobacion"] = 5.0
	_check(og.fuerza() > f0, "con menos aprobación la oposición es más fuerte")
	var s := og.estado()
	ev = _abrir(m, {"a": "acusacion"})
	var antes := m.gabinete.de_ministerio("min_salud")
	r = m.eventos.decidir(String(ev["id"]), 2)
	_check(m.gabinete.de_ministerio("min_salud") != antes and m.gabinete.tiene_ministerio("min_salud") and not (r["renuncia"] as Dictionary).is_empty(), "pedir el cargo: hay reemplazo")
	s["seg"] = []
	ev = _abrir(m, {"a": "acusacion"})
	m.eventos.decidir(String(ev["id"]), 0)
	s["seg"][0]["sem"] = m.eventos.semana_abs()
	var evs := og.eventos_semana([])
	_check(evs.size() == 1 and String(evs[0]["votacion"]["modo"]) == "acusacion" and int(evs[0]["votacion"]["voto"]["min_camara"]) > 0, "la acusación se vota en el Congreso")
	s["act"] = {}
	s["seg"] = []
	ev = _abrir(m, {"a": "acuerdo"})
	m.eventos.decidir(String(ev["id"]), 0)
	s["seg"][0]["sem"] = m.eventos.semana_abs()
	evs = og.eventos_semana([])
	_check(evs.size() == 1 and String(s["h"][-1]["op"]) == "compromiso_mal", "acuerdo sin cumplir: te lo cobran")
	ev = _abrir(m, {"a": "interpelacion"})
	var ap := m.estado.ind("aprobacion")
	s["act"]["sem"] = m.eventos.semana_abs() - 3
	og.eventos_semana([])
	_check((s["act"] as Dictionary).is_empty() and m.estado.ind("aprobacion") < ap, "sin respuesta: la aprovechan")
	s["prox"] = m.eventos.semana_abs() + 5
	s["seg"] = []
	var h := m.estado.calcular_huella()
	_check(og.eventos_semana([]).is_empty() and m.estado.calcular_huella() == h, "una semana sin jugada no cambia nada")
	var t0 := Time.get_ticks_usec()
	for _i in range(1000):
		og.eventos_semana([])
	print("semana sin jugada: %.2f us" % (float(Time.get_ticks_usec() - t0) / 1000.0))
	LiberarMotor.liberar(m)


func _init() -> void:
	var datos := Datos.cargar_todo()
	_datos(datos["leyes"]["oposicion_gobierno"], Datos.leer_json("res://data/i18n/en/oposicion_gobierno.json"), datos["elenco_ampliado"])
	_reglas(datos)
	var vistos := {}
	for x in [[41, "humano"], [42, "humano"], [77, "azar"], [78, "humano"], [12, "azar"]]:
		_partida(datos, int(x[0]), String(x[1]), vistos)
	print("jugadas vistas: ", vistos)
	_check(vistos.size() >= 6, "salen jugadas y resultados distintos (%d)" % vistos.size())
	print("test_oposicion_gobierno: ", "OK" if _fallos == 0 else "%d fallos" % _fallos)
	quit(1 if _fallos > 0 else 0)
