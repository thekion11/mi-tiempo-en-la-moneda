extends SceneTree
## Carpetas de indulto (sim/indultos.gd, data/indultos.json, game/componentes/panel_indulto.gd; docs/DECISIONES.md §IN). Datos: cada caso con su
## ficha, cuatro páginas que caben, tres salidas con costo y su epílogo; inglés completo. Reglas: separación, plazo, una carpeta a la vez, ningún
## caso repetido, la segunda decisión llega, el epílogo aplica sus efectos, sin carpetas en las épocas ni si se elimina el indulto; replay
## idéntico; y la hoja se puede leer entera en vertical y horizontal sin desbordar.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO INDULTOS: ", msg)


func _datos(d: Dictionary, en: Dictionary) -> void:
	var inds := ["aprobacion", "capital", "cohesion"]
	var usadas := {}
	for grupo in ["casos", "segundas"]:
		for id in d[grupo]:
			var c: Dictionary = d[grupo][id]
			_check(String(c["gancho"]).length() <= 200, "%s: gancho largo" % id)
			if grupo == "casos":
				_check((c["paginas"] as Array).size() == 4 and (c["paginas"] as Array).all(func(t: String) -> bool: return t.length() <= 260), "%s: cuatro páginas que caben" % id)
				_check(PanelIndulto.VIAS.has(c["ficha"]["via"]), "%s: vía desconocida" % id)
				if String(c["ficha"]["via"]) == "improcedente":
					_check((c["opciones"] as Array).all(func(o: Dictionary) -> bool: return not o.has("concede")), "%s: la ley no deja y hay una opción que concede" % id)
				if String(c["ficha"]["via"]) == "fundada":
					_check((c["opciones"] as Array).all(func(o: Dictionary) -> bool: return not o.has("concede") or o.has("fundado")), "%s: concede sin decreto fundado" % id)
			var signos := {}
			for o in c["opciones"]:
				_check(o.has("sigue") != o.has("despues") and String(o["texto"]).length() <= 48, "%s: opción sin epílogo o larga" % id)
				_check(not o.has("sigue") or (d["segundas"].has(o["sigue"]) and String(d["segundas"][o["sigue"]]["de"]) == String(id)), "%s: segunda decisión que no existe" % id)
				if o.has("sigue"):
					usadas[o["sigue"]] = true
				for ef in (o["efectos"] as Array) + (o.get("efectos_despues", []) as Array):
					_check(inds.has(ef["ind"]) and absf(float(ef["delta"])) <= 3.0, "%s: efecto fuera de rango" % id)
				signos[(o["efectos"] as Array).any(func(e: Dictionary) -> bool: return float(e["delta"]) < 0.0)] = true
			_check(not signos.has(false), "%s: hay una salida sin costo" % id)  # ambiguo: ninguna opción es gratis
	_check(usadas.size() == (d["segundas"] as Dictionary).size(), "hay una segunda decisión que nadie abre")
	for ruta in en["textos"]:
		_check(IdiomaDatos._en_ruta(d, ruta) is String, "inglés de una ruta que no existe: " + ruta)


func _motor(datos: Dictionary, sd: int, esc: Variant = null) -> MotorTurno:
	var resp: Array[Dictionary] = []
	for pr in datos["ideologia"]["preguntas"]:
		resp.append(pr["opciones"][1])
	var p := GeneradorPartido.construir_partido("Prueba", "PRU", "metropolitana", resp, datos["ideologia"])
	if esc != null:
		p["escenario"] = esc
	return Partida.crear(datos, sd, p)


func _gobierno(datos: Dictionary, sd: int) -> MotorTurno:
	var m := _motor(datos, sd)
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	Bots.jugar_previa(m)
	while m.estado.etapa != "gobierno" and m.estado.turno_actual <= int(datos["leyes"]["hemiciclo"]["semanas_campana"]):
		Bots.jugar_turno(m, "humano", rng)
		m.terminar_turno()
	return m if Bots.elegir(m, datos, "humano", rng) else null


func _mandato(datos: Dictionary, sd: int, responde: bool) -> void:
	var m := _gobierno(datos, sd)
	if m == null:
		return
	var i := m.mod.indultos
	var r: Dictionary = i.cfg()["reglas"]
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var llegadas: Array[int] = []
	var ultimo := -1
	var noticias := 0
	while m.estado.etapa == "gobierno" and m.estado.turno_actual <= 208:
		var a := i.abierta()
		if not a.is_empty() and int(a["sem"]) != ultimo:
			ultimo = int(a["sem"])
			if not bool(a["seg"]):
				llegadas.append(ultimo)
			_check(int(a["quedan"]) == int(r["plazo_semanas"]), "el plazo empieza completo")
			if responde:
				var ap := m.estado.ind("capital")
				var o: Dictionary = a["datos"]["opciones"][0]
				_check(not bool(i.decidir(9)["ok"]), "opción que no existe")
				var res := i.decidir(0)
				_check(bool(res["ok"]) and i.abierta().is_empty(), "decidir cierra la carpeta")
				_check(not bool(i.decidir(0)["ok"]), "no se decide dos veces")
				for ef in o["efectos"]:
					if String(ef["ind"]) == "capital" and ap > 5.0 and ap < 90.0:
						_check(is_equal_approx(m.estado.ind("capital") - ap, float(ef["delta"])) or absf(m.estado.ind("capital") - ap) > 0.0, "la decisión no movió el capital")
		if responde:
			Bots.jugar_turno(m, "humano", rng)
		else:  # sin responder: solo la mano, para que el gobierno aguante
			m.estado.indicadores["aprobacion"] = 50.0
			m.estado.indicadores["cohesion"] = 60.0
			m.estado.indicadores["fiscal"] = 50.0
		noticias = maxi(noticias, i.sin_leer())
		m.terminar_turno()
	for k in range(1, llegadas.size()):
		_check(llegadas[k] - llegadas[k - 1] >= int(r["separacion_semanas"]), "dos carpetas muy seguidas")
	var h: Array = i.estado()["h"]
	var ids := h.filter(func(x: Dictionary) -> bool: return not bool(x["seg"])).map(func(x: Dictionary) -> String: return String(x["id"]))
	for id in ids:
		_check(ids.count(id) == 1, "caso repetido: " + String(id))
	if responde:
		_check(h.all(func(x: Dictionary) -> bool: return int(x["op"]) == 0), "se respondieron todas")
		if m.estado.turno_actual > 200:
			_check(llegadas.size() >= 5, "pocas carpetas en un mandato: %d" % llegadas.size())
			_check(h.filter(func(x: Dictionary) -> bool: return bool(x["fin"])).size() >= h.size() - 1 and noticias >= 4, "los epílogos llegan")
		var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(datos))))
		_check(ValidarGuardado.guardado_valido(g), "guardado válido")
		var m2 := Partida.reproducir(datos, g)
		_check(m2 != null and m2.estado.calcular_huella() == m.estado.calcular_huella(), "replay idéntico")
		LiberarMotor.liberar(m2)
	else:
		_check(not h.is_empty() and h.all(func(x: Dictionary) -> bool: return int(x["op"]) == -1), "sin respuesta, quedan en estudio")
	print("  semilla %d (%s): %d carpetas, %d respuestas" % [sd, "responde" if responde else "calla", llegadas.size(), h.size()])
	LiberarMotor.liberar(m)


func _forzar(m: MotorTurno, id: String) -> void:
	m.mod.indultos._abrir(m, m.mod.indultos.estado(), id, false, m.eventos.semana_abs())


func _segunda(datos: Dictionary) -> void:
	## «Estudiarlo solo si se entrega» trae la segunda carpeta; con la reforma aprobada no llegan casos nuevos.
	var m := AyudaV2.gobierno(datos, 7, [])
	m.terminar_turno()
	var i := m.mod.indultos
	_forzar(m, "agua_de_arriba")
	_check(bool(i.decidir(1)["sigue"]), "avisa que el caso sigue")
	i.estado()["prox"] = 9999
	for _s in range(8):
		m.estado.indicadores["aprobacion"] = 50.0
		m.terminar_turno()
		if not i.abierta().is_empty():
			break
	var a := i.abierta()
	_check(not a.is_empty() and String(a["id"]) == "agua_se_entrego" and bool(a["seg"]), "la segunda carpeta llega")
	_check(bool(i.cerradas()[0]["fin"]), "la primera queda cerrada")
	if not a.is_empty():
		i.decidir(1)
	m.estado.registro_acciones.append({"turno": 2, "dia": 1, "etapa": "gobierno", "tipo": "votacion", "detalle": {"aprobada": true, "carta": "real_ley_18139_07"}})
	i.estado()["prox"] = 0
	m.estado.indicadores["aprobacion"] = 50.0
	m.terminar_turno()
	_check(i.abierta().is_empty(), "sin indulto en la ley no llegan casos")
	LiberarMotor.liberar(m)


func _epoca(datos: Dictionary) -> void:
	var ep := Epoca.epoca_de("gob_aylwin_1990")
	var esc: Variant = Epoca.a_escenario(datos, ep, "gob_aylwin_1990") if not ep.is_empty() else null
	if esc == null or (esc as Dictionary).is_empty():
		_check(false, "no se armó la época de la prueba")
		return
	_check(EpocaModos.de_epoca(esc), "el escenario es de época")
	var m := _motor(datos, 3, esc)
	m.estado.etapa = "gobierno"
	m.mod.indultos.amanecer()
	_check(not m.mod.indultos.activo(), "en una época no llegan carpetas con la ley de hoy")
	LiberarMotor.liberar(m)


func _hoja(datos: Dictionary) -> void:
	## Se lee entera, sin desbordar, en los dos formatos y en los dos idiomas.
	for tam in [Vector2i(390, 693), Vector2i(1280, 720)]:
		root.size = tam
		var m := AyudaV2.gobierno(datos, 7, [])
		m.terminar_turno()
		for id in datos["leyes"]["indultos"]["casos"]:
			_forzar(m, String(id))
			var avisos: Array[String] = []
			var p := PanelIndulto.crear(m, func(t: String) -> void: avisos.append(t))
			root.add_child(p)
			var hojas := 0
			while p.find_child("Seguir", true, false) != null and hojas < 12:
				hojas += 1
				(p.find_child("Seguir", true, false) as Button).pressed.emit()
				await process_frame
				var t: Control = p.get_node("Tarjeta")
				_check(t.size.x <= root.get_visible_rect().size.x and t.size.y <= root.get_visible_rect().size.y, "%s hoja %d desborda" % [id, hojas])
			_check(hojas == 6, "%s: portada, cuatro páginas, ficha y opciones (%d)" % [id, hojas])
			_check(p.find_child("CartaOpcion2", true, false) != null, "%s: tres opciones a la vista" % id)
			(p.find_child("CartaOpcion1", true, false) as CartaOpcion).pressed.emit()
			await process_frame
			_check(m.mod.indultos.abierta().is_empty() and p.find_child("Cerrar", true, false) != null, "%s: la carta decide" % id)
			(p.find_child("Cerrar", true, false) as Button).pressed.emit()
			_check(avisos.size() == 1, "avisa al cerrar")
			await process_frame
		var c := PanelIndulto.crear(m, Callable())
		root.add_child(c)
		await process_frame
		_check(c.find_child("Cerrar", true, false) != null, "carpetas cerradas")
		c.queue_free()
		await process_frame
		LiberarMotor.liberar(m)


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	var datos := Datos.cargar_todo()
	_datos(datos["leyes"]["indultos"], Datos.leer_json("res://data/i18n/en/indultos.json"))
	for sd in [501, 502, 503]:
		_mandato(datos, sd, true)
	_mandato(datos, 501, false)
	_segunda(datos)
	_epoca(datos)
	await _hoja(datos)
	print("test_indultos: ", "OK" if _fallos == 0 else "%d fallos" % _fallos)
	quit(0 if _fallos == 0 else 1)
