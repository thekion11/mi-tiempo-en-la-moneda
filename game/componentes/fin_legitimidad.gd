class_name FinLegitimidad
extends RefCounted
## Final sobrio de un escenario medido por legitimidad (R1-dictadura, 22-dic-2026; sim/escenario_legitimidad.gd): la pantalla final no
## celebra. Dice cómo terminó tu periodo en «legitimidad» y, en lugar del epílogo del juego (que habla de un gobierno elegido y su legado),
## muestra el epílogo del escenario en tono de memoria: el plebiscito de 1988, la transición y las comisiones de verdad, con su fuente.
## Solo presentación: lee el escenario que viaja en el partido.


static func aplica(motor: MotorTurno) -> bool:
	return motor != null and EscenarioLegitimidad.hay(motor.estado.partido.get("escenario"))


static func detalle(motor: MotorTurno) -> String:
	## La línea bajo el título del final.
	var e := motor.estado
	match e.etapa:
		"crisis":
			return Idioma.t("Tu legitimidad cayó a %s y el gobierno no resistió la presión en la semana %d.") % [Tema.pct(e.ind("aprobacion")), e.turno_actual]
		"fin_mandato":
			return Idioma.t("Terminaste el periodo con %s de legitimidad. Este gobierno no salió de una elección: se mide por cuánto resistió la presión, no por votos.") % Tema.pct(float(e.resultado_final.get("aprobacion", e.ind("aprobacion"))))
	return ""


static func seccion(motor: MotorTurno) -> Control:
	## «Lo que vino después»: el epílogo de memoria del escenario (null si no trae uno).
	var t := EscenarioLegitimidad.epilogo(motor.estado.partido.get("escenario"))
	if t == "":
		return null
	var v := FilasUI.col(6)
	v.name = "EpilogoMemoria"
	v.add_child(FilasUI.titulo("Lo que vino después"))
	var c := FilasUI.col(2)
	var l := Tema.etiqueta(Idioma.t(t), 12, Tema.CREMA)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c.add_child(l)
	v.add_child(FilasUI.tarjeta(c, Tema.PANEL))
	return v
