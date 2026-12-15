class_name RitmoCuadros
extends RefCounted
## #232 (batería): tope de cuadros por pantalla en el teléfono. La pantalla del día (mapa, mano, paneles y vistas 3D)
## va a 60 fps; los menús y formularios (portada, afiliación, partido, gabinete, elección, fin) a 30, que bastan para
## sus transiciones. Con «Ahorro de batería» todo queda en Ajustes.FPS_AHORRO, como antes. En el escritorio (Windows,
## Linux, la web) no se pone tope: la sincronía vertical ya limita y el ratón se siente mejor sin él (convención de
## Ajustes.aplicar_ahorro: tope 0 salvo ahorro). En headless no se toca nada (pruebas y CI).
## Solo presentación: el motor (sim/) no depende de los cuadros por segundo.

const FPS_MAPA := 60
const FPS_MENU := 30

static var movil: bool = OS.has_feature("mobile")  # las pruebas lo fuerzan para ejercitar los dos casos
static var _en_mapa := false  # la pantalla actual es la del día


## Tope de cuadros para una pantalla (0 = sin tope). Función pura: la usan aplicar() y las pruebas.
static func tope(en_mapa: bool, ahorro: bool, es_movil: bool) -> int:
	if ahorro:
		return Ajustes.FPS_AHORRO
	if not es_movil:
		return 0
	return FPS_MAPA if en_mapa else FPS_MENU


static func tope_actual() -> int:
	return tope(_en_mapa, Ajustes.ahorro, movil)


## Se engancha a main: cada pantalla nueva (main._cambiar la agrega como hija) fija el tope.
static func iniciar(main: Node) -> void:
	main.child_entered_tree.connect(func(n: Node) -> void:
		if n == main.get("_pantalla"):
			al_cambiar(n))


static func al_cambiar(pantalla: Node) -> void:
	_en_mapa = pantalla is PantallaDia
	aplicar()


static func aplicar() -> void:
	if DisplayServer.get_name() == "headless":
		return
	Engine.max_fps = tope_actual()
