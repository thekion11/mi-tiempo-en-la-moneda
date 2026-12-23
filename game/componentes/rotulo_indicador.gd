class_name RotuloIndicador
extends RefCounted
## Rótulo del indicador de aprobación (R1-dictadura, 22-dic-2026; dueño: «medir la dictadura por legitimidad, sin convertir a las víctimas
## en puntos»). En un escenario con el campo «legitimidad» (sim/escenario_legitimidad.gd: los gobiernos del régimen militar) el mismo
## indicador del motor se rotula «Legitimidad» en la cabecera, el resumen de la semana, los efectos de un evento, el «¿Por qué?», la
## pantalla final y la ficha del escenario. Solo presentación: recibe el escenario (partido.escenario) o, sin él, usa el de la partida en
## pantalla, que fijan la cabecera del día (Barras.pintar_chips) y la pantalla final (fijar).

const ACTUAL := "__partida_en_pantalla__"  # valor por omisión: el escenario fijado con fijar()

static var _esc: Variant = null


static func fijar(esc: Variant) -> void:
	## El escenario de la partida que se está mostrando (null o {} sin escenario).
	_esc = esc


static func legitimidad(esc: Variant = ACTUAL) -> bool:
	return EscenarioLegitimidad.hay(_esc if (esc is String and esc == ACTUAL) else esc)


static func de_estado(est: EstadoSimulacion) -> Variant:
	## El escenario de la partida (null sin estado).
	return est.partido.get("escenario") if est != null else null


static func largo(esc: Variant = ACTUAL) -> String:
	## «Legitimidad» o «Aprobación», traducido.
	return Idioma.t("Legitimidad") if legitimidad(esc) else Idioma.t("Aprobación")


static func corto(esc: Variant = ACTUAL) -> String:
	## Rótulo corto de la cabecera: «Legit.» o «Aprob.».
	return Idioma.t("Legit.") if legitimidad(esc) else Idioma.t("Aprob.")


static func minuscula(esc: Variant = ACTUAL) -> String:
	## Para dentro de una frase: «legitimidad» o «aprobación».
	return Idioma.t("legitimidad") if legitimidad(esc) else Idioma.t("aprobación")


static func nombres(base: Dictionary, esc: Variant = ACTUAL) -> Dictionary:
	## Copia de un diccionario {indicador: nombre} con el de «aprobacion» cambiado si el escenario se mide por legitimidad.
	if not legitimidad(esc) or not base.has("aprobacion"):
		return base
	var d := base.duplicate()
	d["aprobacion"] = largo(esc)
	return d
