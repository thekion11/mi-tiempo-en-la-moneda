class_name AyudaRed
extends RefCounted
## Gobierno de prueba con líneas propias, para «Tu red» y sus capturas: aprueba las primeras `n` propuestas del Comité con la mecánica
## de siempre y avanza las obras `semanas` semanas, con plazos cortos para que alcancen a abrir.

const PROPS := ["prop_metro_suroriente", "prop_metro_norte", "prop_tranvia_oriente", "prop_tren_valparaiso", "prop_buses_maipu"]


static func con_lineas(d: Dictionary, semilla: int, n: int, semanas: int, dias_obra: int = 210) -> MotorTurno:
	var m := AyudaV2.gobierno(d, semilla)
	var e := m.estado
	m.grafo.cargar(d.get("grafo", {}))
	for i in range(n):
		e.indicadores["fiscal"] = 80.0
		e.indicadores["riesgo_ejecucion"] = 0.0
		e.pa_actual = 9
		e.propuestas_abiertas.append(PROPS[i])
		var r := m.aprobar_propuesta(PROPS[i], "A")
		assert(bool(r["ok"]), str(r))
		e.lineas_jugador[-1]["nombres_estaciones"] = NombresEstacion.sugerir(e.lineas_jugador[-1]["estaciones"])  # los mismos que propone el juego
		e.obras_en_curso[-1]["dias_totales"] = dias_obra
		avanzar(m, 8)
	avanzar(m, maxi(0, semanas - n * 8))
	return m


static func avanzar(m: MotorTurno, semanas: int) -> void:
	for i in range(semanas):
		m.obras.avanzar(m.estado, m.estado.dias_por_turno, func(_e: Dictionary, _f: float, _r: String) -> void: pass, func(_c: String) -> void: pass)
		m.estado.turno_actual += 1
		m.mod.metro.amanecer()
		m.estado.dia_actual += m.estado.dias_por_turno


static func partida_real(d: Dictionary, semilla: int, hasta: int, cada_semana: Callable) -> MotorTurno:
	## Una partida jugada desde la campaña, sin tocar el estado a mano, para comprobar que se reproduce: `cada_semana` recibe el motor antes del bot.
	var resp: Array[Dictionary] = []
	for p in d["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var m := Partida.crear(d, semilla, GeneradorPartido.construir_partido("P", "P", "metropolitana", resp, d["ideologia"]))
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	for _i in range(8):
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	Bots.elegir(m, d, "codicioso", rng)
	while m.estado.etapa == "gobierno" and m.estado.turno_actual < hasta:
		cada_semana.call(m)
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	return m


static func partida_con_linea(d: Dictionary, cada_semana: Callable, semanas_abierta: int = 20) -> MotorTurno:
	## La primera partida_real (semillas 1 a 20) con una línea que alcanza a funcionar `semanas_abierta` semanas: qué semilla es cambia con el balance.
	for semilla in range(1, 21):
		var m := partida_real(d, semilla, 205, cada_semana)
		for ln in m.estado.lineas_jugador:
			if m.mod.metro.funciona(String(ln["id"])) and m.eventos.semana_abs() - int(m.mod.metro.estado(String(ln["id"]))["ab"]) >= semanas_abierta:
				return m
		LiberarMotor.liberar(m)
	return null


static func fichas(c: CartaMano) -> Dictionary:
	## Las fichas de una carta como se ven: texto -> 1 verde, -1 rojo, 0 neutro.
	var res := {}
	for f in c._fichas.get_children():
		var tono: Color = ((f as PanelContainer).get_theme_stylebox("panel") as StyleBoxFlat).bg_color
		res[(f.get_child(0) as Label).text] = 1 if tono.is_equal_approx(Tema.bien_tinta()) else (-1 if tono.is_equal_approx(Tema.mal_tinta()) else 0)
	return res


static func ficha_caja_mal(c: CartaMano, p: Dictionary, tienes: float) -> String:
	## "" si la carta dice bien lo que cuesta `p`; si no, qué dice.
	var f := fichas(c)
	var cuesta := -float(p["caja"])
	var de_caja := f.keys().filter(func(t: String) -> bool: return t.begins_with(Idioma.t("Caja −%s").get_slice("%s", 0)) or t.begins_with(Idioma.t("Falta caja: %s").get_slice("%s", 0)))
	if cuesta <= 0.005:
		return "" if de_caja.is_empty() else str(f)
	var bien := [Idioma.t("Falta caja: %s") % Tema.dec(ceilf((cuesta - tienes) * 100.0) / 100.0, 2)] if cuesta > tienes else [Idioma.t("Caja −%s") % Tema.dec(cuesta, 1), Idioma.t("Caja −%s") % Tema.dec(cuesta, 2)]
	return "" if de_caja.size() == 1 and de_caja[0] in bien and f[de_caja[0]] == -1 else str(f)
