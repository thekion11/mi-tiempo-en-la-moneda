class_name EpocaEconomia
extends RefCounted
## Economía de la época para Epoca.a_escenario (docs/EPOCAS.md › «Economía de la época»): arma el campo autocontenido «economia» del
## escenario (sim/escenario_economia.gd) solo con cifras del paquete y su fuente. Plantillas, fuentes y el año del informe en
## data/epocas/indice.json › escenario.economia (copia de tools/epocas_neutros.json); topes del indicador en data/leyes.json › economia.
## - Inflación: la serie anual del gobierno (`economia.inflacion_anual`: IPC-B de Wagner y Díaz hasta 1958; Banco Mundial vía FRED, promedio
##   anual, leída por el importador de su texto desde 1971) da la cifra del año en que empieza el gobierno o, si falta, la del primer año
##   posterior de la serie. Siembra el valor inicial y la media del indicador (el motor no tiene una tendencia que cambie con los años: la
##   media es el nivel al que vuelve; inicial = media no empuja la aprobación ni la caja), acotada a su [min, max]: la hiperinflación de
##   1973 queda en el máximo del juego y la cifra real va en el texto. Una serie de confiabilidad «baja» (1811-1859) no siembra: solo texto.
## - Desempleo: sin cifra en el paquete, un gobierno anterior a hoy parte en la media y no con el dato de hoy (`sin_empuje`).
## - Informe: los gobiernos que empiezan antes de `anio_informe` no publican el informe trimestral.
## - Contexto: inflación, texto de la colección, moneda, exportaciones y hechos, cortado en piezas enteras al largo máximo.
## Determinista: sin azar ni reloj. Sin nada que decir, devuelve {} (el escenario no lleva el campo).


static func campo(datos: Dictionary, epoca: Dictionary, g: Dictionary, cfg_esc: Dictionary, r: Dictionary, anio: int) -> Dictionary:
	## Campo «economia» del escenario del gobierno `g` que empieza el año `anio` ({} si no hay datos).
	var cfg: Dictionary = cfg_esc.get("economia", {})
	if cfg.is_empty():
		return {}
	var eco: Dictionary = g.get("economia", {}) if g.get("economia") is Dictionary else {}
	var out := {}
	var piezas: Array[String] = []
	var dato := _dato(eco, anio)
	var id := String(cfg.get("indicador", ""))
	var ind := _indicador(datos, id)
	if not dato.is_empty() and not ind.is_empty():
		var vals := {"anio": dato["anio"], "valor": _cifra(float(dato["valor"])), "fuente": String((cfg.get("fuentes", {}) as Dictionary).get(String(eco.get("inflacion_fuente", "")), ""))}
		if String(eco.get("inflacion_confiabilidad", "") if eco.get("inflacion_confiabilidad") is String else "").begins_with("baja"):
			piezas.append(String(cfg.get("inflacion_baja", "")).format(vals))
		else:
			var x := clampf(float(dato["valor"]), float(ind["min"]), float(ind.get("max", INF)))
			out["indicadores"] = {id: {"inicial": x, "media": x}}
			if x == float(dato["valor"]):
				piezas.append(String(cfg.get("inflacion", "")).format(vals))
			else:
				vals["borde"] = String(cfg["bordes"]["max" if x < float(dato["valor"]) else "min"])
				vals["juego"] = _cifra(x)
				piezas.append(String(cfg.get("inflacion_tope", "")).format(vals))
	if anio < int(cfg.get("sin_empuje_antes_de", 0)):  # las cifras de partida del juego son las de hoy (§C5-7): otra época empieza en la media
		for sin in cfg["sin_empuje"]:
			var d := _indicador(datos, String(sin))
			(out.get_or_add("indicadores", {}) as Dictionary)[String(sin)] = {"inicial": float(d["media"]), "media": float(d["media"])}
	if anio < int(cfg.get("anio_informe", 0)):
		out["informe"] = false
		piezas.append(String(cfg.get("sin_informe", "")))
	if eco.get("inflacion") is String and not Escenario.en_blanco(String(eco["inflacion"])):
		piezas.append(String(cfg.get("texto", "")).format({"texto": String(eco["inflacion"]).strip_edges().trim_suffix(".")}))
	var ce: Dictionary = epoca.get("contexto_economico", {}) if epoca.get("contexto_economico") is Dictionary else {}
	if ce.get("moneda") is String:
		piezas.append(String(cfg.get("moneda", "")).format({"moneda": String(ce["moneda"])}))
	var expo: Array = eco.get("exportaciones_principales", []) if eco.get("exportaciones_principales") is Array else []
	if not expo.is_empty():
		piezas.append(String(cfg.get("exportaciones", "")).format({"lista": ", ".join(PackedStringArray(expo))}))
	for h in (eco["hechos"] if eco.get("hechos") is Array else []):
		var t := String(h).strip_edges()
		piezas.append(t if t.ends_with(".") else t + ".")
	var texto := ""
	var maximo := int(r.get("max_contexto_economia", 0))
	for p in piezas:  # piezas enteras, en orden, mientras quepan (una que no cabe se salta)
		var junto := p if texto == "" else texto + " " + p
		if p != "" and junto.length() <= maximo and Escenario._texto_ok(junto, maximo, false, r) == "":
			texto = junto
	if texto != "":
		out["contexto"] = texto
	return out


static func _dato(eco: Dictionary, anio: int) -> Dictionary:
	## {anio, valor} de la serie: el año de inicio o el primero posterior; {} si no hay.
	var s: Variant = eco.get("inflacion_anual")
	if not (s is Dictionary):
		return {}
	var mejor := -1
	for k in (s as Dictionary).keys():
		var a := int(String(k))
		if a >= anio and (mejor < 0 or a < mejor) and (s[k] is float or s[k] is int):
			mejor = a
	return {} if mejor < 0 else {"anio": mejor, "valor": float(s[str(mejor)])}


static func _indicador(datos: Dictionary, id: String) -> Dictionary:
	for ind in datos["leyes"]["economia"]["indicadores"]:
		if String(ind["id"]) == id:
			return ind
	return {}


static func _cifra(x: float) -> String:
	## Cifra con coma decimal y al menos un decimal, como en los textos del paquete y en Tema («352,8», «26,0»; «2,22» conserva los dos).
	## Siempre con coma: el texto va en el escenario y entra en la huella, así que no puede depender del idioma (la pantalla lo convierte).
	var t := String.num(x)
	return (t if t.contains(".") else "%.1f" % x).replace(".", ",")
