extends "res://tests/primera_ejecucion.gd"
## §R9 (revisión del 22-dic-2026): el recorrido de la primera partida, en el CI. Instalación limpia: menú → afiliación → personaje y
## test → fundación → «Arma tu partido» → día con el tutorial → primera carta jugada, pulsando los botones reales. Falla si alguna
## pantalla queda sin botón para avanzar, si no se llega al día o si la primera carta no se juega (tests/primera_ejecucion.gd).


func _init() -> void:
	estricto = true
	super()  # el _init del padre no se llama solo: sin esto la prueba quedaba esperando para siempre
