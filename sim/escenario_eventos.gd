class_name EscenarioEventos
extends RefCounted
## Eventos propios de un escenario (§FD, motor de épocas, bloque 2; docs/ESCENARIOS.md y docs/EPOCAS.md). Dos campos opcionales de la raíz:
## - `eventos`: lista de eventos programados en el formato del catálogo del juego (data/eventos.json), un subconjunto estricto: id con el
##   prefijo «esc_», tipo «programado», etapa, día del mandato, título, descripción, familia, fuente, efectos base, opciones con texto y
##   efectos ({ind, delta}), `historia` (lo que pasó en la realidad: se muestra después de decidir, o junto al aviso si no hay opciones) y
##   `meta.fecha_real` (la fecha histórica; como los eventos reales del juego, ocurren una sola vez, en el primer periodo).
## - `quitar_eventos_reales`: true quita de la copia del catálogo los eventos con fecha real de hoy (meta.fecha_real, 2025-2026): un
##   escenario de otra época no debe recibir las leyes publicadas en 2025. Los genéricos sin fecha se quedan.
## - Ramas (ronda 2, épocas): una opción puede llevar `cadena` {"evento": id, "semanas": n}: n semanas después llega ese evento del mismo
##   escenario, de tipo «cadena» (sin `dia_objetivo`: no llega por fecha), como las cadenas del catálogo del juego (MotorEventos.decidir).
##   Así una huelga o una protesta se decide en varios pasos con consecuencias. Seguridad: sim/escenario_ramas.gd (EscenarioRamas).
## Los eventos viajan dentro del escenario (partido.escenario del guardado): si data/epocas cambia, un guardado se reproduce igual.
## Se aplican en Escenario.aplicar sobre la COPIA de `datos` (la huella no cambia). Seguridad (sin reglas.json): tipos, claves conocidas, ids
## únicos con prefijo y que no chocan con el catálogo, indicadores del juego (EstadoSimulacion.IND_DEFECTO), deltas dentro del rango de
## leyes.limites_indicadores, día dentro de su etapa (dias_etapa), al menos una opción si trae opciones, efectos base vacíos si trae opciones
## (con opciones no se aplican) y `memoria` sin opciones ni efectos. Política (reglas.json): cantidad de eventos, de
## opciones y de efectos, largos y textos (los de Escenario._texto_ok), delta máximo, patrón de id y familia conocida.
## - `memoria` (opcional, verdadero o falso): aviso de memoria (los hechos sensibles de una época, EpocaEventos): sin opciones ni efectos y
##   fuera de los sistemas que puntúan o bromean con los hechos de la semana (titular de las redes, carta por hecho, cadena nacional, prensa
##   y titulares del noticiero). Además, las palabras del id de un evento «esc_» no disparan mecánicas del juego (de_escenario).
## - Partida corta (partido.duracion = «corta»): a_corta comprime los días de los eventos de gobierno a las semanas del gobierno corto.
## - `quitar_eventos`: lista de ids de eventos del juego (data/eventos.json y los reales) que no entran en la copia del catálogo. Las épocas
##   quitan así los eventos genéricos de hoy (tools/epocas_eventos_genericos.json; Epoca.a_escenario); un jugador también puede usarlo.
##   Seguridad: lista de textos, ids del catálogo del juego y sin repetir; a lo más tantos como eventos tiene el juego (sin tope en reglas.json).
##   Quitar un evento no rompe nada: lo que lo busca por id (seguimientos de cadena, cartas, balas de plata, choques económicos) mira lo que
##   ocurrió, y un seguimiento cuyo evento falta no se dispara (MotorEventos._cumplir_pendientes).
## - `mover_eventos`: objeto {id de un evento programado del juego: día nuevo}. Las épocas mueven así los eventos genéricos anclados a una
##   fecha civil (Fiestas Patrias, Cuenta Pública, presupuesto…) a esa fecha de la época (EpocaEventos.fechas_fijas). Se aplica en la copia
##   del catálogo con COPIAS de esos eventos (el catálogo normal y el índice compartido, IndiceEventos, no cambian). Seguridad: ids de
##   eventos programados del juego, que no se quitan (`quitar_eventos`), y días de 1 al largo de la etapa del evento (dias_etapa); a lo
##   más tantos como eventos tiene el juego. En la partida corta (a_corta) no se comprimen: van atados al calendario y los que caen después
##   del gobierno corto simplemente no llegan.
##   Un evento al azar de gobierno del juego (aleatorio_semilla) también puede ir: su día es el primero del mandato en que puede salir (en
##   la copia, requiere.dia_min; MotorEventos._cumple_requisitos). Así un gobierno que cruza el año de «desde» del evento lo recibe desde
##   ese año (el terremoto de hoy, desde 1965, con Frei Montalva; repaso conjunto 2, R1).

const CAMPO := "eventos"
const QUITAR_REALES := "quitar_eventos_reales"
const QUITAR := "quitar_eventos"
const MOVER := "mover_eventos"
const PREFIJO := "esc_"  # separa los eventos de escenario de los del juego y de los que MotorEventos.decidir deriva por prefijo
const HORA := "10:00"  # hora que muestra la hoja del evento si el escenario no trae una
const CLAVES := ["id", "tipo", "dia_objetivo", "hora_etiqueta", "titulo", "descripcion", "etapa", "familia", "fuente", "votacion",
		"efectos_base", "opciones", "historia", "meta", "memoria"]
const CLAVES_OPCION := ["texto", "efectos", "cadena"]
const TIPOS := ["programado", "cadena"]  # «cadena»: sin día; llega solo cuando una opción de otro evento del escenario la pide (ramas)
const CLAVES_EFECTO := ["ind", "delta"]
const PATRON_HORA := "^[0-2][0-9]:[0-5][0-9]$"
const PATRON_FECHA := "^[0-9]{4}(-[0-9]{2}(-[0-9]{2})?)?(/[0-9]{4})?$"  # 1990-04-25, 1990-04, 1990 o un rango 1896/1901


static func hay(e: Dictionary) -> bool:
	## true si el escenario cambia el catálogo de eventos (trae eventos o quita los reales de hoy).
	return (e.get(CAMPO) is Array and not (e[CAMPO] as Array).is_empty()) or (e.get(QUITAR_REALES) is bool and bool(e[QUITAR_REALES])) \
			or (e.get(QUITAR) is Array and not (e[QUITAR] as Array).is_empty()) or (e.get(MOVER) is Dictionary and not (e[MOVER] as Dictionary).is_empty())


static func forma_valida(e: Dictionary) -> bool:
	## Tipos de los cuatro campos (la usa Escenario.forma_valida, que no tiene los catálogos).
	return (not e.has(CAMPO) or e[CAMPO] is Array) and (not e.has(QUITAR_REALES) or e[QUITAR_REALES] is bool) and (not e.has(QUITAR) or e[QUITAR] is Array) \
			and (not e.has(MOVER) or e[MOVER] is Dictionary)


static func _calza(patron: String, valor: Variant) -> bool:
	return valor is String and Escenario._calza(patron, String(valor))


static func errores(e: Dictionary, datos: Dictionary, r: Dictionary, out: Array[String], politica: bool) -> void:
	## Errores de `eventos`, `quitar_eventos_reales`, `quitar_eventos` y `mover_eventos` (ver la cabecera: seguridad siempre; política con `politica`).
	if e.has(QUITAR_REALES) and not (e[QUITAR_REALES] is bool):
		out.append("«quitar_eventos_reales» debe ser verdadero o falso.")
	if e.has(QUITAR):
		_errores_quitar(e[QUITAR], datos, out)
	if e.has(MOVER):
		_errores_mover(e, datos, out)
	if not e.has(CAMPO):
		return
	var lista: Variant = e[CAMPO]
	if not (lista is Array):
		out.append("«eventos» debe ser una lista.")
		return
	if politica and (lista as Array).size() > int(r.get("max_eventos", 0)):
		out.append("El escenario trae %d eventos y el máximo es %d." % [(lista as Array).size(), int(r.get("max_eventos", 0))])
	var del_juego := {}
	for ev in datos.get("eventos", []):
		del_juego[String(ev["id"])] = true
	var familias := {}
	if politica:  # las familias solo las usa la política: sin ella no se recorren las cartas
		for ev in datos.get("eventos", []):
			familias[String(ev.get("familia", ""))] = true
		for c in datos.get("cartas", []):
			familias[String(c.get("categoria", ""))] = true
		familias.erase("")
	var vistos := {}
	for i in range((lista as Array).size()):
		_errores_evento(lista[i], i + 1, datos, r, out, politica, del_juego, familias, vistos)


static func _errores_quitar(q: Variant, datos: Dictionary, out: Array[String]) -> void:
	## `quitar_eventos`: lista de ids de eventos del catálogo del juego, sin repetir; a lo más tantos como eventos tiene el juego (crece con el
	## catálogo: la Colonia quita 269 de 310). Sin política propia en reglas.json.
	if not (q is Array):
		out.append("«quitar_eventos» debe ser una lista de ids de eventos del juego.")
		return
	if (q as Array).size() > (datos.get("eventos", []) as Array).size():
		out.append("«quitar_eventos» trae %d eventos y el juego tiene %d." % [(q as Array).size(), (datos.get("eventos", []) as Array).size()])
		return
	var del_juego := {}
	for ev in datos.get("eventos", []):
		del_juego[String(ev["id"])] = true
	var vistos := {}
	for x in q:
		if not (x is String) or not del_juego.has(String(x)) or vistos.has(String(x)):
			out.append("No se puede quitar el evento «%s»: no es un evento del juego o está repetido." % str(x))
			return  # uno basta: la lista puede ser larga
		vistos[String(x)] = true


static func _errores_mover(e: Dictionary, datos: Dictionary, out: Array[String]) -> void:
	## `mover_eventos`: {id: día} con ids de eventos programados del juego que no se quitan y días dentro de la etapa de cada evento.
	var m: Variant = e[MOVER]
	if not (m is Dictionary):
		out.append("«mover_eventos» debe ser un objeto {id de un evento del juego: día}.")
		return
	var cat := {}
	for ev in datos.get("eventos", []):
		cat[String(ev["id"])] = ev
	if (m as Dictionary).size() > cat.size():
		out.append("«mover_eventos» trae %d eventos y el juego tiene %d." % [(m as Dictionary).size(), cat.size()])
		return
	var quitados := {}
	for x in (e[QUITAR] if e.get(QUITAR) is Array else []):
		quitados[str(x)] = true
	for k in (m as Dictionary).keys():
		var ev: Dictionary = cat.get(k, {}) if k is String else {}
		if ev.is_empty() or not (String(ev.get("tipo", "")) in ["programado", "aleatorio_semilla"]) or quitados.has(String(k)) \
				or (String(ev["tipo"]) != "programado" and String(ev.get("etapa", "")) != "gobierno"):
			out.append("No se puede mover el evento «%s»: no es un evento programado o al azar de gobierno del juego, o se quita." % str(k))
			return  # uno basta: el objeto puede ser largo
		var dur := dias_etapa(datos["leyes"], String(ev.get("etapa", "gobierno")))
		var d: Variant = m[k]
		if not Escenario._entero(d) or int(d) < 1 or int(d) > dur:
			out.append("«mover_eventos»: el día del evento «%s» va de 1 a %d." % [String(k), dur])
			return


static func _errores_evento(ev: Variant, n: int, datos: Dictionary, r: Dictionary, out: Array[String], politica: bool, del_juego: Dictionary, familias: Dictionary, vistos: Dictionary) -> void:
	var quien := "Evento %d" % n
	if not (ev is Dictionary):
		out.append("%s: debe ser un objeto." % quien)
		return
	var d: Dictionary = ev
	for k in d.keys():
		if not (String(k) in CLAVES):
			out.append("%s: campo desconocido «%s»." % [quien, String(k)])
	var id := Escenario._s(d.get("id"))
	if id.length() <= PREFIJO.length() or not id.begins_with(PREFIJO) or vistos.has(id) or del_juego.has(id) \
			or (politica and not _calza(Escenario._s(r.get("patron_id_evento")), id)):
		out.append("%s: el id debe empezar con «%s», en minúsculas, sin repetirse ni chocar con un evento del juego." % [quien, PREFIJO])
	else:
		quien = "Evento «%s»" % id
	vistos[id] = true
	if not (Escenario._s(d.get("tipo")) in TIPOS):
		out.append("%s: el tipo debe ser «programado»." % quien)  # o «cadena» (ronda 2; mismo mensaje traducido de siempre)
	if not (Escenario._s(d.get("etapa")) in MotorTurno.ETAPAS_JUEGO):
		out.append("%s: etapa desconocida." % quien)
	var dur := dias_etapa(datos["leyes"], Escenario._s(d.get("etapa")))
	if Escenario._s(d.get("tipo")) == "cadena":
		pass  # sin día: EscenarioRamas revisa que no lo traiga y que una opción lo pida
	elif not Escenario._entero(d.get("dia_objetivo")) or int(d["dia_objetivo"]) < 1 or int(d["dia_objetivo"]) > dur:
		out.append("%s: «dia_objetivo» va de 1 a %d." % [quien, dur])
	if d.has("memoria") and not (d["memoria"] is bool):
		out.append("%s: «memoria» debe ser verdadero o falso." % quien)
	elif bool(d.get("memoria", false)) and (d.has("opciones") or (d.get("efectos_base") is Array and not (d["efectos_base"] as Array).is_empty())):
		out.append("%s: un aviso de memoria no lleva opciones ni efectos." % quien)
	if d.has("opciones") and d.get("efectos_base") is Array and not (d["efectos_base"] as Array).is_empty():
		out.append("%s: lleva «efectos_base» u «opciones», no los dos (con opciones, los efectos base no se aplican)." % quien)
	if d.has("hora_etiqueta") and not _calza(PATRON_HORA, d["hora_etiqueta"]):
		out.append("%s: la hora va como HH:MM." % quien)
	if d.has("votacion") and d["votacion"] != null:
		out.append("%s: un evento de escenario no lleva votación." % quien)
	if d.has("meta") and not meta_valida(d["meta"]):
		out.append("%s: «meta» solo lleva «fecha_real» (AAAA-MM-DD, AAAA-MM, AAAA o AAAA/AAAA)." % quien)
	for par in [["titulo", "max_titulo_evento", true], ["descripcion", "max_texto_evento", true], ["historia", "max_texto_evento", false], ["fuente", "max_fuente_evento", false]]:
		var m := Escenario._texto_ok(d.get(par[0]), int(r.get(par[1], 0)), par[2], r, politica)
		if m != "":
			out.append("%s: «%s» %s." % [quien, String(par[0]), m])
	if d.has("familia") and (not (d["familia"] is String) or (politica and not familias.has(String(d["familia"])))):
		out.append("%s: familia desconocida." % quien)
	if d.has("efectos_base"):
		_errores_efectos(d["efectos_base"], quien, datos, r, out, politica)
	if d.has("opciones"):
		var ops: Variant = d["opciones"]
		if not (ops is Array) or (ops as Array).is_empty():
			out.append("%s: «opciones» debe ser una lista con al menos una opción." % quien)
			return
		if politica and (ops as Array).size() > int(r.get("max_opciones_evento", 0)):
			out.append("%s: más de %d opciones." % [quien, int(r.get("max_opciones_evento", 0))])
		for op in ops:
			if not (op is Dictionary) or (op as Dictionary).keys().any(func(k: Variant) -> bool: return not (String(k) in CLAVES_OPCION)):
				out.append("%s: cada opción lleva solo «texto» y «efectos»." % quien)  # y, si quiere, «cadena» (EscenarioRamas)
				continue
			var m := Escenario._texto_ok(op.get("texto"), int(r.get("max_opcion_evento", 0)), true, r, politica)
			if m != "":
				out.append("%s: el texto de una opción %s." % [quien, m])
			_errores_efectos(op.get("efectos"), quien, datos, r, out, politica)


static func meta_valida(m: Variant) -> bool:
	## `meta` = {"fecha_real": AAAA-MM-DD, AAAA-MM, AAAA o AAAA/AAAA} y, si la fecha es aproximada, "fecha_aproximada": true (épocas).
	if not (m is Dictionary) or not (m as Dictionary).has("fecha_real") or not _calza(PATRON_FECHA, m["fecha_real"]):
		return false
	var resto := (m as Dictionary).keys().filter(func(k: Variant) -> bool: return String(k) != "fecha_real")
	return resto.is_empty() or (resto == ["fecha_aproximada"] and m["fecha_aproximada"] is bool and bool(m["fecha_aproximada"]))


static func _errores_efectos(efs: Variant, quien: String, datos: Dictionary, r: Dictionary, out: Array[String], politica: bool) -> void:
	## Lista de {ind, delta}: indicador del juego y delta finito dentro del rango de los indicadores (y del máximo de reglas.json).
	if not (efs is Array):
		out.append("%s: los efectos van en una lista." % quien)
		return
	if politica and (efs as Array).size() > int(r.get("max_efectos_evento", 0)):
		out.append("%s: más de %d efectos en una lista." % [quien, int(r.get("max_efectos_evento", 0))])
	var lim: Dictionary = datos["leyes"]["limites_indicadores"]
	var rango := float(lim["max"]) - float(lim["min"])
	var tope := minf(rango, float(r.get("max_delta_evento", 0))) if politica else rango
	for ef in efs:
		var ok: bool = ef is Dictionary and (ef as Dictionary).size() == CLAVES_EFECTO.size() and ef.get("ind") is String \
				and EstadoSimulacion.IND_DEFECTO.has(String(ef["ind"])) and ((ef.get("delta") is int) or (ef.get("delta") is float))
		if not ok or not is_finite(float(ef["delta"])) or absf(float(ef["delta"])) > tope:
			out.append("%s: cada efecto va como {ind, delta} con un indicador del juego y un delta de -%s a %s." % [quien, String.num(tope).trim_suffix(".0"), String.num(tope).trim_suffix(".0")])
			return


static func dias_etapa(leyes: Dictionary, etapa: String) -> int:
	## Días de una etapa, el tope de «dia_objetivo» (el día vuelve a 1 al empezar cada etapa): la previa (etapa_previa.semanas), la campaña
	## con su segunda vuelta (hemiciclo.semanas_campana + semanas_balotaje) y el gobierno o la oposición (hemiciclo.duracion_mandato_dias; la
	## oposición puede durar menos si el jugador lo elige). Una etapa desconocida: el mandato (su error es «etapa desconocida»).
	var h: Dictionary = leyes["hemiciclo"]
	var dpt := int(h["dias_por_turno"])
	match etapa:
		"previa":
			return int((leyes.get("etapa_previa", {}) as Dictionary).get("semanas", 0)) * dpt
		"campana":
			return (int(h["semanas_campana"]) + int(h.get("semanas_balotaje", 0))) * dpt
	return int(h["duracion_mandato_dias"])


static func de_escenario(id: String) -> bool:
	## ¿Es un evento propio de un escenario? Sus ids («esc_» + lo que quiera el autor) no disparan las mecánicas que buscan palabras en el id
	## (crisis de la cadena nacional, carta por hecho, incendios del mapa): un escenario importado no debe activarlas por cómo nombra sus hechos.
	return id.begins_with(PREFIJO)


static func para_partido(esc: Variant, partido: Dictionary, leyes: Dictionary) -> Variant:
	## El escenario con que se arma el motor de `partido` (Partida.crear e Instantanea.restaurar): en la partida corta, a_corta; si no, el mismo.
	if esc is Dictionary and String(partido.get("duracion", "")) == "corta":
		return a_corta(esc, leyes)
	return esc


static func a_corta(e: Dictionary, leyes: Dictionary) -> Dictionary:
	## Partida corta (MotorMandato.es_corta: leyes.partida_corta.semanas_gobierno): copia del escenario con los días de sus eventos de
	## gobierno comprimidos al gobierno corto, d -> 1 + (d - 1) * (corta - 1) / (mandato - 1) (entera; conserva el orden), para que no queden
	## hechos después de la última semana. Los demás eventos y el escenario original no cambian. Determinista: el partido va en el guardado.
	var lista: Variant = e.get(CAMPO)
	if not (lista is Array) or (lista as Array).is_empty() or not leyes.has("partida_corta"):
		return e
	var dur := EscenarioCalendario.dias_mandato(e, leyes)  # el mandato del escenario (calendario.fin_mandato) o el del juego
	var corta := int(leyes["partida_corta"]["semanas_gobierno"]) * int(leyes["hemiciclo"]["dias_por_turno"])
	if corta >= dur or dur <= 1:
		return e
	var c := e.duplicate()
	var evs: Array = []
	for ev in lista:
		var x: Variant = ev
		if ev is Dictionary and String(ev.get("etapa", "")) == "gobierno" and Escenario._entero(ev.get("dia_objetivo")):
			x = (ev as Dictionary).duplicate()
			x["dia_objetivo"] = 1 + (int(ev["dia_objetivo"]) - 1) * (corta - 1) / (dur - 1)
		evs.append(x)
	c[CAMPO] = evs
	return c


static func catalogo(datos: Dictionary, e: Dictionary) -> Array:
	## Catálogo de eventos de la partida con el escenario (supone el escenario ya validado): los del juego (sin los de fecha real de hoy si
	## `quitar_eventos_reales` ni los de `quitar_eventos`; copias con su día nuevo los de `mover_eventos`) y los del escenario al final, en el formato completo del catálogo. Copia nueva; `datos` no cambia.
	var base: Array = datos.get("eventos", [])
	var out: Array = []
	var reales: bool = e.get(QUITAR_REALES) is bool and bool(e[QUITAR_REALES])
	var quitar := {}
	for id in e.get(QUITAR, []):
		quitar[String(id)] = true
	var mover: Dictionary = e.get(MOVER, {})
	for ev in base:
		if quitar.has(String(ev["id"])) or (reales and (ev as Dictionary).get("meta") is Dictionary and (ev["meta"] as Dictionary).has("fecha_real")):
			continue
		if mover.has(String(ev["id"])):  # copia: el evento del juego lo comparten el catálogo normal y el índice compartido (IndiceEventos)
			var x: Dictionary = (ev as Dictionary).duplicate()
			if String(ev["tipo"]) == "programado":
				x["dia_objetivo"] = int(mover[String(ev["id"])])
			else:  # al azar: desde ese día puede salir (MotorEventos._cumple_requisitos, requiere.dia_min)
				x["requiere"] = ((ev.get("requiere") as Dictionary).duplicate() if ev.get("requiere") is Dictionary else {}).merged({"dia_min": int(mover[String(ev["id"])])})
			out.append(x)
			continue
		out.append(ev)
	for ev in e.get(CAMPO, []):
		out.append(_evento(ev))
	return out


static func _efectos(efs: Variant) -> Array:
	var out: Array = []
	for ef in (efs if efs is Array else []):
		out.append({"ind": String(ef["ind"]), "delta": float(ef["delta"])})
	return out


static func _evento(ev: Dictionary) -> Dictionary:
	## Evento del escenario en el formato completo del catálogo (enteros y decimales fijos: el guardado en JSON los devuelve como float).
	var rama := String(ev.get("tipo", "")) == "cadena"
	var out := {"id": String(ev["id"]), "tipo": "cadena" if rama else "programado", "dia_objetivo": null if rama else int(ev["dia_objetivo"]), "hora_etiqueta": String(ev.get("hora_etiqueta", HORA)),
		"peso_sorteo": 0.0, "titulo": String(ev["titulo"]), "descripcion": String(ev["descripcion"]), "votacion": null,
		"efectos_base": _efectos(ev.get("efectos_base", [])), "etapa": String(ev["etapa"]), "fuente": String(ev.get("fuente", "")),
		"familia": String(ev.get("familia", ""))}
	if ev.has("opciones"):
		var ops: Array = []
		for op in ev["opciones"]:
			var o := {"texto": String(op["texto"]), "efectos": _efectos(op.get("efectos", []))}
			if op.get("cadena") is Dictionary:
				o["cadena"] = {"evento": String(op["cadena"]["evento"]), "semanas": int(op["cadena"]["semanas"])}
			ops.append(o)
		out["opciones"] = ops
	if String(ev.get("historia", "")) != "":
		out["historia"] = String(ev["historia"])
	if ev.get("meta") is Dictionary:
		out["meta"] = {"fecha_real": String(ev["meta"]["fecha_real"])}
		if bool((ev["meta"] as Dictionary).get("fecha_aproximada", false)):
			out["meta"]["fecha_aproximada"] = true
	if bool(ev.get("memoria", false)):
		out["memoria"] = true  # aviso de memoria: MotorEventos lo marca en lo ocurrido y los sistemas de la semana lo dejan fuera
	return out
