class_name TestIdeologico
extends RefCounted
## §R13 (revisión del 23-dic-2026; evaluación 2, «Test ideológico: 72»): el test del partido propio y del independiente sortea sus
## preguntas de un banco (data/ideologia.json › preguntas + banco, reglas en › sorteo: unas fijas y el resto al azar) y, bajo cada
## respuesta, dice qué mueve: cuánto empuja el eje económico (más Estado o más mercado), cuánto el institucional (cambio desde abajo
## u orden y gradualidad) y en qué perfil quedarías. Solo presentación: lo que entra a la partida son las respuestas elegidas.

static var semilla_fija := 0  # las capturas de referencia (tests/recorrido_ui.gd) la fijan para que el sorteo no cambie entre corridas


static func nueva_semilla() -> int:
	## Semilla del sorteo de una sesión nueva (la sesión la guarda para retomarla con las mismas preguntas).
	return semilla_fija if semilla_fija != 0 else 1 + randi() % 999999


static func sorteo(ideo: Dictionary, semilla: int) -> Array:
	## Preguntas del test: las fijas (en su orden) y las demás sorteadas con la semilla hasta completar el total. Sin `sorteo` en los
	## datos, las preguntas de siempre.
	var cfg: Dictionary = ideo.get("sorteo", {})
	if cfg.is_empty():
		return ideo["preguntas"]
	var fijas: Array = cfg["fijas"]
	var todas: Array = (ideo["preguntas"] as Array) + (ideo.get("banco", []) as Array)
	var res: Array = todas.filter(func(q: Dictionary) -> bool: return fijas.has(q["id"]))
	var resto: Array = todas.filter(func(q: Dictionary) -> bool: return not fijas.has(q["id"]))
	var az := RandomNumberGenerator.new()
	az.seed = semilla
	while res.size() < int(cfg["total"]) and not resto.is_empty():
		res.append(resto.pop_at(az.randi() % resto.size()))
	return res


static func explica(op: Dictionary, previas: Array, ideo: Dictionary) -> String:
	## «Economía: algo hacia más Estado · Instituciones: un poco hacia el orden y la gradualidad · Quedarías en: Centro Gradualista».
	var ejes := GeneradorPartido.calcular_ejes(previas + [op])
	return " · ".join([Idioma.t("Economía: %s") % _eje(float(op["delta_eco"]), "más Estado", "más mercado"),
		Idioma.t("Instituciones: %s") % _eje(float(op["delta_inst"]), "el cambio desde abajo", "el orden y la gradualidad"),
		Idioma.t("Quedarías en: %s") % Idioma.t(GeneradorPartido.perfil_para(ejes.x, ejes.y, ideo))])


static func _eje(d: float, hacia_menos: String, hacia_mas: String) -> String:
	var a := absf(d)
	if a < 0.03:
		return Idioma.t("casi no se mueve")
	var cuanto := "mucho" if a >= 0.25 else ("algo" if a >= 0.1 else "un poco")
	return Idioma.t("%s hacia %s") % [Idioma.t(cuanto), Idioma.t(hacia_menos if d < 0.0 else hacia_mas)]
