class_name LogrosSteam
extends Node
## Capa de logros de Steam (punto 11 de la lista para el Fondo Audiovisual; docs/STEAM.md). Si el juego corre con la integración
## GodotSteam (singleton «Steam»), cada logro para rejugar que la colección desbloquea (Coleccion.al_desbloquear) se marca en Steam
## con su nombre de API, ACH_ + el id en mayúsculas (el mismo que tools/steam/logros_steam.json, que se carga en Steamworks), y al
## arrancar se sincronizan los que ya estaban en la colección. Sin GodotSteam (Android, itch.io, las pruebas) no hace nada y no falla:
## no se agrega ningún nodo. No instala nada ni toca la simulación. Los métodos de Steam se llaman con call() para no depender de que
## la clase exista al compilar.

const SINGLETON := "Steam"  # i18n: no
const PREFIJO := "ACH_"  # i18n: no
const INIT_OK := 0  # Steam.steamInitEx() › status: STEAM_API_INIT_RESULT_OK

var steam: Object = null
var ids: Dictionary = {}  # ids de los logros para rejugar (leyes.json › logros_carrera)
var _previo := Callable()  # gancho anterior de Coleccion.al_desbloquear (se sigue llamando)


static func api(id: String) -> String:
	## Nombre de API en Steamworks del logro `id`.
	return PREFIJO + id.to_upper()


static func singleton() -> Object:
	return Engine.get_singleton(SINGLETON) if Engine.has_singleton(SINGLETON) else null


static func iniciar(main: Node, leyes: Dictionary, doble: Object = null) -> LogrosSteam:
	## Main lo llama al arrancar. Devuelve el nodo si Steam está disponible y respondió; null (sin agregar nada) en cualquier otro caso.
	## `doble`: un objeto con los mismos métodos, solo para las pruebas.
	var s: Object = doble if doble != null else singleton()
	if s == null or not _listo(s):
		return null
	var n := LogrosSteam.new()
	n.name = "LogrosSteam"
	n.steam = s
	for l in LogrosCarrera.catalogo(leyes):
		n.ids[String(l["id"])] = true
	n._previo = Coleccion.al_desbloquear
	Coleccion.al_desbloquear = n.desbloquear
	if main != null:
		main.add_child(n)
	n.sincronizar(Coleccion.cargar().get("logros", {}).keys())
	return n


static func _listo(s: Object) -> bool:
	## ¿Steam corre? Si GodotSteam aún no se inicializó, se intenta con steamInitEx() (lee steam_appid.txt junto al ejecutable).
	if s.has_method("isSteamRunning") and bool(s.call("isSteamRunning")):
		return true
	if not s.has_method("steamInitEx"):
		return false
	var r: Variant = s.call("steamInitEx")
	return r is Dictionary and int((r as Dictionary).get("status", -1)) == INIT_OK


func _process(_delta: float) -> void:
	if steam != null and steam.has_method("run_callbacks"):
		steam.call("run_callbacks")  # GodotSteam necesita atender sus respuestas (aviso de logro, storeStats)


func desbloquear(tipo: String, id: String) -> bool:
	## Gancho de Coleccion: marca en Steam el logro para rejugar `id` (los finales y los logros del gobierno no son logros de Steam).
	if _previo.is_valid():
		_previo.call(tipo, id)
	if tipo != "logro" or not ids.has(id):
		return false
	var ok := bool(steam.call("setAchievement", api(id)))
	steam.call("storeStats")
	return ok


func sincronizar(logrados: Array) -> int:
	## Marca en Steam los logros que ya estaban en la colección (Steam ignora los repetidos). Devuelve cuántos se marcaron.
	var n := 0
	for id in logrados:
		if ids.has(String(id)) and bool(steam.call("setAchievement", api(String(id)))):
			n += 1
	if n > 0:
		steam.call("storeStats")
	return n


func _exit_tree() -> void:
	if Coleccion.al_desbloquear == desbloquear:
		Coleccion.al_desbloquear = _previo
