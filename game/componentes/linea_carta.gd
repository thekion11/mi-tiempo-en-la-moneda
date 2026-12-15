class_name LineaCarta
extends RefCounted
## Texto de la franja bajo la mano (la carta elegida): título, costo, impacto y lo que dice el Corrector. Sin
## observaciones del Corrector no se dice nada: el título va entero y se recuerda la ficha completa (revisión del
## usuario del 30-nov-2026). El número de boletín del título no se muestra. Separado de PantallaDia (límite de líneas).

static var _SIN_BOLETIN := RegEx.create_from_string("\\s*\\(\\d{4,6}(-\\d{1,2})?\\)\\s*$")


static func titulo(c: Dictionary) -> String:
	return _SIN_BOLETIN.sub(Idioma.t(String(c["titulo"])), "")


static func texto(motor: MotorTurno, leyes: Dictionary, sel: int) -> String:
	var est := motor.estado
	if est.mano.is_empty():
		return Idioma.t("[b]Sin cartas:[/b] antes de terminar la semana puedes revisar el Comité, el Congreso o tu gabinete.")
	var v := motor.vista_carta(sel, "")
	var c: Dictionary = est.mano[sel]
	var tit := titulo(c)
	var costo := motor.costo_carta(c, "")
	var cabeza := Idioma.t("[b]%s[/b] · cuesta %d · %s\n") % [tit if tit.length() <= 22 else tit.substr(0, 21) + "…", costo, FichaCarta.linea(c, leyes)]
	if est.pa_actual == 0:  # sin movimientos: qué se puede hacer todavía
		var delega := est.etapa == "gobierno" and est.delegadas_turno < int(motor.catalogo_leyes["delegacion"]["max_por_turno"])
		return cabeza + Idioma.t("[b]Sin movimientos:[/b] ") + (Idioma.t("delega esta carta en un ministro (no gasta movimientos) o termina la semana.") if delega else Idioma.t("termina la semana; se renuevan al empezar la próxima."))
	if est.etapa == "campana":
		return cabeza + Idioma.t("[b]Campaña:[/b] cada carta es una promesa: sube la aprobación de la región elegida y queda como meta de legado.")
	if v["corrector"]["aplica"]:
		return cabeza + Idioma.t("[b]Corrector:[/b] ") + FichaCarta.caber(String(v["corrector"]["mensaje"]))
	return Idioma.t("[b]%s[/b]\ncuesta %d · %s · mantén presionada la carta para ver su ficha.") % [tit if tit.length() <= 56 else tit.substr(0, 55) + "…", costo, FichaCarta.linea(c, leyes)]
