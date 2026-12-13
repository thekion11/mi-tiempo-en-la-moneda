extends SceneTree
## Una ley que el Congreso rechaza o el Tribunal Constitucional derriba no queda «quemada»: deja de contar como ejecutada, entra en espera
## y puede volver a presentarse, así que su promesa de campaña todavía se puede cumplir. Antes quedaba para siempre en cartas_ejecutadas.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO LEY RECHAZADA: ", msg)


func _init() -> void:
	var datos := Datos.cargar_todo()
	var rechazadas := 0
	var aprobadas := 0
	for semilla in range(40, 88):
		var m := AyudaV2.gobierno(datos, semilla, [])
		var e := m.estado
		var previos := e.pendientes.size()  # el primer turno puede dejar una crisis con cuenta regresiva (semillas 77, 92, 93): no es de la ley
		var carta := {}
		for c in datos["cartas"]:
			if c["requisitos"]["ley"] == "reforma_constitucional" and m._cartas_por_id.has(String(c["id"])):
				carta = c
				break
		_check(not carta.is_empty(), "hay una carta de reforma constitucional en el catálogo")
		var id := String(carta["id"])
		e.cartas_ejecutadas[id] = true  # como queda al jugarla desde la mano
		e.proyectos_ley.append({"carta_id": id, "tipo_ley": "reforma_constitucional", "dia_votacion": e.dia_actual, "escala": 1.0, "region": "", "origen": "camara"})
		e.pendientes.append({"tipo": "efecto", "semana": m.eventos.semana_abs() + 20, "origen": id, "efectos": [], "texto": "", "carta": true})  # su beneficio a futuro, programado al presentarla
		e.pendientes.append({"tipo": "efecto", "semana": m.eventos.semana_abs() + 20, "origen": "otra_cosa", "efectos": [], "texto": ""})
		var capital := e.ind("capital")
		var vistos := m.cartas.resolver_proyectos()
		_check(vistos.size() == 1 and e.proyectos_ley.is_empty(), "el proyecto se vota en su semana")
		if bool(vistos[0]["aprobada"]):
			aprobadas += 1
			_check(e.cartas_ejecutadas.has(id) and e.pendientes.size() == previos + 2, "aprobada: la ley queda ejecutada y conserva su beneficio a futuro (semilla %d)" % semilla)
		else:
			rechazadas += 1
			_check(not e.cartas_ejecutadas.has(id), "rechazada: la ley deja de contar como ejecutada (semilla %d)" % semilla)
			var vt: Dictionary = vistos[0]["voto"]
			var espera := "semanas_art68_origen" if int(vt["camara"]) < int(vt["min_camara"]) else "cooldown_rechazo_semanas"  # §FB #112: Art. 68 si la desechó la cámara de origen
			_check(int(e.agenda_rechazos.get(id, 0)) == m.eventos.semana_abs() + int(datos["leyes"]["agenda"][espera]), "y queda en espera las semanas de los datos (%s)" % espera)
			_check(e.ind("capital") < capital, "el rechazo sigue costando capital")
			_check(e.pendientes.size() == previos + 1 and not e.pendientes.any(func(p: Dictionary) -> bool: return String(p["origen"]) == id) and e.pendientes.any(func(p: Dictionary) -> bool: return String(p["origen"]) == "otra_cosa"), "el beneficio a futuro de una ley rechazada se anula (no se cobra por cada intento); lo demás sigue")
			_check(m.agenda.en_espera(id), "en espera: tampoco se puede volver a jugar desde la mano")
			e.mano[0] = carta
			e.pa_actual = 10
			var r := m.jugar_carta(0)
			_check(not bool(r["ok"]) and String(r["razon"]) == "en_espera_tras_rechazo", "jugarla desde la mano durante la espera se rechaza con su razón (%s)" % str(r.get("razon", "")))
		m.cerrar()
	_check(rechazadas > 0, "en 48 semillas alguna reforma constitucional se rechaza (%d rechazadas, %d aprobadas)" % [rechazadas, aprobadas])
	print("LEY RECHAZADA: %s (%d rechazadas, %d aprobadas)" % ["OK" if _fallos == 0 else "%d fallos" % _fallos, rechazadas, aprobadas])
	quit(1 if _fallos > 0 else 0)
