class_name BasePresupuesto
extends RefCounted
## Con qué se compara el reparto de la Ley de Presupuestos (PantallaReparto), según la época (semana del 29-dic, punto 45). En el Chile
## de hoy, la ley 2026 (las proporciones del juego salen de ella). En un gobierno de las épocas no se cita la ley de hoy:
## - desde 1833, «la ley de presupuestos del año»: la Constitución de 1833 dio al Congreso la ley que fija cada año los gastos de la
##   administración pública (Senado de Chile, «Erario fiscal: ¿quién decide cómo se gasta?»; el Congreso no la aprobó para 1891);
## - en la Colonia (antes de la Primera Junta de 1810), «las cuentas de la Real Hacienda»;
## - entre 1810 y 1832, sin una ley anual que se pueda citar, el neutro «las cuentas del gobierno».
## La nota de bases dice entonces que el reparto es ilustrativo y no las cifras de la época. Se decide por el escenario (FinEpoca) y el
## año del calendario de la partida (MotorIndices), sin leer data/epocas. Solo presentación.

const DESDE_LEY_ANUAL := 1833  # Constitución de 1833
const FIN_COLONIA := 1810  # Primera Junta Nacional de Gobierno
const MANUAL_HOY := "A mano, desde la ley 2026"


static func de_epoca(motor: MotorTurno) -> bool:
	return motor != null and FinEpoca.de_epoca(motor)


static func nombre(motor: MotorTurno) -> String:
	## «la ley 2026» (hoy) o el nombre de la base de la época, ya traducido.
	if not de_epoca(motor):
		return Idioma.t("la ley 2026")
	var anio := MotorIndices.anio_inicio(motor)
	if anio >= DESDE_LEY_ANUAL:
		return Idioma.t("la ley de presupuestos del año")
	return Idioma.t("las cuentas de la Real Hacienda") if anio < FIN_COLONIA else Idioma.t("las cuentas del gobierno")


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
