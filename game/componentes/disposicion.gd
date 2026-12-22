class_name Disposicion
extends RefCounted
## Formato de la interfaz: vertical (teléfono, el diseño de la maqueta) u horizontal (ventana ancha de escritorio).
## En Android es SIEMPRE vertical. La versión horizontal solo existe en el escritorio de Windows (ampliación del
## 1-dic-2026, `docs/DECISIONES.md` §CF) y se activa cuando la ventana es al menos un 20 % más ancha que alta.
## Las pruebas fuerzan `escritorio` para ejercitar los dos formatos sin depender del sistema operativo.

const BASE := Vector2i(1280, 720)  # lienzo lógico del formato horizontal en una pantalla grande (se expande si la ventana es más ancha o más alta)
const ESCALA_COMODA := 1.15  # tamaño mínimo cómodo de la interfaz (píxeles de pantalla por píxel lógico): la versión vertical de 450×974 usa 1,15
const ALTO_MINIMO := 640  # alto lógico mínimo: con menos, la pantalla del día no cabe
const ANCHO_MINIMO := 1000  # ancho lógico mínimo del formato horizontal (mapa + columna derecha)
const VENTANA_MIN_HORIZONTAL := Vector2i(960, 540)  # ventana más chica que esto: vuelve al formato de teléfono (la interfaz saldría bajo la escala legible)
const UMBRAL := 1.2  # relación ancho/alto desde la que la ventana se considera horizontal
const MINIMO_VENTANA := Vector2i(360, 480)  # ventana mínima del escritorio (más angosta que alta, vuelve al formato vertical)

## Tamaño lógico del lienzo (la ventana ya escalada). Sirve a las capas que se arman antes de entrar al árbol, donde `get_viewport_rect()` aún no existe.
static func lienzo() -> Vector2:
	var arbol := Engine.get_main_loop() as SceneTree
	return arbol.root.get_visible_rect().size if arbol != null else Vector2(BASE)


## Margen lateral (px lógicos) para que el contenido de una capa quede en `ancho` px de lectura en el formato horizontal; en vertical es `base`.
static func lado(base: float, ancho: float) -> float:
	if not activa():
		return base
	return maxf(base, (lienzo().x - ancho) * 0.5)


static var escritorio: bool = OS.get_name() == "Windows"


## ¿Esta ventana usa el formato horizontal? (solo en escritorio y con la ventana más ancha que alta).
static func horizontal(ventana: Vector2i) -> bool:
	return escritorio and ventana.x >= VENTANA_MIN_HORIZONTAL.x and ventana.y >= VENTANA_MIN_HORIZONTAL.y and float(ventana.x) / float(ventana.y) >= UMBRAL


## ¿La ventana actual usa el formato horizontal? Para las pantallas que se arman según el formato.
static func activa() -> bool:
	var arbol := Engine.get_main_loop() as SceneTree
	return arbol != null and horizontal(arbol.root.size)


## Ancho máximo de lectura (px lógicos) de cada pantalla completa en el formato horizontal; 0 = ocupa todo el ancho.
const ANCHOS := {"PantallaAfiliacion": 1000.0, "PantallaPartido": 1100.0, "PantallaFin": 1200.0, "PantallaGabinete": 1100.0, "PantallaEscenarios": 1000.0, "PantallaEditorEscenario": 1000.0}


## Margen a cada lado de una pantalla completa para que quede en su ancho de lectura (0 en vertical y en las pantallas que ocupan todo el ancho).
static func margen_lateral(pantalla: Control, ancho_ventana: float) -> float:
	if not activa():
		return 0.0
	var nombre: String = pantalla.get_script().get_global_name() if pantalla.get_script() != null else ""
	var ancho: float = float(ANCHOS.get(nombre, 0.0))
	return maxf(0.0, (ancho_ventana - ancho) * 0.5) if ancho > 0.0 else 0.0


## Lienzo lógico del formato horizontal para una ventana: en una ventana chica (720 o 768 de alto) se reduce el lienzo para que la interfaz salga más
## grande (escala mínima ESCALA_COMODA, sin bajar de ANCHO_MINIMO × ALTO_MINIMO); en una grande (1080 o más) es BASE. Mira alto y ancho (una ventana ancha pero baja no se achica de más).
static func base(ventana: Vector2i) -> Vector2i:
	var ajuste := minf(float(ventana.x) / float(BASE.x), float(ventana.y) / float(BASE.y))  # escala a la que el lienzo 1280×720 llena la ventana
	var tope := minf(float(ventana.x) / float(ANCHO_MINIMO), float(ventana.y) / float(ALTO_MINIMO))  # escala máxima que deja el lienzo lógico por encima de los mínimos
	var escala := minf(maxf(ajuste, ESCALA_COMODA) * AjustesEscritorio.factor_tamano_ui(), tope)  # al menos cómoda cuando cabe (× el tamaño elegido en Ajustes, §EF); nunca tan grande que la interfaz no quepa
	return Vector2i(roundi(float(ventana.x) / escala), roundi(float(ventana.y) / escala))
