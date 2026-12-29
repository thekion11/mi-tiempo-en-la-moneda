class_name EtiquetaCallada
extends Label
## Una etiqueta que el lector de pantalla no lee hasta que corresponde: en un Label el lector recibe el texto, no `accessibility_name`,
## así que para no adelantar un resultado hay que ocultarla del todo. Se pone sobre una etiqueta ya hecha con `callar`.

var callada := true:
	set(v):
		callada = v
		queue_accessibility_update()


static func callar(l: Label, demora: float) -> void:
	## `l` queda fuera del lector durante `demora` segundos. Con animaciones apagadas no hay nada que adelantar.
	if demora <= 0.0 or not Movimiento.activo() or l.get_script() != null:
		return
	l.set_script(load("res://game/componentes/etiqueta_callada.gd"))
	l.queue_accessibility_update()
	l.create_tween().tween_callback(func() -> void: l.set("callada", false)).set_delay(demora)


static func callar_todas(raiz: Node, demora: float) -> void:
	for l: Label in raiz.find_children("*", "Label", true, false):
		callar(l, demora)
	if raiz is Label:
		callar(raiz as Label, demora)


func _notification(que: int) -> void:
	if que == NOTIFICATION_VISIBILITY_CHANGED:
		queue_accessibility_update()
	elif que == NOTIFICATION_ACCESSIBILITY_UPDATE:
		AccessibilityServer.update_set_flag(get_accessibility_element(), AccessibilityServer.FLAG_HIDDEN, callada or not visible)
