class_name RecorridoTrazado
extends RefCounted
## Cálculos de la inauguración de una línea del jugador (RecorridoObra3D), sin nodos: ramales de ida y vuelta, separación de las
## líneas que corren juntas, colores y formato de cifras. Solo presentación: no lee ni cambia la partida.

## Colores de las líneas del jugador: tonalidades elegidas para quedar lejos de L1 a L9 y L4A y entre sí, también con daltonismo
## (dueño, 26-dic-2026: «los colores deben ser sí o sí distintos a los de las demás líneas, usa tonalidades»). Distancia mínima
## medida en OKLab: 0,124 con visión normal (el par más cercano entre las líneas reales del Metro está a 0,085) y 0,063 simulando
## deuteranopía, protanopía y tritanopía (Machado 2009); el verde queda a 0,33 de la L5. Hay 5 propuestas en el Comité: sobran
## colores. Son la única excepción de diseño a la paleta congelada (tests/test_paleta.gd): con solo tonos de la paleta la
## distancia a las líneas del Metro baja a 0,079 (0,049 con daltonismo), y el dueño pidió que se distingan «sí o sí».
const COLORES_JUGADOR: Array[Color] = [Color("#D24BC9"), Color("#00D681"), Color("#1F4BFF"), Color("#B8AD14"), Color("#B8146B"), Color("#5F00CC")]

## Comunas del Gran Santiago dentro del mapa: centros aproximados, puestos a mano, solo para rotular (no son límites).
const COMUNAS := [
	["Santiago", -33.449, -70.669], ["Providencia", -33.431, -70.609], ["Las Condes", -33.412, -70.556], ["Vitacura", -33.390, -70.590],
	["Ñuñoa", -33.457, -70.597], ["La Reina", -33.446, -70.542], ["Macul", -33.492, -70.598], ["Peñalolén", -33.487, -70.540],
	["La Florida", -33.540, -70.580], ["San Joaquín", -33.495, -70.628], ["San Miguel", -33.497, -70.651],
	["Pedro Aguirre Cerda", -33.490, -70.675], ["Estación Central", -33.458, -70.698], ["Quinta Normal", -33.425, -70.700],
	["Recoleta", -33.410, -70.642], ["Independencia", -33.417, -70.663], ["Renca", -33.404, -70.728], ["Cerro Navia", -33.425, -70.740],
	["Lo Prado", -33.444, -70.725], ["Pudahuel", -33.440, -70.770], ["Maipú", -33.510, -70.757], ["Cerrillos", -33.497, -70.715],
	["Lo Espejo", -33.520, -70.690], ["La Cisterna", -33.530, -70.664], ["San Ramón", -33.538, -70.643], ["La Granja", -33.536, -70.620],
	["El Bosque", -33.560, -70.675], ["Conchalí", -33.385, -70.675]]

const SIGUE_FUERA := {"prop_tren_valparaiso": "Se ve el tramo en Santiago; la vía sigue hasta Valparaíso"}


static func color_de(indice: int) -> Color:
	## Color de la línea número `indice` del jugador, de la lista de tonos distintos de las líneas existentes.
	return COLORES_JUGADOR[indice % COLORES_JUGADOR.size()]
