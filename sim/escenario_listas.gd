class_name EscenarioListas
extends RefCounted
## Ids válidos para lo que pide y rechaza un partido de escenario (Escenario.LISTAS). Lo usan la validación de Escenario y
## EpocaBandoListas. Sale de sim/escenario.gd para que ese archivo quede bajo el tope de líneas.


static func ids_lista(datos: Dictionary, campo: String) -> Dictionary:
	## Ids válidos para una de LISTAS: ministerios (cargos) de data/ministros.json, o categorías de las cartas y de los partidos del juego.
	var ids := {}
	if campo == "ministerios_pedidos":
		for m in datos.get("ministros", []):
			ids[String(m.get("ministerio", m["id"]))] = true
		return ids
	for c in datos.get("cartas", []):
		ids[String(c.get("categoria", ""))] = true
	for p in datos.get("coalicion", []):
		for k in ["categorias_pedidas", "categorias_rechazadas"]:
			for x in p.get(k, []):
				ids[String(x)] = true
	ids.erase("")
	return ids
