extends SceneTree
## Issue #104 (docs/MEJORAS_PRUEBA_03DIC.md ítems 180 y 265): la regla real de la elección presidencial es «más del 50 %»
## (Art. 26 CPR). El umbral del juego (52 % en Normal, más el ajuste de cada dificultad) se rotula como margen de dificultad.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO UMBRAL ROTULADO: ", msg)


func _init() -> void:
	var leyes: Dictionary = Datos.leer_json("res://data/leyes.json")
	var base := float(leyes["hemiciclo"]["umbral_victoria_presidencial"])
	_check(base > 50.0, "el umbral de Normal pasa la mayoría absoluta (%s)" % base)
	for nivel in leyes["dificultad"]["niveles"].keys():
		var u := base + float(leyes["dificultad"]["niveles"][nivel]["umbral_delta"])
		var t := PantallaEleccion.nota_umbral(u)
		_check(t.contains("más del 50 %") and t.contains("Art. 26"), "la nota cita la regla real (%s: %s)" % [nivel, t])
		if absf(u - 50.0) >= 0.05:
			_check(t.contains("dificultad"), "la diferencia se rotula como dificultad (%s: %s)" % [nivel, t])
		_check(not t.contains("%"+"%") and not t.contains("{"), "sin marcadores sin reemplazar (%s)" % t)
	_check(PantallaEleccion.nota_umbral(52.0).contains("exige 2 puntos más"), "Normal: «exige 2 puntos más» (%s)" % PantallaEleccion.nota_umbral(52.0))
	_check(PantallaEleccion.nota_umbral(47.0).contains("exige 3 puntos menos"), "Fácil: «exige 3 puntos menos»")
	_check(PantallaEleccion.nota_umbral(51.0).contains("1 punto "), "singular con 1 punto")
	if _fallos == 0:
		print("UMBRAL ROTULADO OK")
	quit(1 if _fallos > 0 else 0)
