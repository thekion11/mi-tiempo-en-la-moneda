class_name ModoHistoria
extends RefCounted
## Modo historia (ronda 13, «Súmalas todas», dueño, 16-dic-2026): escenarios cortos de un año de gobierno con un punto de partida
## fijo (partido, indicadores, economía y obras heredadas) y de 3 a 5 objetivos medibles. Reusa la partida corta (52 semanas de
## gobierno, leyes.json › partida_corta) y, como el desafío de la semana, escribe en el partido todo lo que cambia la simulación:
## el guardado se reproduce sin leer leyes.json › modo_historia, que es solo presentación (objetivos y calificación).
## La única función que toca el motor es `aplicar_inicio`, que Partida.crear llama; el resto solo lee el estado.

const OPS := ["<=", ">="]


static func escenarios(leyes: Dictionary) -> Array:
	## Escenarios del modo historia en el orden de los datos ([] si la sección no existe).
	return (leyes.get("modo_historia", {}) as Dictionary).get("escenarios", [])


static func escenario(leyes: Dictionary, id: String) -> Dictionary:
	## Escenario `id` de leyes.json › modo_historia; {} si no existe.
	for e in escenarios(leyes):
		if String(e["id"]) == id:
			return e
	return {}


static func id_de(estado: EstadoSimulacion) -> String:
	## Escenario de la partida ('' si no es del modo historia): lo lleva escrito el partido inicial.
	var h: Variant = estado.partido.get("historia")
	return String((h as Dictionary).get("id", "")) if h is Dictionary else ""


static func partido(esc: Dictionary, datos: Dictionary) -> Dictionary:
	## Partido inicial del escenario: partido propio con su ideología, habilidad y dificultad, partida corta sin etapa previa, los
	## indicadores de partida (valores absolutos) y «historia» {id, economia, obras} para el empuje inicial y el guardado.
	var leyes: Dictionary = datos["leyes"]
	var preguntas: Array = datos["ideologia"]["preguntas"]
	var idx: Array = esc.get("respuestas", [])
	var resp: Array[Dictionary] = []
	for i in range(preguntas.size()):
		var ops: Array = preguntas[i]["opciones"]
		resp.append(ops[clampi(int(idx[i]) if i < idx.size() else ops.size() / 2, 0, ops.size() - 1)])
	var pt: Dictionary = esc["partido"]
	var p := GeneradorPartido.construir_partido_afiliado("propio", {}, String(pt["nombre"]), String(pt["sigla"]), String(pt["region"]), resp, datos["ideologia"], leyes["afiliacion"])
	var colores: Array = leyes["habilidades"]["colores"]
	GeneradorPartido.aplicar_habilidad(p, String(pt["habilidad"]), String(colores[clampi(int(pt.get("color", 0)), 0, colores.size() - 1)]), leyes["habilidades"])
	p["dificultad"] = String(esc.get("dificultad", "normal"))
	p["duracion"] = "corta"
	p["previa"] = false
	p["semana_partido"] = false
	if pt.has("escanos_propios"):
		p["escanos_propios"] = int(pt["escanos_propios"])
	var ind: Dictionary = p["indicadores_iniciales"]
	for k in (esc.get("indicadores", {}) as Dictionary):
		if ind.has(k):
			ind[k] = float(esc["indicadores"][k])
	p["historia"] = {"id": String(esc["id"]), "economia": (esc.get("economia", {}) as Dictionary).duplicate(), "obras": (esc.get("obras", []) as Array).duplicate(true)}
	return p


static func aplicar_inicio(motor: MotorTurno, partido_ini: Dictionary) -> void:
	## Punto de partida de un escenario, leído del partido guardado: la partida empieza en la semana 1 de gobierno (sin etapa previa
	## ni campaña), con el empuje a la economía y las obras heredadas a medio camino. Sin «historia» no hace nada.
	var h: Variant = partido_ini.get("historia")
	if not (h is Dictionary):
		return
	var est := motor.estado
	est.etapa = "gobierno"
	est.turno_actual = 1
	est.dia_actual = 1
	DesafioSemanal.empujar(motor, (h as Dictionary).get("economia"))
	for o in (h as Dictionary).get("obras", []):
		var total := int(o["dias_totales"])
		motor.obras.iniciar(est, String(o["nombre"]), total, String(o["region"]), "", o.get("efectos_final", []),
				{"dias_avanzados": clampi(roundi(float(o.get("avance", 0.0)) * total), 0, total - 1), "historia": String(o["id"])})


static func _inicio_eco(motor: MotorTurno, id: String) -> float:
	var serie: Array = motor.estado.economia.get("serie", [])
	return float(serie[0]["valores"].get(id, motor.economia.valor(id))) if not serie.is_empty() else motor.economia.valor(id)


static func _hacia(inicio: float, actual: float, meta: float, op: String) -> float:
	## Avance de 0 a 1 hacia la meta: «>=» sube hacia el valor; «<=» baja desde el valor de partida hasta el valor.
	if op == ">=":
		return clampf(actual / meta, 0.0, 1.0) if meta > 0.0 else (1.0 if actual >= meta else 0.0)
	if inicio <= meta:
		return 1.0 if actual <= meta else 0.0
	return clampf((inicio - actual) / (inicio - meta), 0.0, 1.0)


static func _minimo_semanal(motor: MotorTurno) -> float:
	## Aprobación más baja al cierre de las semanas de gobierno del periodo (registro «cierre_turno»; INF si aún no cierra ninguna).
	var reg := motor.estado.registro_acciones
	var res := INF
	for i in range(Desenlaces.desde_periodo(reg), reg.size()):
		var a: Dictionary = reg[i]
		if String(a["tipo"]) == "cierre_turno" and String(a["etapa"]) == "gobierno":
			res = minf(res, float(a["detalle"].get("aprobacion", INF)))
	return res


static func _leyes(motor: MotorTurno, categoria: String) -> Array[String]:
	var res: Array[String] = []
	for c in Desenlaces.leyes_del_periodo(motor):
		if RegistroLeyes.es_ley(motor, c) and (categoria == "" or String(motor._cartas_por_id[c].get("categoria", "")) == categoria):
			res.append(c)
	return res


static func objetivo(motor: MotorTurno, o: Dictionary, terminado: bool) -> Dictionary:
	## Estado de un objetivo: {id, tipo, texto, pista, estado (logrado | en_camino | pendiente | fallido), fraccion 0..1, actual, meta,
	## dato, op, minimo (aprobación mínima: la semana más baja), tramite (ley en el Congreso)}. Los de cierre (indicador, economía,
	## aprobación mínima) se deciden al terminar el año.
	var est := motor.estado
	var tipo := String(o["tipo"])
	var meta := float(o.get("valor", o.get("n", 1)))
	var actual := 0.0
	var fr := 0.0
	var logrado := false
	var vigente := false  # cumple hoy un objetivo de cierre
	var roto := false
	var tramite := false
	var minimo := INF
	match tipo:
		"indicador", "economia":
			var dato := String(o["dato"])
			var op := String(o.get("op", ">="))
			actual = est.ind(dato) if tipo == "indicador" else motor.economia.valor(dato)
			var inicio := float(est.partido["indicadores_iniciales"].get(dato, actual)) if tipo == "indicador" else _inicio_eco(motor, dato)
			vigente = actual <= meta if op == "<=" else actual >= meta
			fr = _hacia(inicio, actual, meta, op)
		"aprobacion_minima":
			minimo = _minimo_semanal(motor)
			actual = est.ind("aprobacion")
			roto = minimo < meta
			vigente = not roto and actual >= meta
			fr = 0.0 if roto else clampf(minf(actual, minimo) / maxf(meta, 1.0), 0.0, 1.0)
		"ley":
			var cartas: Array = o.get("cartas", [])
			logrado = _leyes(motor, "").any(func(c: String) -> bool: return cartas.has(c))
			tramite = not logrado and (est.agenda + est.proyectos_ley).any(func(p: Dictionary) -> bool: return cartas.has(String(p["carta_id"])))
			actual = 1.0 if logrado else 0.0
			fr = actual if logrado else (0.5 if tramite else 0.0)
		"leyes":
			actual = float(_leyes(motor, String(o.get("categoria", ""))).size())
			logrado = actual >= meta
			fr = clampf(actual / maxf(meta, 1.0), 0.0, 1.0)
		"metas":
			var sector := String(o["sector"])
			for id in est.metas_cumplidas:
				if String((motor.movimientos.metas.get(id, {}) as Dictionary).get("sector", "")) == sector:
					actual += 1.0
			logrado = actual >= meta
			fr = clampf(actual / maxf(meta, 1.0), 0.0, 1.0)
		"obra":
			meta = 1.0
			for ob in est.obras_terminadas:
				logrado = logrado or String(ob.get("historia", "")) == String(o["obra"])
			for ob in est.obras_en_curso:
				if String(ob.get("historia", "")) == String(o["obra"]):  # al 100 % ya está construida: se inaugura en el avance siguiente
					actual = minf(1.0, float(ob["dias_avanzados"]) / maxf(1.0, float(ob["dias_totales"])))
					logrado = logrado or actual >= 1.0
			if logrado:
				actual = 1.0
			fr = actual
	var estado := "pendiente"
	if logrado:
		estado = "logrado"
	elif roto or (terminado and not (vigente and est.etapa == "fin_mandato")):
		estado = "fallido"
	elif vigente:
		estado = "logrado" if terminado else "en_camino"
	return {"id": String(o.get("id", tipo)), "tipo": tipo, "texto": String(o.get("texto", "")), "pista": String(o.get("pista", "")), "estado": estado,
		"fraccion": 1.0 if estado == "logrado" else fr, "actual": actual, "meta": meta, "dato": String(o.get("dato", "")), "op": String(o.get("op", ">=")),
		"minimo": minimo, "tramite": tramite}


static func objetivos(motor: MotorTurno, leyes: Dictionary) -> Array[Dictionary]:
	## Objetivos del escenario de la partida con su estado ([] si no es del modo historia o el escenario ya no existe).
	var esc := escenario(leyes, id_de(motor.estado))
	var res: Array[Dictionary] = []
	var terminado := not MotorTurno.ETAPAS_JUEGO.has(motor.estado.etapa)
	for o in esc.get("objetivos", []):
		res.append(objetivo(motor, o, terminado))
	return res


static func calificacion(leyes: Dictionary, cumplidos: int, total: int, caido: bool) -> Dictionary:
	## {estrellas, nombre} según la fracción de objetivos cumplidos (leyes.json › modo_historia › calificaciones); un gobierno caído vale 0.
	var cfg: Dictionary = leyes.get("modo_historia", {})
	if caido:
		return (cfg.get("caido", {"estrellas": 0, "nombre": ""}) as Dictionary).duplicate()
	var fr := float(cumplidos) / float(maxi(1, total))
	for c in cfg.get("calificaciones", []):
		if fr >= float(c["min"]) - 0.0001:
			return {"estrellas": int(c["estrellas"]), "nombre": String(c["nombre"])}
	return {"estrellas": 0, "nombre": ""}


static func resultado(motor: MotorTurno, leyes: Dictionary) -> Dictionary:
	## Resumen del escenario: {id, nombre, cumplidos, en_camino, total, semana, semanas, terminado, estrellas, calificacion}.
	## Antes del final, las estrellas son las que tendrías si el año terminara hoy.
	var est := motor.estado
	var lista := objetivos(motor, leyes)
	var cumplidos := lista.filter(func(o: Dictionary) -> bool: return String(o["estado"]) == "logrado").size()
	var en_camino := lista.filter(func(o: Dictionary) -> bool: return String(o["estado"]) == "en_camino").size()
	var terminado := not MotorTurno.ETAPAS_JUEGO.has(est.etapa)
	var c := calificacion(leyes, cumplidos + (0 if terminado else en_camino), lista.size(), est.etapa == "crisis")
	return {"id": id_de(est), "nombre": String(escenario(leyes, id_de(est)).get("nombre", "")), "cumplidos": cumplidos, "en_camino": en_camino,
		"total": lista.size(), "semana": mini(est.turno_actual, motor.turnos_mandato()), "semanas": motor.turnos_mandato(), "terminado": terminado,
		"estrellas": int(c["estrellas"]), "calificacion": String(c["nombre"])}
