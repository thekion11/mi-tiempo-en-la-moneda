extends SceneTree
## Veto presidencial: el Congreso despacha una moción por periodo; promulgar aplica sus efectos, vetar cuesta capital y la
## moción cae salvo que insistan; no se decide dos veces; si vence se promulga sola; el replay es idéntico.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	var datos := Datos.cargar_todo()
	var resp: Array[Dictionary] = []
	for pr in datos["ideologia"]["preguntas"]:
		resp.append(pr["opciones"][1])
	var m: MotorTurno = null
	var rng := RandomNumberGenerator.new()
	for sd in range(5550, 5570):
		rng.seed = sd
		m = Partida.crear(datos, sd, GeneradorPartido.construir_partido("Vet", "VET", "metropolitana", resp, datos["ideologia"]))
		for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(m, "codicioso", rng)
			m.terminar_turno()
		if Bots.elegir(m, datos, "codicioso", rng) and m.estado.etapa == "gobierno":
			break
	_check(m.estado.etapa == "gobierno", "un bot llega al gobierno")
	var mv: MotorVeto = m.mod.veto
	var cfg: Dictionary = datos["leyes"]["veto"]
	var h0 := m.estado.calcular_huella()
	_check(not bool(mv.decidir("firmar")["ok"]) and m.estado.calcular_huella() == h0, "una decisión inválida no cambia nada")
	var guarda := 0
	while mv.pendiente().is_empty() and guarda < int(cfg["primera_semana"]) + int(cfg["cada_semanas"]) + 1:
		m.terminar_turno()
		guarda += 1
	var p := mv.pendiente()
	_check(not p.is_empty(), "llega una moción del Congreso")
	var coal_antes: Dictionary = m.estado.apoyo_coalicion.duplicate()
	var prob_antes := mv.prob_insistencia()
	m.estado.apoyo_coalicion = {"camara": int(m.catalogo_leyes["hemiciclo"]["total_diputados"]), "senado": int(m.catalogo_leyes["hemiciclo"]["total_senadores"])}
	_check(mv.tercio_oficialista() and mv.prob_insistencia() <= prob_antes, "B5: con un tercio en las dos Cámaras les cuesta insistir")
	m.estado.apoyo_coalicion = coal_antes
	m.estado.indicadores["capital"] = maxf(m.estado.ind("capital"), 20.0)
	var cap := m.estado.ind("capital")
	var r := mv.decidir("vetar")
	_check(bool(r["ok"]), "se puede vetar")
	_check(m.estado.ind("capital") < cap, "vetar cuesta capital")
	_check(["vetada", "insistida"].has(String(r["resultado"])), "el veto cae o lo insisten")
	_check(mv.pendiente().is_empty() and not bool(mv.decidir("promulgar")["ok"]), "no se decide dos veces")
	guarda = 0
	while mv.pendiente().is_empty() and guarda < int(cfg["cada_semanas"]) + 1:
		m.terminar_turno()
		guarda += 1
	_check(not mv.pendiente().is_empty(), "llega la moción siguiente")
	var n_acc := m.estado.registro_acciones.size()
	for _i in range(int(cfg["plazo_semanas"])):
		Bots.jugar_turno(m, "experto", rng)  # §R12: «completo» ya decide las mociones; el «experto» gobierna sin decidirla. 15-dic-2026: con el bot «humano» esta semilla cae en crisis en la semana 12 antes de que venza la moción; el «completo» gobierna sin decidirla. Antes: §EN (§FB: el codicioso delega 4 por semana y, con aprobación 25, cae en crisis antes de que venza la moción): el gobierno sigue jugando (sin decidir la moción); solo pasar semanas puede terminar en crisis
		m.terminar_turno()
	var tacita := false
	for a in m.estado.registro_acciones.slice(n_acc):
		if String(a["tipo"]) == "veto" and String(a["detalle"]["resultado"]) == "tacita":
			tacita = true
	_check(tacita, "si vence sin decisión se promulga sola")
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(datos))))
	var rep := Partida.reproducir(datos, g)
	_check(rep != null and rep.estado.calcular_huella() == m.estado.calcular_huella(), "el replay con veto es idéntico")
	if _fallos == 0:
		print("PRUEBA DE VETO SUPERADA")
	quit(1 if _fallos > 0 else 0)
