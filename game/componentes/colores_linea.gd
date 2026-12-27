class_name ColoresLinea
extends RefCounted
## Color de cada línea del jugador (P1, P2…): 24 distintos entre sí y de los que ya usan las diez líneas reales, elegidos por distancia
## perceptual (OKLab, a 0,1 o más del más parecido). Los seis primeros son los mismos de la animación de inauguración.

const LISTA: Array[Color] = [Color("#D24BC9"), Color("#00D681"), Color("#1F4BFF"), Color("#B8AD14"), Color("#B8146B"), Color("#5F00CC"),
		Color("#91D5F2"), Color("#59163E"), Color("#2968A6"), Color("#00A600"), Color("#AE91F2"), Color("#973DF2"),
		Color("#808000"), Color("#004759"), Color("#61F200"), Color("#00B8CC"), Color("#8B63A6"), Color("#CC9B7A"),
		Color("#208076"), Color("#4BA678"), Color("#803963"), Color("#592D00"), Color("#A6664B"), Color("#0000CC")]


static func de(id: String) -> Color:
	## Color de la línea del jugador con ese id («P7» es la séptima). Desde la 25 se repiten: el mapa siempre muestra además su nombre.
	return LISTA[(maxi(1, id.trim_prefix("P").to_int()) - 1) % LISTA.size()]


static func tinta(c: Color) -> Color:
	## Texto legible sobre ese color.
	return Tema.TINTA if c.get_luminance() > 0.42 else Color.WHITE
