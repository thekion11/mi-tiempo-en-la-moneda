extends SceneTree
## Ideas 2 y 3 del dueño (15-dic-2026). 1) Reparto de la Ley de Presupuestos por ministerio: bases de la ley 2026 real (BCN y DIPRES), «ajustar»
## una partida contra el marco fiscal con sus márgenes y pisos, recortes del Congreso (Art. 67 CPR), consecuencias en ministros (hechos con
## memoria), Hacienda, gobernadores y el año de ejecución (deriva de los sectores), replay idéntico y la pantalla de reparto (390 px).
## 2) Sala de crisis: los cuatro tipos con sus cuatro horas, pesos de las primeras horas, marcas que abren opciones, ministros y gobernador
## que reaccionan, ecos semanales, balance a las semanas, resolución sola si no decides, estallido natural por el ritmo compartido con replay
## idéntico, enfriamiento, y la charla con reloj en la pantalla del día.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO PRESUPUESTO CRISIS: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _gobierno_real(datos: Dictionary, semilla: int) -> MotorTurno:
	for sd in range(semilla, semilla + 20):
		var rng := RandomNumberGenerator.new()
		rng.seed = sd
		var resp: Array[Dictionary] = []
		for pr in datos["ideologia"]["preguntas"]:
			resp.append(pr["opciones"][1])
		var m := Partida.crear(datos, sd, GeneradorPartido.construir_partido("Pyc", "PYC", "metropolitana", resp, datos["ideologia"]))
		for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(m, "codicioso", rng)
			m.terminar_turno()
		if Bots.elegir(m, datos, "codicioso", rng) and m.estado.etapa == "gobierno":
			return m
		LiberarMotor.liberar(m)
	return null


func _guardado(m: MotorTurno, datos: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(datos))))


func _memoria(m: MotorTurno, id: String, tipo: String) -> bool:
	for x in m.mod.profundidad.memoria(id):
		if String(x["tipo"]) == tipo:
			return true
	return false


func _correr() -> void:
	Tutorial.marcar_visto()
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var datos: Dictionary = main.datos
	_bases(datos)
	var m := _gobierno_real(datos, 41)
	_check(m != null, "se llega al gobierno")
	if m == null:
		quit(1)
		return
	var g_gob := _guardado(m, datos)
	_presupuesto(datos, m)
	_crisis(datos, g_gob)
	_natural(datos)
	await _ui_sala(main, datos)
	LiberarMotor.liberar(m)
	print("test_presupuesto_crisis: %s (%d fallos)" % ["OK" if _fallos == 0 else "FALLÓ", _fallos])
	quit(1 if _fallos > 0 else 0)


# ---------------------------------------------------------------- presupuesto
func _bases(datos: Dictionary) -> void:
	var c: Dictionary = datos["leyes"]["ley_presupuestos"]["debate"]
	var suma := 0
	for id in c["orden"]:
		suma += int(c["partidas"][id]["base"])
	_check(suma == 100, "las bases suman 100 (%d)" % suma)
	var total_2026 := 94808.0  # BCN: Presupuesto Nacional 2026, $94.807.997.715 miles (miles de millones: 94.808)
	for id in c["orden"]:
		if String(id) == "resto":
			continue
		var s := 0.0
		for k in c["partidas"][id]["ministerios_peso"]:
			s += float(c["partidas"][id]["ministerios_peso"][k])
		_check(absi(roundi(s / total_2026 * 100.0) - int(c["partidas"][id]["base"])) <= 1, "la base de %s es su parte real de 2026 (%.1f %%)" % [id, s / total_2026 * 100.0])
	for o in c["automatico"]:
		_check(DebatePresupuestos.total(c["automatico"][o]) == 100, "el automático %s suma 100" % o)


func _presupuesto(datos: Dictionary, m: MotorTurno) -> void:
	var c: Dictionary = datos["leyes"]["ley_presupuestos"]["debate"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var tope := 80
	while tope > 0 and m.estado.etapa == "gobierno" and not m.mod.ley_presupuestos.pendiente():
		tope -= 1
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	_check(m.mod.ley_presupuestos.pendiente(), "se abre el plazo de la ley")
	var g0 := _guardado(m, datos)
	var a := Partida.reproducir(datos, g0)
	var dl := a.mod.debate_lp
	_check(String(dl.decidir("ajustar", "salud", "+").get("razon", "")) == "lpd_sin_debate", "sin debate no se ajusta")
	_check(bool(dl.decidir("abrir", "neutro", "manual")["ok"]), "se ingresa el proyecto a mano")
	var paso := int(c["paso"])
	_check(bool(dl.decidir("ajustar", "social", "+")["ok"]) and DebatePresupuestos.total(dl.actual()["reparto"]) == 100 + paso, "ajustar sube solo esa partida: el total sale del marco")
	_check(bool(dl.decidir("ajustar", "salud", "+")["ok"]), "salud sube")
	var h := a.estado.calcular_huella()
	_check(String(dl.decidir("ajustar", "salud", "+").get("razon", "")) == "lpd_sobre_marco", "no se pasa del margen sobre el marco")
	_check(String(dl.decidir("ajustar", "seguridad", "-").get("razon", "")) == "lpd_partida_al_minimo", "seguridad no baja de su piso")
	_check(String(dl.decidir("ajustar", "nada", "+").get("razon", "")) == "lpd_partida_invalida" and String(dl.decidir("ajustar", "salud", "x").get("razon", "")) == "lpd_partida_invalida", "ajustes inválidos")
	_check(a.estado.calcular_huella() == h, "los rechazos no cambian nada")
	_check(bool(dl.decidir("ajustar", "obras", "-")["ok"]) and int(dl.actual()["reparto"]["obras"]) == int(c["partidas"]["obras"]["base"]) - paso, "obras baja un paso")
	# Recortes del Congreso (Art. 67 CPR): solo reduce, desde lo que más subiste, hasta el máximo y sin azar.
	var prueba := {"reparto": (c["automatico"]["neutro"] as Dictionary).duplicate()}
	prueba["reparto"]["salud"] = int(prueba["reparto"]["salud"]) + 4
	prueba["reparto"]["social"] = int(prueba["reparto"]["social"]) + 2
	var rec := dl.recortes_congreso(prueba, 0.3)
	_check(rec == {"salud": 4}, "con poco apoyo recorta lo que más subiste (%s)" % [rec])
	_check(dl.recortes_congreso(prueba, 0.75).is_empty(), "con apoyo suficiente no recorta")
	_check(dl.recortes_congreso({"reparto": (c["automatico"]["neutro"] as Dictionary).duplicate()}, 0.1).is_empty(), "sin partidas sobre la base no hay qué recortar")
	var g1 := _guardado(a, datos)
	var a2 := Partida.reproducir(datos, g1)
	_check(a2.estado.calcular_huella() == a.estado.calcular_huella(), "replay idéntico con ajustes")
	LiberarMotor.liberar(a2)
	var mid_salud := a.gabinete.de_ministerio("min_salud")
	var mid_obras := a.gabinete.de_ministerio("min_obras")
	var hac := a.gabinete.de_ministerio("min_hacienda")
	var control := Partida.reproducir(datos, g0)
	control.mod.debate_lp.decidir("abrir", "neutro", "manual")
	var res := dl.decidir("votar")
	control.mod.debate_lp.decidir("votar")
	_check(bool(res["ok"]) and res.has("consecuencias"), "la votación devuelve las consecuencias")
	var r := dl.registro(int(res["anio"]))
	var final_salud := int(r["reparto"]["salud"]) - int(c["partidas"]["salud"]["base"])
	if mid_salud != "" and final_salud >= int(c["consecuencias"]["umbral_puntos"]):
		_check(_memoria(a, mid_salud, "presupuesto_alza"), "el ministro de Salud recuerda el alza")
	if mid_obras != "":
		_check(_memoria(a, mid_obras, "presupuesto_recorte"), "el ministro de Obras recuerda el recorte")
	if int(r["exceso"]) > 0 and hac != "":
		_check(_memoria(a, hac, "marco_excedido"), "Hacienda anota que te pasaste del marco")
	_check(int(r["exceso"]) == DebatePresupuestos.total(r["reparto"]) - 100, "el exceso queda registrado")
	var gobs: Dictionary = res["consecuencias"]["gobernadores"]
	_check(not gobs.is_empty(), "los gobernadores reaccionan al reparto (%d)" % gobs.size())
	var distinto := false
	for gid in gobs:
		distinto = distinto or not is_equal_approx(a.mod.voz.relacion(String(gid)), control.mod.voz.relacion(String(gid)))
	_check(distinto, "la relación de los gobernadores cambia frente al reparto base")
	var lpe := a.mod.ejecucion_lp.vigente()
	_check(not lpe.is_empty() and int(lpe["desde"]) > a.eventos.semana_abs() and int(lpe["hasta"]) - int(lpe["desde"]) == int(c["consecuencias"]["deriva_semanas"]), "el año de ejecución empieza en enero y dura un año (%s)" % [lpe])
	var eco: Dictionary = lpe.get("eco", {})
	_check(float(eco.get("listas_espera", 0.0)) < 0.0 or final_salud <= 0, "más salud: bajan las listas de espera (%s)" % [eco])
	var g2 := _guardado(a, datos)
	var a3 := Partida.reproducir(datos, g2)
	_check(a3.estado.calcular_huella() == a.estado.calcular_huella(), "replay idéntico tras la votación")
	LiberarMotor.liberar(a3)
	var v0 := a.economia.valor("listas_espera")
	a.estado.extra["lpe"]["desde"] = a.eventos.semana_abs()
	a.mod.ejecucion_lp.amanecer()
	_check(is_equal_approx(a.economia.valor("listas_espera") - v0, float(eco.get("listas_espera", 0.0))), "la deriva del año mueve los indicadores del sector")
	LiberarMotor.liberar(control)
	# Pantalla del reparto (390 px): ingreso, «+», total contra el marco y votación.
	var u := Partida.reproducir(datos, g0)
	var p := PantallaReparto.crear(u)
	root.add_child(p)
	_check(p.find_child("Ingresar_manual", true, false) != null and p.find_child("Orientacion_expansivo", true, false) != null, "antes de ingresar: orientaciones y modos")
	(p.find_child("Ingresar_manual", true, false) as Button).pressed.emit()
	var fila := p.find_child("Partida_salud", true, false)
	_check(fila != null and p.find_child("TotalReparto", true, false) != null and p.find_child("BarraMarco", true, false) != null, "con el proyecto ingresado: partidas y marco")
	var antes := int(u.mod.debate_lp.actual()["reparto"]["salud"])
	(fila.find_child("Mas", true, false) as Button).pressed.emit()
	_check(int(u.mod.debate_lp.actual()["reparto"]["salud"]) == antes + paso, "«+» sube la partida")
	_check(String((p.find_child("TotalReparto", true, false) as Label).text).contains("%d %%" % (100 + paso)), "el total se compara con el marco")
	for b in p.find_children("*", "Button", true, false):
		_check((b as Button).custom_minimum_size.y >= 44.0 or (b as Button).size.y >= 44.0, "botón táctil de al menos 44 px: %s" % b.name)
	(p.find_child("PedirVotacion", true, false) as Button).pressed.emit()
	_check(p.find_child("ResultadoReparto", true, false) != null, "votada la ley se ve el resultado")
	p.free()
	var sec := SeccionLeyPresupuestos.crear(Partida.reproducir(datos, g0), func(_t: String) -> void: pass, func() -> void: pass)
	_check(sec.find_child("AbrirReparto", true, false) != null, "Hacienda ofrece abrir el reparto por ministerio")
	sec.free()
	LiberarMotor.liberar(u)
	LiberarMotor.liberar(a)


# ---------------------------------------------------------------- sala de crisis
func _crisis(datos: Dictionary, g_gob: Dictionary) -> void:
	var cfg: Dictionary = datos["leyes"]["sala_crisis"]
	_check(float(cfg["peso_hora"][0]) > float(cfg["peso_hora"][3]), "las primeras horas pesan más")
	for t in cfg["orden"]:
		var x := Partida.reproducir(datos, g_gob)
		var sala := x.mod.sala
		_check(String(sala.forzar("volcan").get("razon", "")) == "sala_tipo_invalido", "tipo inexistente")
		_check(bool(sala.forzar(String(t))["ok"]) and int(sala.pendiente()["etapa"]) == 0, "%s: la sala se abre en H+1" % t)
		_check(String(sala.forzar(String(t)).get("razon", "")) == "sala_en_curso", "no se abren dos a la vez")
		var c: Dictionary = cfg["tipos"][t]
		var o0: Dictionary = c["etapas"][0]["opciones"][0]
		var r := sala.decidir(0)
		_check(bool(r["ok"]) and is_equal_approx(float(r["efectos"][0]["delta"]), float(o0["efectos"][0]["delta"]) * float(cfg["peso_hora"][0])), "%s: en H+1 los efectos pesan ×%s" % [t, cfg["peso_hora"][0]])
		var h := x.estado.calcular_huella()
		_check(String(sala.verificar("decidir", "0", "0").get("razon", "")) == "sala_etapa_invalida", "esa hora ya pasó")
		_check(x.estado.calcular_huella() == h, "un rechazo no cambia nada")
		var bloqueada := -1
		for k in range(1, 4):
			for o in sala.opciones_etapa(String(t), k, sala.pendiente()["marcas"]):
				if not bool(o["disponible"]):
					bloqueada = k
			if String(t) == "terremoto" and k == 2:
				_check(String(sala.verificar("decidir", "2", "0").get("razon", "")) == "sala_requiere", "sin catástrofe no hay jefe de zona")
			var elegida := 1 if String(t) == "terremoto" and k < 3 else 0  # terremoto: cadena sin decretar, luego visita
			while not bool(sala.opciones_etapa(String(t), k, sala.pendiente()["marcas"])[elegida]["disponible"]):
				elegida += 1
			_check(bool(sala.decidir(elegida)["ok"]), "%s: decisión en %s" % [t, cfg["horas"][k]])
		_check(sala.pendiente().is_empty() and String(sala.ultima()["tipo"]) == String(t), "%s: tras H+72 se cierra" % t)
		_check(bloqueada >= 0 or String(t) != "terremoto", "hay opciones que dependen de una marca")
		var mi := x.gabinete.de_ministerio(String(o0.get("ministro", "")))
		if mi != "":
			_check(_memoria(x, mi, String(cfg["hecho_bien"] if int(o0["calidad"]) > 0 else cfg["hecho_mal"])), "%s: el ministro a cargo recuerda su papel" % t)
		var evs: Array = []
		for _w in range(int(cfg["balance_semanas"]) + 1):
			evs.append_array(x.terminar_turno())
		var bal := evs.filter(func(e: Dictionary) -> bool: return String(e["id"]).begins_with("sala_balance_"))
		_check(bal.size() == 1 and bool(bal[0]["menor"]), "%s: llega un aviso breve con el balance" % t)
		LiberarMotor.liberar(x)
	# Ecos, gobernador y replay a mitad de la crisis.
	var y := Partida.reproducir(datos, g_gob)
	var reg := String(cfg["tipos"]["terremoto"]["region"])
	var i: int = y.mod.voz.idx.get(reg, -1)
	var gid := String(y.mod.voz.gobernador(i)["id"]) if i >= 0 else ""
	var rel0 := y.mod.voz.relacion(gid)
	y.mod.sala.forzar("terremoto")
	y.mod.sala.decidir(0)
	if gid != "" and not y.mod.voz.st().is_empty():
		_check(y.mod.voz.relacion(gid) > rel0, "evacuar a tiempo mejora la relación con el gobernador de la zona")
	y.mod.sala.decidir(2)
	var g_mitad := _guardado(y, datos)
	var y2 := Partida.reproducir(datos, g_mitad)
	_check(y2.estado.calcular_huella() == y.estado.calcular_huella() and int(y2.mod.sala.pendiente().get("etapa", -1)) == 2, "replay idéntico a mitad de la crisis")
	LiberarMotor.liberar(y2)
	# Sin decidir: al amanecer siguiente se resuelve sola, con su costo.
	var z := Partida.reproducir(datos, g_gob)
	z.mod.sala.forzar("pandemia")
	z.terminar_turno()
	var u := z.mod.sala.ultima()
	_check(z.mod.sala.pendiente().is_empty() and bool(u.get("auto", false)) and (u["dec"] as Array).size() == 4, "sin decisiones se resuelve sola (%s)" % [u])
	var defectos: Array = []
	for e in cfg["tipos"]["pandemia"]["etapas"]:
		defectos.append(int(e["defecto"]))
	_check(u["dec"] == defectos, "con las opciones por defecto")
	_check(not (z.estado.extra["sala"]["eco"] as Array).is_empty(), "las decisiones dejan ecos semanales")
	LiberarMotor.liberar(z)
	LiberarMotor.liberar(y)


func _natural(datos: Dictionary) -> void:
	## Con probabilidad 1 la crisis estalla en la primera semana permitida, como evento urgente; el replay da lo mismo y luego hay enfriamiento.
	var cfg: Dictionary = datos["leyes"]["sala_crisis"]
	var p0 := float(cfg["prob_semana"])
	var s0 := int(cfg["primera_semana"])
	cfg["prob_semana"] = 1.0
	cfg["primera_semana"] = 4
	var m := _gobierno_real(datos, 43)
	var rng := RandomNumberGenerator.new()
	rng.seed = 43
	var visto := {}
	for _w in range(10):
		for ev in m.ultimos_eventos:
			if ev.has("sala_crisis"):
				visto = ev
		if not visto.is_empty():
			break
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	_check(not visto.is_empty() and not bool(visto["menor"]) and String(visto["id"]).begins_with("sala_"), "la crisis llega sola como evento de pantalla (%s)" % [visto.get("id", "")])
	_check(m.estado.registro_acciones.any(func(a: Dictionary) -> bool: return String(a["tipo"]) == "sala_crisis"), "queda en el registro")
	for _w in range(6):
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	_check(int(m.estado.extra["sala"]["n"]) == 1 and m.mod.sala.pendiente().is_empty(), "el bot decide y el enfriamiento evita otra (%s)" % [m.estado.extra["sala"]["n"]])
	var g := _guardado(m, datos)
	var r := Partida.reproducir(datos, g)
	_check(r.estado.calcular_huella() == m.estado.calcular_huella(), "replay idéntico con la crisis sorteada")
	LiberarMotor.liberar(r)
	LiberarMotor.liberar(m)
	cfg["prob_semana"] = p0
	cfg["primera_semana"] = s0


func _ui_sala(main: Node, datos: Dictionary) -> void:
	var m := AyudaV2.gobierno(datos, 7)
	m.mod.agendas.cargar(datos["elenco_ampliado"])
	for _i in range(3):
		m.terminar_turno()
	m.ultimos_eventos = []
	main.motor = m
	main.mostrar_dia()
	await process_frame
	var dia: PantallaDia = main._pantalla
	m.mod.sala.forzar("terremoto")
	var veces := [0]
	SalaCrisisUI.abrir(dia, func() -> void: veces[0] += 1)
	await process_frame
	_check(dia._capa.find_child("RelojCrisis", true, false) != null, "la sala muestra el reloj")
	var horas: Array[String] = []
	for _k in range(5):
		var d: DialogoPersonaje = null
		for h in dia._capa.get_children():
			if h is DialogoPersonaje and not h.is_queued_for_deletion():
				d = h
		if d == null:
			break
		var rel := dia._capa.find_child("RelojCrisis", true, false) as RelojCrisis
		if rel != null:
			horas.append(rel.hora_texto())
		if not d.con_opciones():
			d.saltar()
		_check(d.con_opciones() and not d.opciones.is_empty(), "cada hora ofrece tarjetas")
		d.elegir(0)
		await process_frame
		await process_frame
	_check(m.mod.sala.pendiente().is_empty() and veces[0] == 1, "las cuatro horas y el balance siguen la cola una vez (%d)" % veces[0])
	_check(horas.size() >= 4 and horas[0].begins_with("H+1") and horas[3].begins_with("H+72"), "el reloj avanza de H+1 a H+72 (%s)" % [horas])
	await process_frame
	_check(dia._capa.find_child("RelojCrisis", true, false) == null, "al cerrar se quita el reloj")
