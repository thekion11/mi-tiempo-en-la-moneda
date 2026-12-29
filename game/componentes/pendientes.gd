class_name Pendientes
extends RefCounted
## Lo que el jugador aún puede hacer esta semana y que se perdería o quedaría esperando al terminarla (dueño, 8-dic-2026:
## «deberian existir notificaciones en las zonas de hacer cosas para que el jugador no deje cosas sin hacer y si falta algo
## le pidan confirmacion para terminar el turno»). Solo lee el motor. Los movimientos normales no cuentan: se ahorran (BL).


const SEMANAS_AVISO_ADP := 4  # el aviso de nombramientos directos de la ADP sale en las últimas semanas del plazo, no las 13


static func lista(motor: MotorTurno) -> Array[Dictionary]:
	## [{pestana, texto}] en orden de importancia; vacía si no queda nada que valga la pena revisar.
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
		if investigacion_libre(motor):
			out.append({"pestana": "gabinete", "texto": Idioma.t("un cupo de investigación libre en Ciencia")})
		var adp = motor.mod.adp if motor.mod != null else null  # §DS: nombramientos directos dentro del plazo de la ley (27-dic: antes estaba dentro
		if adp != null and adp.activa() and adp.en_plazo() and adp.cupos_restantes() > 0 and adp.semanas_restantes() <= SEMANAS_AVISO_ADP:  # del bloque de la etapa previa y nunca salía; sale al final del plazo)
			var quedan: int = adp.semanas_restantes()  # «1 nombramiento directo … (queda 1 semana)»: número y palabra concuerdan
			out.append({"pestana": "gabinete", "texto": Idioma.t("%s de la ADP (queda %s)" if quedan == 1 else "%s de la ADP (quedan %s)") % [Tema.cuantos(adp.cupos_restantes(), "nombramiento directo", "nombramientos directos"), Tema.cuantos(quedan, "semana", "semanas")]})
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
	## Frase de confirmación al terminar la semana; '' si no queda nada.
	var l := lista(motor)
	if l.is_empty():
		return ""
	var partes: Array[String] = []
	for p in l.slice(0, 3):
		partes.append(Idioma.t(String(p["texto"])))
	return Idioma.t("Te queda: %s%s. Pulsa de nuevo para terminar la semana igual.") % [", ".join(partes), Idioma.t(" y más") if l.size() > 3 else ""]
