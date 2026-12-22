extends SceneTree
## Editor de escenarios, núcleo de datos (§FD, Fase 1): los escenarios de muestra validan, los errores se detectan con su motivo, aplicar
## no toca `datos`, el motor juega con el catálogo cambiado, la partida es determinista y el guardado y la instantánea la reproducen igual.

var fallos := 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		print("FALLO: ", msg)


func _muestras() -> Dictionary:
	var out := {}
	for f in DirAccess.get_files_at("res://data/escenarios"):
		if f.ends_with(".json") and not (f in Escenario.NO_ESCENARIOS):
			out[f.get_basename()] = Datos.leer_json("res://data/escenarios/" + f)
	return out


func _base(id: String) -> Dictionary:
	return {"formato": "escenario-mis-anos-en-la-moneda", "version": 1, "id": id, "titulo": "Prueba"}


func _con(campos: Dictionary) -> Dictionary:
	var e := _base("prueba_errores")
	e.merge(campos, true)
	return e


func _partido(datos: Dictionary, esc: Dictionary) -> Dictionary:
	var respuestas: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		respuestas.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", respuestas, datos["ideologia"])
	partido["escenario"] = esc
	return partido


func _jugar(datos: Dictionary, semilla: int, partido: Dictionary, semanas: int) -> MotorTurno:
	var m := Partida.crear(datos, semilla, partido)
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	Bots.jugar_previa(m)
	for _s in range(semanas):
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	return m


func _foto(m: MotorTurno) -> String:
	## Estado completo pasado por JSON (un entero del partido guardado vuelve como decimal: 15 y 15.0 son el mismo valor).
	return JSON.stringify(JSON.parse_string(JSON.stringify(Instantanea.leer(Instantanea.tomar(m, "h", "s"))["estado"])), "", true)


func _errores_esperados(datos: Dictionary) -> void:
	var casos := {
		"no es objeto": [3],
		"formato ajeno": {"formato": "otro", "version": 1, "id": "abc", "titulo": "x"},
		"campo desconocido": _con({"trampa": true}),
		"sigla minúscula": _con({"partidos": {"cambiar": {"laborismo_austral": {"sigla": "mlr"}}}}),
		"quitar inexistente": _con({"partidos": {"quitar": ["no_existe"]}}),
		"agregar sin base": _con({"partidos": {"agregar": [{"id": "nuevo_uno", "nombre": "Nuevo", "sigla": "NVO"}]}}),
		"senado excedido": _con({"partidos": {"cambiar": {"laborismo_austral": {"escanos_senado": 45}}}}),
		"enlace en texto": _con({"partidos": {"cambiar": {"laborismo_austral": {"nombre": "Visita http://x"}}}}),
		"marca en texto": _con({"partidos": {"cambiar": {"laborismo_austral": {"nombre": "Partido {sigla}"}}}}),
		"sigla repetida": _con({"partidos": {"cambiar": {"laborismo_austral": {"sigla": "CPC"}}}}),
		"ideología fuera": _con({"partidos": {"cambiar": {"laborismo_austral": {"ideologia": {"eco": 2.0}}}}}),
		"ministro con partido quitado": _con({"partidos": {"quitar": ["laborismo_austral"]}, "ministros": {"min_interior": {"partido": "laborismo_austral"}}}),
		"ministro desconocido": _con({"ministros": {"min_inexistente": {"alias": "X"}}}),
		"partido numérico de ministro": _con({"ministros": {"min_vivienda": {"partido": 3}}}),
		"formato numérico": {"formato": 3, "version": 1, "id": "abc", "titulo": "x"},
		"id agregado numérico": _con({"partidos": {"agregar": [{"id": 7, "basado_en": 8, "nombre": "N", "sigla": "NNN"}]}}),
		"quitar con número": _con({"partidos": {"quitar": [5]}}),
		"sigla con salto de línea": _con({"partidos": {"cambiar": {"convergencia_progresista": {"sigla": "MLR\n"}}}}),
		"texto con marca de dirección": _con({"partidos": {"cambiar": {"liga_laica": {"nombre": "Liga \u202eLaica"}}}}),
		"cambiar no es objeto": _con({"partidos": {"cambiar": {"liga_laica": "texto"}}}),
	}
	var quitar_casi_todo: Array = []
	for p in datos["coalicion"]:
		if quitar_casi_todo.size() < (datos["coalicion"] as Array).size() - 1:
			quitar_casi_todo.append(String(p["id"]))
	casos["muy pocos partidos"] = _con({"partidos": {"quitar": quitar_casi_todo}})
	for nombre in casos:
		var errs := Escenario.errores(casos[nombre], datos)
		_check(not errs.is_empty(), "el caso «%s» debía dar error" % nombre)
		var seguro := Escenario.errores(casos[nombre], datos, false).is_empty()
		var aplicado := Escenario.aplicar(datos, casos[nombre]) if casos[nombre] is Dictionary else datos
		_check(seguro or aplicado == datos, "un escenario inseguro («%s») no debe aplicarse" % nombre)
	var malo: Dictionary = casos["partido numérico de ministro"]
	_check(not Escenario.errores(malo, datos, false).is_empty(), "un partido numérico es un error de seguridad, no solo de política")
	var p := _partido(datos, malo)
	var m := Partida.crear(datos, 3, p)
	_check(m != null and not m.estado.partido.has("escenario"), "Partida.crear quita un escenario inseguro del partido (el guardado no dice que lo trae)")
	var vacio := Partida.crear(datos, 3, _partido(datos, {}))
	var g: Dictionary = JSON.parse_string(JSON.stringify(vacio.estado.exportar_guardado("h")))
	_check(ValidarGuardado.guardado_valido(g), "un partido con escenario vacío sigue dando un guardado válido")
	var p_vacio := (g["partido"] as Dictionary).duplicate()
	for v in [{}, null]:
		p_vacio["escenario"] = v
		_check(ValidarGuardado.partido_valido(p_vacio), "partido.escenario vacío o nulo es válido (%s)" % str(v))


func _aplicar(datos: Dictionary) -> void:
	var antes := JSON.stringify([datos["coalicion"], datos["ministros"], datos["regiones_voz"]])
	var e := _con({"partidos": {
		"quitar": ["laborismo_austral"],
		"cambiar": {"gremio_solidario": {"nombre": "Unión Gremial del Sur", "sigla": "UGS", "ideologia": {"eco": 0.3}, "lider_nombre": "Ana Pérez Rojas", "color": "#123456"}},
		"agregar": [{"id": "nuevo_partido", "basado_en": "territorios_verdes", "nombre": "Nuevo Partido", "sigla": "NPA", "escanos_camara": 3}]},
		"ministros": {"min_interior": {"alias": "La Prefecta", "partido": "nuevo_partido"}}})
	_check(Escenario.errores(e, datos).is_empty(), "escenario de prueba válido: %s" % str(Escenario.errores(e, datos)))
	var d := Escenario.aplicar(datos, e)
	_check(JSON.stringify([datos["coalicion"], datos["ministros"], datos["regiones_voz"]]) == antes, "aplicar no debe tocar los datos del juego")
	var ids := {}
	for p in d["coalicion"]:
		ids[String(p["id"])] = p
	_check(not ids.has("laborismo_austral"), "el partido quitado no debe quedar")
	_check(ids.has("nuevo_partido") and String(ids["nuevo_partido"]["lider"]["id"]) == "jb_nuevo_partido", "el partido agregado lleva líder propio")
	_check(ids.has("nuevo_partido") and ids["nuevo_partido"]["peticion"] == Datos.por_id(datos["coalicion"], "territorios_verdes")["peticion"], "el agregado copia lo que pide su base")
	_check(ids.has("nuevo_partido") and int(ids["nuevo_partido"]["escanos_senado"]) == 0 and int(ids["nuevo_partido"]["escanos_camara"]) == 3, "un agregado parte sin escaños salvo los que trae")
	var g: Dictionary = ids.get("gremio_solidario", {})
	_check(String(g.get("sigla", "")) == "UGS" and is_equal_approx(float(g["ideologia"]["eco"]), 0.3) and is_equal_approx(float(g["ideologia"]["inst"]), 0.65), "cambiar sigla e ideología (el eje no tocado se mantiene)")
	_check(String(g.get("lider", {}).get("nombre", "")) == "Ana Pérez Rojas", "cambiar el nombre del líder")
	for m in d["ministros"]:
		_check(String(m.get("partido", "")) != "laborismo_austral", "ningún ministro queda en un partido quitado (%s)" % String(m["id"]))
		if String(m["id"]) == "min_interior":
			_check(String(m["alias"]) == "La Prefecta" and String(m["partido"]) == "nuevo_partido", "cambiar alias y partido de un ministro")
	for grupo in ["gobernadores", "alcaldes"]:
		for a in d["regiones_voz"][grupo]:
			_check(String(a.get("partido", "")) != "laborismo_austral", "ninguna autoridad regional queda en un partido quitado")
	_check(Escenario.aplicar(datos, {}) == datos, "sin escenario, los datos son los mismos")


func _partida(datos: Dictionary) -> void:
	var esc: Dictionary = _muestras()["congreso_fragmentado"]
	var m := _jugar(datos, 7, _partido(datos, esc), 6)
	_check(m.coalicion.partidos.has("movimiento_brujula") and m.coalicion.partidos.size() == 19, "el motor juega con el catálogo del escenario")
	var m_sin := Partida.armar(datos, 7)
	_check(m_sin.coalicion.partidos.size() == (datos["coalicion"] as Array).size() and not m_sin.coalicion.partidos.has("movimiento_brujula"), "otra partida sin escenario no hereda el catálogo")
	var m2 := _jugar(datos, 7, _partido(datos, esc), 6)
	_check(_foto(m) == _foto(m2), "misma semilla y mismo escenario: misma partida")
	var g: Dictionary = m.estado.exportar_guardado("h")
	_check(int(g["version"]) == ValidarGuardado.VERSION and g["partido"].has("escenario"), "el guardado lleva el escenario")
	_check(ValidarGuardado.guardado_valido(JSON.parse_string(JSON.stringify(g))), "el guardado con escenario pasa la validación")
	var r := Partida.reproducir(datos, JSON.parse_string(JSON.stringify(g)))
	_check(r != null and _foto(r) == _foto(m), "reproducir el guardado da la misma partida")
	_check(r != null and r.coalicion.partidos.has("movimiento_brujula"), "al reproducir se vuelve a aplicar el escenario")
	var inst := Instantanea.leer(Instantanea.tomar(m, "h", "s"))
	var rest := Instantanea.restaurar(datos, int(m.estado.semilla), inst)
	_check(rest.coalicion.partidos.has("movimiento_brujula") and rest.coalicion.partidos.size() == 19, "la instantánea restaura con el catálogo del escenario")
	var malo: Dictionary = g["partido"].duplicate(true)
	malo["escenario"] = {"formato": "otro"}
	_check(not ValidarGuardado.partido_valido(malo), "un escenario con otra forma invalida el guardado")
	var reglas_estrictas: Dictionary = (datos["escenario_reglas"] as Dictionary).duplicate(true)
	reglas_estrictas["max_partidos"] = 18
	var datos_estrictos := datos.duplicate()
	datos_estrictos["escenario_reglas"] = reglas_estrictas
	_check(not Escenario.errores(esc, datos_estrictos).is_empty(), "con reglas más estrictas la interfaz rechazaría el escenario")
	var r2 := Partida.reproducir(datos_estrictos, JSON.parse_string(JSON.stringify(g)))
	_check(r2 != null and _foto(r2) == _foto(m), "cambiar reglas.json no cambia cómo se reproduce un guardado hecho")


func _init() -> void:
	var datos := Datos.cargar_todo()
	_check(not (datos["escenario_reglas"] as Dictionary).is_empty(), "Datos.cargar_todo trae las reglas de escenario")
	var muestras := _muestras()
	_check(muestras.size() == 7, "hay 7 escenarios de muestra (hay %d)" % muestras.size())
	for id in muestras:
		var errs := Escenario.errores(muestras[id], datos)
		_check(errs.is_empty(), "el escenario de muestra «%s» valida: %s" % [id, str(errs)])
		_check(String(muestras[id].get("id", "")) == String(id), "el id de «%s» coincide con su archivo" % id)
		_check(Escenario.forma_valida(muestras[id]), "forma válida de «%s»" % id)
	_errores_esperados(datos)
	_aplicar(datos)
	_partida(datos)
	if fallos > 0:
		print("test_escenario: %d fallos" % fallos)
		quit(1)
		return
	print("test_escenario OK")
	quit(0)
