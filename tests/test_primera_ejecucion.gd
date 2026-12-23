extends "res://tests/primera_ejecucion.gd"
## R1-pantallas (22-dic-2026): el recorrido de la primera ejecución (tests/primera_ejecucion.gd) como prueba del CI. Sin ventana
## no guarda capturas; sale con 1 si el camino menú → afiliación → personaje → test → fundación → día → primera carta se rompe.


func _init() -> void:
	estricto = true  # integración con main (§R9): el recorrido sale con 1 si hay avisos
	super()
