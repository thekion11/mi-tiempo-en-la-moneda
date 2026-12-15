class_name PartidaMuestra
extends RefCounted
## Partida de muestra en el año 3 del mandato (lista de cambios para el Fondo Audiovisual, punto 2): para que el jurado vea el contenido
## avanzado sin jugar 130 semanas. La muestra viaja con el juego (res://muestras/, generada con tools/generar_muestra.gd) y se abre en su
## propio archivo (user://muestra.json): nunca pisa la partida del jugador ni sus ranuras. Cada vez que se elige, parte de nuevo en el año 3.

const ORIGEN := "res://muestras/partida_anio3.json"
const RUTA := "user://muestra.json"
const RESPALDO := "user://muestra.bak"
const CACHE := "user://muestra.cache"


## ¿El juego trae la muestra? (Sin el archivo, el menú no ofrece el botón.)
static func disponible() -> bool:
	return FileAccess.file_exists(ORIGEN)


## Lee la muestra incluida en el juego; {} si falta o está dañada.
static func leer() -> Dictionary:
	if not disponible():
		return {}
	var g: Variant = JSON.parse_string(FileAccess.get_file_as_string(ORIGEN))
	return g if g is Dictionary else {}


## ¿La muestra es de estos datos? Con otra huella (datos cambiados sin regenerarla) no se puede reproducir.
static func vale_para(g: Dictionary, huella: String) -> bool:
	return g.has("semilla") and g.has("entradas") and str(g.get("huella_datos", "")) == huella and ValidarGuardado.guardado_valido(g)


## Abre la muestra en `main` (Main): la copia a su archivo propio, apunta el guardado de Main a ese archivo y la continúa como cualquier
## partida. Al volver al menú, Main.mostrar_menu devuelve el guardado a la ranura del jugador.
static func abrir(main: Node) -> void:
	var g := leer()
	if not vale_para(g, String(main.get("_huella_datos"))):
		main.call("mostrar_menu", Idioma.t("La partida de muestra no corresponde a esta versión del juego."))
		return
	for r in [RUTA, RESPALDO, CACHE]:  # cada vez parte de nuevo en el año 3
		if FileAccess.file_exists(r):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(r))
	if not GuardadoPartida.escribir(FileAccess.get_file_as_string(ORIGEN), RUTA, RESPALDO):
		main.call("mostrar_menu", Idioma.t("No se pudo abrir la partida de muestra."))
		return
	main.set("RUTA_GUARDADO", RUTA)
	main.set("RUTA_RESPALDO", RESPALDO)
	main.set("RUTA_CACHE", CACHE)
	main.call("continuar_guardado")
