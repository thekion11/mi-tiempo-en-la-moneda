class_name EpocaDesignados
extends RefCounted
## Senadores designados y vitalicios de la Constitución de 1980 en los gobiernos de época (docs/EPOCAS.md › «Senadores designados»; item
## 32 de la semana del 29-dic-2026). Del 11-mar-1990 al 11-mar-2006 (Ley 20.050) el Senado tuvo, además de los 38 electos, nueve
## designados (Consejo de Seguridad Nacional, Corte Suprema y Presidente de la República) y los ex Presidentes vitalicios. Los datos
## (indice.json › escenario.cascara.institucionales, copia de tools/epocas_cascara.json › congreso.institucionales, con fuentes) dicen
## cuántos había cada día (`tramos`) y, por gobierno, de qué bandos del paquete salen (el paquete los contaba dentro de los bandos).
## Epoca.a_escenario los separa en bandos propios con sus escaños fijos (no se reparten como los electos) y marca el Senado del escenario
## con `congreso.institucionales` (EscenarioCamaras): no se eligen en la elección parlamentaria ni entran a la coalición, pero cuentan en
## el quórum y en la mayoría del Senado. Cada gobierno guarda el Senado de su primer día (los cambios dentro del mandato no se modelan).
## Sin nombres de personas: bloques por su origen. Sin azar. Un bloque marcado «aproximado» en los datos (2000: no hay fuente de la
## afinidad de cada designado de 1998) lleva como bloque del partido el de `bloque_aproximado` según su posición («Oposición (inclinación
## aproximada)»): se ve en la Coalición y en la ficha del escenario, en español y en inglés.

const TIPOS := ["designados", "vitalicios"]
const MARCA := "institucional"  # campo interno del bando separado (no viaja al escenario)
const BLOQUE := "alias_bloque"  # bloque ya escrito del bando separado cuando su inclinación es aproximada («Oposición (inclinación aproximada)»)


static func _cfg(cfg: Dictionary) -> Dictionary:
	return ((cfg.get("cascara", {}) as Dictionary).get("institucionales", {}) as Dictionary)


static func en_fecha(cfg: Dictionary, fecha: String) -> Dictionary:
	## {designados, vitalicios, total} en ejercicio el día `fecha` (AAAA-MM-DD; desde ≤ fecha < hasta). `cfg` es indice.json › escenario.
	var out := {"designados": 0, "vitalicios": 0}
	for t in _cfg(cfg).get("tramos", []):
		if String(t["tipo"]) in TIPOS and String(t["desde"]) <= fecha and fecha < String(t["hasta"]):
			out[String(t["tipo"])] += int(t["senadores"])
	out["total"] = int(out["designados"]) + int(out["vitalicios"])
	return out


static func separar(cfg: Dictionary, g: Dictionary, bandos: Array) -> int:
	## Saca de los bandos del gobierno `g` los senadores no electos y los agrega como bandos propios (al final, con la ideología y la
	## posición del primer bando de donde salen, sin diputados). Devuelve cuántos son (0 fuera de 1990-2006).
	var bl: Dictionary = _cfg(cfg).get("bloques", {})
	var n := 0
	for x in (_cfg(cfg).get("gobiernos", {}) as Dictionary).get(String(g.get("id", "")), []):
		var base := {}
		var k := 0
		for b in bandos:
			if (x["de"] as Dictionary).has(String(b["id"])):
				base = b if base.is_empty() else base
				b["escanos_senado"] = maxf(0.0, float(b["escanos_senado"]) - float(x["de"][String(b["id"])]))
				k += int(x["de"][String(b["id"])])
		var tipo: Dictionary = bl.get(String(x["bloque"]), {})
		var b := {"id": "inst_" + String(x["bloque"]), "nombre": tipo.get("nombre", ""), "sigla": tipo.get("sigla", ""), MARCA: true,
			"ideologia": base.get("ideologia", {}), "posicion": base.get("posicion", ""), "region_fuerte": base.get("region_fuerte", ""),
			"escanos_senado": k, "escanos_camara": 0, "peso_pct": 0, "lider": null}
		if bool(x.get("aproximado", false)):  # sin fuente de su inclinación (2000): el bloque lo dice (Epoca._partido lo usa como alias_bloque)
			b[BLOQUE] = String((_cfg(cfg).get("bloque_aproximado", {}) as Dictionary).get(String(b["posicion"]), ""))
		bandos.append(b)
		n += k
	return n


static func electos(bandos: Array, pesos: Array) -> Array:
	## Pesos del Senado con los bandos no electos en 0 (los electos se reparten los escaños de los partidos sin ellos).
	var out := pesos.duplicate()
	for i in range(mini(bandos.size(), out.size())):
		if bool(bandos[i].get(MARCA, false)):
			out[i] = 0.0
	return out


static func fijar(bandos: Array, esc_sen: Array) -> void:
	## Escaños fijos de los bandos no electos (los suyos, sin escalar).
	for i in range(mini(bandos.size(), esc_sen.size())):
		if bool(bandos[i].get(MARCA, false)):
			esc_sen[i] = int(bandos[i]["escanos_senado"])


static func campo(bandos: Array, agregar: Array, camaras: Dictionary, n: int) -> void:
	## `congreso.institucionales` del escenario: cuántos y los ids de sus partidos. Nada si no hay o si el Senado es el de hoy.
	if n <= 0 or not (camaras.get(EscenarioCamaras.CAMPO) is Dictionary):
		return
	var ids: Array = []
	for i in range(mini(bandos.size(), agregar.size())):
		if bool(bandos[i].get(MARCA, false)):
			ids.append(String(agregar[i]["id"]))
	camaras[EscenarioCamaras.CAMPO][EscenarioCamaras.INST] = {"senadores": n, "partidos": ids}
