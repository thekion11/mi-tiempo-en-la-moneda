class_name AyudaRed
extends RefCounted
## Gobierno de prueba con líneas propias, para «Tu red» y sus capturas: aprueba las primeras `n` propuestas del Comité con la mecánica
## de siempre y avanza las obras `semanas` semanas, con plazos cortos para que alcancen a abrir.

const PROPS := ["prop_metro_suroriente", "prop_metro_norte", "prop_tranvia_oriente", "prop_tren_valparaiso", "prop_buses_maipu"]

const NOMBRES := [["Bellas Artes", "Rondizzoni", "Las Torres", "Los Quillayes", "Bajos de Mena"], ["Mapocho", "Hospitales", "Conchalí Viejo", "Huechuraba"],
		["Los Leones Norte", "El Golf", "Apumanque", "San Carlos"], ["Alameda", "Pajaritos Sur", "Noviciado", "Pudahuel"], ["Estación Central", "Del Sol", "Tres Poniente", "Plaza de Maipú"]]


static func con_lineas(d: Dictionary, semilla: int, n: int, semanas: int, dias_obra: int = 210) -> MotorTurno:
	var m := AyudaV2.gobierno(d, semilla)
	var e := m.estado
	m.grafo.cargar(d.get("grafo", {}))
	for i in range(n):
		e.indicadores["fiscal"] = 80.0
		e.indicadores["riesgo_ejecucion"] = 0.0
		e.pa_actual = 9
		e.propuestas_abiertas.append(PROPS[i])
		var r := m.aprobar_propuesta(PROPS[i], "A", "", {}, {"estaciones": NOMBRES[i]})
		assert(bool(r["ok"]), str(r))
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
