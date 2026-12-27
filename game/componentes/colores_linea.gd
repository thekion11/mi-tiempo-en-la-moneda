class_name ColoresLinea
extends RefCounted
## Color de cada línea del jugador (P1, P2…): uno distinto por línea y ninguno de los que ya usan las diez líneas reales. Los seis primeros
## son los mismos de la animación de inauguración; desde la séptima se repiten en un tono más claro y, después, en uno más oscuro.

const BASE: Array[Color] = [Color("#D24BC9"), Color("#00D681"), Color("#1F4BFF"), Color("#B8AD14"), Color("#B8146B"), Color("#5F00CC")]


static func de(id: String) -> Color:
	## Color de la línea del jugador con ese id («P7» es la séptima).
	var n := maxi(1, id.trim_prefix("P").to_int()) - 1
	var c := BASE[n % BASE.size()]
	match (n / BASE.size()) % 3:
		1:
			return c.lerp(Color.WHITE, 0.42)
		2:
			return c.darkened(0.38)
	return c


static func tinta(c: Color) -> Color:
	## Texto legible sobre ese color.
	return Tema.TINTA if c.get_luminance() > 0.42 else Color.WHITE
