extends SceneTree
## Revisión de 0.10.0 (29-dic-2026), dos fallas medias al continuar una partida:
## M2) al continuar a mitad de semana el día volvía a mostrar los eventos ya respondidos, y elegir otra opción no hacía nada (el motor
##     contestaba «ya_decidido» o, en los módulos, «evento_sin_decision»). Ahora (EventosRespondidos en PantallaDia._siguiente_evento):
##     lo respondido no vuelve, lo que falta por responder sí, y una semana nueva no cambia.
## M1) en teléfono, el aviso de un guardado de 0.9.5 era un toast de dos líneas en y=112 que tapaba el título de la hoja de evento y se
##     cortaba. Ahora, con el día a la vista, lo dice entero la asistente (DialogoPersonaje) encima de la hoja y queda en el registro.
## Además, dos detalles bajos de la misma revisión: una época anterior a 2020 nombra la «Cámara de Diputados» (no la de 2022) y la hoja
## de inicio dice la fecha del mandato legible («11 de marzo de 1990», no «1990-03-11»).
## Usa la partida E de tests/fixtures/guardados_095/ (semana 11 de gobierno con un evento del catálogo y una movilización por decidir)
## y la C (elección fijada). Copia los archivos a user:// y los borra al terminar.
## Uso: godot --headless --path . -s tests/test_continuar_semana.gd

const DIR := "res://tests/fixtures/guardados_095/"
const ARCHIVOS := ["guardado.json", "guardado.cache", "guardado.bak", "guardado_descartado.json", "guardado_version_anterior.json"]
var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO CONTINUAR SEMANA: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()  # Idioma y el árbol listos antes de armar pantallas


func _borrar() -> void:
	for a in ARCHIVOS:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + a))


func _poner(nombre: String) -> void:
	_borrar()
	var f := FileAccess.open("user://guardado.json", FileAccess.WRITE)
	f.store_string(FileAccess.get_file_as_string(DIR + nombre + ".json"))
	f.close()


func _abrir() -> Node:
	## Main nuevo y «Continuar», como el botón del menú.
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.continuar_guardado()
	for _i in range(4):
		await process_frame
	return main


func _cerrar(main: Node) -> void:
	main.queue_free()
	for _i in range(2):
		await process_frame


static func _a_la_vista(main: Node, ev: Dictionary) -> bool:
	## true si la hoja de `ev` está abierta en el día o espera en la cola.
	var d: PantallaDia = main._pantalla
	if d._cola_eventos.any(func(x: Dictionary) -> bool: return String(x.get("id", "")) == String(ev["id"])):
		return true
	for l in d._capa.find_children("*", "Label", true, false):
		if (l as Label).text == String(ev["titulo"]):
			return true
	return false


func _hojas(main: Node) -> int:
	return ((main._pantalla as PantallaDia)._capa).get_children().filter(func(c: Node) -> bool: return c.is_in_group(EventosRespondidos.GRUPO_HOJA) and not c.is_queued_for_deletion()).size()


static func _con_opciones(m: MotorTurno) -> Array[Dictionary]:
	var r: Array[Dictionary] = []
	r.assign(m.ultimos_eventos.filter(func(e: Dictionary) -> bool: return (e.get("opciones", []) as Array).size() > 0))
	return r


func _semana_a_medias() -> void:
	## M2: se responde uno de los dos eventos de la semana, se guarda y se continúa.
	_poner("E_rapida_humano_gobierno10")
	var main := await _abrir()  # la primera vez migra el guardado de 0.9.5 (aviso de la asistente encima)
	var m: MotorTurno = main.motor
	var evs := _con_opciones(m)
	_check(evs.size() >= 2, "la semana de E debe traer al menos dos eventos con opciones (trae %d)" % evs.size())
	if evs.size() < 2:
		await _cerrar(main)
		return
	var cat: Dictionary = evs[0]
	var mov: Dictionary = evs[1]
	main.guardar()  # sin responder nada: al continuar cada hoja sale una sola vez (antes retomar_decisiones repetía la del catálogo encima)
	await _cerrar(main)
	main = await _abrir()
	m = main.motor
	var d0: PantallaDia = main._pantalla
	var ids: Array = d0._cola_eventos.map(func(x: Dictionary) -> String: return String(x.get("id", "")))
	_check(_hojas(main) == 1, "sin responder nada, al continuar hay una sola hoja abierta (hay %d)" % _hojas(main))
	_check(not ids.has(String(cat["id"])) and ids.count(String(mov["id"])) == 1, "la primera hoja abierta y la otra en la cola una sola vez: %s" % str(ids))
	_check(String(cat["id"]).begins_with("evt_") and String(mov["id"]).begins_with("mov_"), "un evento del catálogo y una movilización: %s, %s" % [cat["id"], mov["id"]])
	_check(not EventosRespondidos.respondido(m, cat) and not EventosRespondidos.respondido(m, mov), "antes de responder, ninguno cuenta como respondido")
	_check(bool(m.eventos.decidir(String(cat["id"]), 1).get("ok", false)), "se responde el del catálogo")
	_check(EventosRespondidos.respondido(m, cat) and not EventosRespondidos.respondido(m, mov), "el del catálogo queda respondido; la movilización, no")
	main.guardar()
	await _cerrar(main)
	# continuar: el respondido no vuelve, el que falta sí
	main = await _abrir()
	m = main.motor
	_check(main._pantalla is PantallaDia, "continúa en el día")
	_check(not _a_la_vista(main, cat), "el evento ya respondido no debe volver a mostrarse al continuar")
	_check(_a_la_vista(main, mov), "la movilización sin responder debe mostrarse al continuar")
	_check(_hojas(main) == 1, "una sola hoja abierta, la de la movilización (hay %d)" % _hojas(main))
	var r: Dictionary = m.eventos.decidir(String(mov["id"]), 1)
	_check(bool(r.get("ok", false)), "la movilización se puede responder después de continuar (%s)" % str(r))
	_check(EventosRespondidos.respondido(m, mov), "la movilización queda respondida (entrada «ext» de la semana)")
	main.guardar()
	await _cerrar(main)
	# continuar otra vez: ya no queda ninguno por mostrar
	main = await _abrir()
	m = main.motor
	_check(not _a_la_vista(main, cat) and not _a_la_vista(main, mov), "con todo respondido, ninguna de las dos hojas vuelve")
	_check(EventosRespondidos.respondido(m, cat) and EventosRespondidos.respondido(m, mov), "al reproducir el guardado, los dos siguen respondidos")
	_check(not EventosRespondidos.respondido(m, {"id": String(cat["id"]), "titulo": "x"}), "un evento sin opciones nunca cuenta como respondido")
	# semana nueva: nada de lo recién salido cuenta como respondido
	m.terminar_turno()
	var nuevos := _con_opciones(m)
	_check(not nuevos.any(func(e: Dictionary) -> bool: return EventosRespondidos.respondido(m, e)), "en una semana nueva ningún evento sale como respondido")
	main.mostrar_dia()
	for _i in range(3):
		await process_frame
	if not nuevos.is_empty():
		_check(_a_la_vista(main, nuevos[0]), "en una semana nueva el primer evento con opciones se muestra")
	print("semana a medias: %s respondido, %s pendiente; semana nueva con %d eventos con opciones" % [cat["id"], mov["id"], nuevos.size()])
	await _cerrar(main)


func _aviso_migracion() -> void:
	## M1: el aviso del guardado de 0.9.5 lo dice la asistente, entero y encima de la hoja de evento; no hay toast.
	HistorialAvisos.limpiar()
	_poner("C_desafio_gobierno10")
	var main := await _abrir()
	var d: PantallaDia = main._pantalla if main._pantalla is PantallaDia else null
	_check(d != null, "C: abre en el día")
	if d == null:
		await _cerrar(main)
		return
	var dlg := d._capa.find_children("*", "DialogoPersonaje", true, false)
	_check(dlg.size() == 1, "C: un diálogo de la asistente con el aviso (hay %d)" % dlg.size())
	_check(main._aviso_atras == null or not (main._aviso_atras as Toast).visible, "C: sin el toast de dos líneas que tapaba la hoja")
	if dlg.size() == 1:
		var dp: DialogoPersonaje = dlg[0]
		var l: Dictionary = dp._lineas[0]
		var txt := String(l["texto"])
		_check(String(l["rol"]) == "asistente", "C: lo dice la asistente")
		_check(txt.begins_with("El juego se actualizó y tu partida sigue: se mantuvo el resultado de tu elección y sigues gobernando (semana 11).") and txt.ends_with("Tu archivo anterior quedó guardado aparte."), "C: el aviso entero en el diálogo: %s" % txt)
		_check(dp._texto.text == txt, "C: el diálogo muestra el texto completo (sin cortar)")
		var hoja_idx := -1
		for c in d._capa.get_children():
			if c != dp and c is Control and not (c is Toast) and (c as Control).find_children("*", "Label", true, false).any(func(x: Node) -> bool: return (x as Label).text.begins_with("Ley ")):
				hoja_idx = c.get_index()
		_check(hoja_idx >= 0 and dp.get_index() > hoja_idx, "C: el diálogo queda encima de la hoja de evento (hoja %d, diálogo %d)" % [hoja_idx, dp.get_index()])
		_check(HistorialAvisos.lista().has(txt), "C: el aviso queda en el registro de la semana")
		dp.cerrar()
		for _i in range(3):
			await process_frame
		_check(d._capa.find_children("*", "DialogoPersonaje", true, false).is_empty() or not is_instance_valid(dp) or dp._cerrado, "C: el diálogo se cierra con un toque y deja la hoja")
	await _cerrar(main)


func _epoca() -> void:
	var datos := Datos.cargar_todo()
	var hoy: Dictionary = datos["leyes"]["congreso"]["nombres"]
	var e90 := {"calendario": {"inicio_mandato": "1990-03-11", "fin_mandato": "1994-03-11"}}
	var l90 := EscenarioCalendario.leyes(datos["leyes"], e90)
	_check(String(l90["congreso"]["nombres"]["camara"]) == "Cámara de Diputados", "1990: la Cámara con su nombre de entonces (%s)" % l90["congreso"]["nombres"]["camara"])
	_check(String(l90["congreso"]["nombres"]["senado"]) == String(hoy["senado"]), "1990: el Senado sigue igual")
	_check(String(hoy["camara"]) == "Cámara de Diputadas y Diputados", "las leyes de los datos no se tocan")
	var l22 := EscenarioCalendario.leyes(datos["leyes"], {"calendario": {"inicio_mandato": "2022-03-11", "fin_mandato": "2026-03-11"}})
	_check(String(l22["congreso"]["nombres"]["camara"]) == "Cámara de Diputadas y Diputados", "2022: el nombre de hoy")
	var t := HojaInicio.que_cambia({"formato": "escenario-mis-anos-en-la-moneda", "version": 1, "id": "x_90", "titulo": "X", "calendario": e90["calendario"]})
	_check(t.to_lower().contains("mandato desde el 11 de marzo de 1990") and not t.contains("1990-03-11"), "la hoja de inicio dice la fecha legible: %s" % t)


func _correr() -> void:
	Movimiento.forzado = 0
	Tutorial.ruta = "user://preferencias_continuar_semana.json"
	Tutorial.marcar_visto()
	await _semana_a_medias()
	await _aviso_migracion()
	_epoca()
	_borrar()
	print("test_continuar_semana: %s (%d fallos)" % ["OK" if _fallos == 0 else "FALLA", _fallos])
	quit(1 if _fallos > 0 else 0)
