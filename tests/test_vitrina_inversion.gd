extends SceneTree
## Los cuatro hechos con fecha real de la vitrina (eclipse, juegos de la inclusión, feria del libro y telescopio; data/leyes.json › vitrina ›
## sin_inversion) salen como pantalla con decisión solo si su área está en «Se nota» o más el día que ocurren; si no, ocurren igual como
## aviso breve sin efecto, que no ocupa el cupo de eventos. Comprueba: el aviso y la pantalla según el nivel; y, en el primer gobierno de
## 12 semillas, que quien no invierte ve solo avisos y quien invierte (cada área sostenida en 62, como un jugador que juega sus cartas)
## ve las cuatro pantallas. Quien no invierte es el bot «humano» sin las cartas de las tres áreas y sin poner plata en sus eventos
## (entrada 4, 29-dic-2026: antes ninguna carta sin ley movía el nivel, así que el «humano» de siempre nunca llegaba a «Se nota»; ahora
## juega las de la vitrina y las de siempre marcadas, e invierte: se mide aparte, como «casual», sin exigirle pantallas ni avisos y con el
## mínimo de agendas en promedio). Mide además, para cada grupo, las agendas del elenco por mandato. Mínimo de 10 por mandato: en cada
## partida para quien no invierte, como test_elenco_ampliado, y en promedio para quien invierte (dueño, 25-dic-2026: «Acéptalo»; sus cuatro
## decisiones con fecha pueden dejar a una partida en 9).

const SEMILLAS := 12
const DESDE := 900
const FECHADOS := ["evt_vit_cie_eclipse", "evt_vit_dep_inclusion", "evt_vit_cul_feria", "evt_vit_cie_telescopio"]
const NIVEL_INVIERTE := 62.0
const MINIMO_AGENDAS := 10

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO VITRINA INVERSION: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _partido(datos: Dictionary) -> Dictionary:
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	return GeneradorPartido.construir_partido("Elenco", "ELE", "metropolitana", resp, datos["ideologia"])


func _al_gobierno(datos: Dictionary, semilla: int, rng: RandomNumberGenerator) -> MotorTurno:
	var m := Partida.crear(datos, semilla, _partido(datos))
	Bots.jugar_previa(m)
	for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	if Bots.elegir(m, datos, "codicioso", rng):
		return m
	m.cerrar()
	return null


func _sostener(m: MotorTurno) -> void:
	var vs: Variant = m.estado.extra.get(MotorVitrina.CLAVE)
	if vs is Dictionary:
		for a in vs["n"]:
			vs["n"][a] = maxf(float(vs["n"][a]), NIVEL_INVIERTE)


func _sin_plata(m: MotorTurno) -> void:
	## En los eventos de las tres áreas el bot que no invierte elige la opción que no gasta caja (la que menos gasta).
	for ev in m.ultimos_eventos:
		var d: Dictionary = m.eventos._por_id.get(String(ev["id"]), {})
		if not d.has("area") or not ev.has("opciones") or m.estado.decisiones.has(String(ev["id"])):
			continue
		var mejor := 0
		var menor := INF
		for i in range((ev["opciones"] as Array).size()):
			var c := MotorVitrina._costo(ev["opciones"][i].get("efectos", []), 1.0)
			if c < menor:
				menor = c
				mejor = i
		m.eventos.decidir(String(ev["id"]), mejor)


func _correr() -> void:
	var datos := Datos.cargar_todo()
	var txs: Dictionary = datos["leyes"]["vitrina"]["sin_inversion"]["textos"]
	_check(txs.keys().size() == FECHADOS.size() and FECHADOS.all(func(id: String) -> bool: return txs.has(id)), "un aviso por hecho con fecha real")
	for id in txs:
		_check(String(txs[id]["titulo"]).length() <= 60 and String(txs[id]["texto"]).length() <= 260, "%s: textos que caben" % id)
	# El aviso o la pantalla, según el nivel del área.
	var rng0 := RandomNumberGenerator.new()
	rng0.seed = DESDE
	var m0 := _al_gobierno(datos, DESDE, rng0)
	_check(m0 != null, "el bot llega al gobierno")
	if m0 != null:
		var evt: Dictionary = {}
		for e in datos["eventos"]:
			if String(e["id"]) == "evt_vit_cie_eclipse":
				evt = e
		var vs: Dictionary = m0.estado.extra.get(MotorVitrina.CLAVE, {})
		if vs.is_empty():
			m0.mod.vitrina.semana()
			vs = m0.estado.extra.get(MotorVitrina.CLAVE, {})
		vs["n"]["ciencia"] = 40.0
		var lista: Array[Dictionary] = []
		_check(m0.mod.vitrina.sin_inversion(evt, lista) and lista.size() == 1, "con la ciencia en 40, el eclipse llega como aviso")
		if lista.size() == 1:
			_check(bool(lista[0]["menor"]) and (lista[0]["efectos"] as Array).is_empty() and not lista[0].has("opciones"), "aviso breve, sin efecto ni decisión")
			_check(String(lista[0]["titulo"]) == String(txs["evt_vit_cie_eclipse"]["titulo"]), "con el título de sin_inversion")
		vs["n"]["ciencia"] = 55.0
		lista.clear()
		_check(not m0.mod.vitrina.sin_inversion(evt, lista) and lista.is_empty(), "con la ciencia en «Se nota», el eclipse es la pantalla con decisión")
		m0.cerrar()
	# Tres grupos en el primer gobierno: sin invertir, sosteniendo las tres áreas y el «humano» con todas sus cartas.
	for grupo: String in ["no invierte", "invierte", "casual"]:
		var invierte: bool = grupo == "invierte"
		var por_mandato: Array[int] = []
		var pantallas := 0
		var avisos := 0
		var gobiernos := 0
		for semilla in range(DESDE, DESDE + SEMILLAS):
			var rng := RandomNumberGenerator.new()
			rng.seed = semilla
			var m := _al_gobierno(datos, semilla, rng)
			if m == null:
				continue
			gobiernos += 1
			var semanas := 0
			var ag := 0
			while m.estado.etapa == "gobierno" and m.estado.ciclo == 1:
				semanas += 1
				for ev in m.ultimos_eventos:
					var id := String(ev["id"])
					if id.begins_with("ag_"):
						ag += 1
					elif FECHADOS.has(id):
						pantallas += 1
					elif id.ends_with("_sin") and FECHADOS.has(id.trim_suffix("_sin")):
						avisos += 1
				if invierte:
					_sostener(m)
				BotsSistemas.sin_areas = grupo == "no invierte"
				if grupo == "no invierte":
					_sin_plata(m)
				Bots.jugar_turno(m, "humano", rng)
				BotsSistemas.sin_areas = false
				m.terminar_turno()
			por_mandato.append(roundi(float(ag) * 208.0 / float(maxi(1, semanas))))
			m.cerrar()
		_check(gobiernos >= 8, "%s: al menos 8 partidas llegan al gobierno (%d)" % [grupo, gobiernos])
		if invierte:
			_check(avisos == 0 and pantallas >= 3 * gobiernos, "invierte: los hechos con fecha salen como pantalla (%d pantallas, %d avisos)" % [pantallas, avisos])
		elif grupo == "casual":
			print("  casual (el «humano» con todas sus cartas): %d pantallas y %d avisos de los hechos con fecha" % [pantallas, avisos])
		else:
			_check(pantallas == 0 and avisos >= 3 * gobiernos, "no invierte: los hechos con fecha llegan como aviso (%d pantallas, %d avisos)" % [pantallas, avisos])
		var suma := 0
		for x in por_mandato:
			suma += x
		var minimo: int = por_mandato.min() if not por_mandato.is_empty() else 0
		var promedio := float(suma) / float(maxi(1, por_mandato.size()))
		print("  %s: %d gobiernos, agendas por mandato %s (promedio %.1f, mínimo %d)" % [grupo, gobiernos, str(por_mandato), promedio, minimo])
		if invierte or grupo == "casual":
			_check(promedio >= MINIMO_AGENDAS, "%s: %.1f agendas por mandato en promedio (mínimo %d)" % [grupo, promedio, MINIMO_AGENDAS])
		else:
			_check(minimo >= MINIMO_AGENDAS, "no invierte: una partida con %d agendas por mandato (mínimo %d en cada una)" % [minimo, MINIMO_AGENDAS])
	print("test_vitrina_inversion: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)
