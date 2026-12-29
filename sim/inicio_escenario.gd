class_name InicioEscenario
extends RefCounted
## Fase 4 del editor de escenarios (docs/ESCENARIOS.md, docs/DECISIONES.md §FD; dueño, 22-dic-2026: «el jugador elige: campaña o directo en
## el gobierno» y «gabinete sugerido»). Tres campos opcionales de la raíz del escenario:
## - `inicio`: «campana» (lo de siempre) o «gobierno»: la partida empieza en la semana 1 de gobierno, como la deja la elección ganada.
## - `bancada_propia`: {senadores, diputados} de tu bancada al empezar en el gobierno; sin ella el Congreso sale de la misma elección
##   conjunta de la 1ª vuelta (MotorMandato.elegir_congreso) con tu aprobación por región.
## - `gabinete_sugerido`: {ministerio: ministro} que el selector del gabinete muestra ya elegidos (se pueden cambiar).
## Todo ocurre dentro de Partida.crear, sin entradas nuevas: reproducir el guardado o restaurar la instantánea da la misma partida. Sin azar.

const INICIOS := ["campana", "gobierno"]
const BANCADA := ["senadores", "diputados"]


static func es_gobierno(esc: Variant) -> bool:
	## true si el escenario empieza en el gobierno.
	return Escenario.hay(esc) and (esc as Dictionary).get("inicio") is String and String(esc["inicio"]) == "gobierno"


static func forma_valida(e: Dictionary) -> bool:
	## Tipos de los campos de inicio (la usa Escenario.forma_valida, que no tiene los catálogos).
	return (not e.has("inicio") or e["inicio"] is String) and (not e.has("bancada_propia") or e["bancada_propia"] is Dictionary) \
			and (not e.has("gabinete_sugerido") or e["gabinete_sugerido"] is Dictionary)


static func errores(e: Dictionary, datos: Dictionary, final: Array, out: Array[String]) -> void:
	## Errores de los campos de inicio (seguridad: tipos, ids y sumas de escaños con el catálogo final del escenario).
	if e.has("inicio") and not (e["inicio"] is String and String(e["inicio"]) in INICIOS):
		out.append("«inicio» va como «campana» o «gobierno».")
	if e.has("bancada_propia"):
		_errores_bancada(e, datos, final, out)
	if e.has("gabinete_sugerido"):
		_errores_gabinete(e["gabinete_sugerido"], datos, out)


static func _errores_bancada(e: Dictionary, datos: Dictionary, final: Array, out: Array[String]) -> void:
	var b: Variant = e["bancada_propia"]
	if not es_gobierno(e):
		out.append("«bancada_propia» solo sirve si el escenario empieza en el gobierno.")
	if not (b is Dictionary):
		out.append("«bancada_propia» lleva «senadores» y «diputados».")
		return
	var hc: Dictionary = datos["leyes"]["hemiciclo"]
	for k in (b as Dictionary).keys():
		if not (String(k) in BANCADA):
			out.append("«bancada_propia»: campo desconocido «%s»." % String(k))
	for par in [["senadores", "escanos_senado", "total_senadores", "senadores"], ["diputados", "escanos_camara", "total_diputados", "diputados"]]:
		var v: Variant = b.get(par[0])
		var total := int(hc[par[2]])
		if not Escenario._entero(v) or int(v) < 0 or int(v) > total:
			out.append("«bancada_propia.%s» va de 0 a %d." % [par[0], total])
			continue
		var otros := 0
		for p in final:
			otros += int(p.get(par[1], 0))
		if int(v) + otros > total:
			out.append("Tu bancada (%d %s) y los partidos (%d) pasan de %d." % [int(v), par[3], otros, total])


static func _errores_gabinete(g: Variant, datos: Dictionary, out: Array[String]) -> void:
	if not (g is Dictionary):
		out.append("«gabinete_sugerido» va como {ministerio: ministro}.")
		return
	var por_id := {}
	for m in datos.get("ministros", []):
		por_id[String(m["id"])] = m
	for slot in (g as Dictionary).keys():
		var mid := Escenario._s(g[slot])
		if not por_id.has(mid) or String(por_id[mid].get("ministerio", mid)) != String(slot):
			out.append("Gabinete sugerido: «%s» no es un candidato a «%s»." % [mid, String(slot)])


static func sin_etapa_previa(partido: Dictionary) -> Dictionary:
	## Partido de una partida que empieza en el gobierno: sin etapa previa ni semana del partido (no hay campaña que preparar).
	if not partido.has("previa") and not partido.has("semana_partido"):
		return partido
	var p := partido.duplicate()
	p.erase("previa")
	p.erase("semana_partido")
	return p


static func aplicar(motor: MotorTurno, esc: Variant) -> void:
	## Después de aplicar el partido y antes del primer turno (Partida.crear): gabinete sugerido e inicio en el gobierno.
	if not Escenario.hay(esc):
		return
	var e: Dictionary = esc
	if e.get("gabinete_sugerido") is Dictionary and not (e["gabinete_sugerido"] as Dictionary).is_empty():
		_gabinete(motor, e["gabinete_sugerido"])
	if es_gobierno(e):
		_gobierno(motor, e.get("bancada_propia"))


static func _gabinete(motor: MotorTurno, g: Dictionary) -> void:
	## Los sugeridos y, en los demás ministerios, el relleno automático que nunca pisa lo elegido (PR-05).
	var ids: Array[String] = []
	var slots := g.keys()
	slots.sort()  # el guardado en JSON ordena las claves: sin esto la partida rehecha tenía el gabinete en otro orden
	for slot in slots:
		ids.append(String(g[slot]))
	for n in motor.gabinete.rellenar(ids):
		ids.append(String(n["id"]))
	motor.estado.gabinete = ids


static func _gobierno(motor: MotorTurno, bancada: Variant) -> void:
	## Como la deja la elección ganada: quien asume tiene al menos la aprobación que pide ganar en 1ª vuelta (con la dificultad), el Congreso
	## sale de la elección conjunta (o es la bancada del escenario) y la partida queda en la semana 1 de gobierno con el gabinete por confirmar.
	var e := motor.estado
	var umbral := UmbralEleccion.de_ronda(motor, 1)
	if e.ind("aprobacion") < umbral:
		var camp: Dictionary = motor.catalogo_leyes.get("campana", {})
		var bastion := String(e.partido.get("region_bastion", ""))
		motor.regiones.inicializar(e, umbral, bastion, float(camp.get("bono_bastion", 0.0)), float(camp.get("variacion_regional_inicial", 0.0)))
		if motor.regiones.pesos.is_empty():
			e.indicadores["aprobacion"] = umbral
		elif e.ind("aprobacion") < umbral:  # la variación regional y los pisos mueven el promedio por población: se corrige una vez
			motor.regiones.inicializar(e, 2.0 * umbral - e.ind("aprobacion"), bastion, float(camp.get("bono_bastion", 0.0)), float(camp.get("variacion_regional_inicial", 0.0)))
	if bancada is Dictionary:
		e.extra["congreso"] = {"senadores": int(bancada["senadores"]), "diputados": int(bancada["diputados"]), "por_region": {},
				"grupo": EleccionParlamentaria.grupo_senado(e.ciclo), "heredado": 0, "fijo": true}
	else:
		var filas: Array = []
		for id in e.aprobacion_regional.keys():
			filas.append({"id": String(id), "voto": float(e.aprobacion_regional[id])})
		motor.mandato.elegir_congreso(filas)
	DesafioSemanal.al_asumir(motor)  # «Asumes cuesta arriba»: baja después de subirla al umbral (o se borraría) y antes de la foto con que parte el gobierno
	motor.mandato.asumir_gobierno()
	e.registrar_accion("inicio_gobierno", {"aprobacion": snappedf(e.ind("aprobacion"), 0.01), "diputados": int(e.extra.get("congreso", {}).get("diputados", 0))}, true)
