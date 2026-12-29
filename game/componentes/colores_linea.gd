class_name ColoresLinea
extends RefCounted
## Color de cada línea del jugador (P1, P2…): 24 distintos entre sí y de los que ya usan las diez líneas reales, elegidos por distancia
## perceptual (OKLab, a 0,1 o más del más parecido). Los seis primeros son los mismos de la animación de inauguración.

static var LISTA: Array = FichaLinea.COLORES.map(func(h: String) -> Color: return Color(h))


static func de(id: String) -> Color:
	## Color de la línea del jugador con ese id («P7» es la séptima). Desde la 25 se repiten: el mapa siempre muestra además su nombre.
	return LISTA[(maxi(1, id.trim_prefix("P").to_int()) - 1) % LISTA.size()]


static func tinta(c: Color) -> Color:
	## Texto legible sobre ese color.
	return Tema.TINTA if c.get_luminance() > 0.42 else Color.WHITE
