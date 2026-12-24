extends SceneTree
## §CR: redes sociales. Muro semanal ficticio y estable (misma semilla y semana: mismas publicaciones; no cambia a mitad de semana ni al
## reproducir el guardado), una interacción por semana con efecto pequeño y riesgo, sin consumir el azar de la partida, y replay idéntico.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO REDES: ", msg)


func _partida(datos: Dictionary, semilla: int) -> MotorTurno:
	var resp: Array[Dictionary] = []
	for pr in datos["ideologia"]["preguntas"]:
		resp.append(pr["opciones"][1])
	var m := Partida.crear(datos, semilla, GeneradorPartido.construir_partido("Redes", "RED", "metropolitana", resp, datos["ideologia"]))
	return m


func _init() -> void:
	var datos := Datos.cargar_todo()
	var cfg: Dictionary = datos["leyes"]["redes"]
	var tipos := {}
	for a in cfg["autores"]:
		tipos[String(a["tipo"])] = true
		_check(String(a["usuario"]).begins_with("@"), "el usuario de %s empieza con @" % a["nombre"])
	var tonos := {}
	for p in cfg["plantillas"]:
		tonos[String(p["tono"])] = true
		for t in p["autores"]:
			_check(tipos.has(String(t)), "la plantilla %s pide un tipo de autor que existe (%s)" % [p["id"], t])
		_check(String(p["texto"]).contains("{evento}") == bool(p.get("cuando", {}).get("evento", false)), "%s usa {evento} solo si su condición lo pide" % p["id"])
		for k in ["ministro", "region"]:  # variantes de R1-contenido
			_check(String(p["texto"]).contains("{%s}" % k) == bool(p.get("cuando", {}).get(k, false)), "%s usa {%s} solo si su condición lo pide" % [p["id"], k])
	for r in cfg["respuestas"]:
		for t in r["efectos"]:
			_check(tonos.has(String(t)), "la respuesta %s cubre un tono que existe (%s)" % [r["id"], t])
	for t in tonos:
		_check((cfg["respuestas"] as Array).any(func(r: Dictionary) -> bool: return (r["efectos"] as Dictionary).has(t)), "toda publicación de tono «%s» tiene al menos una respuesta" % t)
	for lista in [cfg["respuestas"], cfg["publicar"]]:
		for a in lista:
			_check(float(a["riesgo"]) > 0.0 and float(a["riesgo"]) < 1.0 and not (a["mal"] as Array).is_empty(), "%s tiene riesgo y consecuencia si sale mal" % a["id"])
	# 1) Muro: tamaño, sin autores repetidos, estable y distinto entre semanas.
	var m := _partida(datos, 71)
	var muro := m.redes.muro()
	_check(muro.size() == int(cfg["publicaciones_por_semana"]), "el muro trae %d publicaciones (%d)" % [int(cfg["publicaciones_por_semana"]), muro.size()])
	var usuarios := {}
	for p in muro:
		usuarios[String(p["usuario"])] = true
		_check(not String(p["texto"]).contains("{"), "el texto no deja marcas sin reemplazar: %s" % p["texto"])
	_check(usuarios.size() == muro.size(), "no se repite el autor dentro de la semana")
	var estado_azar := m.rng.state
	_check(str(m.redes.muro()) == str(muro) and m.rng.state == estado_azar, "el muro es el mismo al volver a mirarlo y no consume el azar de la partida")
	var m2 := _partida(datos, 71)
	_check(str(m2.redes.muro()) == str(muro), "misma semilla y semana: mismo muro")
	m2.cerrar()
	# 2) Una interacción: aplica lo anunciado (o su versión «salió mal»), marca la publicación y gasta el cupo de la semana.
	var post: Dictionary = muro[0]
	var accion := ""
	for r in cfg["respuestas"]:
		if (r["efectos"] as Dictionary).has(String(post["tono"])):
			accion = String(r["id"])
			break
	var antes := m.estado.indicadores.duplicate()
	_check(not bool(m.redes.interactuar(0, "no_existe")["ok"]) and not bool(m.redes.interactuar(99, accion)["ok"]) and m.redes.restantes() == int(cfg["max_interacciones_semana"]), "una acción o una publicación inválida se rechaza sin gastar el cupo")
	var r1 := m.redes.interactuar(0, accion)
	_check(bool(r1["ok"]), "responder a la primera publicación funciona (%s)" % str(r1.get("razon", "")))
	var movio := false
	for ef in r1["efectos"]:
		movio = movio or not is_equal_approx(float(m.estado.indicadores[ef["ind"]]), float(antes[ef["ind"]]))
	_check(movio, "la interacción movió lo que dice su efecto")
	_check(bool(m.redes.muro()[0]["respondida"]) and str(m.redes.muro().map(func(p: Dictionary) -> String: return String(p["texto"]))) == str(muro.map(func(p: Dictionary) -> String: return String(p["texto"]))), "el muro no cambia tras interactuar; solo marca la publicación respondida")
	_check(m.redes.restantes() == 0 and String(m.redes.interactuar(-1, "logro").get("razon", "")) == "redes_tope_semana", "el cupo de la semana se agota")
	_check(m.rng.state == estado_azar, "interactuar tampoco consume el azar de la partida")
	# 3) Semana siguiente: cupo nuevo, muro nuevo; publicar algo propio.
	m.terminar_turno()
	_check(m.redes.restantes() == int(cfg["max_interacciones_semana"]) and str(m.redes.muro()) != str(muro), "la semana siguiente trae cupo y muro nuevos")
	_check(bool(m.redes.interactuar(-1, "equipo")["ok"]), "publicar algo propio funciona")
	# 4) Replay: el guardado reproduce las dos interacciones y da el mismo estado.
	var huella := m.estado.calcular_huella()
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(datos))))
	_check((g["entradas"] as Array).filter(func(x: Dictionary) -> bool: return String(x["tipo"]) == "red").size() == 2, "las dos interacciones están en el guardado")
	var re := Partida.reproducir(datos, g)
	_check(re != null and re.estado.calcular_huella() == huella, "el replay da el mismo estado")
	if re != null:
		re.cerrar()
	# 5) El riesgo existe: en muchas semanas alguna interacción sale mal y otras bien.
	var mal := 0
	var bien := 0
	for _i in range(40):
		m.terminar_turno()
		if not MotorTurno.ETAPAS_JUEGO.has(m.estado.etapa) or m.redes.restantes() == 0:
			break
		var r2 := m.redes.interactuar(-1, "cercania")
		if bool(r2.get("ok", false)):
			if bool(r2["salio_mal"]):
				mal += 1
			else:
				bien += 1
	_check(bien > 0, "publicar suele salir bien (%d bien, %d mal)" % [bien, mal])
	# 6) Pantalla: el muro se arma, sus botones son tocables y al responder cambia el cupo y llega el aviso.
	var m3 := _partida(datos, 71)
	var avisos: Array[String] = []
	var panel := PanelRedes.crear(m3, func(t: String) -> void: avisos.append(t))
	root.add_child(panel)
	var botones := panel.find_children("", "Button", true, false)
	_check(botones.size() >= 3 + (cfg["publicar"] as Array).size(), "el panel trae respuestas para cada publicación y las opciones de publicar (%d botones)" % botones.size())
	for b in botones:
		_check((b as Button).custom_minimum_size.y >= 44.0 and (b as Button).text.contains("riesgo"), "cada botón mide al menos 44 px y dice su riesgo")
	(botones[0] as Button).pressed.emit()
	_check(avisos.size() == 1 and (avisos[0].begins_with("Funcionó") or avisos[0].begins_with("Salió mal")) and RegEx.create_from_string("\\d\\.\\d").search(avisos[0]) == null, "al responder llega el aviso con lo que pasó, con coma decimal: %s" % str(avisos))
	_check(m3.redes.restantes() == 0 and panel.find_children("", "Button", true, false).filter(func(b: Node) -> bool: return not b.is_queued_for_deletion()).is_empty(), "gastado el cupo, el panel ya no ofrece botones")
	panel.queue_free()
	m3.cerrar()
	m.cerrar()
	print("REDES: %s (%d bien, %d mal)" % ["OK" if _fallos == 0 else "%d fallos" % _fallos, bien, mal])
	quit(1 if _fallos > 0 else 0)
