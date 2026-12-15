class_name AjustesEscritorio
extends RefCounted
## Preferencias de la versión de escritorio: modo de ventana y volumen de la música y de los efectos. Se guardan en user://ajustes_escritorio.json
## (aparte de Ajustes, para no tocar el formato de las preferencias del teléfono). E3 de docs/PENDIENTES_USUARIO.md (aprobado por el usuario, 1-dic-2026).
## §FB #203: los dos volúmenes valen también en Android (deslizadores en Ajustes); el modo de ventana y el tamaño de la interfaz, solo en Windows.

const RUTA := "user://ajustes_escritorio.json"
const BUS_EFECTOS := "Efectos"
const MODO_VENTANA := 0
const MODO_COMPLETA := 1
const MODO_SIN_BORDES := 2
const NOMBRES_MODO := ["En ventana", "Pantalla completa", "Sin bordes"]

static var modo: int = MODO_VENTANA
static var musica: float = 1.0  # volumen de la música, 0 a 1
static var efectos: float = 1.0  # volumen de los efectos de sonido, 0 a 1
static var voces: float = 1.0  # volumen de las voces de los personajes, 0 a 1 (Voces, 14-dic-2026)
const NOMBRES_TAMANO_UI := ["Chica", "Normal", "Grande"]
const FACTORES_TAMANO_UI: Array[float] = [0.85, 1.0, 1.2]  # escala de la interfaz del formato horizontal (dueño, 8-dic-2026, §EF punto 7)
static var tamano_ui: int = 1  # 0 chica, 1 normal, 2 grande


## Factor de escala de la interfaz elegido en Ajustes (solo el formato horizontal de escritorio).
static func factor_tamano_ui() -> float:
	return FACTORES_TAMANO_UI[clampi(tamano_ui, 0, FACTORES_TAMANO_UI.size() - 1)]


## Volumen lineal (0 a 1) a decibelios; 0 es silencio.
static func db(v: float) -> float:
	return -80.0 if v <= 0.001 else linear_to_db(clampf(v, 0.0, 1.0))


static func cargar() -> void:
	if not FileAccess.file_exists(RUTA):
		return
	var j := JSON.new()  # no JSON.parse_string: con un archivo dañado dejaría un error en el registro del motor
	var d: Variant = j.data if j.parse(FileAccess.get_file_as_string(RUTA)) == OK else null
	if d is Dictionary:
		modo = clampi(int(d.get("modo", MODO_VENTANA)), MODO_VENTANA, MODO_SIN_BORDES)
		musica = clampf(float(d.get("musica", 1.0)), 0.0, 1.0)
		efectos = clampf(float(d.get("efectos", 1.0)), 0.0, 1.0)
		voces = clampf(float(d.get("voces", 1.0)), 0.0, 1.0)
		tamano_ui = clampi(int(d.get("tamano_ui", 1)), 0, FACTORES_TAMANO_UI.size() - 1)


static func guardar() -> void:
	var f := FileAccess.open(RUTA, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"modo": modo, "musica": musica, "efectos": efectos, "voces": voces, "tamano_ui": tamano_ui}))


## Crea el bus de los efectos si no existe (la música ya tiene el suyo, Musica.BUS). Solo en escritorio.
static func asegurar_bus_efectos() -> void:
	if AudioServer.get_bus_index(BUS_EFECTOS) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, BUS_EFECTOS)
		AudioServer.set_bus_send(AudioServer.bus_count - 1, Idioma.t("Master"))


## Aplica los volúmenes guardados a los buses (si aún no existen, no hace nada: se llama otra vez al crearlos).
static func aplicar_volumenes() -> void:
	var i := AudioServer.get_bus_index(Musica.BUS)
	if i >= 0:
		AudioServer.set_bus_volume_db(i, db(musica) + (Musica.ATENUACION if Musica.atenuada else 0.0) + (Voces.AGACHE_DB if Voces.agachada else 0.0))
	var j := AudioServer.get_bus_index(BUS_EFECTOS)
	if j >= 0:
		AudioServer.set_bus_volume_db(j, db(efectos))
	var k := AudioServer.get_bus_index(Voces.BUS)
	if k >= 0:
		AudioServer.set_bus_volume_db(k, db(voces))


## Modo de ventana actual según el sistema (para mostrarlo en el selector aunque se haya cambiado con F11).
static func modo_actual() -> int:
	if DisplayServer.get_name() == "headless":
		return modo
	if DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]:
		return MODO_COMPLETA
	return MODO_SIN_BORDES if DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_BORDERLESS) else MODO_VENTANA


static func poner_modo(nuevo: int) -> void:
	modo = clampi(nuevo, MODO_VENTANA, MODO_SIN_BORDES)
	if DisplayServer.get_name() == "headless":
		return
	match modo:
		MODO_COMPLETA:
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		MODO_SIN_BORDES:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
			var pantalla := DisplayServer.window_get_current_screen()
			DisplayServer.window_set_position(DisplayServer.screen_get_position(pantalla))
			DisplayServer.window_set_size(DisplayServer.screen_get_size(pantalla))
		_:
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)


## Al arrancar: carga lo guardado y lo aplica. Los volúmenes, en todas las plataformas (#203); el modo de ventana, solo en Windows.
static func iniciar() -> void:
	cargar()
	asegurar_bus_efectos()
	aplicar_volumenes()
	if Disposicion.escritorio and modo != MODO_VENTANA:
		poner_modo(modo)


static var prefijo := "user://"  # solo lo cambian las pruebas, para no tocar nunca el guardado real


## Archivos de la partida guardada en la ranura activa (no incluye las preferencias ni «como la última vez»).
static func archivos_de_partida() -> Array[String]:
	return [Ranuras.archivo(Ajustes.ranura, "json", prefijo), Ranuras.archivo(Ajustes.ranura, "bak", prefijo), Ranuras.archivo(Ajustes.ranura, "cache", prefijo)]


## Borra la partida guardada. Devuelve cuántos archivos borró.
static func borrar_partida() -> int:
	var n := 0
	for r in archivos_de_partida():
		if FileAccess.file_exists(r):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(r))
			n += 1
	return n


## Abre la carpeta donde el juego guarda sus datos en el explorador del sistema.
static func abrir_carpeta_de_guardados() -> void:
	OS.shell_open(ProjectSettings.globalize_path("user://"))


## Avisa si ya hay otra ventana del juego abierta con el mismo guardado (el portable y el instalado, o dos ventanas): las dos se pisarían la partida.
## Deja en user://instancia.lock el número de proceso propio; un número de un proceso que ya no existe no cuenta. Solo en escritorio y con ventana.
static func otra_instancia() -> bool:
	if not Disposicion.escritorio or DisplayServer.get_name() == "headless":
		return false
	var ruta := prefijo + "instancia.lock"
	var otra := false
	if FileAccess.file_exists(ruta):
		otra = bloqueo_ajeno(FileAccess.get_file_as_string(ruta), OS.get_process_id(), OS.is_process_running)
	if not otra:
		var f := FileAccess.open(ruta, FileAccess.WRITE)
		if f != null:
			f.store_string(str(OS.get_process_id()))
	return otra


## Al salir: quita el bloqueo de ventana única si es el de este proceso.
static func liberar_instancia() -> void:
	var ruta := prefijo + "instancia.lock"
	if FileAccess.file_exists(ruta) and int(FileAccess.get_file_as_string(ruta).strip_edges()) == OS.get_process_id():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(ruta))


## ¿El contenido del archivo de bloqueo es el de otro proceso que sigue vivo? (función pura: `esta_vivo` recibe el número de proceso.)
static func bloqueo_ajeno(texto: String, propio: int, esta_vivo: Callable) -> bool:
	var pid := int(texto.strip_edges())
	return pid > 0 and pid != propio and bool(esta_vivo.call(pid))
