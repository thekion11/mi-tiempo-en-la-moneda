class_name HojaCentrada
extends RefCounted
## Ubica la tarjeta de una hoja sobre la pantalla del día (ronda 16): en el teléfono ocupa el ancho con márgenes; en el escritorio es una
## hoja centrada de ancho de lectura. Misma medida que PanelGira.


static func ubicar(tarjeta: Control) -> void:
	tarjeta.anchor_top = 0.0
	tarjeta.anchor_bottom = 1.0
	if Disposicion.activa():
		tarjeta.anchor_left = 0.5
		tarjeta.anchor_right = 0.5
		tarjeta.offset_left = -300.0
		tarjeta.offset_right = 300.0
		tarjeta.offset_top = 40.0
		tarjeta.offset_bottom = -40.0
	else:
		tarjeta.anchor_left = 0.0
		tarjeta.anchor_right = 1.0
		tarjeta.offset_left = 12.0
		tarjeta.offset_right = -12.0
		tarjeta.offset_top = 70.0
		tarjeta.offset_bottom = -70.0


static func ajustar_alto(tarjeta: Control, contenido: Control) -> void:
	## Una hoja corta mide lo que su contenido y queda centrada, en vez de dejar media tarjeta vacía; una larga usa todo el alto y se
	## desplaza. Se ajusta en el mismo cuadro en que el contenido cambia de tamaño: no salta.
	var medir := func() -> void:
		var vista := tarjeta.get_parent() as Control
		if vista == null or vista.size.y <= 0.0:
			return
		var tope := 40.0 if Disposicion.activa() else 70.0
		var alto := contenido.get_combined_minimum_size().y + tarjeta.get_theme_stylebox("panel").get_minimum_size().y
		var aire := maxf(tope, floorf((vista.size.y - alto) * 0.5))
		tarjeta.offset_top = aire
		tarjeta.offset_bottom = -aire
	contenido.minimum_size_changed.connect(medir)
	contenido.resized.connect(medir)
	(tarjeta.get_parent() as Control).resized.connect(medir)
	medir.call()
