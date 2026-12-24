extends SceneTree
## Dilema de entrada de cada escenario (game/componentes/dilema_entrada.gd, data/escenarios/*.json; dueño, 23-dic-2026: «Las cinco, en
## orden»). Los seis escenarios alternativos abren con una decisión de tres salidas el día 1, cada una con consecuencia más adelante; se
## muestra en la lista y en la hoja de inicio; es lo primero que se ve al empezar; y la partida se reproduce idéntica.

const CON_DILEMA := ["coalicion_siete", "congreso_fragmentado", "dos_bloques", "presidente_sin_mayoria", "regiones_primero", "sin_el_centro"]

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO DILEMA DE ENTRADA: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _partida(datos: Dictionary, esc: Dictionary, opcion: int) -> MotorTurno:
	## Partida nueva con el escenario por el camino de «Decidir ya», con el dilema decidido y ocho semanas más.
	FlujoEscenarios.elegir(esc, datos)
	var d := FlujoEscenarios.datos(datos)
	var m := Partida.crear(datos, 31, FlujoEscenarios.al_iniciar(InicioRapido.partido_defecto(d)))
	_check(bool(m.gabinete.elegir(m.estado.gabinete)["ok"]), "%s: el gabinete armado sirve" % esc["id"])
	var evs := DilemaEntrada.primero(m.ultimos_eventos)
	_check(evs.size() == m.ultimos_eventos.size() and not evs.is_empty() and String(evs[0]["id"]).ends_with(DilemaEntrada.FIN), "%s: el dilema es lo primero" % esc["id"])
	if not evs.is_empty():
		_check(bool(m.eventos.decidir(String(evs[0]["id"]), opcion).get("ok", true)), "%s: se puede decidir" % esc["id"])
	for i in range(8):
		m.terminar_turno()
	return m


func _correr() -> void:
	var datos := Datos.cargar_todo()
	for id in CON_DILEMA:
		var esc: Dictionary = Datos.leer_json("res://data/escenarios/%s.json" % id)
		var ev := DilemaEntrada.de(esc)
		_check(not ev.is_empty() and (ev["opciones"] as Array).size() == 3, "%s: dilema con tres salidas" % id)
		if ev.is_empty():
			continue
		var todos := {}
		for e in esc["eventos"]:
			todos[String(e["id"])] = true
		for op in ev["opciones"]:
			_check(op.has("cadena") and todos.has(String(op["cadena"]["evento"])), "%s: «%s» trae consecuencia" % [id, op["texto"]])
		_check(DilemaEntrada.linea(esc).text.contains(String(ev["titulo"])), "%s: la lista lo anuncia" % id)
		_check((DilemaEntrada.tarjeta(esc, func() -> void: pass).find_child("DecidirYa", true, false) as Button) != null, "%s: botón «Decidir ya»" % id)
		for k in range(3):
			var m := _partida(datos, esc, k)
			var visto := m.estado.eventos_ocurridos.has(String(ev["opciones"][k]["cadena"]["evento"]))
			_check(visto or int(ev["opciones"][k]["cadena"]["semanas"]) > 7, "%s: la consecuencia %d llegó" % [id, k])
			if k == 0:
				_check(_partida(datos, esc, 0).estado.calcular_huella() == m.estado.calcular_huella(), "%s: idéntica" % id)
	_check(DilemaEntrada.de(Datos.leer_json("res://data/escenarios/chile_2025.json")).is_empty(), "Chile 2025 empieza como siempre")
	_check(DilemaEntrada.linea(null) == null and DilemaEntrada.tarjeta({}, func() -> void: pass) == null, "sin escenario no hay tarjeta")
	FlujoEscenarios.elegir(null)
	print("TEST DILEMA DE ENTRADA ", "OK" if _fallos == 0 else "CON %d FALLOS" % _fallos)
	quit(1 if _fallos > 0 else 0)
