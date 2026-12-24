class_name SubirTeclado
extends RefCounted
## Sube un campo de texto sobre el teclado de Android al enfocarlo (antes en game/tema.gd; separado en la integración de las rondas 1 y 2
## con main para que tema.gd quede bajo el tope de 450 líneas).


static func al_enfocar(campo: Control) -> void:
	## El teclado de Android se superpone (no achica la ventana): al enfocar un campo, sus listas desplazables lo suben
	## al tope para que no quede debajo del teclado (cola 8: la sigla quedaba tapada en 390×693 con letra grande).
	## En escritorio no hay teclado en pantalla: la lista solo se mueve si el campo estaba fuera de la vista.
	campo.focus_entered.connect(func() -> void:
		if Disposicion.escritorio:
			_asomar(campo)
		else:
			_subir(campo, 0))


static func _asomar(campo: Control) -> void:
	var p := campo.get_parent()
	while p != null:
		if p is ScrollContainer:
			(p as ScrollContainer).ensure_control_visible(campo)
		p = p.get_parent()


static func _subir(campo: Control, nivel: int) -> void:
	if not is_instance_valid(campo) or not campo.is_inside_tree() or nivel > 3:
		return
	var p := campo.get_parent()
	var k := 0
	while p != null:
		if p is ScrollContainer:
			if k == nivel:  # de la lista más cercana hacia afuera, un cuadro cada una (el desplazamiento se aplica al reacomodar)
				var sc := p as ScrollContainer
				sc.scroll_vertical = maxi(0, sc.scroll_vertical + roundi(campo.get_global_rect().position.y - sc.get_global_rect().position.y - 12.0))
				campo.get_tree().process_frame.connect(func() -> void: _subir(campo, nivel + 1), CONNECT_ONE_SHOT)
				return
			k += 1
		p = p.get_parent()
