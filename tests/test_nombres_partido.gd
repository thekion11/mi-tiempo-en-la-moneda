extends SceneTree
## Nombres de partido como marcas (editor de escenarios, 22-dic-2026): los textos de quien preside cada partido de la coalición
## (data/figuras_entorno.json › «coalicion:<id>») traen {sigla} y {partido}, y se llenan al mostrar con el catálogo vivo de la partida
## (MotorCoalicion.partidos). (a) Por el camino real (ficha de ProfundidadPersonajes, líneas de LineasPersonajes, figura de
## FichasPersonajes y el rol del panel de Coalición) ningún texto de los 15 partidos deja una marca suelta. (b) Con un catálogo copiado
## donde un partido cambia de sigla y nombre, sus textos dicen los nuevos y no los viejos, sin filtrarse a otra partida. (c) En inglés,
## el texto con marcas se traduce y después se llena, y el que sim/ ya llenó en español se traduce por plantilla.

const PID := "laborismo_austral"
const SIGLA_NUEVA := "PZQ"
const NOMBRE_NUEVO := "Partido Zeta de Quimeras"

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO: ", msg)


func _init() -> void:
	Movimiento.forzado = 0
	_correr.call_deferred()


func _correr() -> void:
	var datos := Datos.cargar_todo()
	var m := Partida.armar(datos, 4242)
	_sin_marcas(m, datos)
	var m2 := Partida.armar(_renombrado(datos), 4242)
	_renombre(m, m2, datos)
	_respaldo()
	_ingles(m, m2, datos)
	print("test_nombres_partido: ", "OK" if _fallos == 0 else "FALLO")
	quit(1 if _fallos > 0 else 0)


func _renombrado(datos: Dictionary) -> Dictionary:
	## Copia de los datos con el catálogo de coalición duplicado y un partido renombrado (como haría un escenario); `datos` no cambia.
	var d := datos.duplicate()
	d["coalicion"] = (datos["coalicion"] as Array).duplicate(true)
	for p in d["coalicion"]:
		if String(p["id"]) == PID:
			p["sigla"] = SIGLA_NUEVA
			p["nombre"] = NOMBRE_NUEVO
	return d


func _textos(v: Variant, out: Array) -> Array:
	if v is String:
		out.append(v)
	elif v is Array:
		for x in v:
			_textos(x, out)
	elif v is Dictionary:
		for k in v:
			_textos(v[k], out)
	return out


func _mostrado(m: MotorTurno, pid: String) -> Array:
	## Todo texto de quien preside `pid` que llega a la pantalla o sale de una API de sim/.
	var id := "coalicion:" + pid
	var f := m.mod.profundidad.ficha(id)
	var res := _textos(f, [])
	res.append_array(_textos(FichasPersonajes.base(m, id), []))
	res.append_array(_textos(FichasPersonajes.figura(m, id), []))
	for sit in ["saludo", "consulta", "crisis"]:
		res.append(LineasPersonajes.texto(m, id, sit))
		res.append(String(LineasPersonajes.linea(m, id, sit).get("cargo", "")))
	res.append(NombresPartido.resolver(Idioma.t(String(FichasPersonajes.entorno()[id]["rol"])), pid, m.coalicion.partidos))  # panel de Coalición
	return res


func _sin_marcas(m: MotorTurno, datos: Dictionary) -> void:
	var n := 0
	for p in datos["coalicion"]:
		var pid := String(p["id"])
		var crudo: Dictionary = FichasPersonajes.entorno().get("coalicion:" + pid, {})
		_check(not crudo.is_empty(), "%s: quien preside el partido tiene figura" % pid)
		var marcas := 0
		for t in _textos(crudo, []):
			marcas += 1 if NombresPartido.tiene_marcas(String(t)) else 0
		_check(marcas >= 5, "%s: los datos usan marcas en vez de la sigla escrita (%d textos con marca)" % [pid, marcas])
		var f := m.mod.profundidad.ficha("coalicion:" + pid)
		_check(String(f.get("cargo", "")).contains(String(p["sigla"])), "%s: el cargo dice la sigla (%s)" % [pid, f.get("cargo", "")])
		_check(String(f.get("bio", "")).contains(String(p["nombre"])), "%s: la bio dice el nombre del partido" % pid)
		for t in _mostrado(m, pid):
			n += 1
			_check(not String(t).contains("{"), "%s: texto con marca suelta: «%s»" % [pid, t])
	_check(n > 15 * 20, "se revisaron los textos de los 15 partidos (%d)" % n)
	_check(NombresPartido.tiene_marcas(String(FichasPersonajes.entorno()["coalicion:" + PID]["bio"])), "la caché de figuras queda con marcas (no se llena en su lugar)")


func _renombre(m: MotorTurno, m2: MotorTurno, datos: Dictionary) -> void:
	var viejo: Dictionary = {}
	for p in datos["coalicion"]:
		if String(p["id"]) == PID:
			viejo = p
	_check(String(m2.coalicion.partidos[PID]["sigla"]) == SIGLA_NUEVA, "el catálogo vivo de la partida renombrada trae la sigla nueva")
	var t2 := "\n".join(_mostrado(m2, PID))
	var f2 := m2.mod.profundidad.ficha("coalicion:" + PID)
	_check(String(f2["cargo"]).ends_with(SIGLA_NUEVA), "renombrado: el cargo usa la sigla nueva («%s»)" % f2["cargo"])
	_check(String(f2["bio"]).contains("%s (%s)" % [SIGLA_NUEVA, NOMBRE_NUEVO]), "renombrado: la bio usa sigla y nombre nuevos («%s»)" % f2["bio"])
	var lineas := "\n".join(_textos(f2["lineas"], []))
	_check(lineas.contains(SIGLA_NUEVA), "renombrado: las líneas dicen la sigla nueva")
	_check(not t2.contains(String(viejo["sigla"])) and not t2.contains(String(viejo["nombre"])), "renombrado: no queda la sigla ni el nombre viejos")
	_check(not t2.contains("{"), "renombrado: sin marcas sueltas")
	var t1 := "\n".join(_mostrado(m, PID))  # la otra partida (catálogo original) sigue igual: la caché no mezcla partidas
	_check(t1.contains(String(viejo["sigla"])) and not t1.contains(SIGLA_NUEVA), "la partida con el catálogo original no ve el renombre")
	var otra := m2.mod.profundidad.ficha("coalicion:convergencia_progresista")
	_check(String(otra["cargo"]).ends_with("CPC"), "renombrado: los demás partidos siguen igual («%s»)" % otra["cargo"])


func _respaldo() -> void:
	## Sin el partido en el catálogo se usan los valores de data/coalicion.json; sin ninguno, nada queda como marca.
	var o: Dictionary = NombresPartido.original()[PID]
	_check(NombresPartido.resolver("El {sigla} ({partido})", PID, {}) == "El %s (%s)" % [o["sigla"], o["nombre"]], "respaldo: catálogo vacío usa data/coalicion.json")
	_check(NombresPartido.resolver("El {sigla}", PID, {PID: {"sigla": "", "nombre": "Solo Nombre"}}) == "El %s" % o["sigla"], "respaldo: sigla vacía sale del archivo")
	_check(not NombresPartido.resolver("El {sigla} ({partido})", "no_existe", {}).contains("{"), "respaldo: partido desconocido no deja marcas")
	_check(NombresPartido.resolver("Sin marcas {otra}", PID, {}) == "Sin marcas {otra}", "otras marcas quedan para quien las llena")


func _ingles(m: MotorTurno, m2: MotorTurno, datos: Dictionary) -> void:
	Tutorial.ruta = "user://preferencias_nombres_partido.json"
	Idioma.aplicar("en")
	var n := 0
	for p in datos["coalicion"]:
		var pid := String(p["id"])
		var crudo: Dictionary = FichasPersonajes.entorno()["coalicion:" + pid]
		for mot in [m, m2]:
			var cat: Dictionary = (mot as MotorTurno).coalicion.partidos
			var f := (mot as MotorTurno).mod.profundidad.ficha("coalicion:" + pid)
			var pares := [[String(crudo["rol"]), String(f["cargo"])], [String(crudo["bio"]), String(f["bio"])]]
			for k in ["saludo", "apoyo", "critica"]:
				for i in range((crudo["lineas"][k] as Array).size()):
					pares.append([String(crudo["lineas"][k][i]), String(f["lineas"][k][i])])
			for par in pares:
				n += 1
				var esperado := NombresPartido.resolver(Idioma.t(par[0]), pid, cat)  # traducir con marcas y llenar después
				_check(esperado != par[1] and not esperado.contains("{"), "%s: «%s» tiene traducción con marcas" % [pid, par[0]])
				var visto := Idioma.t(par[1])  # lo que hace una etiqueta con el texto que sim/ ya llenó en español
				_check(visto == esperado, "%s: inglés por plantilla «%s» ≠ «%s»" % [pid, visto, esperado])
	_check(n >= 15 * 2 * 8, "se revisaron los textos en inglés (%d)" % n)
	var rol2 := Idioma.t(String(m2.mod.profundidad.ficha("coalicion:" + PID)["cargo"]))
	_check(rol2.contains(SIGLA_NUEVA) and rol2.begins_with("Leader"), "renombrado en inglés: «%s»" % rol2)
	Idioma.aplicar("es")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.ruta))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Ajustes.RUTA))
