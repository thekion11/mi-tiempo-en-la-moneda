class_name Pendientes
extends RefCounted
## Lo que el jugador aún puede hacer esta semana y que se perdería o quedaría esperando al terminarla (dueño, 8-dic-2026:
## «deberian existir notificaciones en las zonas de hacer cosas para que el jugador no deje cosas sin hacer y si falta algo
## le pidan confirmacion para terminar el turno»). Solo lee el motor. Los movimientos normales no cuentan: se ahorran (BL).


const SEMANAS_AVISO_ADP := 4  # el aviso de nombramientos directos de la ADP sale en las últimas semanas del plazo, no las 13


static func lista(motor: MotorTurno) -> Array[Dictionary]:
	## [{pestana, texto, puede_esperar?, vence_ya?}] en orden de importancia; vacía si no queda nada que valga la pena revisar.
	var est := motor.estado
	var out: Array[Dictionary] = []
	if est.etapa == "gobierno":
		if PanelDiaRed.titulo(motor) != "":
			out.append({"pestana": "dia_red", "texto": Idioma.t("un día difícil en una de tus líneas (si no respondes, sale mal)")})
		if PanelImprevisto.titulo(motor) != "":
			out.append({"pestana": "imprevisto", "texto": Idioma.t("un imprevisto en la obra de una de tus líneas (sigue detenida)")})
		if est.internos_actual > 0:
			out.append({"pestana": "gabinete", "texto": Idioma.t("%d %s de la coalición sin usar (se pierden)") % [est.internos_actual, Idioma.t("movimiento interno") if est.internos_actual == 1 else Idioma.t("movimientos internos")]})
		if not est.propuestas_abiertas.is_empty():
			out.append({"pestana": "comite", "texto": Idioma.t("%d %s del Comité por aprobar") % [est.propuestas_abiertas.size(), Idioma.t("propuesta" if est.propuestas_abiertas.size() == 1 else "propuestas")]})
		if Desbloqueos.visible(motor, "ciencia") and investigacion_libre(motor):  # «Modo simple» oculta Ciencia e instituciones: no se pide lo que no se ve
			out.append({"pestana": "gabinete", "texto": Idioma.t("un cupo de investigación libre en Ciencia")})
		for e in motor.mod.nom.pendientes() if Desbloqueos.visible(motor, "instituciones") else []:  # terna, reparo de la Contraloría, informe: se responden en Congreso, con plazo
			var quedan := maxi(1, int(e["vence"]) - motor.eventos.semana_abs() + 1)
			out.append({"pestana": "congreso", "texto": "%s (%s)" % [Idioma.t(String(e["titulo"])), _plazo(quedan)], "puede_esperar": quedan > 1, "vence_ya": quedan == 1})
		var adp = motor.mod.adp  # §DS: nombramientos directos dentro del plazo de la ley; avisa al final, no cada semana
		if adp != null and adp.activa() and adp.en_plazo() and adp.cupos_restantes() > 0 and adp.semanas_restantes() <= SEMANAS_AVISO_ADP:
			var q: int = adp.semanas_restantes()
			var que := Tema.cuantos(adp.cupos_restantes(), "nombramiento directo", "nombramientos directos")
			out.append({"pestana": "gabinete", "texto": Idioma.t("%s de la ADP (queda %s)" if q == 1 else "%s de la ADP (quedan %s)") % [que, Tema.cuantos(q, "semana", "semanas")], "puede_esperar": q > 1, "vence_ya": q == 1})
	if est.etapa == "previa" and motor.mod.previa.inscripcion_abierta():  # etapa previa (§DZ): regiones sin candidaturas y cuota de género
		var sin: int = motor.mod.previa.regiones_sin_inscribir().size()
		if sin > 0:
			var cierra := Idioma.t("cierra al terminar la semana %d") % motor.mod.previa.ultima_semana_inscripcion() if motor.mod.previa.corta() else Idioma.t("cierra el 18 de agosto")
			out.append({"pestana": "congreso", "texto": Idioma.t("%d %s sin candidaturas inscritas (%s)") % [sin, Idioma.t("región") if sin == 1 else Idioma.t("regiones"), cierra]})
		if not bool(motor.mod.previa.cuota()["ok"]) and PreviaCiclos.rige_cuota(motor):  # sin cuota antes de la Ley 20.840
			out.append({"pestana": "congreso", "texto": Idioma.t("la cuota de género de tus candidaturas (ningún sexo sobre el 60 %)")})
	if motor.redes.restantes() > 0:
		out.append({"pestana": "nacion", "texto": Idioma.t("la interacción de la semana en redes sociales")})
	return out


static func _plazo(quedan: int) -> String:
	return Idioma.t("última semana") if quedan <= 1 else Idioma.t("quedan %d semanas") % quedan


static func investigacion_libre(motor: MotorTurno) -> bool:
	## ¿Hay un cupo de investigación sin usar y alguna tecnología que se pueda empezar?
	var mt = motor.mod.tecnologias if motor.mod != null else null
	if mt == null or not bool(motor.catalogo_leyes.get("tecnologias", {}).get("activo", true)) or mt.activos().size() >= mt.cupos():
		return false
	for t: Dictionary in motor.catalogo_leyes.get("tecnologias", {}).get("catalogo", []):
		if mt.estado_de(String(t["id"])) == "disponible":
			return true
	return false


static func por_pestana(motor: MotorTurno, pestana: String) -> int:
	## Cuántos pendientes caen en esa pestaña de la barra (para el número sobre el botón).
	var n := 0
	for p in lista(motor):
		if String(p["pestana"]) == pestana:
			n += 1
	return n


static func resumen(motor: MotorTurno) -> String:
	## Frase de confirmación al terminar la semana; '' si no queda nada. Lo que todavía tiene plazo no frena la semana.
	var todo := lista(motor)
	var l := todo.filter(func(p: Dictionary) -> bool: return bool(p.get("vence_ya", false)))  # primero lo que se pierde esta semana
	l.append_array(todo.filter(func(p: Dictionary) -> bool: return not bool(p.get("puede_esperar", false)) and not bool(p.get("vence_ya", false))))
	if l.is_empty():
		return ""
	var partes: Array[String] = []
	for p in l.slice(0, 3):
		partes.append(Idioma.t(String(p["texto"])))
	return Idioma.t("Te queda: %s%s. Pulsa de nuevo para terminar la semana igual.") % [", ".join(partes), Idioma.t(" y más") if l.size() > 3 else ""]
