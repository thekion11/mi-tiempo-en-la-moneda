class_name TextoAvance
extends RefCounted
## Texto del botón central de la barra de Nación: «Avanzar · N sin usar», con N = movimientos disponibles según el motor.


static func texto(motor: MotorTurno) -> String:
	var n := int(motor.movimientos.ahorro_movimientos()["disponibles"])
	return "Avanzar · %d sin usar" % n if n > 0 else "Avanzar"


static func refrescar(nav: Control, motor: MotorTurno) -> void:
	## Reescribe la etiqueta del botón central (el único Button no plano de la barra) con el estado actual del motor.
	if nav == null or not is_instance_valid(nav):
		return
	var partes := texto(motor).split(" · ", true, 1)  # dos líneas: «Avanzar» y, debajo y más chico, «N sin usar» (ver Barras._boton_central)
	for b in nav.find_children("*", "Button", true, false):
		if not (b as Button).flat:
			for l in b.find_children("*", "Label", true, false):
				if l.name == "TextoSinUsar":
					(l as Label).text = partes[1] if partes.size() > 1 else ""
					l.visible = partes.size() > 1
				else:
					(l as Label).text = partes[0]
