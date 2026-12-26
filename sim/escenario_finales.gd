class_name EscenarioFinales
extends RefCounted
## Finales históricos evitables de un escenario (R2-epocas_cascara, 23-dic-2026; mejora E4 de la evaluación de épocas: «golpe de Estado,
## derrota en la guerra civil, renuncia de 1931, plebiscito perdido… estados de fin que el jugador puede evitar, y eso le da sentido a
## Cambiar la historia»). Campo opcional de la raíz, autocontenido (viaja en partido.escenario):
##   "finales": [{"id": "golpe_1973", "semana": 150, "si": [{"ind": "aprobacion", "bajo": 45}, {"ind": "cohesion", "bajo": 35}],
##                "titulo": "…", "texto": "…", "evitado": "…", "fuente": "…", "termina": true}]
## «termina» (opcional, R25): si el jugador evita el final, el periodo termina en esa semana y `evitado` es el final alternativo.
## Al cerrar la semana `semana` del mandato (la que contiene la fecha histórica; Epoca.a_escenario la calcula), en el primer periodo de la
## carrera (estado.ciclo 1, la época): si se cumple ALGUNA condición de `si` (el indicador está bajo su umbral), el gobierno termina como
## en la historia (MotorMandato.finalizar «crisis», con resultado_final.final_historico = id) y la pantalla final muestra `titulo`, `texto`
## y `fuente`. Si no, el jugador lo evitó: queda en estado.extra.finales_evitados y la pantalla final muestra `evitado`; el gobierno sigue
## (hasta su fin constitucional, calendario.fin_mandato). En la partida corta la semana se comprime como los hechos del escenario.
## Seguridad: tipos, claves conocidas, ids sin repetir, semana entera de 1 a las semanas del mandato del escenario, indicadores del juego y
## umbrales dentro de leyes.limites_indicadores. Política (reglas.json): cuántos finales y largos de los textos. Sin azar.

const CAMPO := "finales"
const CLAVES := ["id", "semana", "si", "titulo", "texto", "evitado", "fuente", "termina"]
const EXTRA := "finales_evitados"


static func de(esc: Variant) -> Array:
	## La lista de finales del escenario ([] si no la trae).
	return (esc as Dictionary)[CAMPO] if Escenario.hay(esc) and (esc as Dictionary).get(CAMPO) is Array else []


static func por_id(esc: Variant, id: String) -> Dictionary:
	## El final con ese id ({} si no está).
	for f in de(esc):
		if f is Dictionary and Escenario._s(f.get("id")) == id:
			return f
	return {}


static func forma_valida(e: Dictionary) -> bool:
	## Tipo del campo (la usa Escenario.forma_valida, que no tiene los catálogos).
	return not e.has(CAMPO) or e[CAMPO] is Array


static func errores(e: Dictionary, datos: Dictionary, r: Dictionary, out: Array[String], politica: bool) -> void:
	## Errores del campo `finales`; `datos` con el calendario del escenario aplicado (las semanas se miden contra su mandato).
	if not e.has(CAMPO):
		return
	var fs: Variant = e[CAMPO]
	if not (fs is Array):
		out.append("«finales» debe ser una lista.")
		return
	if politica and (fs as Array).size() > int(r.get("max_finales", 0)):
		out.append("«finales» admite hasta %d." % int(r.get("max_finales", 0)))
	var h: Dictionary = datos["leyes"]["hemiciclo"]
	var semanas := int(h["duracion_mandato_dias"]) / maxi(1, int(h["dias_por_turno"]))
	var lim: Dictionary = datos["leyes"]["limites_indicadores"]
	var inds: Dictionary = datos["leyes"]["indicadores_iniciales"]
	var ids := {}
	for i in range((fs as Array).size()):
		var f: Variant = fs[i]
		var quien := "«finales» n.º %d" % (i + 1)
		if not (f is Dictionary):
			out.append("%s debe ser un objeto." % quien)
			continue
		for k in (f as Dictionary).keys():
			if not (String(k) in CLAVES):
				out.append("%s: campo desconocido «%s»." % [quien, String(k)])
		var id := Escenario._s(f.get("id"))
		if Escenario.en_blanco(id) or ids.has(id):
			out.append("%s: falta el id o está repetido." % quien)
		ids[id] = true
		if not Escenario._entero(f.get("semana")) or int(f["semana"]) < 1 or int(f["semana"]) > semanas:
			out.append("%s: «semana» va de 1 a %d." % [quien, semanas])
		var si: Variant = f.get("si")
		if not (si is Array) or (si as Array).is_empty():
			out.append("%s: «si» lleva al menos una condición." % quien)
		else:
			for s in si:
				var v: Variant = s.get("bajo") if s is Dictionary else null
				if not (s is Dictionary) or not inds.has(Escenario._s(s.get("ind"))) or not ((v is int) or (v is float)) or not is_finite(float(v)) \
						or float(v) <= float(lim["min"]) or float(v) > float(lim["max"]) or (s as Dictionary).size() != 2:
					out.append("%s: cada condición es {ind, bajo} con un indicador del juego y un umbral entre %s y %s." % [quien, String.num(float(lim["min"])), String.num(float(lim["max"]))])
					break
		if (f as Dictionary).has("termina") and not (f["termina"] is bool):
			out.append("%s: «termina» es true o false." % quien)
		for par in [["titulo", "max_titulo_evento"], ["texto", "max_texto_final"], ["evitado", "max_texto_final"], ["fuente", "max_fuente_evento"]]:
			var m := Escenario._texto_ok(f.get(par[0]), int(r.get(par[1], 0)), true, r, politica)
			if m != "":
				out.append("%s: «%s» %s." % [quien, String(par[0]), m])


static func semana_de(m: MotorTurno, f: Dictionary) -> int:
	## Semana del mandato en que se decide el final; en la partida corta, comprimida como los hechos (EscenarioEventos.a_corta).
	var s := int(f.get("semana", 0))
	if not m.mandato.es_corta():
		return s
	var total := int(m.catalogo_leyes["hemiciclo"]["duracion_mandato_dias"]) / maxi(1, m.estado.dias_por_turno)
	var corta := m.mandato.turnos_mandato()
	return s if corta >= total or total <= 1 else 1 + (s - 1) * (corta - 1) / (total - 1)


static func evaluar(m: MotorTurno) -> void:
	## Al cerrar la semana de un final (solo gobierno y solo el primer periodo, el de la época): termina el gobierno como en la historia si
	## se cumple alguna condición; si no, lo anota como evitado.
	var e := m.estado
	if e.etapa != "gobierno" or e.ciclo != 1:
		return
	for f in de(e.partido.get("escenario")):
		if not (f is Dictionary) or semana_de(m, f) != e.turno_actual:
			continue
		var cae := false
		for s in f.get("si", []):
			if e.ind(String(s["ind"])) < float(s["bajo"]):
				cae = true
		var id := String(f["id"])
		if cae:
			m.mandato.finalizar("crisis")
			e.resultado_final["final_historico"] = id
			e.registrar_accion("final_historico", {"id": id})
			return
		var ev: Array = e.extra.get(EXTRA, [])
		if not ev.has(id):
			ev.append(id)
		e.extra[EXTRA] = ev
		e.registrar_accion("final_evitado", {"id": id})
		if bool(f.get("termina", false)):  # R25: evitado, el periodo termina ahí (final alternativo; sin gobierno jugable después)
			m.mandato.finalizar("fin_mandato")
			e.resultado_final["final_alternativo"] = id
			return


static func historico(m: MotorTurno) -> Dictionary:
	## El final histórico con que terminó el periodo ({} si no terminó así).
	return por_id(m.estado.partido.get("escenario"), Escenario._s(m.estado.resultado_final.get("final_historico")))


static func evitados(m: MotorTurno) -> Array:
	## Los finales que el jugador evitó en esta partida (en el orden del escenario).
	var ids: Array = m.estado.extra.get(EXTRA, [])
	return de(m.estado.partido.get("escenario")).filter(func(f: Variant) -> bool: return f is Dictionary and ids.has(Escenario._s(f.get("id"))))
