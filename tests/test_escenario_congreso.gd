extends SceneTree
## §FD, Fase 3: Congreso «elegido» de un escenario (sim/escenario_congreso.gd). La fuerza por región reparte los escaños con D'Hondt
## y los lleva al total de los partidos del juego; los errores se detectan con su motivo; la partida con fuerza es determinista y el
## guardado la reproduce igual.

var fallos := 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		print("FALLO: ", msg)


func _esc(fz: Variant, extra: Dictionary = {}) -> Dictionary:
	var e := {"formato": "escenario-mis-anos-en-la-moneda", "version": 1, "id": "prueba_fuerza", "titulo": "Prueba", "fuerza_regional": fz}
	e.merge(extra, true)
	return e


func _totales(cat: Array) -> Array:
	var s := 0
	var c := 0
	for p in cat:
		s += int(p["escanos_senado"])
		c += int(p["escanos_camara"])
	return [s, c]


func _por_id(cat: Array, id: String) -> Dictionary:
	for p in cat:
		if String(p["id"]) == id:
			return p
	return {}


func _init() -> void:
	var datos := Datos.cargar_todo()
	var base_tot := _totales(datos["coalicion"])
	# restos mayores
	_check(EscenarioCongreso.restos_mayores([1, 1, 1], 10) == [4, 3, 3], "restos mayores: empate al índice menor")
	_check(EscenarioCongreso.restos_mayores([0, 0], 5) == [0, 0], "restos mayores sin pesos no reparte")
	var r := EscenarioCongreso.restos_mayores([7, 11, 3, 0, 29], 149)
	_check(r.reduce(func(a: int, b: int) -> int: return a + b, 0) == 149 and r[3] == 0, "restos mayores reparte el total exacto")
	# todas las regiones: un partido arrasa
	var fz := {}
	for reg in datos["regiones"]:
		fz[String(reg["id"])] = {"liga_laica": 60, "laborismo_austral": 40}
	var e := _esc(fz)
	_check(Escenario.errores(e, datos).is_empty(), "una fuerza por región válida no tiene errores: %s" % str(Escenario.errores(e, datos)))
	var cat: Array = Escenario.aplicar(datos, e)["coalicion"]
	_check(_totales(cat) == base_tot, "con fuerza los escaños suman lo mismo que los partidos del juego (%s)" % str(_totales(cat)))
	_check(int(_por_id(cat, "liga_laica")["escanos_camara"]) > int(_por_id(cat, "laborismo_austral")["escanos_camara"]) and int(_por_id(cat, "vanguardia_civica")["escanos_camara"]) == 0, "la fuerza decide quién tiene escaños")
	_check(_por_id(datos["coalicion"], "liga_laica")["escanos_camara"] != _por_id(cat, "liga_laica")["escanos_camara"], "los datos del juego no cambian")
	# una sola región nombrada: el resto pesa por los escaños que trae cada partido
	var una := _esc({"antofagasta": {"liga_laica": 100}})
	var cat1: Array = Escenario.aplicar(datos, una)["coalicion"]
	_check(Escenario.errores(una, datos).is_empty() and _totales(cat1) == base_tot, "una sola región nombrada sigue sumando lo mismo")
	_check(int(_por_id(cat1, "liga_laica")["escanos_camara"]) >= int(_por_id(datos["coalicion"], "liga_laica")["escanos_camara"]), "ganar una región suma escaños")
	# con partidos agregados y quitados
	var mixto := _esc({"metropolitana": {"nuevo_partido": 50, "liga_laica": 50}}, {"partidos": {"quitar": ["concilio_familia"], "agregar": [{"id": "nuevo_partido", "basado_en": "liga_laica", "nombre": "Nuevo", "sigla": "NVO"}]}})
	var catm: Array = Escenario.aplicar(datos, mixto)["coalicion"]
	_check(Escenario.errores(mixto, datos).is_empty() and int(_por_id(catm, "nuevo_partido")["escanos_camara"]) > 0, "un partido agregado gana escaños con fuerza")
	# todos los partidos nuevos (sin escaños) y una sola región con fuerza: las demás regiones no regalan sus escaños al primero
	var quitar_todos: Array = []
	for p in datos["coalicion"]:
		quitar_todos.append(String(p["id"]))
	var nuevos := _esc({"arica": {"dos_b": 90}}, {"partidos": {"quitar": quitar_todos, "agregar": [{"id": "uno_a", "basado_en": "liga_laica", "nombre": "Uno", "sigla": "UNO"}, {"id": "dos_b", "basado_en": "liga_laica", "nombre": "Dos", "sigla": "DOS"}]}})
	var catn: Array = Escenario.aplicar(datos, nuevos)["coalicion"]
	_check(Escenario.errores(nuevos, datos).is_empty() and int(_por_id(catn, "dos_b")["escanos_camara"]) > int(_por_id(catn, "uno_a")["escanos_camara"]), "sin escaños propios, una región sin fuerza no da sus escaños al primer partido")
	# errores
	var casos := {
		"no es objeto": _esc([1]),
		"región desconocida": _esc({"marte": {"liga_laica": 10}}),
		"partido ajeno": _esc({"metropolitana": {"no_existe": 10}}),
		"fuera de rango": _esc({"metropolitana": {"liga_laica": 101}}),
		"negativo": _esc({"metropolitana": {"liga_laica": -1}}),
		"texto": _esc({"metropolitana": {"liga_laica": "mucho"}}),
		"partido quitado": _esc({"metropolitana": {"concilio_familia": 10}}, {"partidos": {"quitar": ["concilio_familia"]}}),
	}
	for k in casos:
		_check(not Escenario.errores(casos[k], datos).is_empty(), "error esperado: %s" % k)
		_check(not Escenario.errores(casos[k], datos, false).is_empty(), "también es inseguro: %s" % k)
		_check(is_same(Escenario.aplicar(datos, casos[k]), datos), "un escenario inseguro no se aplica: %s" % k)
	var cero := _esc({"metropolitana": {"liga_laica": 0}})
	_check(not Escenario.errores(cero, datos).is_empty() and Escenario.errores(cero, datos, false).is_empty(), "una región sin fuerza es un error de reglas, no de seguridad")
	_check(_totales(Escenario.aplicar(datos, cero)["coalicion"]) == base_tot, "una región sin fuerza usa los escaños de cada partido")
	_check(not Escenario.forma_valida(_esc("hola")) and Escenario.forma_valida(e), "forma_valida revisa que la fuerza sea un objeto")
	# la partida y su guardado
	var resp: Array[Dictionary] = []
	for q in datos["ideologia"]["preguntas"]:
		resp.append(q["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", resp, datos["ideologia"])
	partido["escenario"] = e
	var m := Partida.crear(datos, 11, partido)
	_check(int(m.coalicion.partidos["liga_laica"]["escanos_camara"]) == int(_por_id(cat, "liga_laica")["escanos_camara"]), "la partida usa los escaños de la fuerza por región")
	var g: Variant = JSON.parse_string(m.estado.exportar_json(""))
	var r2 := Partida.cargar(datos, g)
	_check(int(r2.coalicion.partidos["liga_laica"]["escanos_camara"]) == int(m.coalicion.partidos["liga_laica"]["escanos_camara"]), "el guardado reproduce los mismos escaños")
	m.cerrar()
	r2.cerrar()
	var res1 := EscenarioCongreso.resultado(datos, datos["coalicion"].duplicate(true), fz)
	var res2 := EscenarioCongreso.resultado(datos, datos["coalicion"].duplicate(true), fz)
	_check(res1 == res2, "el resultado es determinista")
	print("test_escenario_congreso: ", "OK" if fallos == 0 else "%d fallos" % fallos)
	quit(1 if fallos > 0 else 0)
