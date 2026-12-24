class_name LegadoCarrera
extends RefCounted
## Legado acumulado de la carrera (docs/DECISIONES.md §CQ; pedido del usuario del 2-dic-2026: «si lo del legado acumulado»). Cada gobierno que
## cierras deja huella: su puntaje lo ubica en un tramo (recordado, correcto, sin huella; o caído si terminó en crisis) y cada tramo suma o
## resta aprobación al empezar tus campañas siguientes, con tope. El total de puntos de todos tus gobiernos da tu nivel en la carrera.
## Solo lectura: se calcula de estado.carrera con las cifras de data/leyes.json › legado_carrera (sin estado propio).


static func tramo(entrada: Dictionary, cfg: Dictionary) -> Dictionary:
	## Tramo de un periodo cerrado: {id, nombre, bono}. {} si no fue un gobierno (una derrota electoral no deja legado).
	match String(entrada["resultado"]):
		"crisis":
			return {"id": "caido", "nombre": String(cfg["caido"]["nombre"]), "bono": float(cfg["caido"]["bono"])}
		"fin_mandato":
			for t in cfg["tramos"]:  # ordenados de mayor a menor puntaje mínimo
				if int(entrada["puntaje"]) >= int(t["min_puntaje"]):
					return {"id": String(t["id"]), "nombre": String(t["nombre"]), "bono": float(t["bono"])}
	return {}


static func resumen(carrera: Array, cfg: Dictionary) -> Dictionary:
	## {gobiernos, puntaje_total, mejor, bono, nivel, filas: [{ciclo, nombre, puntaje, bono}]}: `bono` es la aprobación con que parte tu próxima
	## campaña (suma de los tramos, acotada a ±tope_bono) y `nivel` sale del total de puntos de tus gobiernos.
	var filas: Array[Dictionary] = []
	var total := 0
	var mejor := 0
	var bono := 0.0
	for c in carrera:
		var t := tramo(c, cfg)
		if t.is_empty():
			continue
		var puntos := int(c["puntaje"])
		total += puntos
		mejor = maxi(mejor, puntos)
		bono += float(t["bono"]) + float(c.get("bono_expres", 0.0))  # §R21: lo que hiciste como expresidente
		filas.append({"ciclo": int(c["ciclo"]), "nombre": String(t["nombre"]), "puntaje": puntos, "bono": float(t["bono"])})
	var nivel := ""
	for n in cfg["niveles"]:  # ordenados de mayor a menor total mínimo
		if total >= int(n["min_total"]):
			nivel = String(n["nombre"])
			break
	return {"gobiernos": filas.size(), "puntaje_total": total, "mejor": mejor, "bono": clampf(bono, -float(cfg["tope_bono"]), float(cfg["tope_bono"])), "nivel": nivel if not filas.is_empty() else "", "filas": filas}


static func alcanza(entrada: Dictionary, minimo: String, cfg: Dictionary) -> bool:
	## ¿El periodo cerrado `entrada` ({resultado, puntaje}) llega al tramo `minimo` (id de cfg.tramos) o a uno mejor? Lo usan los epílogos
	## con `tramo_min` (data/leyes.json › finales) para no decir «te recuerdan» de un gobierno que el legado da por «sin huella».
	var orden: Array = cfg["tramos"].map(func(t: Dictionary) -> String: return String(t["id"]))  # de mayor a menor puntaje mínimo
	var i := orden.find(String(tramo(entrada, cfg).get("id", "")))
	return i >= 0 and i <= orden.find(minimo)
