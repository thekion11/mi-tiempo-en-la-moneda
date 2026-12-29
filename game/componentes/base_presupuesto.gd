class_name BasePresupuesto
extends RefCounted
## Con qué se compara el reparto de la Ley de Presupuestos (PantallaReparto), según la época (semana del 29-dic, punto 45). En el Chile
## de hoy, la ley 2026 (las proporciones del juego salen de ella). En un gobierno de las épocas no se cita la ley de hoy, y la base se
## elige con la fecha de la semana en curso (la de la cabecera), no con el año en que empezó el gobierno: Prieto (1831-1841) pasa de
## «el presupuesto que aprueba el Congreso» a «la ley de presupuestos del año» en 1833.
## - desde 1833, «la ley de presupuestos del año»: la Constitución de 1833 dio al Congreso la ley que fija cada año los gastos de la
##   administración pública (Senado de Chile, «Erario fiscal: ¿quién decide cómo se gasta?»; el Congreso no la aprobó para 1891);
## - de 1828 a 1832, «el presupuesto que aprueba el Congreso»: la Constitución de 1828 (promulgada el 8-ago-1828), art. 46 N°3, dio al
##   Congreso «aprobar o reprobar, aumentar o disminuir los presupuestos de gastos que el Gobierno presente», y el art. 84 N°3 obligó al
##   Ejecutivo a presentarlo cada año (texto en el archivo histórico de la Cámara de Diputados, c_1828.pdf);
## - en la Colonia (antes de la Primera Junta, 18-sep-1810) y en la Reconquista (Osorio 1814 y Marcó del Pont 1815-1817, que
##   restablecieron la Real Hacienda), «las cuentas de la Real Hacienda»;
## - entre 1810 y la Constitución de 1828, sin una ley anual que se pueda citar, el neutro «las cuentas del gobierno».
## La nota de bases dice entonces que el reparto es ilustrativo y no las cifras de la época. Se decide por el escenario (FinEpoca, el id
## del escenario de época) y la fecha del calendario de la partida (LineasReales), sin leer data/epocas. Solo presentación.

const DESDE_LEY_ANUAL := "1833-01-01"  # Constitución de 1833 (año de la primera ley anual que se cita)
const DESDE_CONGRESO := "1828-08-08"  # Constitución de 1828, art. 46 N°3
const FIN_COLONIA := "1810-09-18"  # Primera Junta Nacional de Gobierno
const RECONQUISTA: Array[String] = ["ep_osorio_1814", "ep_marco_del_pont_1815"]  # escenarios de Epoca.a_escenario
const MANUAL_HOY := "A mano, desde la ley 2026"


static func de_epoca(motor: MotorTurno) -> bool:
	return motor != null and FinEpoca.de_epoca(motor)


static func nombre(motor: MotorTurno) -> String:
	## «la ley 2026» (hoy) o el nombre de la base de la época, ya traducido.
	if not de_epoca(motor):
		return Idioma.t("la ley 2026")
	var f := fecha(motor)
	if f >= DESDE_LEY_ANUAL:
		return Idioma.t("la ley de presupuestos del año")
	if f >= DESDE_CONGRESO:
		return Idioma.t("el presupuesto que aprueba el Congreso")
	if f < FIN_COLONIA or reconquista(motor):
		return Idioma.t("las cuentas de la Real Hacienda")
	return Idioma.t("las cuentas del gobierno")


static func fecha(motor: MotorTurno) -> String:
	## Fecha ISO del primer día de la semana en curso (la de la cabecera), con el calendario de la partida.
	return EscenarioCalendario.iso(LineasReales.hoy(motor) - motor.estado.dias_por_turno + 1)


static func reconquista(motor: MotorTurno) -> bool:
	## ¿Gobierno de la Reconquista (Osorio, Marcó del Pont)? Restablecieron la Real Hacienda.
	var esc: Variant = motor.estado.partido.get("escenario")
	return esc is Dictionary and RECONQUISTA.has(String((esc as Dictionary).get("id", "")))


static func modo_manual(motor: MotorTurno) -> String:
	## Rótulo del botón «A mano, desde …».
	return Idioma.t(MANUAL_HOY) if not de_epoca(motor) else Idioma.t("A mano, desde %s") % nombre(motor)


static func sin_cambios(motor: MotorTurno, quien: String) -> String:
	if not de_epoca(motor):
		return Idioma.t("%s: sin cambios frente a la ley 2026.") % quien
	return Idioma.t("%s: sin cambios frente a %s.") % [quien, nombre(motor)]


static func sin_subidas(motor: MotorTurno) -> String:
	if not de_epoca(motor):
		return Idioma.t("Con poco apoyo el Congreso recortaría, pero no subiste ninguna partida sobre la ley 2026.")
	return Idioma.t("Con poco apoyo el Congreso recortaría, pero no subiste ninguna partida sobre %s.") % nombre(motor)


static func nota_bases(motor: MotorTurno) -> String:
	var unidad := Idioma.t(UnidadFiscal.rotulo(motor.catalogo_leyes))
	if not de_epoca(motor):
		return Idioma.t("Bases: Ley de Presupuestos 2026 por partida (BCN, montos de la DIPRES, sin el Tesoro Público). Montos en US$ y efectos: %s.") % unidad
	return Idioma.t("Bases: un reparto ilustrativo del juego, no las cifras de la época. Montos en US$ y efectos: %s.") % unidad
