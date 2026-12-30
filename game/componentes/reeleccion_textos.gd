class_name ReeleccionTextos
extends RefCounted
## Textos de la reforma de reelección (§R19): la nota de la pantalla de fin cuando llegaste al tope de mandatos seguidos o el Congreso
## derogó la reelección sin límite. Solo presentación: todo lo decide ReformaReeleccion.


static func nota_fin(m: MotorTurno) -> String:
	## « Llegaste al tope de 2 mandatos seguidos de tu reforma: toca la oposición.» o la derogación; "" si nada de eso.
	var r := m.mod.reeleccion.resumen()
	if not bool(r["vigente"]) or m.estado.etapa != "fin_mandato":
		return ""
	if bool(r["se_deroga"]):
		return " " + Idioma.t("Llegas débil al final y el Congreso deroga tu reelección sin límite: toca la oposición.")
	if not bool(r["puede_postular"]):
		return " " + Idioma.t("Llegaste al tope de %d mandatos seguidos de tu reforma: toca la oposición.") % int(r["mandatos_max"])
	return ""


static func linea_version(m: MotorTurno, carta_id: String) -> String:
	## Para la ficha de la carta de la reforma: la versión elegida o que falta elegirla; "" en las demás.
	if carta_id != ReformaReeleccion.CARTA:
		return ""
	var r := m.mod.reeleccion.resumen()
	if not m.estado.extra.has("reeleccion_version"):
		return Idioma.t("Al presentarla eliges qué reforma va al Congreso.")
	return Idioma.t("Versión elegida: %s.") % Idioma.t(String(r["nombre"]))
