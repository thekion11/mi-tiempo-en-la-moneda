class_name FrenoDelegacion
extends RefCounted
## Revisión del 24-dic-2026 (evaluación 3, docs/DECISIONES.md › «Delegar con criterio»): un ministro no ejecuta un encargo que
## rompe lo que el gobierno ya no puede sostener. Delegar era una trampa medida: los ministros abrían unas 40 obras por mandato sin
## mirar la capacidad de ejecución y gastaban con la caja vacía, y no delegar rendía 10 puntos más de aprobación media.
## Dos frenos, en leyes.json › delegacion: con la capacidad de obras llena (dinamica.max_obras_concurrentes más las constructoras del
## Estado) no se abre una obra nueva por delegación, y un encargo con gasto no se ejecuta si deja la caja bajo `reserva_fiscal`
## (Hacienda no da el visto bueno). Jugar la carta tú mismo sigue permitido: el freno es del ministro, no tuyo.


static func razon(m: MotorTurno, f: Array) -> String:
	## "" si el ministro puede ejecutar la carta (ficha compilada `f`, ver FichasCartas); si no, la razón ("capacidad_obras" o
	## "sin_visto_bueno_hacienda") para Razones.texto y el panel de delegar.
	var d: Dictionary = m.catalogo_leyes["delegacion"]
	var e := m.estado
	if bool(d.get("respeta_capacidad_obras", false)) and f[FichasCartas.OBRA] != null \
			and e.obras_en_curso.size() - (LineasLibres.obras_aparte(e) if not e.lineas_jugador.is_empty() else 0) >= int(m.catalogo_leyes["dinamica"]["max_obras_concurrentes"]) + m.mod.construccion.obras_extra():
		return "capacidad_obras"
	var reserva := float(d.get("reserva_fiscal", -1.0))
	var caja := float(e.indicadores.get("fiscal", 0.0))  # sin caja para el gasto manda fiscal_insuficiente, no este freno
	if reserva >= 0.0 and float(f[FichasCartas.CF]) > 0.0 and caja >= float(f[FichasCartas.CF]) and caja - float(f[FichasCartas.CF]) < reserva:
		return "sin_visto_bueno_hacienda"
	return ""


static func de_carta(m: MotorTurno, carta: Dictionary) -> String:
	## Lo mismo, desde la carta (la interfaz y los bots no tienen la ficha a mano).
	return razon(m, m.cartas.fichas.de(carta)) if m.estado.etapa == "gobierno" else ""
