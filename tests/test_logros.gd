extends SceneTree
## P07-02: logros. Cumplir todas las promesas suma 1,0 por semana y cada otro logro 0,4; §R14 (dueño, 23-dic): con tope, cada logro rinde menos que el anterior.
## R1-equilibrio (22-dic-2026): con modo «unico» cada logro suma su bono una sola vez, al desbloquearse.
## Una partida con trucos no gana logros; los logros salen del estado y el replay da lo mismo.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _motor(datos: Dictionary, leyes: Dictionary = {}) -> MotorTurno:
	if leyes.is_empty():
		leyes = datos["leyes"]
	var estado := EstadoSimulacion.new()
	estado.configurar(20261207, int(leyes["hemiciclo"]["dias_por_turno"]), leyes)
	estado.etapa = "gobierno"
	var motor := MotorTurno.new()
	motor.inicializar(estado, datos["cartas"], datos["eventos"], leyes, datos["ministros"], {"regiones": datos["regiones"], "propuestas": datos["propuestas"]})
	motor.regiones.inicializar(estado, estado.ind("aprobacion"), "", 0.0)
	return motor


func _unico(datos: Dictionary) -> void:
	## Modo «unico» (R1-equilibrio; sigue en el código, los datos usan «semanal» con el tope de §R14): el bono llega una vez, al desbloquearse.
	var unico: Dictionary = datos["leyes"].duplicate(true)
	unico["logros"]["modo"] = "unico"
	unico["logros"]["bono_promesas"] = 3.0
	unico["logros"]["bono_por_logro"] = 1.0
	var cfg: Dictionary = unico["logros"]
	var m := _motor(datos, unico)
	var lg: MotorLogros = m.mod.logros
	m.fx.sumar_ind("aprobacion", -35.0)  # la cifra nacional sale de las regiones: se mueve por ellas, lejos del techo y de los 60 de «Respaldo popular»
	var paso := func() -> float:  # un amanecer: devuelve cuánto subió la aprobación y comprueba que sea el bono de los logros nuevos
		var ya := lg.desbloqueados().duplicate()
		var a0 := m.estado.ind("aprobacion")
		lg.amanecer()
		var esperado := 0.0
		for id in lg.desbloqueados():
			if not ya.has(id):
				esperado += lg.bono_de(String(id))
		_check(absf(m.estado.ind("aprobacion") - a0 - esperado) < 0.01, "modo único: la semana suma justo el bono de los logros nuevos (%.2f, esperado %.2f)" % [m.estado.ind("aprobacion") - a0, esperado])
		return esperado
	m.estado.promesas_campana.append({"carta_id": "a", "cumplida": true})
	m.estado.promesas_campana.append({"carta_id": "b", "cumplida": false})
	_check(paso.call() >= float(cfg["bono_por_logro"]), "modo único: «A mitad de camino» suma su bono al desbloquearse")
	_check(lg.bono_semanal() == 0.0, "modo único: no hay bono semanal")
	_check(paso.call() == 0.0, "modo único: la semana siguiente no suma nada")
	m.estado.promesas_campana[1]["cumplida"] = true
	_check(paso.call() >= float(cfg["bono_promesas"]), "modo único: «Palabra cumplida» suma su bono una vez")


func _init() -> void:
	var datos := Datos.cargar_todo()
	_unico(datos)
	var semanal: Dictionary = datos["leyes"]  # §R14 (dueño, 23-dic): los datos usan el modo «semanal» (1,0 y 0,4) con tope
	var cfg: Dictionary = semanal["logros"]
	_check(String(cfg.get("modo", "semanal")) == "semanal" and is_equal_approx(float(cfg["bono_promesas"]), 1.0) and is_equal_approx(float(cfg["bono_por_logro"]), 0.4), "los datos usan el modo «semanal» con 1,0 y 0,4")
	var m := _motor(datos, semanal)
	var lg: MotorLogros = m.mod.logros
	m.estado.indicadores["aprobacion"] = 40.0
	m.estado.indicadores["fiscal"] = 50.0
	m.estado.indicadores["cohesion"] = 50.0
	m.estado.promesas_campana.append({"carta_id": "a", "cumplida": true})
	m.estado.promesas_campana.append({"carta_id": "b", "cumplida": false})
	_check(lg.revisar() == ["media_palabra"], "con la mitad de las promesas sale solo «A mitad de camino»")
	_check(is_equal_approx(lg.bono_semanal(), float(cfg["bono_por_logro"])), "un logro común suma 0,4")
	m.estado.promesas_campana[1]["cumplida"] = true
	_check(lg.revisar() == ["palabra_cumplida"], "todas las promesas dan «Palabra cumplida»")
	_check(is_equal_approx(lg.bono_semanal(), float(cfg["bono_promesas"]) + float(cfg["bono_por_logro"])), "1,0 + 0,4")
	m.estado.indicadores["fiscal"] = 80.0
	m.estado.obras_terminadas.append({"id": "x"})
	lg.revisar()
	var fk := float(cfg.get("rendimiento", {}).get("factor_por_logro", 1.0))  # §R14 (dueño, 23-dic: «los logros tendran tope»): el k-ésimo logro rinde fk^k
	_check(is_equal_approx(lg.bono_semanal(), 1.0 + 0.4 * (1.0 + fk + fk * fk)), "con tope: «Palabra cumplida» completa y cada otro logro rinde menos que el anterior (1 + 0,4 × (1 + %.2f + %.2f²))" % [fk, fk])
	m.estado.indicadores["fiscal"] = 10.0
	lg.revisar()
	_check(lg.desbloqueados().has("caja_sana"), "un logro no se pierde aunque la condición deje de cumplirse")
	var antes := m.estado.ind("aprobacion")
	m.mod.logros.amanecer()
	_check(m.estado.ind("aprobacion") > antes, "el amanecer suma el bono")
	m.estado.indicadores["aprobacion"] = 99.9
	m.mod.logros.amanecer()
	_check(m.estado.ind("aprobacion") <= 100.0, "la aprobación no pasa de 100")
	# Con trucos: ni logros nuevos ni bono.
	var t := _motor(datos)
	t.estado.promesas_campana.append({"carta_id": "a", "cumplida": true})
	t.mod.trucos.aplicar("capital", 1.0)
	_check(t.mod.logros.revisar().is_empty() and t.mod.logros.bono_semanal() == 0.0, "una partida con trucos no gana logros")
	# Partida real de bots: la serie de aprobación no se dispara y el replay es idéntico.
	var resp: Array[Dictionary] = []
	for pr in datos["ideologia"]["preguntas"]:
		resp.append(pr["opciones"][1])
	var p: MotorTurno = null
	var rng := RandomNumberGenerator.new()
	for sd in range(4242, 4262):
		rng.seed = sd
		p = Partida.crear(datos, sd, GeneradorPartido.construir_partido("Log", "LOG", "metropolitana", resp, datos["ideologia"]))
		for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(p, "codicioso", rng)
			p.terminar_turno()
		if Bots.elegir(p, datos, "codicioso", rng) and p.estado.etapa == "gobierno":
			break
	_check(p.estado.etapa == "gobierno", "un bot llega al gobierno")
	for _i in 200:
		if p.estado.etapa != "gobierno":
			break
		Bots.jugar_turno(p, "codicioso", rng)
		p.terminar_turno()
		_check(p.estado.ind("aprobacion") <= 100.0 and p.estado.ind("aprobacion") >= 0.0, "aprobación dentro de 0..100")
	print("logros del bot: ", p.mod.logros.desbloqueados().keys(), " aprobación final ", p.estado.ind("aprobacion"))
	var g: Dictionary = JSON.parse_string(JSON.stringify(p.estado.exportar_guardado(Datos.huella(datos))))
	var r := Partida.reproducir(datos, g)
	_check(r != null and r.estado.calcular_huella() == p.estado.calcular_huella(), "el replay con logros es idéntico")
	_check(r != null and r.mod.logros.desbloqueados() == p.mod.logros.desbloqueados(), "el replay recalcula los mismos logros")
	if _fallos == 0:
		print("PRUEBA DE LOGROS SUPERADA")
	quit(1 if _fallos > 0 else 0)
