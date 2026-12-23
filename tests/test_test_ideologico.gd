extends SceneTree
## §R13 (23-dic-2026): el test ideológico sortea 6 preguntas de un banco de 12 (data/ideologia.json › preguntas + banco, › sorteo)
## y dice bajo cada respuesta qué mueve. Comprueba: 6 preguntas, las fijas primero, sin repetir; el sorteo cambia con la semilla y con
## 60 semillas salen las 12; la misma semilla da el mismo sorteo; responder todo a la izquierda o todo a la derecha lleva a perfiles
## distintos en cualquier sorteo (el rango de los ejes se mantiene); la explicación nombra los dos ejes y el perfil, también en inglés.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO: ", msg)


func _init() -> void:
	_correr.call_deferred()  # diferido: el árbol ya existe y las traducciones de plantillas se sueltan al salir (si no, Godot aborta)


func _correr() -> void:
	var ideo: Dictionary = Datos.cargar_todo()["ideologia"]
	var cfg: Dictionary = ideo["sorteo"]
	_check((ideo["preguntas"] as Array).size() + (ideo["banco"] as Array).size() >= 10, "banco de 10 a 12 preguntas")
	var vistas := {}
	var distintos := {}
	for s in range(1, 61):
		var q := TestIdeologico.sorteo(ideo, s)
		_check(q.size() == int(cfg["total"]), "%d preguntas (semilla %d)" % [int(cfg["total"]), s])
		var ids: Array = q.map(func(x: Dictionary) -> String: return String(x["id"]))
		_check(ids.slice(0, (cfg["fijas"] as Array).size()) == cfg["fijas"], "las fijas van primero")
		var unicos := {}
		for i in ids:
			unicos[i] = true
			vistas[i] = true
		_check(unicos.size() == ids.size(), "sin preguntas repetidas")
		distintos[",".join(ids)] = true
		var izq: Array = q.map(func(x: Dictionary) -> Dictionary: return x["opciones"][0])
		var der: Array = q.map(func(x: Dictionary) -> Dictionary: return x["opciones"][4])
		var ei := GeneradorPartido.calcular_ejes(izq)
		var ed := GeneradorPartido.calcular_ejes(der)
		_check(ei.x <= -0.6 and ed.x >= 0.6, "todo a la izquierda y todo a la derecha llegan a los extremos del eje económico (semilla %d: %.2f, %.2f)" % [s, ei.x, ed.x])
		_check(GeneradorPartido.perfil_para(ei.x, ei.y, ideo) != GeneradorPartido.perfil_para(ed.x, ed.y, ideo), "los extremos dan perfiles distintos")
	_check(vistas.size() == (ideo["preguntas"] as Array).size() + (ideo["banco"] as Array).size(), "con 60 semillas salen todas las preguntas (%d)" % vistas.size())
	_check(distintos.size() >= 10, "el sorteo cambia con la semilla (%d sorteos distintos)" % distintos.size())
	var s7a := JSON.stringify(TestIdeologico.sorteo(ideo, 7))
	var s7b := JSON.stringify(TestIdeologico.sorteo(ideo, 7))
	_check(s7a == s7b, "misma semilla, mismo sorteo")
	var op: Dictionary = ideo["preguntas"][0]["opciones"][0]
	var t := TestIdeologico.explica(op, [], ideo)
	_check(t.contains("Economía") and t.contains("más Estado") and t.contains("Instituciones") and t.contains("Quedarías en"), "explicación en español: %s" % t)
	Idioma.aplicar("en")
	var te := TestIdeologico.explica(op, [], ideo)
	_check(te.contains("Economy") and te.contains("more state") and te.contains("Institutions") and not te.contains("Economía"), "explicación en inglés: %s" % te)
	print("TEST IDEOLÓGICO: %d preguntas en el banco, %d sorteos distintos en 60 semillas; «%s» / «%s»" % [vistas.size(), distintos.size(), t, te])
	Idioma.aplicar("es")
	if _fallos == 0:
		print("TEST IDEOLÓGICO OK")
	quit(0 if _fallos == 0 else 1)
