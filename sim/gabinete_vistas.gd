class_name GabineteVistas
extends RefCounted
## Consultas del gabinete que son solo salida para la interfaz (no cambian el estado): transición por confirmar, efecto semanal de un gabinete,
## ficha de un candidato y efecto de nombrarlo. Salieron de MotorGabinete por su tope de líneas (§EX); MotorGabinete conserva atajos con el mismo nombre.


static func pendiente_confirmar(g: MotorGabinete) -> bool:
	## Solo salida: true en la transición, o sea recién ganada la elección (turno 1 de gobierno) y sin nombrar gabinete desde la votación. La pantalla del gabinete
	## se muestra entonces; confirmar el que viene preseleccionado también cuenta (se llama a `elegir` con esos mismos ids y queda registrado). Se deduce del historial: sirve tras recargar.
	var est := g.m.estado
	if est.etapa != "gobierno" or est.turno_actual != 1:
		return false
	for i in range(est.entradas.size() - 1, -1, -1):
		var tipo := String(est.entradas[i]["tipo"])
		if tipo == "gabinete":
			return false
		if tipo == "eleccion":
			return true
	return InicioEscenario.es_gobierno(est.partido.get("escenario")) and est.ciclo == 1  # escenario que empieza en el gobierno (§FD): su primer gabinete; sin él, nada que confirmar


static func efecto_semanal_de(g: MotorGabinete, ids: Array) -> Dictionary:
	## Solo salida (no cambia el estado): efecto semanal que daría este gabinete por estilos y afinidad, {indicador: delta}; lo mismo que aplica `amanecer`.
	var cfg: Dictionary = g._cfg()["identidad"]
	var res := {}
	var afin := 0.0
	for id in ids:
		var est: Dictionary = cfg["estilos"].get(String(g.m.catalogo_ministros[id].get("estilo", "")), {})
		for ind in est.keys():
			res[ind] = float(res.get(ind, 0.0)) + float(est[ind])
		afin += g.afinidad(String(id))
	if not ids.is_empty():
		res["cohesion"] = float(res.get("cohesion", 0.0)) + float(cfg["peso_afinidad"]) * (afin / float(ids.size()) - 0.5)
	return res


static func ficha_candidato(g: MotorGabinete, id: String) -> Dictionary:
	## Solo salida: lo que el motor sabe de un candidato para mostrarlo (alias, cartera, estilo, afinidad 0 a 1 con tu partido, ahorro y bono, riesgo
	## de escándalo y partido: id de data/coalicion.json o «independiente»).
	var mi: Dictionary = g.m.catalogo_ministros[id]
	return {"id": id, "alias": mi["alias"], "cartera": mi["cartera"], "ministerio": mi["ministerio"], "estilo": mi.get("estilo", ""), "rasgo": mi.get("rasgo", ""),
			"categoria_afin": mi["categoria_afin"], "afinidad": g.afinidad(id), "reduccion_costo_pa": int(mi["reduccion_costo_pa"]),
			"bono_ejecucion": float(mi["bono_ejecucion"]), "riesgo_escandalo": float(mi["riesgo_escandalo"]),
			"partido": String(mi.get("partido", "independiente"))}


static func efecto_de_nombrar(g: MotorGabinete, id: String) -> Dictionary:
	## Solo salida: cómo cambiaría el efecto semanal del gabinete si nombraras a `id` (reemplaza al que ocupe su ministerio, o se suma si está vacío): {indicador: diferencia por semana}.
	var nuevo: Array = []
	for x in g.m.estado.gabinete:
		if g.slot_de(String(x)) != g.slot_de(id):
			nuevo.append(x)
	nuevo.append(id)
	var antes := efecto_semanal_de(g, g.m.estado.gabinete)
	var despues := efecto_semanal_de(g, nuevo)
	var dif := {}
	for k in despues.keys() + antes.keys():
		var d := float(despues.get(k, 0.0)) - float(antes.get(k, 0.0))
		if not is_zero_approx(d):
			dif[k] = d
	return dif


static func bloqueo(g: MotorGabinete, carta: Dictionary) -> Dictionary:
	## Única regla de disponibilidad: {} si la carta circula; si no, {"codigo": gabinete|anio_desde|anio_hasta|evento|fiscal|meta, "valor": ...}.
	var _m: MotorTurno = g._ref.get_ref()
	var cat := String(carta["categoria"])
	var oposicion := _m.estado.etapa == "oposicion"
	if oposicion != (cat == "oposicion"):  # en oposición solo circulan sus cartas; en campaña y gobierno, nunca
		return {"codigo": "etapa", "valor": "oposicion" if cat == "oposicion" else "gobierno"}
	if oposicion:
		return {}
	if not g.categoria_activa(cat):
		return {"codigo": "gabinete", "valor": cat}
	var d: Variant = carta.get("disponibilidad", null)
	if d == null:
		return {}
	var anio := g.anio_gobierno()
	if d.get("anio_desde", null) != null and anio < int(d["anio_desde"]):
		return {"codigo": "anio_desde", "valor": int(d["anio_desde"])}
	if d.get("anio_hasta", null) != null and anio > int(d["anio_hasta"]):
		return {"codigo": "anio_hasta", "valor": int(d["anio_hasta"])}
	if d.get("evento", null) != null and not _m.estado.eventos_ocurridos.has(String(d["evento"])):
		return {"codigo": "evento", "valor": String(d["evento"])}
	if d.get("fiscal_min", null) != null and _m.estado.ind("fiscal") < float(d["fiscal_min"]):
		return {"codigo": "fiscal", "valor": float(d["fiscal_min"])}
	if d.get("meta", null) != null and not _m.estado.metas_cumplidas.has(String(d["meta"])):
		return {"codigo": "meta", "valor": String(d["meta"])}
	return {}
