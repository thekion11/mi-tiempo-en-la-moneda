class_name AnchoPrevio
extends RefCounted
## Ancho provisional de una etiqueta con ajuste de línea hasta que la acomoda su contenedor (sale de tema.gd por el tope de 450 líneas).
## Una etiqueta así nace de ancho 0: al entrar al árbol se partía letra por letra (0,17 ms cada una) y se rehacía al recibir su ancho
## real. Con un ancho provisional entra 3 veces más rápido y el contenedor le da el definitivo.

const ANCHO := 389.5


static func poner(l: Label) -> void:
	l.offset_right = ANCHO
	l.tree_entered.connect(_quitar.bind(l), CONNECT_ONE_SHOT)


static func _quitar(l: Label) -> void:
	## Fuera de un contenedor nadie le da ancho: la etiqueta vuelve a los desplazamientos que le puso quien la creó.
	if not l.get_parent() is Container and (l.offset_right == ANCHO or l.offset_right - l.offset_left == ANCHO):
		l.offset_right -= ANCHO
