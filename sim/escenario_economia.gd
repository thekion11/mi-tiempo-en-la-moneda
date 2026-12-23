class_name EscenarioEconomia
extends RefCounted
## Economía propia de un escenario (§FD, motor de épocas: «Lo que falta» 5 y «Propuesta» 4 de docs/EPOCAS.md; formato en docs/ESCENARIOS.md).
## Campo opcional de la raíz, autocontenido (viaja en `partido.escenario`: el replay y la instantánea aplican lo mismo sin leer data/epocas/):
##   "economia": {"indicadores": {"inflacion": {"inicial": 15.0, "media": 15.0}}, "informe": false, "contexto": "texto"}
## - `indicadores`: valor inicial y media de largo plazo (a la que vuelve el indicador cada semana, MotorEconomia.amanecer) de indicadores de
##   data/leyes.json › economia › indicadores, dentro de su [min, max]. La aprobación y la caja se mueven con la distancia a la media, así que
##   una época con inicial = media parte sin empuje propio (la épocas lo escriben así: ver Epoca.a_escenario y EpocaEconomia).
## - `informe`: false oculta el informe trimestral (aviso de la semana y botón de Hacienda): cita el Consejo del Banco Central, la tasa de
##   política monetaria, la meta de 3 % y series de hoy (dólar, petróleo, riesgo país).
## - `contexto`: texto de la economía de la época con su fuente (Hacienda lo muestra); solo presentación.
## Escenario.aplicar lo aplica sobre una COPIA de las leyes (solo los niveles que cambian: leyes, economia, la lista de indicadores y los
## indicadores tocados; nunca muta los datos compartidos). Seguridad (sin reglas.json): tipos, claves, ids e intervalos; política: el largo
## del contexto (`max_contexto_economia`) y sus marcas prohibidas. tools/validar_escenarios_economia.py aplica las mismas reglas.

const CAMPO := "economia"
const CLAVES := ["indicadores", "informe", "contexto"]
const CLAVES_IND := ["inicial", "media", "max"]  # «max» (ronda 2): techo propio de la época, hasta techo_libre (la hiperinflación de 1972-1973)
const VISIBLE := "informe_visible"  # claves que la copia agrega a leyes › economia (las lee MotorEconomia)
const CONTEXTO := "contexto_escenario"


static func hay(e: Dictionary) -> bool:
	## true si el escenario trae una economía propia.
	return e.get(CAMPO) is Dictionary and not (e[CAMPO] as Dictionary).is_empty()


static func forma_valida(e: Dictionary) -> bool:
	## Tipo del campo (la usa Escenario.forma_valida, que no tiene los catálogos).
	return not e.has(CAMPO) or e[CAMPO] is Dictionary


static func _num(v: Variant) -> bool:
	return (v is int) or ((v is float) and is_finite(float(v)))


static func _defs(datos: Dictionary) -> Dictionary:
	var out := {}
	for ind in datos["leyes"]["economia"]["indicadores"]:
		if not out.has(String(ind["id"])):
			out[String(ind["id"])] = ind
	return out


static func errores(e: Dictionary, datos: Dictionary, r: Dictionary, out: Array[String], politica: bool) -> void:
	## Errores del campo `economia` (ver la cabecera: seguridad siempre; política con `politica`).
	if not e.has(CAMPO):
		return
	var c: Variant = e[CAMPO]
	if not (c is Dictionary):
		out.append("«%s» debe ser un objeto." % CAMPO)
		return
	for k in (c as Dictionary).keys():
		if not (String(k) in CLAVES):
			out.append("«%s»: campo desconocido «%s»." % [CAMPO, String(k)])
	if c.has("informe") and not (c["informe"] is bool):
		out.append("«economia.informe» debe ser verdadero o falso.")
	if c.has("contexto"):
		var m := Escenario._texto_ok(c["contexto"], int(r.get("max_contexto_economia", 0)), false, r, politica)
		if m != "":
			out.append("«economia.contexto» %s." % m)
	if not c.has("indicadores"):
		return
	var inds: Variant = c["indicadores"]
	if not (inds is Dictionary):
		out.append("«%s» debe ser un objeto." % "economia.indicadores")
		return
	var defs := _defs(datos)
	for id in (inds as Dictionary).keys():
		if not defs.has(String(id)):
			out.append("«economia.indicadores»: indicador desconocido «%s»." % String(id))
			continue
		var x: Variant = inds[id]
		var d: Dictionary = defs[String(id)]
		var lo := float(d["min"])
		var hi := techo(d)
		var ok := x is Dictionary and not (x as Dictionary).is_empty()
		if ok and x.has("max"):
			ok = _num(x["max"]) and float(x["max"]) >= lo and float(x["max"]) <= maxf(hi, techo_libre(d))
			hi = float(x["max"]) if ok else hi
		if ok:
			for k in (x as Dictionary).keys():
				var v: Variant = x[k]
				ok = ok and String(k) in CLAVES_IND and _num(v) and float(v) >= lo and float(v) <= hi
		if not ok:
			out.append("«economia.indicadores.%s» lleva «inicial» o «media», números de %s a %s." % [String(id), String.num(lo), String.num(maxf(hi, techo_libre(d)))])  # o «max» (ronda 2)


static func techo(d: Dictionary) -> float:
	## Máximo de un indicador para un escenario: su «max» de data/leyes.json o, si no lo trae (crecimiento, listas de espera), un techo de
	## seguridad que sale de sus propios datos: la media más su distancia al mínimo dividida por la reversión semanal (lo que el motor
	## tarda en desandar; con reversión nula, la media más esa distancia). Sin literales (CLAUDE.md §3) y sin reglas.json (es seguridad:
	## no cambia lo que se reproduce). Hoy: crecimiento 202 y listas de espera 212.400; un 1e300 no entra.
	if d.has("max"):
		return float(d["max"])
	var media := float(d.get("media", d["min"]))
	var dist := absf(media - float(d["min"]))
	var r := float(d.get("reversion", 0.0))
	return media + (dist / r if r > 0.0 else dist)


static func techo_libre(d: Dictionary) -> float:
	## El techo de seguridad de techo() sin mirar «max»: hasta ahí puede llegar el «max» propio de un escenario (inflación: 103).
	var sin_max := d.duplicate()
	sin_max.erase("max")
	return techo(sin_max)


static func leyes(leyes_juego: Dictionary, e: Dictionary) -> Dictionary:
	## Leyes con la economía del escenario (supone el escenario ya validado): copia de primer nivel con `economia`, su lista de indicadores
	## y los indicadores tocados copiados. Los datos del juego no cambian.
	var c: Dictionary = e[CAMPO]
	var l := leyes_juego.duplicate()
	var eco: Dictionary = (leyes_juego["economia"] as Dictionary).duplicate()
	var cambios: Dictionary = c.get("indicadores", {})
	if not cambios.is_empty():
		var lista: Array = (eco["indicadores"] as Array).duplicate()
		for i in range(lista.size()):
			var id := String(lista[i]["id"])
			if cambios.has(id):
				var ind: Dictionary = (lista[i] as Dictionary).duplicate()
				for k in (cambios[id] as Dictionary).keys():
					ind[String(k)] = float(cambios[id][k])
				lista[i] = ind
		eco["indicadores"] = lista
	if c.has("informe"):
		eco[VISIBLE] = bool(c["informe"])
	if c.get("contexto") is String and not Escenario.en_blanco(String(c["contexto"])):
		eco[CONTEXTO] = String(c["contexto"])
	l["economia"] = eco
	return l
