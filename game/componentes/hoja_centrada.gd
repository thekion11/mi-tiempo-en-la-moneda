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
