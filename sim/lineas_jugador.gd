class_name LineasJugador
extends RefCounted
## Líneas de Metro del jugador (propuestas del Comité aprobadas): registro en el estado y limpieza de los nombres elegidos.
## Salió de MotorCartas para dejarle espacio (tope de líneas); mismo código.


static func registrar(_m: MotorTurno, prop: Dictionary, prop_id: String, variante: Dictionary, variante_id: String, custom: Dictionary, nombres: Dictionary, id_linea: String) -> void:
	## La línea aprobada (variante A/B/C o trazado propio) queda en el estado como línea del jugador: se dibuja en el mapa
	## en construcción y pasa a operativa al terminar su obra. Se reconstruye al reproducir el guardado (por eventos).
	var estaciones: Array = []
	if _m.grafo.listo():
		var ids: Array = custom["estaciones"] if not custom.is_empty() else _m.grafo.estaciones_base(variante)
		for id in ids:
			if _m.grafo.pos.has(id):
				estaciones.append([snappedf(_m.grafo.pos[id].x, 0.0001), snappedf(_m.grafo.pos[id].y, 0.0001)])
	var trazado: Array = []
	var propio: Array = _m.mod.lineas.trazado_comite(prop_id, String(custom["base"]), custom["estaciones"]) if not custom.is_empty() and _m.grafo.listo() else []
	for q in propio if not propio.is_empty() else variante["trazado"]:
		trazado.append([snappedf(float(q[0]), 0.0001), snappedf(float(q[1]), 0.0001)])
	var nom_est: Array = []
	var dados: Array = nombres.get("estaciones", [])
	if custom.is_empty() and not dados.is_empty() and dados.size() == (variante.get("estaciones_antes", []) as Array).size() and dados.size() != estaciones.size():
		dados = _reubicar(_m.grafo, dados, variante["estaciones_antes"], variante["estaciones"])
	for i in range(estaciones.size()):
		var n := String(dados[i]) if i < dados.size() else ""
		nom_est.append(n if n != "" else "Estación %d" % (i + 1))
	var nombre_linea := String(nombres.get("linea", ""))
	_m.estado.lineas_jugador.append({"id": id_linea, "nombre": nombre_linea if nombre_linea != "" else String(prop["titulo"]), "nombre_propio": nombre_linea != "",
			"prop": prop_id, "variante": variante_id, "trazado": trazado, "estaciones": estaciones, "nombres_estaciones": nom_est,
			"estado": "en_construccion", "dia_aprobacion": _m.estado.dia_actual})
	if not custom.is_empty():  # con qué tipo de línea se hace: el de la variante que se modificó
		_m.estado.lineas_jugador[-1]["base"] = String(custom["base"])
	_m.mod.metro.al_aprobar(_m.estado.lineas_jugador[-1], variante)


static func base_de(variante: Dictionary, custom: Dictionary) -> Dictionary:
	## La variante contra la que se mide un trazado propio. En las partidas de antes del 29-dic-2026, con las estaciones que tenía entonces
	## (`estaciones_antes`): su costo y su plazo no cambian al reproducirlas.
	if bool(custom.get("red_real", false)) or not variante.has("estaciones_antes"):
		return variante
	return variante.merged({"estaciones": variante["estaciones_antes"]}, true)


static func _reubicar(grafo: GrafoTrazado, dados: Array, antes: Array, ahora: Array) -> Array:
	## Partidas de antes del 29-dic-2026: la variante ganó estaciones en medio y cada nombre sigue en la suya, o en la que quedó más cerca.
	var res: Array = []
	res.resize(ahora.size())
	res.fill("")
	var libres: Array = ahora.duplicate()
	for exactas in [true, false]:
		for i in range(antes.size()):
			if ahora.has(antes[i]) != exactas or libres.is_empty():
				continue
			var mejor: String = antes[i]
			if not exactas:
				mejor = libres.reduce(func(a: String, b: String) -> String: return a if grafo.pos[a].distance_to(grafo.pos[antes[i]]) <= grafo.pos[b].distance_to(grafo.pos[antes[i]]) else b)
			libres.erase(mejor)
			res[ahora.find(mejor)] = dados[i]
	return res


static func limpiar_nombre(texto: String, maximo: int) -> String:
	## Nombre elegido por el jugador: sin saltos ni caracteres de control, espacios colapsados y con largo máximo.
	var t := ""
	for i in range(texto.length()):
		var c := texto.unicode_at(i)
		t += " " if c < 32 or c == 127 else texto[i]
	return " ".join(t.strip_edges().split(" ", false)).left(maximo)


static func nombres_limpios(nombres: Dictionary) -> Dictionary:
	## Nombres de la línea y sus estaciones, limpios y con largo máximo.
	var est: Array = []
	for n in nombres.get("estaciones", []):
		est.append(limpiar_nombre(String(n), 26))
	return {"linea": limpiar_nombre(String(nombres.get("linea", "")), 30), "estaciones": est}


static func parte_que_alcanza(prop: Dictionary, variante: Dictionary, leyes: Dictionary) -> float:
	## Qué parte de una variante del Comité alcanza a pagar la caja (0 a 1): por ella se multiplican sus efectos. Su plazo no (dias_de_obra).
	var costo_musd := float(variante["costo_musd"])  # ítem 273: guarda contra una variante sin costo (división por cero)
	return 1.0 if costo_musd <= 0.0 else clampf(float(prop["capacidad_musd"]) / costo_musd, float(leyes["dinamica"]["ratio_obra_min"]), 1.0)


static func dias_de_obra(e: EstadoSimulacion, variante: Dictionary, parte: float, leyes: Dictionary) -> int:
	## Días de obra de una variante del Comité. Su plazo es de calendario y se cumple entero aunque la caja no alcance a pagarla completa: la
	## misma cuenta de las líneas trazadas a mano (LineasLibres.estudiar), porque las obras avanzan `ritmo` días por día.
	## En una partida empezada antes de ese cambio, la cuenta de entonces: sin el ritmo y solo por la `parte` que alcanza a pagarse.
	if not ReglasGuardado.rige(e, ReglasGuardado.TRANSPORTE):
		return roundi(float(variante["plazo_anios"]) * float(leyes["lineas_libres"]["dias_anio"]) * parte)
	return roundi(float(variante["plazo_anios"]) * float(leyes["lineas_libres"]["dias_anio"]) * float(leyes["obras"].get("ritmo", 1.0)))
