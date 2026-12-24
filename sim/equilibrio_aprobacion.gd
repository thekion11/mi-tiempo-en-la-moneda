class_name EquilibrioAprobacion
extends RefCounted
## Equilibrio de la aprobación (R14-equilibrio, 23-dic-2026): el nivel en que se asienta la aprobación de un gobierno que juega razonable.
## Las mecánicas de la ronda 14 que reaccionan a «la aprobación baja» (facciones, choques entre ministros, movilizaciones y el rival con
## nombre) fijan sus umbrales como puntos sobre o bajo este nivel (claves `*_rel` de leyes.json) y no como números absolutos: si el
## balance general mueve el ancla (`dinamica › ancla_base`), sus umbrales se mueven con ella.
## Nivel = `dinamica › ancla_base` + `equilibrio_aprobacion › sobre_ancla` (lo que las cartas y los eventos sostienen sobre el ancla,
## medido con bots). Solo lectura de datos: sin estado.

const _NADA := {}


static func nivel(leyes: Dictionary) -> float:
	## Aprobación de equilibrio del juego: el ancla base de la dinámica semanal más lo medido sobre ella.
	var d: Dictionary = leyes.get("dinamica", _NADA)
	var e: Dictionary = leyes.get("equilibrio_aprobacion", _NADA)
	return float(d.get("ancla_base", 0.0)) + float(e.get("sobre_ancla", 0.0))


static func umbral(leyes: Dictionary, rel: Variant) -> float:
	## Umbral absoluto de aprobación para un umbral relativo `rel` (puntos sobre el equilibrio; negativo = bajo el equilibrio).
	return nivel(leyes) + float(rel)
