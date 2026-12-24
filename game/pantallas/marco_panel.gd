class_name MarcoPanel
extends RefCounted
## Marco con los márgenes de los paneles de la pantalla del día (sale de pantalla_dia.gd por el tope de 450 líneas).

const ANCHO_LECTURA := 1000.0  # ancho máximo de los paneles de lectura en el formato horizontal
const ANCHO_COMITE := 1200.0  # el Comité lleva el mapa a un lado y la decisión al otro: necesita más ancho


static func crear(contenido: Control, cual: String, horizontal: bool, ancho_vista: float) -> MarginContainer:
	var m := MarginContainer.new()
	var lado := 0 if cual == "nacion" else 16
	if horizontal and cual != "nacion":  # escritorio ancho: el texto se lee en una columna centrada de hasta 1000 px, no a lo ancho de la ventana
		lado = maxi(16, int((ancho_vista - (ANCHO_COMITE if cual == "comite" else ANCHO_LECTURA)) * 0.5))
	m.add_theme_constant_override("margin_left", lado)
	m.add_theme_constant_override("margin_right", lado)
	m.add_theme_constant_override("margin_top", 0 if cual == "nacion" else 14)
	m.add_child(contenido)
	return m
