extends SceneTree
## Puntos 10 y 11 de la lista para el Fondo Audiovisual: contador anónimo (Estadisticas, PanelEstadisticas) y capa de logros de
## Steam (LogrosSteam). El contador solo guarda conteos, cuenta cada fin de periodo una vez, se exporta como JSON y no envía nada sin
## consentimiento ni URL; la capa de Steam no hace nada sin GodotSteam y, con un doble de Steam, marca los logros con el mismo nombre
## de API que tools/steam/logros_steam.json. Nada de esto toca la simulación.

const RUTA := "user://prueba_estadisticas.json"
const RUTA_EXP := "user://prueba_estadisticas_exportadas.json"

var _fallos := 0
var datos: Dictionary


# gdlint: disable=function-name
class SteamFalso:  # doble de GodotSteam: sus métodos llevan los nombres de la API de Steam
	extends RefCounted
	var corriendo := true
	var init_status := 1
	var marcados: Array[String] = []
	var guardados := 0

	func isSteamRunning() -> bool:
		return corriendo

	func steamInitEx() -> Dictionary:
		return {"status": init_status, "verbal": "prueba"}

	func setAchievement(nombre: String) -> bool:
		marcados.append(nombre)
		return true

	func storeStats() -> bool:
		guardados += 1
		return true
# gdlint: enable=function-name


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _fin(semilla: int, aprob: float) -> MotorTurno:
	var m := AyudaV2.gobierno(datos, semilla)
	var e := m.estado
	e.etapa = "fin_mandato"
	for id in e.aprobacion_regional.keys():
		e.aprobacion_regional[id] = aprob
	e.indicadores["aprobacion"] = aprob
	e.turno_actual = 209
	e.resultado_final = {"motivo": "fin_mandato", "puntaje": 0}
	return m


func _correr() -> void:
	datos = Datos.cargar_todo()
	var leyes: Dictionary = datos["leyes"]
	Estadisticas.ruta = RUTA
	Estadisticas.ruta_exportada = RUTA_EXP
	Estadisticas.borrar()
	var prefijo_previo := Coleccion.prefijo
	Coleccion.prefijo = "user://prueba_estadisticas_col_"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Coleccion.ruta()))
	_contador(leyes)
	await _consentimiento(leyes)
	await _pantallas(leyes)
	_steam(leyes)
	Estadisticas.borrar()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Coleccion.ruta()))
	Coleccion.prefijo = prefijo_previo
	Estadisticas.ruta = Estadisticas.RUTA
	Estadisticas.ruta_exportada = Estadisticas.RUTA_EXPORTADA
	print("test_estadisticas_steam: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)


func _contador(leyes: Dictionary) -> void:
	_check(not Ajustes.compartir_estadisticas, "compartir viene apagado")
	_check(Estadisticas.url_envio() == "", "la URL de envío viene vacía en project.godot")
	_check(not Estadisticas.puede_enviar() and not Estadisticas.enviar(root), "sin permiso ni URL no se envía nada")
	Ajustes.compartir_estadisticas = true
	_check(not Estadisticas.puede_enviar() and not Estadisticas.enviar(root), "con permiso pero sin URL tampoco")
	_check(not Estadisticas.puede_enviar("http://ejemplo.invalid/x"), "solo https")
	_check(Estadisticas.puede_enviar("https://ejemplo.invalid/x"), "con permiso y URL https se podría enviar")
	Ajustes.compartir_estadisticas = false
	_check(not Estadisticas.puede_enviar("https://ejemplo.invalid/x"), "sin permiso no, aunque haya URL")
	var d := Estadisticas.cargar()
	_check(int(d["partidas_empezadas"]) == 0 and (d["desenlaces"] as Dictionary).is_empty(), "sin archivo parte de cero")
	Estadisticas.partida_empezada()
	Estadisticas.partida_empezada()
	_check(int(Estadisticas.cargar()["partidas_empezadas"]) == 2, "cuenta las partidas empezadas")
	var m := _fin(41, 75.0)
	var antes := JSON.stringify(m.estado.entradas) + JSON.stringify(m.estado.indicadores)
	var n := Coleccion.registrar_partida(m)
	_check(bool(n.get("periodo_nuevo", false)), "el primer fin de periodo es nuevo")
	Estadisticas.al_terminar(m, n)
	d = Estadisticas.cargar()
	var fin_id := String(m.mandato.epilogo()["id"])
	_check(int(d["partidas_terminadas"]) == 1 and int(d["mandatos_cerrados"]) == 1, "suma la partida terminada y el mandato (%s)" % [d])
	_check(fin_id != "" and int(d["desenlaces"].get(fin_id, 0)) == 1, "suma el desenlace «%s»" % fin_id)
	_check(int(d["logros"].get("idolo", 0)) == 1, "suma el logro «Ídolo de multitudes» (75 %%): %s" % [d["logros"]])
	var n2 := Coleccion.registrar_partida(m)  # la pantalla de fin se abre de nuevo
	Estadisticas.al_terminar(m, n2)
	_check(not bool(n2["periodo_nuevo"]) and int(Estadisticas.cargar()["partidas_terminadas"]) == 1, "volver a abrir el fin no cuenta dos veces")
	var m2 := _fin(42, 75.0)
	Estadisticas.al_terminar(m2, Coleccion.registrar_partida(m2))
	d = Estadisticas.cargar()
	_check(int(d["partidas_terminadas"]) == 2 and int(d["logros"].get("idolo", 0)) == 2, "otra partida suma otra vez el mismo logro")
	_check(antes == JSON.stringify(m.estado.entradas) + JSON.stringify(m.estado.indicadores), "contar no toca la partida")
	var r := Estadisticas.resumen(leyes)
	_check(int(r["desenlaces_total"]) == 27 and int(r["logros_total"]) == 28 and int(r["logros_gobierno_total"]) == 10, "totales del catálogo: 27 desenlaces (§R13: derrota en las primarias), 28 logros y 10 del gobierno (%d, %d, %d)" % [r["desenlaces_total"], r["logros_total"], r["logros_gobierno_total"]])
	_check(int(r["desenlaces_distintos"]) >= 1 and int(r["logros_distintos"]) >= 1, "cuenta los distintos")
	var exp: Variant = JSON.parse_string(Estadisticas.exportar(leyes))
	_check(exp is Dictionary and int(exp["partidas_empezadas"]) == 2, "el JSON exportado se lee")
	var plano := Estadisticas.exportar(leyes) + JSON.stringify(Estadisticas.carga_envio())
	for prohibido in ["semilla", "\"nombre\"", "partido", "fecha", "usuario", "device", "unique_id", OS.get_unique_id()]:
		if prohibido != "":
			_check(not plano.contains(prohibido), "ni el archivo exportado ni el envío llevan «%s»" % prohibido)
	var carga := Estadisticas.carga_envio()
	_check(carga.keys().all(func(k: String) -> bool: return k in ["formato", "version"] + Estadisticas.CONTADORES + Estadisticas.LISTAS), "el envío solo lleva conteos y versión: %s" % [carga.keys()])
	var ruta := Estadisticas.guardar_exportacion(leyes)
	_check(ruta != "" and FileAccess.file_exists(RUTA_EXP), "la exportación queda en un archivo")
	# archivo dañado o con campos de más: se ignoran
	var f := FileAccess.open(RUTA, FileAccess.WRITE)
	f.store_string("{no es json")
	f.close()
	_check(int(Estadisticas.cargar()["partidas_terminadas"]) == 0, "un archivo dañado parte de cero")
	f = FileAccess.open(RUTA, FileAccess.WRITE)
	f.store_string(JSON.stringify({"partidas_empezadas": 3, "nombre": "Ana", "logros": {"idolo": 2, "x": "texto"}}))
	f.close()
	d = Estadisticas.cargar()
	_check(int(d["partidas_empezadas"]) == 3 and not d.has("nombre") and not (d["logros"] as Dictionary).has("x"), "solo se leen conteos")


func _boton(n: Node, nombre: String) -> BaseButton:
	var l := n.find_children(nombre, "BaseButton", true, false)
	return l[0] if not l.is_empty() else null


func _consentimiento(_leyes: Dictionary) -> void:
	var padre := Control.new()
	root.add_child(padre)
	var avisos: Array[String] = []
	var bloque := PanelEstadisticas.filas_ajustes(padre, func(t: String) -> void: avisos.append(t))
	padre.add_child(bloque)
	await process_frame
	var cb := _boton(bloque, "CompartirEstadisticas") as CheckButton
	_check(cb != null and not cb.button_pressed, "interruptor apagado")
	cb.button_pressed = true
	await process_frame
	var tarjeta := padre.get_node_or_null("ConsentimientoEstadisticas")
	_check(tarjeta != null and not Ajustes.compartir_estadisticas and not cb.button_pressed, "encender pide consentimiento antes de activar")
	_boton(tarjeta, "Rechazar").pressed.emit()
	await process_frame
	_check(not Ajustes.compartir_estadisticas, "«No, gracias» deja todo apagado")
	cb.button_pressed = true
	await process_frame
	tarjeta = padre.get_node_or_null("ConsentimientoEstadisticas")
	for b in tarjeta.find_children("*", "Button", true, false):
		_check((b as Control).size.y >= 44.0, "botón del consentimiento ≥ 44 px: %s" % (b as Button).text)
	_boton(tarjeta, "Aceptar").pressed.emit()
	await process_frame
	_check(Ajustes.compartir_estadisticas and cb.button_pressed and not avisos.is_empty(), "«Acepto compartir» activa y avisa")
	cb.button_pressed = false
	await process_frame
	_check(not Ajustes.compartir_estadisticas, "apagar no pide nada")
	Ajustes.compartir_estadisticas = false
	padre.queue_free()
	await process_frame


func _pantallas(leyes: Dictionary) -> void:
	var g := GaleriaFinales.crear(leyes)
	root.add_child(g)
	await process_frame
	var b := _boton(g, "Estadisticas")
	_check(b != null, "la galería «Finales y logros» tiene el botón «Estadísticas»")
	if b != null:
		b.pressed.emit()
		await process_frame
	var p := g.get_node_or_null("PanelEstadisticas")
	_check(p != null, "el botón abre la pantalla de estadísticas")
	if p != null:
		for x in p.find_children("*", "Button", true, false):
			if (x as Control).is_visible_in_tree():
				_check((x as Control).size.y >= 44.0, "botón ≥ 44 px: %s" % (x as Button).text)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(RUTA_EXP))
		_boton(p, "Exportar").pressed.emit()
		_check(FileAccess.file_exists(RUTA_EXP), "«Exportar» deja el JSON en un archivo")
	g.queue_free()
	await process_frame
	var aj := PantallaAjustes.new()
	root.add_child(aj)
	await process_frame
	_check(_boton(aj, "VerEstadisticas") != null and _boton(aj, "CompartirEstadisticas") != null, "Ajustes tiene «Ver estadísticas» y «Compartir estadísticas anónimas»")
	aj.queue_free()
	await process_frame


func _steam(leyes: Dictionary) -> void:
	var previo := Coleccion.al_desbloquear
	_check(not Engine.has_singleton("Steam"), "las pruebas corren sin GodotSteam")
	_check(LogrosSteam.iniciar(root, leyes) == null and root.get_node_or_null("LogrosSteam") == null, "sin GodotSteam no se agrega nada")
	_check(Coleccion.al_desbloquear == previo, "sin GodotSteam el gancho de la colección no cambia")
	var apagado := SteamFalso.new()
	apagado.corriendo = false
	_check(LogrosSteam.iniciar(root, leyes, apagado) == null, "si Steam no arranca no se agrega nada")
	var mapa: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://tools/steam/logros_steam.json"))
	_check(mapa is Dictionary and (mapa["logros"] as Array).size() == 28, "tools/steam/logros_steam.json tiene los 28 logros")
	if mapa is Dictionary:
		var por_id := {}
		for l in mapa["logros"]:
			por_id[String(l["id_juego"])] = l
		for l in LogrosCarrera.catalogo(leyes):
			var id := String(l["id"])
			_check(por_id.has(id) and String(por_id[id]["api_name"]) == LogrosSteam.api(id), "nombre de API del juego = el del mapa: %s" % id)
			_check(por_id.has(id) and bool(por_id[id]["oculto"]) == bool(l.get("secreto", false)), "secreto = oculto en Steam: %s" % id)
	Coleccion.registrar("", ["idolo", "primer_anio"])
	var s := SteamFalso.new()
	var n := LogrosSteam.iniciar(root, leyes, s)
	_check(n != null and root.get_node_or_null("LogrosSteam") == n, "con Steam se agrega el nodo")
	_check(s.marcados.has("ACH_IDOLO") and not s.marcados.has("ACH_PRIMER_ANIO") and s.guardados == 1, "al arrancar sincroniza los logros para rejugar ya logrados: %s" % [s.marcados])
	s.marcados.clear()
	Coleccion.registrar("", ["caja_de_acero", "primera_obra"])
	_check(s.marcados.size() == 1 and s.marcados[0] == "ACH_CAJA_DE_ACERO", "un logro nuevo se marca en Steam; los del gobierno no: %s" % [s.marcados])
	_check(not n.desbloquear("final", "popular"), "los finales no son logros de Steam")
	n.free()
	_check(Coleccion.al_desbloquear == previo, "al salir se devuelve el gancho anterior")
