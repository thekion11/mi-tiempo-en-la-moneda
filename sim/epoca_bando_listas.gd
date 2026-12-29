class_name EpocaBandoListas
extends RefCounted
## Lo que un bando de época pide y rechaza (Escenario.LISTAS: categorías de cartas pedidas y rechazadas, ministerios pedidos), para el
## partido que Epoca arma con él. Sale de epoca.gd para que ese archivo quede bajo el tope de líneas.


static func de(datos: Dictionary, b: Dictionary) -> Dictionary:
	## Las listas del bando `b` que vienen como Array, sin repetir y solo con ids que el juego tiene (EscenarioListas.ids_lista); las demás no
	## aparecen. Son lo que el bando pide y rechaza, no lo del partido de hoy en que se basa.
	var out := {}
	for campo in Escenario.LISTAS:
		if b.get(campo) is Array:
			var validos := EscenarioListas.ids_lista(datos, campo)
			var lista: Array = []
			for x in b[campo]:
				if x is String and validos.has(x) and not lista.has(x):
					lista.append(x)
			out[campo] = lista
	return out
