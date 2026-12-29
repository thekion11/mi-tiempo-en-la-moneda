class_name RotuloOrigen
extends RefCounted
## §R10 (evaluación del 22-dic-2026, «Mezcla real y ficticio: 60/100»): una regla única y visible de qué es real y qué es del
## juego, en cada evento, carta y personaje. Solo presentación: lee los mismos datos que el motor y no cambia nada.
## - HECHO REAL: un hecho con fecha y fuente primaria de 2025-2026 (data/eventos_reales.json → juego_eventos_reales.json);
##   las opciones y sus efectos siempre son del juego.
## - HECHO HISTÓRICO: un hecho de una época (escenarios y data/epocas), con lo que pasó en la realidad.
## - BASADO EN DATOS REALES: carta o evento con fuente oficial (ley, Dipres, Constitución) y cifras del juego.
## - ILUSTRATIVO: situación, carta o personaje inventado para el juego (fuente «ficticio_2026»).
## - SÁTIRA: un político real con alias satírico (CLAUDE.md §2); ministros, asesores y elenco son ficticios.

const FICTICIO := "ficticio"
const ANIOS_HOY: Array[String] = ["2025", "2026"]


static func de_evento(evt: Dictionary) -> String:
	## Rótulo de la cabecera de la hoja de un evento (desde su definición en el catálogo); "" si no hay con qué decidirlo.
	var meta: Variant = evt.get("meta", null)
	if meta is Dictionary and (meta as Dictionary).has("fecha_real"):
		var f := String((meta as Dictionary)["fecha_real"])
		var aprox := FechaHistorica.de_meta(evt)  # semana del 29-dic, punto 65: «HECHO HISTÓRICO · hacia 1973»
		if f.left(4) in ANIOS_HOY and f.length() == 10 and not aprox:
			return Idioma.t("HECHO REAL · %s · las opciones son del juego") % Hitos.fecha_corta(f)
		return Idioma.t("HECHO HISTÓRICO · %s") % (FechaHistorica.texto(f.left(4), true) if aprox else f.left(4))
	if String(evt.get("historia", "")) != "":
		return Idioma.t("HECHO HISTÓRICO · al decidir verás lo que pasó")
	var fuente := String(evt.get("fuente", ""))
	if fuente == "":
		return ""
	if fuente.contains(FICTICIO):
		return Idioma.t("SITUACIÓN ILUSTRATIVA · inventada para el juego")
	return Idioma.t("BASADO EN DATOS REALES · efectos del juego")


static func de_carta(carta: Dictionary) -> String:
	## Rótulo para la ficha ampliada de una carta que no es de proyecto real (esas ya dicen «proyecto real»); "" sin fuente.
	if String(carta.get("id", "")).begins_with("real_"):
		return ""
	var fuente := String(carta.get("fuente", ""))
	if String(carta.get("dato_real", "")) != "" or (fuente != "" and not fuente.contains(FICTICIO)):
		return Idioma.t("basada en datos reales, cifras del juego")
	return Idioma.t("carta ilustrativa") if fuente != "" else ""


static func corto_carta(carta: Dictionary) -> String:
	## Versión corta para la cabecera de la ficha: «REAL», «DATOS REALES» o «ILUSTRATIVA» ("" sin fuente).
	if String(carta.get("id", "")).begins_with("real_"):
		return Idioma.t("REAL")
	var largo := de_carta(carta)
	if largo == "":
		return ""
	return Idioma.t("DATOS REALES") if largo == Idioma.t("basada en datos reales, cifras del juego") else Idioma.t("ILUSTRATIVA")


static func de_personaje(real_con_alias: bool = false) -> String:
	## Ministros, asesores y elenco son ficticios; un político real solo aparece con alias satírico.
	return Idioma.t("Sátira: alias de una figura pública") if real_con_alias else Idioma.t("Personaje ficticio")


static func unir(linea: String, extra: String) -> String:
	## Suma `extra` a una línea de marcas separadas por « · » (sin separadores sueltos).
	if extra == "":
		return linea
	return extra if linea == "" else "%s · %s" % [linea, extra]
