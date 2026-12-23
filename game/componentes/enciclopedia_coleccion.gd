class_name EnciclopediaColeccion
extends RefCounted
## Qué cartas ha descubierto el jugador para la enciclopedia (PantallaEnciclopedia; pedido del dueño, 22-dic-2026: «un agente mas para
## una wikipedia interna, como colecion, incluyendo a futuro digfrentes cartas por epoca»). Vive en user://enciclopedia.json, aparte de
## la partida: no toca el guardado, la huella ni las reglas, y no da ningún bono. Una carta se descubre al verla en la mano, al jugarla o
## al presentarla como ley. No suman las partidas «con trucos» ni la partida de muestra. Los ids son los de data/ (estables).
## A disco solo se escribe agrupado: al cambiar de semana, al salir de la pantalla del día, al pausar o cerrar la app (ManoUI) y al abrir
## o cerrar la enciclopedia.

const ARCHIVO := "enciclopedia.json"
const VERSION := 1
const MAX_CARTAS := 6000  # tope de ids guardados: un archivo ajeno o dañado no crece sin fin

static var prefijo := "user://"  # solo lo cambian las pruebas, para no tocar la colección real
static var escrituras := 0  # veces que se escribió a disco (pruebas)
static var _datos: Dictionary = {}  # {cartas: {id: fecha}, nuevas: {id: true}} en memoria; vacío = todavía no se lee
static var _pendiente := false
static var _semana := ""
static var _motor_id := 0
static var _motor_vale := true


static func ruta() -> String:
	return prefijo + ARCHIVO


static func datos() -> Dictionary:
	## {cartas: {id: fecha en que se descubrió}, nuevas: {id: true, sin abrir todavía}}. Un archivo que falta o está dañado parte de cero.
	if not _datos.is_empty():
		return _datos
	_datos = {"cartas": {}, "nuevas": {}}
	if not FileAccess.file_exists(ruta()):
		return _datos
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(ruta()))
	if not (d is Dictionary):
		return _datos
	var cartas: Variant = (d as Dictionary).get("cartas")
	if cartas is Dictionary:
		for id in cartas:
			if cartas[id] is String and String(id) != "" and (_datos["cartas"] as Dictionary).size() < MAX_CARTAS:
				_datos["cartas"][String(id)] = String(cartas[id])
	var nuevas: Variant = (d as Dictionary).get("nuevas")
	if nuevas is Dictionary:
		for id in nuevas:
			if (_datos["cartas"] as Dictionary).has(String(id)):
				_datos["nuevas"][String(id)] = true
	return _datos


static func olvidar() -> void:
	## Vuelve a leer del disco la próxima vez (pruebas).
	_datos = {}
	_pendiente = false
	_semana = ""
	_motor_id = 0


static func descubierta(id: String) -> bool:
	return (datos()["cartas"] as Dictionary).has(id)


static func fecha(id: String) -> String:
	return String((datos()["cartas"] as Dictionary).get(id, ""))


static func es_nueva(id: String) -> bool:
	return (datos()["nuevas"] as Dictionary).has(id)


static func n_nuevas() -> int:
	return (datos()["nuevas"] as Dictionary).size()


static func descubrir(ids: Array, dia: String = "") -> int:
	## Suma cartas a la colección (en memoria) y devuelve cuántas eran nuevas.
	var d := datos()
	var n := 0
	for id in ids:
		var clave := String(id)
		if clave == "" or (d["cartas"] as Dictionary).has(clave) or (d["cartas"] as Dictionary).size() >= MAX_CARTAS:
			continue
		if dia == "":
			dia = Time.get_date_string_from_system()
		d["cartas"][clave] = dia
		d["nuevas"][clave] = true
		n += 1
	_pendiente = _pendiente or n > 0
	return n


static func leida(id: String) -> void:
	## Se abrió la página de la carta: deja de estar marcada como nueva.
	if (datos()["nuevas"] as Dictionary).erase(id):
		_pendiente = true


static func ver(motor: MotorTurno) -> void:
	## Lo llama ManoUI al pintar la mano: descubre las cartas a la vista y las ya jugadas o presentadas. Barato: solo consulta diccionarios.
	if motor == null or motor.mod.trucos.con_trucos():
		return
	if motor.get_instance_id() != _motor_id:
		_motor_id = motor.get_instance_id()
		_motor_vale = not _es_muestra()
		_semana = ""
	if not _motor_vale:
		return
	var e := motor.estado
	var semana := "%d:%s:%d" % [e.ciclo, e.etapa, e.turno_actual]
	if semana != _semana:
		if _semana != "":
			volcar()
		_semana = semana
	var vistas: Dictionary = datos()["cartas"]
	var faltan: Array = []
	for c in e.mano:
		var id := String((c as Dictionary).get("id", ""))
		if not vistas.has(id):
			faltan.append(id)
	for id in e.cartas_ejecutadas:
		if not vistas.has(id):
			faltan.append(id)
	if not faltan.is_empty():
		descubrir(faltan)


static func _es_muestra() -> bool:
	## La partida de muestra del año 3 trae cartas que el jugador no jugó: no cuenta para la colección.
	var arbol := Engine.get_main_loop() as SceneTree
	if arbol == null:
		return false
	for n in arbol.root.get_children():
		if n.get("RUTA_GUARDADO") is String and String(n.get("RUTA_GUARDADO")) == PartidaMuestra.RUTA:
			return true
	return false


static func volcar() -> void:
	## Escribe a disco si hay algo pendiente (primero a un archivo temporal: un corte a medio escribir no pierde la colección).
	if not _pendiente:
		return
	var tmp := ruta() + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"version": VERSION, "cartas": datos()["cartas"], "nuevas": datos()["nuevas"]}))
	f.close()
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(ruta())) == OK:
		_pendiente = false
		escrituras += 1
