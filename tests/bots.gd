class_name Bots
extends RefCounted
## Políticas automáticas para balancear con Monte Carlo. Usan solo la API pública del motor.

static var usar_presupuesto: bool = false  # solo la medición (tests/informe_balas.gd): asigna el mayor extra posible a cada ministerio con proyectos
static var austero: bool = false  # solo la medición del superávit (tests/informe_superavit.gd): en gobierno no juega cartas que restan caja
static var posponer_todo: bool = false  # solo la medición (§R12): pospone todas las consultas de ministros
static var responder_siempre: bool = false  # solo la medición (§R12): responde toda consulta que pueda pagar
static var usar_balas: bool = false  # solo la medición de balance (tests/informe_balas.gd): el bot usa las balas de plata «siempre que puede»
static var sin_extras_semanales: bool = false  # solo la ablación de tests/test_bandas_equilibrio.gd: el completo arma su coalición pero no delega, ni hace internos, ni publica
const PROB_MIN_AGENDA := 0.6  # R1-equilibrio: probabilidad mínima de aprobación para presentar por la agenda
const RESERVA_CAPITAL := 35.0  # R1-equilibrio: capital bajo el cual un bot competente no gasta en internos
const RESERVA_METAS := 15.0  # R25: una meta por semana desde este capital (cuesta 1 de capital y devuelve más; con 35 el bot casi nunca las buscaba)
const PESOS := {"rival": -0.6, "aprobacion": 1.0, "capital": 0.5, "cohesion": 0.4, "fiscal": 0.6, "riesgo_ejecucion": -0.5, "viviendas_anio": 0.0002}


static func _valor(carta: Dictionary, estado: EstadoSimulacion) -> float:
	var v := 0.0
	for ef in carta["efectos"]:
		var w: float = PESOS.get(ef["ind"], 0.0)
		if ef["ind"] == "fiscal" and estado.ind("fiscal") < 45.0:
			w *= 2.5
		if ef["ind"] == "capital" and estado.ind("capital") < 30.0:
			w *= 2.0
		v += w * float(ef["delta"])
	if carta.has("riesgo"):  # valor esperado de que salga mal
		for ef in carta["riesgo"]["efectos"]:
			v += float(carta["riesgo"]["prob"]) * float(PESOS.get(ef["ind"], 0.0)) * float(ef["delta"])
	if carta.has("diferido"):  # consecuencia futura, algo descontada
		for ef in carta["diferido"]["efectos"]:
			v += 0.8 * float(PESOS.get(ef["ind"], 0.0)) * float(ef["delta"])
	v /= float(carta["costo_pa"])
	if carta["requisitos"]["ley"] != null:
		v *= 0.8
	if carta.has("obra"):
		v *= 0.5  # la aprobación de una obra llega tarde (a su inauguración)
	return v


static func _valor_ley(motor: MotorTurno, carta: Dictionary, v: float) -> float:
	## R1-equilibrio (22-dic-2026): un proyecto de ley rinde según la probabilidad de que el Congreso lo apruebe (la interfaz la muestra)
	## y, si cae, cuesta capital. El jugador competente lo pesa; antes los bots presentaban todo a ciegas.
	var pr := motor.legal.prob_aprobacion(motor.estado, String(carta["requisitos"]["ley"]))
	var p := float(pr["senado"]) * float(pr["camara"])
	return v * p - (1.0 - p) * float(PESOS["capital"]) * float(motor.catalogo_leyes["congreso"]["penal_capital_rechazo"]) / float(carta["costo_pa"])


static func _valor_opcion(op: Dictionary) -> float:
	## Valor esperado de una opción de evento: efectos + riesgo (por su probabilidad) + efecto a futuro (algo descontado) + relación con el actor.
	var v := 0.0
	for ef in op["efectos"]:
		v += float(PESOS.get(ef["ind"], 0.0)) * float(ef["delta"])
	if op.has("riesgo"):
		for ef in op["riesgo"]["efectos"]:
			v += float(op["riesgo"]["prob"]) * float(PESOS.get(ef["ind"], 0.0)) * float(ef["delta"])
	if op.has("diferido"):
		for ef in op["diferido"]["efectos"]:
			v += 0.8 * float(PESOS.get(ef["ind"], 0.0)) * float(ef["delta"])
	return v + 0.3 * float(op.get("relacion", 0.0))


static func _opcion(ev: Dictionary, politica: String, rng: RandomNumberGenerator) -> int:
	## Cómo decide cada política ante un evento con opciones: azar elige al azar, humano acierta ~70 % de las veces, el resto maximiza el valor esperado.
	var ops: Array = ev["opciones"]
	if politica == "azar" or (politica == "humano" and rng.randf() < 0.3):
		return rng.randi_range(0, ops.size() - 1)
	if politica == "pasivo":
		return 0
	var mejor := 0
	var mejor_v := -1.0e9
	for i in range(ops.size()):
		var v := _valor_opcion(ops[i])
		if v > mejor_v:
			mejor_v = v
			mejor = i
	return mejor


static func _prob_ley(motor: MotorTurno, tipo_ley: String) -> float:
	var p := motor.legal.prob_aprobacion(motor.estado, tipo_ley)
	return float(p["senado"]) * float(p["camara"])


static func _sala_mejor(motor: MotorTurno, act: Dictionary, libres: Array[int]) -> int:
	## §R7: en la sala de crisis el bot no ve la calidad de cada opción: elige el mejor efecto a la vista más su eco (antes, la primera).
	var ops: Array = motor.mod.sala.tipo(String(act["tipo"]))["etapas"][int(act["etapa"])]["opciones"]
	var mejor := libres[0]
	var mejor_v := -1.0e9
	for i in libres:
		var o: Dictionary = ops[i]
		var v := 0.0
		for ef in o["efectos"]:
			v += float(PESOS.get(ef["ind"], 0.0)) * float(ef["delta"])
		if o.has("eco"):
			v += float(PESOS.get(o["eco"]["ind"], 0.0)) * float(o["eco"]["delta"]) * float(o["eco"]["semanas"])
		if v > mejor_v:
			mejor_v = v
			mejor = i
	return mejor


static func _legislar(motor: MotorTurno) -> void:
	## R1-equilibrio: presenta con urgencia suma solo si le queda capital sobre la reserva, y pesa la probabilidad de aprobación
	## (como _valor_ley); antes presentaba a ciegas cada semana y se quedaba sin capital.
	var urg := "suma" if motor.estado.ind("capital") >= RESERVA_CAPITAL + 2.0 * float(motor.agenda.urgencia("suma")["costo_capital"]) + 20.0 else "simple"  # la urgencia solo con capital de sobra
	var n_urg := (motor.catalogo_leyes["agenda"]["urgencias"] as Array).find(motor.agenda.urgencia(urg))
	var mejor := ""
	var mejor_v := 0.0
	for e in motor.agenda.agenda_catalogo():
		var p: float = e["urgencias"][n_urg]["prob"]  # el catálogo ya trae la probabilidad de cada urgencia (prob_estimada)
		var c: Dictionary = motor._cartas_por_id[e["carta_id"]]
		if p < PROB_MIN_AGENDA or not motor.legal.presupuesto_carta(c, motor.estado).is_empty():
			continue  # el panel muestra la probabilidad: un proyecto que probablemente cae no se presenta; sin caja fiscal, tampoco
		var v := _valor(c, motor.estado) * p - (1.0 - p) * float(PESOS["capital"]) * float(motor.catalogo_leyes["congreso"]["penal_capital_rechazo"]) / float(c["costo_pa"])
		if v > mejor_v and int(e["costo_mov"]) <= motor.estado.pa_actual:
			mejor_v = v
			mejor = String(e["carta_id"])
	if mejor != "":
		motor.agenda.presentar(mejor, urg)


static func _estrat_presupuesto(motor: MotorTurno) -> void:
	## Presupuesto extra: si el fiscal está sano y hay cupo, al ministerio con más proyectos de su sector, con el nivel más barato posible.
	var pan := motor.presupuesto.panel()
	if motor.estado.ind("fiscal") < 55.0 or int(pan["simultaneos"]) >= int(pan["max_simultaneos"]):
		return
	var mejor: Dictionary = {}
	for f in pan["ministerios"]:
		if bool(f["puede_asignar"]) and not bool(f["activo"]) and (mejor.is_empty() or (f["candidatos"] as Array).size() > (mejor["candidatos"] as Array).size()):
			mejor = f
	if not mejor.is_empty() and not (mejor["candidatos"] as Array).is_empty():
		motor.presupuesto.asignar(String(mejor["slot"]), String(mejor["niveles_posibles"][0]))


static func _estrat_balas(motor: MotorTurno) -> void:
	## Balas de plata: usa la primera disponible (versión completa) cuando quedan usos y no hay enfriamiento.
	if motor.balas.usos_restantes() <= 0 or motor.balas.semanas_de_espera() > 0:
		return
	for it in motor.balas.baul()["items"]:
		if bool(it["disponible"]) and not bool(it["usada"]):
			motor.balas.usar(String(it["id"]))
			return


static func _delegar(motor: MotorTurno) -> void:
	## Delega las mejores cartas en el ministro afín del gabinete (sin gastar movimientos; puede salir mal).
	var est := motor.estado
	for _n in range(int(motor.catalogo_leyes["delegacion"]["max_por_turno"])):
		var mejor := -1
		var ministro := ""
		var mejor_v := 0.0
		for i in range(est.mano.size()):
			var c: Dictionary = est.mano[i]
			if motor.es_unica(c) and est.cartas_ejecutadas.has(String(c["id"])) or c.has("obra") or FrenoDelegacion.de_carta(motor, c) != "" or BotsSistemas.vetada(c):
				continue  # el panel avisa cuando el ministro no puede (sin capacidad de obras o sin visto bueno de Hacienda)
			for id in est.gabinete:
				if motor.catalogo_ministros[id]["categoria_afin"] == c["categoria"] and _valor(c, est) > mejor_v:
					mejor_v = _valor(c, est)
					mejor = i
					ministro = String(id)
		if mejor < 0:
			return
		motor.delegar_carta(mejor, ministro)


static func _internos(motor: MotorTurno) -> void:
	## Movimientos internos: cumplir la meta más barata (desde RESERVA_METAS), bajar errores si el riesgo es alto y acelerar la obra más avanzada.
	var est := motor.estado
	if est.ind("capital") >= RESERVA_METAS:
		var metas := motor.movimientos.metas_disponibles()
		metas.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["costo_mov"]) < int(b["costo_mov"]))
		for mt in metas.slice(0, 1):  # la más barata
			motor.buscar_meta(String(mt["id"]))
	if est.ind("capital") < RESERVA_CAPITAL:
		return  # R1-equilibrio: los internos cuestan capital; el jugador competente no lo gasta por debajo de su reserva (el Congreso lo pide)
	if est.ind("riesgo_ejecucion") > 30.0:
		motor.reducir_errores()
	if not est.obras_en_curso.is_empty():
		motor.acelerar_proyecto(0)
	if est.ind("riesgo_ejecucion") > 30.0:
		motor.reducir_errores()


static func _cuotas(motor: MotorTurno) -> void:
	## Entrega a cada aliado los ministerios y asesores que pide (lo que haría una persona atenta); se revisa cada turno por si hubo renuncias.
	var est := motor.estado
	for id in est.coalicion.keys():
		var pet: Dictionary = motor.coalicion.partidos[id]["peticion"]
		var c: Dictionary = est.coalicion[id]
		for mid in est.gabinete:
			if c["ministros"].size() >= int(pet["ministerios"]):
				break
			motor.asignar_cuota(String(id), "ministerio", String(mid))
		for aid in est.asesores:
			if c["asesores"].size() >= int(pet["asesores"]):
				break
			motor.asignar_cuota(String(id), "asesor", String(aid))


static func _balas(motor: MotorTurno) -> void:
	## Medición de dominancia: usa toda bala disponible apenas se puede (el peor caso de «usar siempre»).
	for it in motor.balas.baul()["items"]:
		if bool(it["disponible"]):
			motor.balas.usar(String(it["id"]))
			return


static func _presupuesto(motor: MotorTurno) -> void:
	for f in motor.presupuesto.panel()["ministerios"]:
		if not bool(f["activo"]) and not (f["niveles_posibles"] as Array).is_empty():
			motor.presupuesto.asignar(String(f["slot"]), String((f["niveles_posibles"] as Array).back()))


static func _ley_presupuestos(motor: MotorTurno, politica: String, rng: RandomNumberGenerator) -> void:
	## Azar elige una orientación al azar; el resto ajusta a la caja: austera si está baja, expansiva si sobra, neutra en medio.
	var orden: Array = motor.catalogo_leyes["ley_presupuestos"]["orden"]
	var f := motor.estado.ind("fiscal")
	var o := "austero" if f < 25.0 else ("expansivo" if f > 60.0 else "neutro")
	if politica == "azar":
		o = String(orden[rng.randi() % orden.size()])
	motor.mod.ley_presupuestos.presentar(o)


static func _consulta(motor: MotorTurno, politica: String, rng: RandomNumberGenerator) -> void:
	## §R7: consultas de ministros. Azar responde al azar; humano responde 7 de cada 10; el resto da presupuesto si le sobra caja, si no
	## aprueba si hay capital y, si no hay ninguno de los dos, pospone (que ahora cuesta).
	if politica == "azar":
		motor.mod.consultas.responder(["aprobar", "presupuesto", "posponer"][rng.randi_range(0, 2)])
		return
	if posponer_todo or (politica == "humano" and rng.randf() < 0.3):
		return
	if responder_siempre and (bool(motor.mod.consultas.responder("aprobar")["ok"]) or bool(motor.mod.consultas.responder("presupuesto")["ok"])):
		return
	# §R12: posponer dos seguidas hace renunciar al ministro: el jugador competente responde mientras le alcance
	if motor.estado.ind("fiscal") >= 20.0 and bool(motor.mod.consultas.responder("presupuesto")["ok"]):
		return
	if motor.estado.ind("capital") >= 8.0 and bool(motor.mod.consultas.responder("aprobar")["ok"]):
		return
	motor.mod.consultas.responder("posponer")


static func _extras(motor: MotorTurno) -> void:
	## Política "completo": además de jugar cartas como el codicioso usa asesores, coalición, delegación y movimientos internos.
	var est := motor.estado
	if usar_balas:
		_balas(motor)
	if usar_presupuesto and est.etapa == "gobierno":
		_presupuesto(motor)
	if est.turno_actual == 1:
		var ids: Array = motor.equipo.asesores.keys()
		ids.sort()
		for id in ids.slice(0, 3):
			motor.contratar_asesor(String(id))
		var pids: Array = motor.coalicion.partidos.keys()
		pids.sort_custom(func(a: String, b: String) -> bool: return motor.coalicion.afinidad(a) > motor.coalicion.afinidad(b))
		for id in pids.slice(0, 2):
			motor.unirse_coalicion(String(id))
	_cuotas(motor)
	if sin_extras_semanales:
		return  # ablación (R1-integración): la misma estrategia de coalición sin las acciones de cada semana
	for _d in range(0 if BotsSistemas.sin_delegar else 2):  # delegar las cartas más baratas en el ministro con menor probabilidad de fallo
		if est.mano.is_empty() or est.gabinete.is_empty():
			break
		var mejor_m := ""
		var mejor_p := 2.0
		for mid in est.gabinete:
			var pf := motor.prob_fallo_delegacion(0, String(mid))
			if pf < mejor_p:
				mejor_p = pf
				mejor_m = String(mid)
		if not bool(motor.delegar_carta(0, mejor_m)["ok"]):
			break
	if est.ind("capital") < RESERVA_CAPITAL:
		return  # R1-equilibrio: ver _internos
	if est.ind("riesgo_ejecucion") > 25.0:
		motor.reducir_errores()
	if not est.obras_en_curso.is_empty():
		motor.acelerar_proyecto(0)
	var metas := motor.movimientos.metas_disponibles()
	if not metas.is_empty():
		motor.buscar_meta(String(metas[0]["id"]))


static func jugar_turno(motor: MotorTurno, politica: String, rng: RandomNumberGenerator) -> void:
	var est := motor.estado; BotsSistemas.cartas(motor, politica)  # §IN y §VC: indultos y cartas de vecinos
	for ev in motor.ultimos_eventos:  # decisiones de eventos con opciones: el bot elige la primera (azar: una al azar)
		if ev.has("opciones") and not est.decisiones.has(String(ev["id"])):
			motor.eventos.decidir(String(ev["id"]), _opcion(ev, politica, rng))
	var guardia := 4  # sala de crisis (15-dic-2026): el bot decide las cuatro horas (azar: una al azar; el resto, la primera disponible)
	while guardia > 0 and est.etapa == "gobierno" and not motor.mod.sala.pendiente().is_empty():
		guardia -= 1
		var act := motor.mod.sala.pendiente()
		var libres: Array[int] = []
		for o in motor.mod.sala.opciones_etapa(String(act["tipo"]), int(act["etapa"]), act["marcas"]):
			if bool(o["disponible"]):
				libres.append(int(o["idx"]))
		motor.mod.sala.decidir(libres[rng.randi() % libres.size()] if politica == "azar" else (BotsSistemas.sala_prudente(motor, act, libres) if politica == "prudente" else _sala_mejor(motor, act, libres)))
	if est.etapa == "gobierno" and motor.mod.ley_presupuestos.pendiente():  # revisión 22-dic (A13): no presentarla ya cuesta
		_ley_presupuestos(motor, politica, rng)
	if est.etapa == "gobierno" and politica != "pasivo" and not motor.mod.consultas.pendiente().is_empty():  # §R7: posponer ya cuesta
		_consulta(motor, politica, rng)
	var max_jugadas := 12
	var usa_redes := politica == "completo" or politica == "experto"; var reserva := -1.0  # R1: redes; §R12: el prudente no juega cartas que dejan la caja bajo esta reserva
	if politica == "humano":  # jugador casual: a veces no juega la semana y rara vez usa más de 3 cartas ni las mecánicas avanzadas
		if rng.randf() < 0.2:
			return
		politica = "codicioso"
		max_jugadas = 3
	elif politica == "ahorrador":  # BL: en gobierno juega solo las semanas pares (guarda los movimientos) y gasta todo de golpe
		if est.etapa == "gobierno" and est.turno_actual % 2 == 1:
			return
		politica = "codicioso"
		max_jugadas = 24
	elif politica == "legislador":  # BM: además de jugar sus cartas, presenta la mejor ley del catálogo con urgencia suma cada semana
		politica = "codicioso"
		if est.etapa == "gobierno":
			_legislar(motor)
	elif politica == "estratega":  # BM + balas + presupuesto: usa a la vez la agenda legislativa, las balas de plata y el presupuesto extra a ministerios
		politica = "codicioso"
		if est.etapa == "gobierno":
			_legislar(motor)
			_estrat_presupuesto(motor)
			_estrat_balas(motor)
	elif politica == "estratega_max":  # peor caso: agenda + todas las balas apenas se puede + el mayor extra a todos los ministerios
		politica = "codicioso"
		if est.etapa == "gobierno":
			_legislar(motor)
			_presupuesto(motor)
			_balas(motor)
	elif politica == "completo" or politica == "experto" or politica == "sistemas" or politica == "balas" or politica == "prudente":  # §R8/§R12: experto + sistemas
		var sis := politica
		reserva = BotsSistemas.reserva if politica == "prudente" else -1.0
		if politica != "completo" and est.etapa == "campana" and est.turno_actual == 1 and est.ciclo == 1:
			motor.elegir_gabinete(Array(motor.gabinete.rellenar([], "eficaz").map(func(n: Dictionary) -> String: return String(n["id"]))))  # gabinete de máxima eficacia
		politica = "codicioso"
		if est.etapa == "gobierno":
			_extras(motor)
			BotsSistemas.jugar(motor, sis)
	if est.etapa == "gobierno" and politica != "azar" and politica != "pasivo":
		_internos(motor)
		BotsSistemas.delegar(motor)  # 26-dic: primero los encargos propios de los ministros, después delegar cartas (Bots._delegar)
	var guard := 0
	while guard < max_jugadas and not est.mano.is_empty():
		guard += 1
		var mejor := -1
		var mejor_v := -1.0e9
		for i in range(est.mano.size()):
			if motor.costo_carta(est.mano[i]) > est.pa_actual:
				continue
			var c: Dictionary = est.mano[i]
			if est.etapa == "gobierno" and (motor.es_unica(c) and est.cartas_ejecutadas.has(String(c["id"])) or BotsSistemas.vetada(c)):
				continue
			var caja := motor.legal.presupuesto(c["efectos"], est) if est.etapa == "gobierno" else {}
			if not caja.is_empty() and not motor.cartas._version_viable(c, caja):
				continue  # sin caja fiscal la carta se rechaza (fiscal_insuficiente): el jugador la ve marcada y elige otra
			if est.etapa == "gobierno" and MotorCartas.costo_capital(c) > est.ind("capital"):
				continue  # sin capital político la carta se rechaza (capital_carta_insuficiente, revisión 16-dic)
			if austero and est.etapa == "gobierno" and c["efectos"].any(func(ef: Dictionary) -> bool: return ef["ind"] == "fiscal" and float(ef["delta"]) < 0.0):
				continue
			if reserva > 0.0 and est.etapa == "gobierno" and est.ind("fiscal") + BotsSistemas.fiscal_de(c["efectos"]) < reserva and BotsSistemas.fiscal_de(c["efectos"]) < 0.0:
				continue  # §R12: el prudente guarda una reserva de caja (no se endeuda por una carta)
			if est.etapa == "gobierno" and politica != "azar" and c["requisitos"]["ley"] != null and _prob_ley(motor, String(c["requisitos"]["ley"])) < 0.35:
				continue  # §R7: la carta muestra su probabilidad en el Congreso; con apoyo muy bajo, quien juega con cuidado no la presenta
			if c.has("obra") and est.etapa == "gobierno" and politica != "azar" and est.obras_en_curso.size() >= int(motor.catalogo_leyes["dinamica"]["max_obras_concurrentes"]):
				continue  # el jugador competente no satura la capacidad de ejecución con obras simultáneas
			var v := rng.randf() if politica == "azar" else _valor(c, est)
			if est.etapa == "gobierno" and politica != "azar" and c["requisitos"]["ley"] != null:
				v = _valor_ley(motor, c, v)
			if v > mejor_v:
				mejor_v = v
				mejor = i
		if mejor < 0 or politica == "pasivo":
			break
		if est.etapa == "gobierno" and politica != "azar" and mejor_v <= 0.0:
			break  # un jugador competente no juega cartas que le hacen daño: guarda los movimientos
		var region := ""
		if est.etapa == "campana" and not motor.regiones.catalogo.is_empty():
			region = String(motor.regiones.catalogo[rng.randi_range(0, motor.regiones.catalogo.size() - 1)]["id"]) if politica == "azar" else _region_objetivo(motor)
		motor.jugar_carta(mejor, "", region)
	if usa_redes and not sin_extras_semanales and est.etapa == "gobierno" and motor.redes.restantes() > 0 and est.pa_actual >= motor.redes.costo_mov():
		motor.redes.interactuar(-1, "logro")  # R1-equilibrio: el bot completo publica un logro con los movimientos que le sobran
	for pid in est.propuestas_abiertas.duplicate():
		if est.etapa == "gobierno" and politica != "azar" and est.obras_en_curso.size() >= int(motor.catalogo_leyes["dinamica"]["max_obras_concurrentes"]):
			break
		var vs := ["A", "B", "C"]
		motor.aprobar_propuesta(pid, vs[rng.randi_range(0, 2)] if politica == "azar" else "C")


static func _region_objetivo(motor: MotorTurno) -> String:
	## Estrategia electoral: reforzar la región más poblada con menor aprobación relativa.
	var mejor := ""
	var mejor_v := -1.0
	for r in motor.regiones.catalogo:
		var v := float(motor.regiones.pesos[r["id"]]) * (100.0 - float(motor.estado.aprobacion_regional[r["id"]]))
		if v > mejor_v:
			mejor_v = v
			mejor = String(r["id"])
	return mejor


static func partida_completa(datos: Dictionary, semilla: int, politica: String, dificultad: String = "", afiliacion: String = "") -> MotorTurno:
	## politica = "campaña" o "campaña>gobierno" (p. ej. "codicioso>pasivo"). afiliacion vacía = partido de siempre (sin PR-01).
	var partes := politica.split(">")
	var pol_camp := partes[0]
	var pol_gob := partes[partes.size() - 1]
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla * 31 + 7
	var respuestas: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		respuestas.append(p["opciones"][rng.randi_range(0, 2)])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", respuestas, datos["ideologia"])
	if afiliacion != "":
		var base: Dictionary = datos["coalicion"][semilla % (datos["coalicion"] as Array).size()] if afiliacion == "existente" else {}
		partido = GeneradorPartido.construir_partido_afiliado(afiliacion, base, "Partido Prueba", "PRU", "metropolitana", respuestas, datos["ideologia"], datos["leyes"]["afiliacion"])
	if dificultad != "":
		partido["dificultad"] = dificultad
	var motor := Partida.crear(datos, semilla, partido)
	var est := motor.estado
	jugar_previa(motor)
	for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
		jugar_turno(motor, pol_camp, rng)
		motor.terminar_turno()
	if elegir(motor, datos, pol_camp, rng):
		while est.etapa == "gobierno":
			jugar_turno(motor, pol_gob, rng)
			motor.terminar_turno()
	return motor


static func jugar_previa(motor: MotorTurno) -> void:
	## Etapa previa (§DZ), si la partida la tiene: inscribe listas completas con la cuota cumplida y pasa las semanas hasta la campaña.
	if motor.estado.etapa != "previa":
		return
	motor.mod.previa.inscribir_todas()
	while motor.estado.etapa == "previa":
		motor.terminar_turno()


static func elegir(motor: MotorTurno, datos: Dictionary, politica: String, rng: RandomNumberGenerator) -> bool:
	## Resuelve la elección con su posible segunda vuelta (4 semanas más de campaña). true si llega al gobierno.
	var r := motor.resolver_eleccion_presidencial()
	if bool(r["balotaje"]):
		motor.iniciar_turno()
		for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_balotaje"])):
			jugar_turno(motor, politica, rng)
			motor.terminar_turno()
		r = motor.resolver_eleccion_presidencial()
	if bool(r["electo"]):
		motor.iniciar_turno()
	return bool(r["electo"])
