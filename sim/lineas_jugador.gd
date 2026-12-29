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
	var propio: Array = _m.mod.lineas.trazado_comite(prop_id, variante_id, custom["estaciones"]) if not custom.is_empty() and _m.grafo.listo() else []
	for q in propio if not propio.is_empty() else variante["trazado"]:
		trazado.append([snappedf(float(q[0]), 0.0001), snappedf(float(q[1]), 0.0001)])
	var nom_est: Array = []
	var dados: Array = nombres.get("estaciones", [])
	for i in range(estaciones.size()):
		var n := String(dados[i]) if i < dados.size() else ""
		nom_est.append(n if n != "" else "Estación %d" % (i + 1))
	var nombre_linea := String(nombres.get("linea", ""))
	_m.estado.lineas_jugador.append({"id": id_linea, "nombre": nombre_linea if nombre_linea != "" else String(prop["titulo"]), "nombre_propio": nombre_linea != "",
			"prop": prop_id, "variante": variante_id, "trazado": trazado, "estaciones": estaciones, "nombres_estaciones": nom_est,
			"estado": "en_construccion", "dia_aprobacion": _m.estado.dia_actual})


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
