extends SceneTree
## §CX: el mundo. 193 Estados Miembros de la ONU con relación ilustrativa; visitas de Estado como misiones con objetivo, costo, espera,
## probabilidad según la relación, azar propio, solo lectura al mirar y replay idéntico.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO MUNDO: ", msg)


func _resp(datos: Dictionary) -> Array[Dictionary]:
	var resp: Array[Dictionary] = []
	for pr in datos["ideologia"]["preguntas"]:
		resp.append(pr["opciones"][1])
	return resp


func _gobierno_real(datos: Dictionary, semilla: int) -> MotorTurno:
	## Partida de verdad hasta el gobierno: campaña jugada por el bot codicioso; si pierde, prueba la semilla siguiente.
	for sd in range(semilla, semilla + 20):
		var rng := RandomNumberGenerator.new()
		rng.seed = sd
		var resp: Array[Dictionary] = []
		for pr in datos["ideologia"]["preguntas"]:
			resp.append(pr["opciones"][1])
		var m := Partida.crear(datos, sd, GeneradorPartido.construir_partido("Mundo", "MUN", "metropolitana", resp, datos["ideologia"]))
		for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(m, "codicioso", rng)
			m.terminar_turno()
		if Bots.elegir(m, datos, "codicioso", rng) and m.estado.etapa == "gobierno":
			return m
		LiberarMotor.liberar(m)
	return null


func _init() -> void:
	var datos := Datos.cargar_todo()
	var cfg: Dictionary = datos["leyes"]["mundo"]
	var v: Dictionary = cfg["visita"]
	# 0) Catálogo: 193 países con ISO único, Chile incluido; las relaciones de los vecinos son las del mapa del continente.
	var isos := {}
	for p in datos["mundo"]["paises"]:
		isos[String(p["iso"])] = true
	_check(isos.size() == 193 and isos.has("CHL"), "193 Estados Miembros con ISO único y Chile entre ellos (%d)" % isos.size())
	var vec: Dictionary = Datos.leer_json("res://data/vecinos.json")
	for iso in vec["paises"].keys():
		if String(iso) != "CHL":
			_check(isos.has(String(iso)) and is_equal_approx(float(cfg["relaciones_iniciales"].get(iso, -1)), float(vec["paises"][iso]["relacion"])), "%s: misma relación inicial que en el mapa del continente" % iso)
	var m := AyudaV2.gobierno(datos, 21, [])
	var e := m.estado
	var mu := m.mod.mundo
	# 1) Mirar no cambia nada; la lista no trae a Chile y todo está entre 0 y 100.
	var h0 := e.calcular_huella()
	var todos := mu.paises()
	_check(e.calcular_huella() == h0 and todos.size() == 192, "la lista trae 192 países (sin Chile) y mirar no cambia el estado")
	var suma := 0
	for c in PanelMundo.CONTINENTES:
		suma += mu.paises(c).size()
	_check(suma == 192, "los cinco continentes del panel cubren todos los países (%d)" % suma)
	for p in todos:
		_check(float(p["relacion"]) >= 0.0 and float(p["relacion"]) <= 100.0 and mu.tramo(float(p["relacion"])) != "", "%s: relación en rango y con texto" % p["iso"])
	_check(mu.relacion("XXX") == 0.0 and mu.pais("XXX").is_empty(), "un país inexistente no existe")
	# 2) La probabilidad sube con la relación y respeta sus topes.
	_check(mu.prob_exito("ESP", "comercio") > mu.prob_exito("BOL", "comercio"), "con mejor relación, más probable el éxito")
	for o in v["objetivos"]:
		for iso in ["ESP", "BOL", "RUS", "ARG"]:
			var pr := mu.prob_exito(iso, String(o["id"]))
			_check(pr >= float(v["exito_min"]) and pr <= float(v["exito_max"]), "probabilidad dentro de sus topes (%s, %s)" % [iso, o["id"]])
	# 3) Rechazos sin cambiar nada.
	_check(String(mu.visitar("CHL", "comercio").get("razon", "")) == "mundo_opcion_invalida" and String(mu.visitar("ARG", "no_existe").get("razon", "")) == "mundo_opcion_invalida", "no se visita Chile ni con un objetivo inexistente")
	e.pa_actual = 0
	_check(String(mu.visitar("ARG", "comercio").get("razon", "")) == "pa_insuficiente", "sin movimientos no hay visita")
	e.pa_actual = 5
	var cap := e.ind("capital")
	e.indicadores["capital"] = 0.0
	_check(String(mu.visitar("ARG", "comercio").get("razon", "")) == "mundo_sin_capital", "sin capital no hay visita")
	e.indicadores["capital"] = cap
	_check((e.extra.get("mundo", {}) as Dictionary).is_empty(), "los rechazos no escriben estado")
	# 4) Una visita: gasta movimientos y capital, mueve la relación según el resultado y abre la espera.
	var rel0 := mu.relacion("ARG")
	var r := mu.visitar("ARG", "gesto")
	var o_gesto: Dictionary = v["objetivos"][2]
	_check(bool(r["ok"]) and e.pa_actual == 5 - int(v["costo_movimientos"]), "la visita gasta movimientos")
	_check(is_equal_approx(mu.relacion("ARG") - rel0, float(o_gesto["relacion_exito" if bool(r["exito"]) else "relacion_fracaso"])), "la relación se mueve según el resultado (%s)" % str(r))
	_check(String(r["texto"]).contains("Argentina") and not String(r["texto"]).contains("{"), "el resultado nombra al país")
	_check(mu.semanas_para_visita() == int(v["semanas_entre_visitas"]) and String(mu.visitar("PER", "gesto").get("razon", "")) == "mundo_muy_pronto", "hay que esperar antes de la próxima visita")
	for _i in range(int(v["semanas_entre_visitas"])):
		m.terminar_turno()
	_check(mu.semanas_para_visita() == 0, "pasada la espera se puede volver a viajar")
	# 5) Replay idéntico (partida real: campaña jugada por un bot, elección ganada, visitas en el gobierno) y resultado repetible.
	var limpio := _gobierno_real(datos, 33)
	_check(limpio.estado.etapa == "gobierno", "la partida de prueba llega al gobierno")
	var r1: Dictionary = limpio.mod.mundo.visitar("PER", "comercio")
	_check(bool(r1["ok"]), "visita en una partida real (%s)" % str(r1.get("razon", "")))
	for _i in range(int(v["semanas_entre_visitas"])):
		limpio.terminar_turno()
	_check(bool(limpio.mod.mundo.visitar("JPN", "cooperacion")["ok"]), "segunda visita tras la espera")
	var g: Dictionary = JSON.parse_string(JSON.stringify(limpio.estado.exportar_guardado(Datos.huella(datos))))
	_check((g["entradas"] as Array).filter(func(x: Dictionary) -> bool: return String(x["tipo"]) == "ext" and String(x.get("modulo", "")) == "mundo").size() == 2, "las visitas están en el guardado")  # §R11: la campaña también deja «ext» (entrevistas)
	var re := Partida.reproducir(datos, g)
	_check(re != null and re.estado.calcular_huella() == limpio.estado.calcular_huella(), "el replay de una partida con visitas da el mismo estado")
	var otro := _gobierno_real(datos, 33)
	_check(bool(otro.mod.mundo.visitar("PER", "comercio")["exito"]) == bool(r1["exito"]), "misma semilla, mismo resultado")
	# 6) A lo largo de muchas semillas hay éxitos y fracasos.
	var exitos := 0
	for sd in range(30):
		var mm := AyudaV2.gobierno(datos, 500 + sd, [])
		exitos += 1 if bool(mm.mod.mundo.visitar("BOL", "comercio")["exito"]) else 0
		LiberarMotor.liberar(mm)
	_check(exitos > 2 and exitos < 28, "una visita difícil a veces resulta y a veces no (%d de 30)" % exitos)
	# 7) Fuera del gobierno no hay visitas; el panel se arma y abre la ficha de un país.
	var camp := Partida.crear(datos, 5, GeneradorPartido.construir_partido("M", "MUN", "metropolitana", _resp(datos), datos["ideologia"]))
	_check(String(camp.mod.mundo.verificar_visita("ARG", "gesto").get("razon", "")) == "mundo_fuera_de_etapa", "en campaña no hay visitas de Estado")
	var ui := PanelMundo.crear(m, Callable())
	var filas := ui.find_children("", "Button", true, false).filter(func(b: Button) -> bool: return b.has_meta("pais"))
	_check(filas.size() == mu.paises("América").size(), "el panel lista los países del continente elegido (%d)" % filas.size())
	(filas[0] as Button).pressed.emit()
	_check(ui.find_child("RelacionPais", true, false) != null and ui.find_children("", "Button", true, false).filter(func(b: Button) -> bool: return b.has_meta("objetivo")).size() == (v["objetivos"] as Array).size(), "al tocar un país se ve su ficha con los objetivos de la visita")
	ui.free()
	print("OK: mundo" if _fallos == 0 else "FALLOS: %d" % _fallos)
	quit(1 if _fallos > 0 else 0)
