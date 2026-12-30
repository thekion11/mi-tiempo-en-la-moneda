class_name EventosRespondidos
extends RefCounted
## M2 de la revisión de 0.10.0 (29-dic-2026): al continuar una partida a mitad de semana, el día vuelve a mostrar los eventos de esa
## semana (motor.ultimos_eventos), pero los que el jugador ya respondió no deben volver: elegir otra opción no hacía nada (el motor
## contesta «ya_decidido» o, en los módulos, «evento_sin_decision») y el jugador creía haber cambiado su respuesta.
## Un evento cuenta como respondido si el motor ya guardó su decisión (estado.decisiones: catálogo, oposición, voces regionales) o si en
## lo que va de la semana hay una entrada «ext» de respuesta con su id (movilizaciones, casos, choques, personajes, exterior, campaña,
## nombrados…). Solo lee el estado: no cambia la partida ni el guardado.

const LIMITES := ["cerrar", "eleccion", "continuar"]  # entradas que abren una semana nueva (las mismas con que Main guarda la instantánea)
const GRUPO_HOJA := "hoja_evento"  # la hoja de evento abierta en el día (EventoDia.abrir)


static func respondido(m: MotorTurno, ev: Dictionary) -> bool:
	## true si `ev` trae opciones y el jugador ya lo respondió (mostrarlo otra vez no serviría).
	var id := String(ev.get("id", ""))
	if id == "" or not ev.get("opciones") is Array or (ev["opciones"] as Array).is_empty():
		return false
	if m.estado.decisiones.has(id):
		return true
	var ents: Array[Dictionary] = m.estado.entradas
	for k in range(ents.size() - 1, -1, -1):
		var t := String(ents[k].get("tipo", ""))
		if LIMITES.has(t):
			return false
		if t == "ext" and String(ents[k].get("accion", "")).ends_with("decidir") and String(ents[k].get("a", "")).get_slice("|", 0) == id:
			return true
	return false


static func retomables(m: MotorTurno) -> Array[Dictionary]:
	## Al continuar (PantallaDia.retomar_decisiones): los eventos con decisión de esta semana que quedaron sin responder y que la cola del
	## día no trae ya desde motor.ultimos_eventos (antes se repetían: la misma hoja salía dos veces y la segunda no respondía nada).
	var ya := {}
	for e in m.ultimos_eventos:
		ya[String(e.get("id", ""))] = true
	var out: Array[Dictionary] = []
	var ahora := m.eventos.semana_abs()
	for evt: Dictionary in m.catalogo_eventos.map(func(x: Dictionary) -> Dictionary: return MazoCampana.con_variante(m, x)):  # §R15: en la versión que salió
		var id := String(evt["id"])
		if evt.has("opciones") and int(m.estado.eventos_ocurridos.get(id, -1)) == ahora and not m.estado.decisiones.has(id) and not ya.has(id):
			out.append({"id": id, "titulo": evt["titulo"], "descripcion": evt["descripcion"], "hora": evt["hora_etiqueta"], "votacion": null, "efectos": [], "opciones": evt["opciones"]})
	for x: Dictionary in m.mod.opos_gob.sin_responder():  # la jugada de la oposición que quedó abierta (§C5-2)
		if not ya.has(String(x.get("id", ""))):
			out.append(x)
	return out


static func hoja_abierta(capa: Control) -> bool:
	## true si en el día hay una hoja de evento abierta (al cerrarse, ella sigue con la cola).
	return capa.get_children().any(func(c: Node) -> bool: return c.is_in_group(GRUPO_HOJA) and not c.is_queued_for_deletion())
