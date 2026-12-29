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
	var cabeza := Idioma.t("[b]%s[/b]\ncuesta %s · %s\n") % [tit if tit.length() <= 56 else tit.substr(0, 55) + "…", _costo_txt(c, costo), FichaCarta.linea(c, leyes)]  # R2-interfaz: el título entero en su propia línea (antes se cortaba a 22 letras)
	if est.pa_actual == 0:  # sin movimientos: qué se puede hacer todavía
		var delega := est.etapa == "gobierno" and est.delegadas_turno < int(motor.catalogo_leyes["delegacion"]["max_por_turno"]) \
				and int(motor.catalogo_leyes["delegacion"].get("costo_mov", 0)) == 0  # R1-equilibrio: si delegar cuesta movimientos, sin movimientos tampoco se puede
		return cabeza + Idioma.t("[b]Sin movimientos:[/b] ") + (Idioma.t("delega esta carta en un ministro (no gasta movimientos) o termina la semana.") if delega else Idioma.t("termina la semana; se renuevan al empezar la próxima."))
	if est.etapa == "campana":
		return cabeza + Idioma.t("[b]Promesa:[/b] %s de aprobación en la región elegida; queda como meta del gobierno.") % Tema.dec_signo(ManoUI.valor_campana(motor, c))
	if est.etapa == "previa":
		return cabeza + Idioma.t("[b]Etapa previa:[/b] la carta prepara tu lista de candidaturas en la región elegida y suma voto ahí.")
	var aviso := ManoUI.aviso_recursos(motor, c)
	if aviso != "":
		return cabeza + Idioma.t("[b]%s:[/b] esta semana no la puedes pagar. Juega cartas que den capital o caja, o espera a que se recuperen.") % aviso
	var hace := VozCiudadanaLectura.contra(motor, String(c["id"]))  # §VC: dijiste en público lo contrario de lo que hace esta carta
	if hace >= 0:
		return cabeza + Idioma.t("[b]Tu palabra:[/b] dijiste lo contrario hace %d semanas. Si la juegas, te lo van a recordar.") % hace
	if v["corrector"]["aplica"]:
		return cabeza + Idioma.t("[b]Corrector:[/b] ") + FichaCarta.caber(Idioma.t(String(v["corrector"]["mensaje"])))  # sim/ lo arma en español (MotorLegal.corregir): FrasesSim lo traduce y se corta ya en el idioma
	return Idioma.t("[b]%s[/b]\ncuesta %s · %s · mantén presionada la carta para ver su ficha.") % [tit if tit.length() <= 56 else tit.substr(0, 55) + "…", _costo_txt(c, costo), FichaCarta.linea(c, leyes)]


static func _costo_txt(c: Dictionary, costo: int) -> String:
	## «2 mov.», y si la carta gasta capital político o caja, también eso (revisión 16-dic, F3 y F14).
	var t := AvisoTextos.movs(costo)
	var cap := MotorCartas.costo_capital(c)
	if cap > 0.0:
		t += Idioma.t(" + %s capital") % Tema.dec(cap, 0 if is_equal_approx(cap, roundf(cap)) else 1)
	var caja := 0.0
	for ef in c.get("efectos", []):
		if String(ef["ind"]) == "fiscal" and float(ef["delta"]) < 0.0:
			caja -= float(ef["delta"])
	if caja > 0.0:
		t += Idioma.t(" + %s caja") % Tema.dec(caja, 0 if is_equal_approx(caja, roundf(caja)) else 1)
	return t
