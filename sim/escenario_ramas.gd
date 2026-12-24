class_name EscenarioRamas
extends RefCounted
## Ramas de los eventos de un escenario (ronda 2, área épocas; dueño: las protestas de 1957 y las huelgas reprimidas siguen como decisiones
## interactivas). Una opción de un evento del escenario puede llevar `cadena` {"evento": id, "semanas": n}: n semanas después llega ese
## evento, que el escenario trae con tipo «cadena» y sin «dia_objetivo» (no llega por fecha, como las cadenas de data/eventos.json; lo
## programa MotorEventos.decidir). EscenarioEventos acepta el tipo y la clave; aquí va la seguridad propia de las ramas (sin reglas.json):
## la cadena apunta a un evento «cadena» del mismo escenario, las semanas van de 1 a las del mandato, un evento «cadena» no trae día y
## alguna opción lo pide (si no, nunca llegaría). tools/validar_escenarios_medidor.py › ramas aplica las mismas reglas.


static func errores(e: Dictionary, datos: Dictionary, out: Array[String]) -> void:
	## Errores de las ramas del escenario `e` (ver la cabecera), agregados a `out`.
	var lista: Variant = e.get("eventos", [])
	if not (lista is Array):
		return  # EscenarioEventos ya lo dice
	var ramas := {}
	for ev in lista:
		if ev is Dictionary and Escenario._s(ev.get("tipo")) == "cadena":
			ramas[Escenario._s(ev.get("id"))] = false
			if ev.get("dia_objetivo") != null:
				out.append("Evento «%s»: un evento «cadena» no lleva «dia_objetivo» (llega por una opción)." % Escenario._s(ev.get("id")))
	var h: Dictionary = datos["leyes"]["hemiciclo"]
	var semanas := int(h["duracion_mandato_dias"]) / maxi(1, int(h["dias_por_turno"]))
	for ev in lista:
		for op in (ev.get("opciones") if ev is Dictionary and ev.get("opciones") is Array else []):
			if not (op is Dictionary) or not op.has("cadena"):
				continue
			var c: Variant = op["cadena"]
			if not (c is Dictionary) or (c as Dictionary).size() != 2 or not ramas.has(Escenario._s(c.get("evento"))) \
					or not Escenario._entero(c.get("semanas")) or int(c.get("semanas", 0)) < 1 or int(c.get("semanas", 0)) > semanas:
				out.append("Evento «%s»: «cadena» lleva {evento, semanas} con un evento «cadena» del escenario y de 1 a %d semanas." % [Escenario._s(ev.get("id")), semanas])
				return
			ramas[Escenario._s(c.get("evento"))] = true
	for id in ramas:
		if not bool(ramas[id]):
			out.append("Evento «%s»: ninguna opción lo pide con «cadena», así que nunca llegaría." % String(id))
