class_name SesionApp
extends RefCounted
## Autoguardado de la sesión de la app (pedido del dueño, 8-dic-2026: «al salir de la aplicación sin cerrarla y volver se
## pierde lo que se estaba haciendo»). Al pasar a segundo plano, perder el foco o cerrar la ventana se escribe aquí qué
## pantalla estaba abierta y lo que iba a medias en ella (pestaña del día, fundación del partido con sus respuestas y textos).
## Si el sistema mató el proceso, el siguiente arranque vuelve a ese mismo lugar en vez de dejar al jugador en el menú.
## Es un archivo aparte del guardado de la partida: el formato del guardado (versión 17) no cambia. Solo se escribe en esos
## avisos del sistema operativo, nunca por semana ni por cuadro (sin costo por tick).

const VERSION := 1
const VIGENCIA_S := 7 * 24 * 3600  # una sesión de hace más de una semana ya no se retoma: se abre el menú

static var ruta := "user://sesion.json"


static func escribir(sesion: Dictionary) -> bool:
	## Se escribe aparte y se renombra, como el guardado: un corte no deja el archivo a medias.
	var s := sesion.duplicate(true)
	s["version"] = VERSION
	s["hora"] = int(Time.get_unix_time_from_system())
	var tmp := ruta + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(s))
	f.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(ruta)) == OK


static func leer(huella: String, ranura: int) -> Dictionary:
	## La sesión guardada si es de esta versión de los datos y de esta ranura y no está vencida; si no, vacía.
	if not FileAccess.file_exists(ruta):
		return {}
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string(ruta)) != OK or not (j.data is Dictionary):
		return {}
	var v: Variant = j.data
	if not (v is Dictionary):
		return {}
	var s: Dictionary = v
	if int(s.get("version", 0)) != VERSION or str(s.get("huella", "")) != huella or int(s.get("ranura", -1)) != ranura:
		return {}
	if int(Time.get_unix_time_from_system()) - int(s.get("hora", 0)) > VIGENCIA_S:
		return {}
	if not (s.get("pantalla") is String):
		return {}
	return s


static func borrar() -> void:
	if FileAccess.file_exists(ruta):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(ruta))


static func capturar(main: Node) -> Dictionary:
	## Qué pantalla está abierta en Main y lo que va a medias en ella.
	var p: Variant = main.get("_pantalla")
	var s := {"pantalla": "menu", "huella": String(main.get("_huella_datos")), "ranura": Ajustes.ranura}
	if p is PantallaDia:
		s["pantalla"] = "dia"
		s["panel"] = (p as PantallaDia)._panel_actual
	elif p is PantallaGabinete or p is PantallaFin:
		s["pantalla"] = "partida"  # Continuar vuelve solo al gabinete pendiente o al final
	elif p is PantallaPartido:
		s["pantalla"] = "partido"
		s["borrador"] = (p as PantallaPartido).borrador()
	elif p is PantallaAfiliacion:
		s["pantalla"] = "afiliacion"
	if s["pantalla"] in ["partido", "afiliacion"] and Escenario.hay(FlujoEscenarios.elegido):
		s["escenario"] = FlujoEscenarios.elegido  # §FD: la partida que se está armando sigue en su escenario
	return s


static func retomar(main: Node, s: Dictionary) -> bool:
	## Vuelve a la pantalla de la sesión `s` (de leer()). Devuelve false si no había nada que retomar.
	FlujoEscenarios.elegir(s.get("escenario"), main.get("datos"))  # §FD: sin escenario (o con uno que ya no pasa la revisión) queda la partida normal
	match String(s.get("pantalla", "menu")):
		"dia", "partida":
			if not FileAccess.file_exists(String(main.get("RUTA_GUARDADO"))):
				return false
			main.call("continuar_guardado")
			var dia: Variant = main.get("_pantalla")
			var panel := String(s.get("panel", "mapa"))
			if dia is PantallaDia and panel != (dia as PantallaDia)._panel_actual:  # continuar_guardado pudo reabrir el último panel (#20): manda la sesión
				(dia as PantallaDia)._abrir_panel(panel)  # la pestaña que estaba abierta (Congreso, Gabinete…)
			return true
		"afiliacion":
			main.call("mostrar_afiliacion")
			return true
		"partido":
			var b: Variant = s.get("borrador", {})
			if not (b is Dictionary):
				return false
			var p := PantallaPartido.new()
			p.datos = FlujoEscenarios.datos(main.get("datos"))
			p.con_recuerdo = SelectorRecuerdo.corresponde()
			p.retomar(b)
			p.fundado.connect(Callable(main, "_iniciar_campana"))
			main.call("_cambiar", p)
			return true
	return false


static func al_arrancar(main: Node) -> void:
	## Solo cuando Main es la escena principal (no en pruebas que la instancian): retoma y consume la sesión guardada.
	if main.get_tree().current_scene != main:
		return
	var s := leer(String(main.get("_huella_datos")), Ajustes.ranura)
	borrar()
	if not s.is_empty():
		retomar(main, s)


static func al_salir(main: Node) -> void:
	## Segundo plano, pérdida de foco o cierre: guardado de la partida, instantánea y sesión. Nada por semana ni por cuadro.
	if main.get("motor") != null:
		main.call("guardar")
		main.call("guardar_instantanea")
	if not (main.get("datos") as Dictionary).is_empty():
		escribir(capturar(main))
