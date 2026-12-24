extends SceneTree
## Respuestas del dueño del 8-dic-2026 (docs/DECISIONES.md §EF) que tocan datos y reglas: nombramiento de jefes de instituciones con su
## quórum real en el Senado (punto 4) y segundo mandato en la misma partida (punto 1). Replay idéntico.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO DECISIONES EF DATOS: ", msg)
		_fallos += 1


func _gobierno(datos: Dictionary, corta: bool) -> MotorTurno:
	var resp: Array[Dictionary] = []
	for pr in datos["ideologia"]["preguntas"]:
		resp.append(pr["opciones"][1])
	var rng := RandomNumberGenerator.new()
	for sd in range(7100, 7130):
		rng.seed = sd
		var p := GeneradorPartido.construir_partido("Jef", "JEF", "metropolitana", resp, datos["ideologia"])
		if corta:
			p["duracion"] = "corta"
		var m := Partida.crear(datos, sd, p)
		for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(m, "codicioso", rng)
			m.terminar_turno()
		if Bots.elegir(m, datos, "codicioso", rng) and m.estado.etapa == "gobierno":
			return m
	return null


func _init() -> void:
	var datos := Datos.cargar_todo()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	# 4: jefaturas (§IN: la Suprema y el Fiscal Nacional pasaron a la quina de Nombramientos; los perfiles siguen en los demás cargos,
	# aquí el Servel, también con dos tercios del Senado en ejercicio)
	var m := _gobierno(datos, false)
	_check(m != null, "un bot llega al gobierno")
	if m != null:
		_check(String(Jefaturas.verificar(m, "ministro_suprema", "consenso").get("razon", "")) == "jefe_por_quina", "la Suprema se nombra por quina")
		_check(not bool(Jefaturas.ventana(m, "consejero_servel")["abierta"]), "en la semana 1 no hay vacante en el Servel")
		var r0 := Jefaturas.verificar(m, "consejero_servel", "consenso")
		_check(String(r0.get("razon", "")) == "jefe_sin_vacante", "sin vacante no se puede nombrar")
		while LunaDeMiel.semana(m.estado) < 80 and m.estado.etapa == "gobierno":
			Bots.jugar_turno(m, "codicioso", rng)
			m.terminar_turno()
		_check(m.estado.etapa == "gobierno", "el gobierno de prueba llega a la semana 80 (%s)" % m.estado.etapa)
		if m.estado.etapa == "gobierno":
			_check(bool(Jefaturas.ventana(m, "consejero_servel")["abierta"]), "en la semana 80 se abre la vacante")
			var pc := Jefaturas.prob(m, "consejero_servel", "consenso")
			var pa := Jefaturas.prob(m, "consejero_servel", "afin")
			_check(pc >= pa, "un candidato de consenso tiene al menos la probabilidad de uno afín (%.2f, %.2f)" % [pc, pa])
			m.estado.pa_actual = maxi(m.estado.pa_actual, 3)
			var r := Jefaturas.proponer(m, "consejero_servel", "consenso")
			_check(bool(r["ok"]), "se puede proponer en la vacante")
			var v: Dictionary = r.get("voto", {})
			_check(int(v.get("min_senado", 0)) == ceili(float(v.get("total_senado", 0)) * 2.0 / 3.0), "el quórum es dos tercios del Senado en ejercicio")
			if bool(r.get("aprobada", false)):
				_check(Jefaturas.nombrado(m, "consejero_servel") and String(Jefaturas.verificar(m, "consejero_servel", "afin")["razon"]) == "jefe_ya_nombrado", "nombrado, la vacante se cierra")
			else:
				_check(String(Jefaturas.verificar(m, "consejero_servel", "afin")["razon"]) == "jefe_rechazado_semana", "rechazado, se espera a la semana siguiente")
			var filas := Jefaturas.panel(m)
			_check(filas.size() == (datos["leyes"]["instituciones"]["jefaturas"]["cargos"] as Array).filter(func(c: Dictionary) -> bool: return not bool(c.get("quina", false))).size(), "el panel lista todos los cargos que no van por quina")
			var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(datos))))
			_check(Partida.reproducir(datos, g).estado.calcular_huella() == m.estado.calcular_huella(), "replay idéntico con un nombramiento")
	# 1: segundo mandato (partida corta para llegar rápido al fin del mandato)
	var c := _gobierno(datos, true)
	_check(c != null, "un bot llega al gobierno en partida corta")
	if c != null:
		for _t in range(80):
			if c.estado.etapa != "gobierno":
				break
			Bots.jugar_turno(c, "codicioso", rng)
			c.terminar_turno()
		if c.estado.etapa == "fin_mandato":
			c.estado.cartas_ejecutadas.erase("reforma_reeleccion")
			_check(not c.mandato.puede_segundo_mandato(), "sin la reforma no hay segundo mandato")
			c.estado.cartas_ejecutadas["reforma_reeleccion"] = true
			c.estado.indicadores["aprobacion"] = float(datos["leyes"]["segundo_mandato"]["aprobacion_min"]) - 1.0
			_check(not c.mandato.puede_segundo_mandato(), "con aprobación baja no hay segundo mandato")
			c.estado.indicadores["aprobacion"] = float(datos["leyes"]["segundo_mandato"]["aprobacion_min"]) + 5.0
			_check(c.mandato.puede_segundo_mandato(), "reforma aprobada y aprobación alta: se ofrece el segundo mandato")
			var gab := c.estado.gabinete.duplicate(true)
			var cap := c.estado.ind("capital")
			var ciclo := c.estado.ciclo
			var r2 := c.mandato.continuar_segundo_mandato()
			_check(c.estado.gabinete == gab and is_equal_approx(c.estado.ind("capital"), cap), "mismo gabinete e indicadores al abrir el segundo mandato")
			c.iniciar_turno()
			_check(c.estado.gabinete == gab, "el gabinete sigue tras la primera semana")
			_check(bool(r2["ok"]) and c.estado.etapa == "gobierno" and c.estado.turno_actual == 1 and c.estado.ciclo == ciclo + 1, "empieza otro gobierno sin campaña")
			var ult: Dictionary = c.estado.entradas[c.estado.entradas.size() - 1]
			_check(String(ult["tipo"]) == "continuar" and bool(ult.get("segundo", false)) and ValidarGuardado.entrada_valida(ult), "se guarda como «continuar» con «segundo»")
			c.estado.etapa = "fin_mandato"
			_check(not c.mandato.puede_segundo_mandato(), "no hay tercer mandato seguido (mandatos_max)")
		else:
			print("aviso: la partida corta no llegó al fin del mandato (%s)" % c.estado.etapa)
	print("DECISIONES EF DATOS OK" if _fallos == 0 else "DECISIONES EF DATOS FALLOS: %d" % _fallos)
	quit(1 if _fallos > 0 else 0)
