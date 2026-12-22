class_name Estadisticas
extends RefCounted
## Contador anónimo de uso (punto 10 de la lista para postular al Fondo de Fomento Audiovisual, dueño 15-dic-2026: «cuando las
## revises, comparas y pues haces las mejoras necesarias»; docs/ESTADISTICAS_ANONIMAS.md). Solo conteos, guardados en
## user://estadisticas.json, aparte de las partidas y de la colección: partidas empezadas, partidas terminadas (cualquier fin de
## periodo), mandatos cerrados, cuántas veces se vio cada uno de los 26 desenlaces y cuántas veces se cumplió cada uno de los 28
## logros para rejugar (más los 10 logros del gobierno). Nada de nombres, semillas, fechas de juego ni identificadores del equipo.
## Se exporta como JSON para la postulación (PanelEstadisticas). El envío a un servidor está listo pero APAGADO: exige que el
## jugador active Ajustes › «Compartir estadísticas anónimas» (con consentimiento explícito) y una URL https en
## project.godot › estadisticas/envio/url, que viene vacía: sin servidor no se envía nada. Solo presentación: no toca la
## simulación, el guardado ni la huella. Las partidas con trucos no suman (igual que la colección).

const RUTA := "user://estadisticas.json"
const RUTA_EXPORTADA := "user://estadisticas_exportadas.json"
const FORMATO := 1
const AJUSTE_URL := "estadisticas/envio/url"  # project.godot; vacía = no se envía nada
const CONTADORES := ["partidas_empezadas", "partidas_terminadas", "mandatos_cerrados"]
const LISTAS := ["desenlaces", "logros", "logros_gobierno"]

static var ruta := RUTA  # las pruebas usan otra
static var ruta_exportada := RUTA_EXPORTADA


static func vacias() -> Dictionary:
	return {"formato": FORMATO, "partidas_empezadas": 0, "partidas_terminadas": 0, "mandatos_cerrados": 0,
		"desenlaces": {}, "logros": {}, "logros_gobierno": {}}


static func cargar() -> Dictionary:
	## Conteos guardados; un archivo que falta o está dañado parte de cero, y lo que no es un conteo se descarta.
	var base := vacias()
	var j := JSON.new()  # sin JSON.parse_string: un archivo dañado no llena el registro de errores
	var d: Variant = j.data if FileAccess.file_exists(ruta) and j.parse(FileAccess.get_file_as_string(ruta)) == OK else null
	if not d is Dictionary:
		return base
	for k in CONTADORES:
		var v: Variant = (d as Dictionary).get(k)
		if v is float or v is int:
			base[k] = maxi(0, int(v))
	for k in LISTAS:
		var l: Variant = (d as Dictionary).get(k)
		if l is Dictionary:
			for id in l:
				if l[id] is float or l[id] is int:
					base[k][String(id)] = maxi(0, int(l[id]))
	return base


static func _guardar(d: Dictionary) -> void:
	var f := FileAccess.open(ruta, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(d, "\t"))


static func partida_empezada(partido: Dictionary = {}) -> void:
	## Una partida nueva (Main._iniciar_campana). Continuar un guardado no cuenta, ni una partida con escenario (§FD: logros aparte).
	if Escenario.hay(partido.get("escenario")):
		return
	var d := cargar()
	d["partidas_empezadas"] = int(d["partidas_empezadas"]) + 1
	_guardar(d)


static func registrar_fin(final_id: String, etapa: String, logros: Array, logros_gobierno: Array) -> void:
	## Un fin de periodo (pantalla de fin): suma la partida terminada, el mandato si se cerró completo, el desenlace y cada logro cumplido.
	var d := cargar()
	d["partidas_terminadas"] = int(d["partidas_terminadas"]) + 1
	if etapa == "fin_mandato":
		d["mandatos_cerrados"] = int(d["mandatos_cerrados"]) + 1
	if final_id != "":
		d["desenlaces"][final_id] = int(d["desenlaces"].get(final_id, 0)) + 1
	for par in [["logros", logros], ["logros_gobierno", logros_gobierno]]:
		for id in par[1]:
			d[par[0]][String(id)] = int(d[par[0]].get(String(id), 0)) + 1
	_guardar(d)


static func al_terminar(motor: MotorTurno, nuevos: Dictionary, padre: Node = null) -> void:
	## Desde la pantalla de fin, con lo que devolvió Coleccion.registrar_partida: cuenta el periodo una sola vez (si la pantalla se
	## abre de nuevo, o hubo trucos, Coleccion no lo marca como nuevo) y, si el jugador lo autorizó y hay URL, envía los conteos.
	if not bool(nuevos.get("periodo_nuevo", false)):
		return
	var fin := motor.mandato.epilogo()
	registrar_fin(String(fin.get("id", "")), motor.estado.etapa, nuevos.get("carrera", []), motor.mod.logros.desbloqueados().keys())
	if padre != null:
		enviar(padre)


static func resumen(leyes: Dictionary) -> Dictionary:
	## Lo que se exporta (y, con permiso, lo que se enviaría): conteos y totales del catálogo, con la versión del juego.
	var d := cargar()
	var n_fin: int = leyes.get("desenlaces", {}).get("lista", []).size()
	var n_log: int = leyes.get("logros_carrera", {}).get("catalogo", []).size()
	var n_gob: int = leyes.get("logros", {}).get("catalogo", []).size()
	return {"juego": String(ProjectSettings.get_setting("application/config/name", "")),
		"version": String(ProjectSettings.get_setting("application/config/version", "")), "formato": FORMATO,
		"nota": "Conteos anónimos y locales, sin datos personales ni identificadores del equipo.",  # i18n: no (va en el archivo exportado, no en pantalla)
		"partidas_empezadas": d["partidas_empezadas"], "partidas_terminadas": d["partidas_terminadas"], "mandatos_cerrados": d["mandatos_cerrados"],
		"desenlaces_distintos": _distintos(d["desenlaces"]), "desenlaces_total": n_fin,
		"logros_distintos": _distintos(d["logros"]), "logros_total": n_log,
		"logros_gobierno_distintos": _distintos(d["logros_gobierno"]), "logros_gobierno_total": n_gob,
		"desenlaces": d["desenlaces"], "logros": d["logros"], "logros_gobierno": d["logros_gobierno"]}


static func _distintos(l: Dictionary) -> int:
	return l.values().filter(func(n: int) -> bool: return n > 0).size()


static func exportar(leyes: Dictionary) -> String:
	## JSON legible para adjuntar a la postulación.
	return JSON.stringify(resumen(leyes), "\t")


static func guardar_exportacion(leyes: Dictionary) -> String:
	## Escribe el JSON exportado junto a los demás archivos del juego y devuelve su ruta en el equipo ("" si no se pudo).
	var f := FileAccess.open(ruta_exportada, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_string(exportar(leyes))
	f.close()
	return ProjectSettings.globalize_path(ruta_exportada)


static func borrar() -> void:
	for r in [ruta, ruta_exportada]:
		if FileAccess.file_exists(r):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(r))


static func url_envio() -> String:
	return String(ProjectSettings.get_setting(AJUSTE_URL, "")).strip_edges()


static func puede_enviar(url: String = url_envio()) -> bool:
	## Solo con el permiso explícito del jugador y una URL https configurada (de fábrica no hay ninguna).
	return Ajustes.compartir_estadisticas and url.begins_with("https://")


static func carga_envio() -> Dictionary:
	## Lo único que viaja: los conteos y la versión del juego (sin la nota ni nada del equipo).
	var d := cargar()
	var res := {"formato": FORMATO, "version": String(ProjectSettings.get_setting("application/config/version", ""))}
	for k in CONTADORES + LISTAS:
		res[k] = d[k]
	return res


static func enviar(padre: Node) -> bool:
	## POST de carga_envio() a la URL configurada; false (y nada sale) sin permiso o sin URL. No reintenta ni guarda respuesta.
	var url := url_envio()
	if not puede_enviar(url) or padre == null or not padre.is_inside_tree():
		return false
	var h := HTTPRequest.new()
	h.timeout = 10.0
	padre.add_child(h)
	h.request_completed.connect(func(_r: int, _c: int, _hd: PackedStringArray, _b: PackedByteArray) -> void: h.queue_free())
	if h.request(url, PackedStringArray(["Content-Type: application/json"]), HTTPClient.METHOD_POST, JSON.stringify(carga_envio())) != OK:  # i18n: no
		h.queue_free()
		return false
	return true
